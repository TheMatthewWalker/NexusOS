#!/usr/bin/env python3
"""Slow keys and bounce keys (Settings, Accessibility), as in Windows' Filter Keys.

  slow keys    a key counts only once it has been held for SLOW ms, so a brush
               against the wrong key types nothing
  bounce keys  pressing the same key again within BOUNCE ms of letting it go is
               ignored, for hands that tremble or press twice

Hyprland has no AccessX of its own, so this runs below the desktop, as root:
each keyboard is grabbed (EVIOCGRAB) and its keys come out of a virtual
keyboard ("nexus filter keys") after filtering. Everything that is not a key
(and the keyboard's lights) passes through untouched. If this stops for any
reason, the grab ends with it and the keyboards work as they did before.

  nexus-filter-keys --slow 500 --bounce 0     options from nix/modules/filter-keys.nix
  nexus-filter-keys ... --only "keyd virtual keyboard"
                     with sticky keys on: keyd has the keyboards, so filter its keyboard alone
"""
import argparse
import asyncio
import sys

NAME = "nexus filter keys"
# The virtual keyboard's id, which keyd (sticky keys) is told to leave alone.
VENDOR, PRODUCT = 0x4E58, 0x464B
DOWN, UP, REPEAT = 1, 0, 2


class Filter:
    """The decisions alone, with times in seconds: feed() each key event, poll() when due."""

    def __init__(self, slow_ms=0, bounce_ms=0):
        self.slow = max(0, slow_ms) / 1000.0
        self.bounce = max(0, bounce_ms) / 1000.0
        self.held = {}             # code -> time pressed, waiting out slow keys
        self.passed = set()        # codes whose press went out
        self.dropped = set()       # codes whose press was ignored (bounce), until let go
        self.last_up = (None, -1e9)

    def feed(self, code, value, now):
        """The (code, value) events to send for one key event."""
        if value == DOWN:
            last_code, last_time = self.last_up
            if self.bounce and code == last_code and now - last_time < self.bounce:
                self.dropped.add(code)
                return []
            if self.slow:
                self.held[code] = now
                return []
            self.passed.add(code)
            return [(code, DOWN)]
        if value == REPEAT:
            return [(code, REPEAT)] if code in self.passed else []
        # let go
        self.held.pop(code, None)
        if code in self.dropped:
            self.dropped.discard(code)
            return []
        if code in self.passed:
            self.passed.discard(code)
            self.last_up = (code, now)
            return [(code, UP)]
        return []                  # let go before slow keys counted it: nothing was typed

    def poll(self, now):
        """Presses that have now been held long enough."""
        out = []
        for code, since in sorted(self.held.items(), key=lambda kv: kv[1]):
            if now - since >= self.slow - 1e-6:
                del self.held[code]
                self.passed.add(code)
                out.append((code, DOWN))
        return out

    def next_due(self):
        return min(self.held.values()) + self.slow if self.held else None


def is_keyboard(device, evdev, only=""):
    if device.name.startswith(NAME) or (only and device.name != only):
        return False
    keys = device.capabilities().get(evdev.ecodes.EV_KEY, [])
    return evdev.ecodes.KEY_A in keys and evdev.ecodes.KEY_SPACE in keys


async def serve(path, slow, bounce, evdev, active, only=""):
    device = evdev.InputDevice(path)
    try:
        if not is_keyboard(device, evdev, only):
            return
        out = evdev.UInput.from_device(device, name=f"{NAME} ({device.name})"[:79], vendor=VENDOR, product=PRODUCT)
        try:
            device.grab()
        except OSError:            # another program has it (keyd, for sticky keys): its own keyboard comes here instead
            out.close()
            return
        loop = asyncio.get_running_loop()
        f = Filter(slow, bounce)
        timer = None

        def send(events):
            for code, value in events:
                out.write(evdev.ecodes.EV_KEY, code, value)
            if events:
                out.syn()

        def due():
            nonlocal timer
            timer = None
            send(f.poll(loop.time()))
            arm()

        def arm():
            nonlocal timer
            when = f.next_due()
            if when is not None and timer is None:
                timer = loop.call_at(when, due)

        try:
            async for event in device.async_read_loop():
                if event.type == evdev.ecodes.EV_KEY:
                    send(f.feed(event.code, event.value, loop.time()))
                    arm()
                elif event.type != evdev.ecodes.EV_SYN:
                    out.write(event.type, event.code, event.value)
                    out.syn()
        finally:
            if timer:
                timer.cancel()
            try:
                device.ungrab()
            except OSError:
                pass
            out.close()
    except OSError:
        pass                       # unplugged
    finally:
        active.discard(path)
        device.close()


async def main_loop(slow, bounce, only=""):
    import evdev
    active = set()
    while True:                    # keyboards plugged in later are picked up within two seconds
        for path in evdev.list_devices():
            if path not in active:
                active.add(path)
                asyncio.ensure_future(serve(path, slow, bounce, evdev, active, only))
        await asyncio.sleep(2)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Slow keys and bounce keys")
    parser.add_argument("--slow", type=int, default=0, help="ms a key is held before it counts (0: off)")
    parser.add_argument("--bounce", type=int, default=0, help="ms in which pressing the same key again is ignored (0: off)")
    parser.add_argument("--only", default="", help="filter only the keyboard with this name")
    args = parser.parse_args(argv)
    if not args.slow and not args.bounce:
        return 0
    asyncio.run(main_loop(min(args.slow, 5000), min(args.bounce, 5000), args.only))
    return 0


if __name__ == "__main__":
    sys.exit(main())
