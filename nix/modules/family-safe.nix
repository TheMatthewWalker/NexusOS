# Blocking adult and harmful websites for the whole computer (Settings,
# Accounts, for families), off until turned on through Guardian
# (nexusos.familySafe.enable): every name is looked up through Cloudflare's
# 1.1.1.1 for Families, which refuses malware and adult sites, whatever
# network the computer is on. NetworkManager's global DNS overrides each
# network's own, and Firefox and Chromium are held to the same service over
# encrypted DNS, so their own "secure DNS" cannot go round it. Only an
# administrator can turn it off. It is not perfect: a VPN or a browser
# brought from elsewhere can still go round it.
{ config, lib, ... }:
let
  doh = "https://family.cloudflare-dns.com/dns-query";
in
{
  options.nexusos.familySafe.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Block adult and malware websites for everyone, through 1.1.1.1 for Families (DNS), in every browser and network.";
  };

  config = lib.mkIf config.nexusos.familySafe.enable {
    warnings = lib.optional config.nexusos.directory.enable
      "Blocking websites for families sends every lookup to 1.1.1.1 for Families, so a company directory's own names may not be found.";
    networking.networkmanager.settings."global-dns-domain-*".servers = "1.1.1.3,1.0.0.3,2606:4700:4700::1113,2606:4700:4700::1003";
    programs.firefox.policies.DNSOverHTTPS = { Enabled = true; ProviderURL = doh; Fallback = false; Locked = true; };
    programs.chromium = {
      enable = true;
      extraOpts = {
        DnsOverHttpsMode = "secure";
        DnsOverHttpsTemplates = doh;
        ForceGoogleSafeSearch = true;
        ForceYouTubeRestrict = 1;      # moderate
      };
    };
  };
}
