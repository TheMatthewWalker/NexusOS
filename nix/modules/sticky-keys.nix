# Sticky keys (Settings, Accessibility), off until turned on through
# Guardian (nexusos.accessibility.stickyKeys.enable): Shift, Ctrl, Alt and
# Super can be pressed one at a time, as Windows' Sticky Keys. Press Ctrl,
# let go, then C: that is Ctrl+C. Hyprland has no AccessX of its own, so
# keyd does it for every keyboard, below the desktop: a modifier tapped on
# its own applies to the next key; held as usual, it works as usual.
{ config, lib, ... }:
{
  options.nexusos.accessibility.stickyKeys.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Sticky keys: Shift, Ctrl, Alt and Super pressed one at a time apply to the next key (keyd one-shot modifiers).";
  };

  config = lib.mkIf config.nexusos.accessibility.stickyKeys.enable {
    services.keyd = {
      enable = true;
      keyboards.default = {
        # Every keyboard but the slow and bounce keys one (nix/modules/filter-keys.nix), which filters keyd's.
        ids = [ "*" "-4e58:464b" ];
        settings.main = {
          shift = "oneshot(shift)";
          control = "oneshot(control)";
          leftalt = "oneshot(alt)";
          rightalt = "oneshot(altgr)";
          meta = "oneshot(meta)";
        };
      };
    };
  };
}
