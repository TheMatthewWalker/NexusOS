# Security updates for the system itself, delivered as Guardian changes
# (docs/GUARDIAN-DEPLOYMENT.md, "Security updates"). Flathub apps update on
# their own (apps.nix); this is for everything from nixpkgs: the kernel,
# Firefox, Chromium, the desktop and its libraries.
#
#   nexus-update-check  root, weekly once online (and when the person asks
#                       Nexus): moves only NexusOS's nixpkgs input forward on
#                       its release branch, in a copy of /etc/nixos, and records
#                       the new flake.lock in /var/lib/nexus-updates
#   Guardian            its builder builds and VM-tests the host configuration
#                       with that lock and signs what changed; the person
#                       approves it with their password; it is used from the next
#                       restart as a one-time trial, and only a confirmed trial
#                       copies the lock into /etc/nixos
#
# NexusOS's own source (/etc/nixos/nexusos) is never changed.
{ config, lib, pkgs, ... }:
let
  cfg = config.nexusos.updates;
  guardian = config.services.nexus-guardian;
  # The builder writes this file when the person asks Nexus to check now
  # (local_builder.py check-updates); the path unit below starts the check.
  request = "/var/lib/nexus-guardian-builder/work/update-requested";
  # Settings, Updates: which NexusOS channel to follow. Root, through pkexec
  # (an administrator's password); it only records the choice and asks for a
  # check. Moving to the other branch is then an update like any other
  # (system_update.py, CHANNELS): forward only, built, tested and approved.
  channel = pkgs.writeShellScriptBin "nexus-update-channel" ''
    case "''${1:-}" in
      stable|testing) ;;
      *) echo '{"error": "Choose stable or testing"}'; exit 2 ;;
    esac
    umask 022
    printf '%s\n' "$1" > /etc/nixos/nexusos-channel.tmp && ${pkgs.coreutils}/bin/mv /etc/nixos/nexusos-channel.tmp /etc/nixos/nexusos-channel
    ${pkgs.systemd}/bin/systemctl start --no-block nexus-update-check.service || true
    echo '{"message": "Following the '"$1"' channel. Guardian looks for its newest version now."}'
  '';
  channelPolicy = pkgs.writeTextDir "share/polkit-1/actions/org.nexusos.updates.policy" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
     "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <vendor>NexusOS</vendor>
      <action id="org.nexusos.updates.channel">
        <description>Choose the NexusOS update channel</description>
        <message>An administrator's password is needed to choose which NexusOS versions this computer gets.</message>
        <defaults>
          <allow_any>no</allow_any>
          <allow_inactive>no</allow_inactive>
          <allow_active>auth_admin</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">/run/current-system/sw/bin/nexus-update-channel</annotate>
      </action>
    </policyconfig>
  '';
  waitOnline = lib.optionalString config.networking.networkmanager.enable
    " --wait-online ${pkgs.networkmanager}/bin/nm-online";
in
{
  options.nexusos.updates = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Look for security updates weekly and offer them through Guardian.";
    };
    minFreeGiB = lib.mkOption {
      type = lib.types.ints.between 1 1000;
      default = 10;
      description = "Free space /nix needs before an update is fetched or built.";
    };
  };

  config = lib.mkIf (cfg.enable && guardian.enable && guardian.localBuilder.enable) {
    security.polkit.enable = true;
    environment.systemPackages = [ channel channelPolicy ];
    systemd.services.nexus-update-check = {
      description = "NexusOS: look for security updates and hand them to Guardian";
      after = [ "network-online.target" "nix-daemon.socket" "nexus-guardian-builder.service" ];
      wants = [ "network-online.target" ];
      path = [ config.nix.package ];
      environment = { NIX_REMOTE = "daemon"; HOME = "/var/lib/nexus-updates"; };
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${guardian.package}/bin/nexus-update-check --dir /var/lib/nexus-updates --host-flake /etc/nixos"
          + " --min-free-gib ${toString cfg.minFreeGiB}" + waitOnline;
        # 75: offline; try again in an hour rather than waiting a week.
        RestartForceExitStatus = "75";
        RestartSec = "1h";
        TimeoutStartSec = "2h";
        StateDirectory = "nexus-updates";
        StateDirectoryMode = "0700";
        UMask = "0077";
        # In the background: never in the way of what the person is doing.
        Nice = 19;
        CPUSchedulingPolicy = "idle";
        IOSchedulingClass = "idle";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ReadWritePaths = [ "/var/lib/nexus-updates" ];
      };
    };
    systemd.timers.nexus-update-check = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnCalendar = "weekly"; Persistent = true; RandomizedDelaySec = "1d"; };
    };
    # No ordering on the path unit itself: path units always come before
    # paths.target (so before basic.target), and after= Guardian's builder
    # here made a cycle that systemd broke by dropping a job, sometimes
    # Guardian's own key set-up. The service carries the ordering instead.
    systemd.paths.nexus-update-check = {
      wantedBy = [ "multi-user.target" ];
      pathConfig = { PathChanged = request; Unit = "nexus-update-check.service"; };
    };
  };
}
