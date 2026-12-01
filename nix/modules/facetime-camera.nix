# The FaceTime HD camera in MacBooks from about 2013 to 2017 (Broadcom
# 14e4:1570), through the facetimehd driver, which the kernel does not carry.
# Off until turned on through Guardian (nexusos.hardware.facetimeCamera.enable),
# from Settings, Health when the camera has no driver: the camera needs
# Apple's own firmware (unfree, taken from Apple's Boot Camp download when it
# is turned on). The driver crashes the computer if it is loaded while the
# computer sleeps, so NixOS unloads it before sleep and loads it again after.
{ config, lib, ... }:
{
  options.nexusos.hardware.facetimeCamera.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "The FaceTime HD camera in older MacBooks (facetimehd, with Apple's firmware).";
  };

  config = lib.mkIf config.nexusos.hardware.facetimeCamera.enable {
    hardware.facetimehd.enable = true;
    nexusos.unfree.names = [ "facetimehd-firmware" ];
  };
}
