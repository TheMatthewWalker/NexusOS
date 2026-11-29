# Slow keys and bounce keys (Settings, Accessibility), each off until turned
# on through Guardian, as Windows' Filter Keys: with slow keys a key counts
# only once it has been held a moment, so brushing the wrong key types
# nothing; with bounce keys pressing the same key again straight after is
# ignored. scripts/desktop/nexus_filter_keys.py grabs each keyboard below the
# desktop and types through a virtual one; if it stops, the keyboards work as
# before. With sticky keys too, keyd has the keyboards and this filters keyd's
# keyboard alone, and keyd leaves this one's keyboard (4e58:464b) alone, so
# neither takes the other's.
{ config, lib, pkgs, ... }:
let
  cfg = config.nexusos.accessibility;
  python = pkgs.python3.withPackages (ps: [ ps.evdev ]);
  slow = if cfg.slowKeys.enable then cfg.slowKeys.delay else 0;
  bounce = if cfg.bounceKeys.enable then cfg.bounceKeys.delay else 0;
  only = lib.optionalString cfg.stickyKeys.enable " --only 'keyd virtual keyboard'";
in
{
  options.nexusos.accessibility = {
    slowKeys.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Slow keys: a key counts only once it has been held for slowKeys.delay milliseconds.";
    };
    slowKeys.delay = lib.mkOption {
      type = lib.types.ints.between 100 2000;
      default = 500;
      description = "How long a key is held before it counts, in milliseconds.";
    };
    bounceKeys.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Bounce keys: pressing the same key again within bounceKeys.delay milliseconds is ignored.";
    };
    bounceKeys.delay = lib.mkOption {
      type = lib.types.ints.between 100 2000;
      default = 500;
      description = "How soon after letting go a second press of the same key is ignored, in milliseconds.";
    };
  };

  config = lib.mkIf (cfg.slowKeys.enable || cfg.bounceKeys.enable) {
    boot.kernelModules = [ "uinput" ];
    systemd.services.nexus-filter-keys = {
      description = "Slow keys and bounce keys";
      wantedBy = [ "multi-user.target" ];
      after = [ "keyd.service" ];
      serviceConfig = {
        ExecStart = "${python}/bin/python3 -I ${../../scripts/desktop/nexus_filter_keys.py} --slow ${toString slow} --bounce ${toString bounce}${only}";
        Restart = "always";
        RestartSec = 2;
        # It needs the input devices and uinput, and nothing else.
        DeviceAllow = [ "char-input rw" "/dev/uinput rw" ];
        DevicePolicy = "closed";
        PrivateNetwork = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        NoNewPrivileges = true;
        RestrictAddressFamilies = [ "AF_UNIX" ];
        CapabilityBoundingSet = [ "" ];
      };
    };
  };
}
