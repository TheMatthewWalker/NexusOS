# Netflix, Disney+ and Spotify's web player in Chromium: Google's Widevine
# module, off until turned on through Guardian (nexusos.chromium.widevine.enable)
# from Settings, Default apps. Firefox already plays them (it fetches Widevine
# itself, nix/modules/apps.nix). Widevine may not be passed on, so it is not in
# the installer: turning this on downloads it from Google onto this computer.
# Chromium itself is the same build; only its wrapper adds the module.
{ config, lib, ... }:
{
  options.nexusos.chromium.widevine.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Protected video and music (Netflix, Spotify) in Chromium, with Google's Widevine module.";
  };

  config = lib.mkIf config.nexusos.chromium.widevine.enable {
    nixpkgs.overlays = [ (final: prev: { chromium = prev.chromium.override { enableWideVine = true; }; }) ];
    # Widevine is unfree, and Chromium with it is marked unfree too (the same build).
    nexusos.unfree.names = [ "widevine-cdm" "chromium" "chromium-unwrapped" ];
    environment.etc."nexus/chromium-widevine".text = "on\n";
  };
}
