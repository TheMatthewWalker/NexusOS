# The guest account (nix/modules/guest.nix): it logs in with no password
# (greetd's PAM) while other accounts still need theirs, and everything the
# guest leaves behind is wiped when their user manager stops (log out) and
# at start-up, with the home folder back, empty and private.
{ pkgs, guestModule }:
pkgs.testers.runNixOSTest {
  name = "guest";
  nodes.machine = { pkgs, ... }: {
    imports = [ guestModule ];
    system.stateVersion = "26.05";
    nexusos.guest.enable = true;
    users.users.alice = { isNormalUser = true; password = "alice-password-1"; };
    environment.systemPackages = [ pkgs.pamtester ];
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    # The start-up reset ran, and succeeded (a oneshot: inactive afterwards).
    machine.succeed("test \"$(systemctl show -P Result nexus-guest-reset.service)\" = success")
    machine.succeed("test \"$(systemctl show -P ExecMainStartTimestampMonotonic nexus-guest-reset.service)\" != 0")

    # No password for the guest; alice still needs hers.
    machine.succeed("printf '\\n' | pamtester greetd guest authenticate")
    machine.fail("printf '\\n' | pamtester greetd alice authenticate")
    machine.succeed("printf 'alice-password-1\\n' | pamtester greetd alice authenticate")

    # The guest uses the computer: files at home, a process left running.
    machine.succeed("systemctl start user@1999.service")
    machine.succeed("su guest -s /bin/sh -c 'echo secret > ~/notes.txt; mkdir -p ~/.mozilla; touch ~/.mozilla/history'")
    machine.succeed("su guest -s /bin/sh -c 'setsid sleep 1000 >/dev/null 2>&1 &'")
    machine.succeed("pgrep -u guest sleep")

    # Log out: the user manager stops, and the wipe runs.
    machine.succeed("systemctl stop user@1999.service")
    machine.wait_until_fails("pgrep -u guest sleep")
    machine.fail("test -e /home/guest/notes.txt")
    machine.fail("test -e /home/guest/.mozilla")
    assert machine.succeed("stat -c '%U %a' /home/guest").strip() == "guest 700"

    # Something left behind before a power cut is gone after the next start.
    machine.succeed("su guest -s /bin/sh -c 'echo left > ~/left.txt'")
    machine.shutdown()
    machine.start()
    machine.wait_for_unit("multi-user.target")
    machine.fail("test -e /home/guest/left.txt")
    assert machine.succeed("stat -c '%U %a' /home/guest").strip() == "guest 700"
  '';
}
