# Slow keys and bounce keys (nix/modules/filter-keys.nix) on a real kernel:
# the keyboard is grabbed and keys come out of "nexus filter keys", filtered.
#  - bounce: the same key twice in quick succession comes out once;
#  - slow, with sticky keys (keyd) too: a short press types nothing, a long one
#    types, and keyd's and this keyboard do not take each other's.
{ pkgs, filterKeysModule, stickyKeysModule }:
let
  # Every filtered keyboard, including ones that appear later: QEMU has a PS/2
  # and a virtio keyboard, and types on the virtio one.
  reader = pkgs.writers.writePython3 "read-keys" { libraries = [ pkgs.python3Packages.evdev ]; } ''
    import select
    import sys
    import evdev
    devices, seen = {}, set()
    with open(sys.argv[1], "a", buffering=1) as out:
        out.write("ready\n")
        while True:
            for path in evdev.list_devices():
                if path not in seen:
                    seen.add(path)
                    d = evdev.InputDevice(path)
                    if d.name.startswith("nexus filter keys"):
                        devices[path] = d
                    else:
                        d.close()
            ready, _, _ = select.select(list(devices.values()), [], [], 0.2)
            for d in ready:
                for e in d.read():
                    if e.type == evdev.ecodes.EV_KEY and e.value == 1:
                        out.write(evdev.ecodes.KEY[e.code] + "\n")
  '';
  node = extra: { ... }: {
    imports = [ filterKeysModule stickyKeysModule extra ];
    system.stateVersion = "26.05";
  };
in
pkgs.testers.runNixOSTest {
  name = "filter-keys";
  nodes.bounce = node { nexusos.accessibility.bounceKeys.enable = true; };
  nodes.slow = node {
    nexusos.accessibility.slowKeys = { enable = true; delay = 300; };
    nexusos.accessibility.stickyKeys.enable = true;
  };

  testScript = ''
    import time

    def keys(m):
        return m.succeed("grep -v '^ready' /tmp/keys || true").split()

    def start(m, keyboard):
        m.wait_for_unit("nexus-filter-keys.service")
        # The keyboard QEMU types on, filtered, before any key is sent.
        m.wait_until_succeeds(f"grep -q 'nexus filter keys ({keyboard})' /proc/bus/input/devices")
        m.succeed("systemd-run --unit read-keys ${reader} /tmp/keys")
        m.wait_until_succeeds("grep -q ready /tmp/keys")
        time.sleep(1)

    start_all()

    with subtest("bounce keys: a second press straight after is ignored"):
        start(bounce, "QEMU Virtio Keyboard")
        bounce.send_key("a")
        bounce.send_key("a")
        time.sleep(1)
        bounce.send_key("a")
        bounce.send_key("b")
        bounce.wait_until_succeeds("grep -q KEY_B /tmp/keys")
        assert keys(bounce) == ["KEY_A", "KEY_A", "KEY_B"], keys(bounce)

    with subtest("slow keys, through keyd: only a key held long enough counts"):
        start(slow, "keyd virtual keyboard")
        print(slow.succeed("grep -A1 '^N: Name=\"nexus filter keys' /proc/bus/input/devices"))
        slow.send_monitor_command("sendkey x 50")
        slow.send_monitor_command("sendkey y 700")
        slow.wait_until_succeeds("grep -q KEY_Y /tmp/keys")
        time.sleep(1)
        assert keys(slow) == ["KEY_Y"], keys(slow)
        # One filter keyboard, made once: neither keyd nor the filter took the other's.
        assert slow.succeed("grep -c 'nexus filter keys' /proc/bus/input/devices").strip() == "1"
        slow.succeed("systemctl is-active keyd.service nexus-filter-keys.service")
  '';
}
