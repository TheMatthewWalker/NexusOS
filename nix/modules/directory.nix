# Joining a company or school directory (Active Directory, or Samba as one),
# off until turned on through Guardian (nexusos.directory.enable) from
# Settings, Accounts. Then Settings, Accounts joins with the domain's name and
# an IT administrator's (nexus-directory, through nexus-account and pkexec),
# and SSSD answers for the domain's people: they log in as name@domain under
# "Someone else" on the login screen, their home folder is made the first
# time, and a person who has logged in here before can again with no network.
#
# The domain is not known when the system is built, so SSSD's own settings
# hold no domain: the join writes one to /var/lib/sssd/conf.d, and SSSD only
# starts once it is there.
{ config, lib, pkgs, ... }:
let
  directory = pkgs.writeShellScriptBin "nexus-directory" ''
    export PATH=${lib.makeBinPath [ pkgs.adcli pkgs.systemd pkgs.coreutils ]}
    exec ${pkgs.python3}/bin/python3 -I ${../../scripts/accounts/nexus_directory.py} "$@"
  '';
  snippet = "/var/lib/sssd/conf.d/nexus-directory.conf";
in
{
  options.nexusos.directory.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Join a company or school directory (Active Directory) from Settings, Accounts: SSSD, adcli and Kerberos.";
  };

  config = lib.mkIf config.nexusos.directory.enable {
    environment.systemPackages = [ directory pkgs.adcli pkgs.sssd pkgs.krb5 ];

    services.sssd = {
      enable = true;
      settings = {
        sssd = { services = "nss, pam"; config_file_version = 2; };
        nss = { };
        pam = { offline_credentials_expiration = 30; };
      };
    };
    systemd.services.sssd.unitConfig.ConditionPathExists = snippet;
    systemd.tmpfiles.rules = [ "d /var/lib/sssd/conf.d 0700 root root -" ];

    # Kerberos finds the domain's servers through DNS, as Windows does.
    security.krb5 = {
      enable = true;
      settings = {
        includedir = [ "/var/lib/sss/pubconf/krb5.include.d" ];
        libdefaults = { dns_lookup_realm = true; dns_lookup_kdc = true; rdns = false; ticket_lifetime = "24h"; renew_lifetime = "7d"; };
      };
    };

    # A home folder the first time someone from the directory logs in.
    security.pam.services.greetd.makeHomeDir = true;
    security.pam.services.login.makeHomeDir = true;
  };
}
