# Managed settings for an organisation (a school, a company): desktop
# settings fixed for everyone on this computer, from the system's own
# configuration. The shell applies them at login and Settings will not
# change them ("set by your organisation"). Keys are desktop.json's
# (shell/qml/DesktopSettings.qml), for example:
#   nexusos.managed.settings = { appTheme = "light"; screenOffMinutes = 10; crashNotices = true; };
{ config, lib, ... }:
let
  cfg = config.nexusos.managed;
in
{
  options.nexusos.managed.settings = lib.mkOption {
    type = with lib.types; attrsOf (oneOf [ bool int str float ]);
    default = { };
    example = { appTheme = "light"; screenOffMinutes = 10; };
    description = "Desktop settings fixed for everyone on this computer (desktop.json keys). Settings shows them as set by the organisation.";
  };

  config = lib.mkIf (cfg.settings != { }) {
    environment.etc."nexus/managed.json".text = builtins.toJSON cfg.settings;
  };
}
