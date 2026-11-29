# Smart cards and their readers: national ID cards (eID), work and
# government badges (PIV, CAC), signing cards, and the cards in security
# keys that GnuPG and SSH use. pcscd talks to the reader (started when
# something asks); OpenSC knows the cards, and is registered with p11-kit, so
# Chromium and other NSS apps find it, and with Firefox by policy, so a site
# that asks for a certificate on the card gets it after the card's PIN.
{ config, lib, pkgs, ... }:
let
  module = "${pkgs.opensc}/lib/opensc-pkcs11.so";
in
{
  options.nexusos.smartcards.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Smart card readers and cards (eID, PIV/CAC badges, signing cards): pcscd and OpenSC, in Firefox and Chromium.";
  };

  config = lib.mkIf config.nexusos.smartcards.enable {
    services.pcscd.enable = true;
    environment.systemPackages = [ pkgs.opensc pkgs.pcsc-tools ];
    environment.etc."pkcs11/modules/opensc.module".text = ''
      module: ${module}
    '';
    programs.firefox.policies.SecurityDevices.Add.OpenSC = module;
  };
}
