# Slow keys and bounce keys (nix/modules/filter-keys.nix) on a real kernel:
# the keyboard is grabbed and keys come out of "nexus filter keys", filtered.
#  - bounce: the same key twice in quick succession comes out once;
#  - slow, with sticky keys (keyd) too: a short press types nothing, a long one
#    types, and keyd's and this keyboard do not take each other's.
{ pkgs, filterKeysModule, stickyKeysModule }:
let
  reader = pkgs.writers.writePython3 "read-keys" { libraries = [ pkgs.python3Packages.evdev ]; } ''
    import evdev
    import sys
    want = [d for d in map(evdev.InputDevice, evdev.list_devices())
            if d.name.startswith("nexus filter keys")]
    assert len(want) == 1, [d.name for d in want]
    with open(sys.argv[1], "a", buffering=1) as out:
        out.write("ready " + want[0].name + "\n")
        for e in want[0].read_loop():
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

    def start(m):
        m.wait_for_unit("nexus-filter-keys.service")
        m.wait_until_succeeds("grep -q 'nexus filter keys' /proc/bus/input/devices")
        m.succeed("systemd-run --unit read-keys ${reader} /tmp/keys")
        m.wait_until_succeeds("grep -q ready /tmp/keys")

    start_all()

    with subtest("bounce keys: a second press straight after is ignored"):
        start(bounce)
        bounce.send_key("a")
        bounce.send_key("a")
        time.sleep(1)
        bounce.send_key("a")
        bounce.send_key("b")
        bounce.wait_until_succeeds("grep -q KEY_B /tmp/keys")
        assert keys(bounce) == ["KEY_A", "KEY_A", "KEY_B"], keys(bounce)

    with subtest("slow keys, through keyd: only a key held long enough counts"):
        start(slow)
        print(slow.succeed("grep -A1 '^N: Name=\"nexus filter keys' /proc/bus/input/devices"))
        slow.succeed("grep -q 'nexus filter keys (keyd virtual keyboard)' /proc/bus/input/devices")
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
