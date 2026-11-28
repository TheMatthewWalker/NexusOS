# The Xbox Wireless Adapter (the USB dongle that pairs Xbox controllers and
# headsets without Bluetooth), through the xone driver. Off until turned on
# through Guardian (nexusos.gaming.xboxDongle.enable): the adapter needs
# Microsoft's own firmware (unfree, downloaded from Microsoft when it is
# turned on), and xone sets aside two kernel drivers it replaces: xpad (wired
# Xbox controllers, which xone and xpad-noone drive instead) and mt76x2u,
# which some MediaTek USB Wi-Fi adapters use. Xbox controllers over
# Bluetooth need none of this (xpadneo, always on).
{ config, lib, ... }:
{
  options.nexusos.gaming.xboxDongle.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "The Xbox Wireless Adapter for Xbox controllers and headsets (xone, with Microsoft's firmware).";
  };

  config = lib.mkIf config.nexusos.gaming.xboxDongle.enable {
    hardware.xone.enable = true;
    nexusos.unfree.names = [ "xone-dongle-firmware" ];
  };
}
