# Smart cards and their readers: national ID cards (eID), work and
# government badges (PIV, CAC), signing cards, and the cards in security
# keys that GnuPG and SSH use. pcscd talks to the reader (started when
# something asks); OpenSC knows the cards, and is registered with p11-kit, so
# Chromium and other NSS apps find it, and with Firefox by policy, so a site
# that asks for a certificate on the card gets it after the card's PIN.
#
# NFC readers on USB (ACS ACR122U and ACR1252U, SCM, Identiv) are smart card
# readers too: pcscd uses them through CCID and ACS's own driver, so contactless
# eID cards and the apps that read cards work, and pcsc_scan shows a tag's id
# when one is held to the reader. The kernel's pn533 NFC driver would take
# the ACR122U first and leave pcscd nothing, so it is not loaded.
{ config, lib, pkgs, ... }:
let
  module = "${pkgs.opensc}/lib/opensc-pkcs11.so";
in
{
  options.nexusos.smartcards.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Smart card and NFC readers and cards (eID, PIV/CAC badges, signing cards, NFC tags): pcscd and OpenSC, in Firefox and Chromium.";
  };

  config = lib.mkIf config.nexusos.smartcards.enable {
    services.pcscd.enable = true;
    services.pcscd.plugins = [ pkgs.acsccid ];     # with CCID, which NixOS adds
    boot.blacklistedKernelModules = [ "pn533_usb" "pn533" ];
    environment.systemPackages = [ pkgs.opensc pkgs.pcsc-tools ];
    environment.etc."pkcs11/modules/opensc.module".text = ''
      module: ${module}
    '';
    programs.firefox.policies.SecurityDevices.Add.OpenSC = module;
  };
}
