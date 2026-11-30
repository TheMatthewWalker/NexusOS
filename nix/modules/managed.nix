# Managed settings and policies for an organisation (a school, a company),
# from the system's own configuration (/etc/nixos/local.nix), for everyone
# on this computer:
#
#  - settings: desktop settings fixed for everyone. The shell applies them
#    at login and Settings will not change them ("set by your organisation").
#    Keys are desktop.json's (shell/qml/DesktopSettings.qml), for example:
#      nexusos.managed.settings = { appTheme = "light"; screenOffMinutes = 10; crashNotices = true; };
#  - browser: Firefox's and Chromium's policies (a start page, bookmarks,
#    sites blocked, extensions installed for everyone, private windows and
#    saved passwords), which their own settings show as set by the organisation;
#  - apps.blocked: apps nobody may use here, closed within a minute with a
#    notice saying why (by command name or Flathub id, as screen time);
#  - nexus: whether Nexus may use a cloud model at all, how long it keeps
#    conversations, and notes it follows before the person's own.
{ config, lib, pkgs, ... }:
let
  cfg = config.nexusos.managed;
  b = cfg.browser;
  host = "[A-Za-z0-9]([A-Za-z0-9-]{0,62}[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]{0,62}[A-Za-z0-9])?)+";
  appName = "[a-z0-9][a-z0-9._+-]{0,79}";
  chromeId = "[a-p]{32}";
  browserOn = b.homepage != null || b.bookmarks != [ ] || b.blockedSites != [ ] || !b.privateBrowsing
    || !b.savePasswords || b.firefoxExtensions != { } || b.chromiumExtensions != [ ];
in
{
  options.nexusos.managed = {
    settings = lib.mkOption {
      type = with lib.types; attrsOf (oneOf [ bool int str float ]);
      default = { };
      example = { appTheme = "light"; screenOffMinutes = 10; };
      description = "Desktop settings fixed for everyone on this computer (desktop.json keys). Settings shows them as set by the organisation.";
    };

    browser = {
      homepage = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "https://intranet.example.com";
        description = "The page Firefox and Chromium open at start and with Home, for everyone.";
      };
      bookmarks = lib.mkOption {
        type = lib.types.listOf (lib.types.submodule {
          options = {
            name = lib.mkOption { type = lib.types.str; description = "What the bookmark is called."; };
            url = lib.mkOption { type = lib.types.str; description = "Where it goes (https://…)."; };
          };
        });
        default = [ ];
        example = [{ name = "Timetable"; url = "https://school.example.com/timetable"; }];
        description = "Bookmarks on the bookmarks bar of Firefox and Chromium for everyone, which they cannot remove.";
      };
      blockedSites = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "example.com" "games.example.net" ];
        description = "Websites (with every page and subdomain) Firefox and Chromium will not open.";
      };
      privateBrowsing = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether private (incognito) windows may be opened.";
      };
      savePasswords = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether the browsers offer to save passwords.";
      };
      firefoxExtensions = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        example = { "uBlock0@raymondhill.net" = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi"; };
        description = "Firefox extensions installed for everyone and not removable: the extension's id and where to download it.";
      };
      chromiumExtensions = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "cjpalhdlnbpafiamejdnhcphjbkeiagm" ];
        description = "Chromium extensions installed for everyone from the Chrome Web Store, by their 32-letter id.";
      };
    };

    apps.blocked = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "steam" "discord" ];
      description = ''
        Apps nobody may use on this computer: a program's command name, or a
        Flathub app's id or the last part of it (com.valvesoftware.Steam is
        "steam"). Closed within a minute, with a notice saying the
        organisation does not allow it.
      '';
    };

    nexus = {
      cloud = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether Nexus may send questions to a cloud model at all. false keeps every answer on this computer, whatever is chosen in Settings.";
      };
      historyDays = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        example = 7;
        description = "Days Nexus keeps conversations before forgetting them. null keeps the default.";
      };
      notes = lib.mkOption {
        type = lib.types.lines;
        default = "";
        example = "Staff save work to the S: drive, which is ~/Shared. IT help: extension 4000.";
        description = "What Nexus should know about this organisation, followed before the person's own notes (at most 4,000 characters are read).";
      };
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = lib.all (s: builtins.match host s != null) b.blockedSites;
          message = "nexusos.managed.browser.blockedSites: give site names such as example.com (no https:// or paths).";
        }
        {
          assertion = lib.all (u: builtins.match "https?://[^[:space:]]+" u != null)
            ((lib.optional (b.homepage != null) b.homepage) ++ map (x: x.url) b.bookmarks);
          message = "nexusos.managed.browser: the homepage and bookmarks must be https:// (or http://) addresses.";
        }
        {
          assertion = lib.all (i: builtins.match chromeId i != null) b.chromiumExtensions;
          message = "nexusos.managed.browser.chromiumExtensions: use the 32-letter id from the Chrome Web Store.";
        }
        {
          assertion = lib.all (u: builtins.match "https://[^[:space:]]+" u != null) (lib.attrValues b.firefoxExtensions);
          message = "nexusos.managed.browser.firefoxExtensions: each extension's download address must be https://.";
        }
        {
          assertion = lib.all (a: builtins.match appName a != null) cfg.apps.blocked;
          message = "nexusos.managed.apps.blocked: use names such as steam or com.discordapp.Discord, in lower case.";
        }
      ];
    }

    (lib.mkIf (cfg.settings != { }) {
      environment.etc."nexus/managed.json".text = builtins.toJSON cfg.settings;
    })

    (lib.mkIf browserOn {
      programs.firefox.policies = lib.mkMerge [
        (lib.mkIf (b.homepage != null) {
          Homepage = { URL = b.homepage; Locked = true; StartPage = "homepage"; };
        })
        (lib.mkIf (b.bookmarks != [ ]) {
          DisplayBookmarksToolbar = "always";
          Bookmarks = map (x: { Title = x.name; URL = x.url; Placement = "toolbar"; }) b.bookmarks;
        })
        (lib.mkIf (b.blockedSites != [ ]) {
          WebsiteFilter.Block = lib.concatMap (s: [ "*://${s}/*" "*://*.${s}/*" ]) b.blockedSites;
        })
        (lib.mkIf (!b.privateBrowsing) { DisablePrivateBrowsing = true; })
        (lib.mkIf (!b.savePasswords) { PasswordManagerEnabled = false; OfferToSaveLogins = false; })
        (lib.mkIf (b.firefoxExtensions != { }) {
          ExtensionSettings = lib.mapAttrs (_: url: { installation_mode = "force_installed"; install_url = url; }) b.firefoxExtensions;
        })
      ];
      programs.chromium = {
        enable = true;
        homepageLocation = lib.mkIf (b.homepage != null) b.homepage;
        extensions = lib.mkIf (b.chromiumExtensions != [ ]) b.chromiumExtensions;
        extraOpts = lib.mkMerge [
          (lib.mkIf (b.homepage != null) {
            HomepageIsNewTabPage = false;
            RestoreOnStartup = 4;                 # open these pages
            RestoreOnStartupURLs = [ b.homepage ];
          })
          (lib.mkIf (b.bookmarks != [ ]) {
            BookmarkBarEnabled = true;
            ManagedBookmarks = [{ toplevel_name = "Organisation"; }] ++ map (x: { inherit (x) name url; }) b.bookmarks;
          })
          (lib.mkIf (b.blockedSites != [ ]) { URLBlocklist = b.blockedSites; })
          (lib.mkIf (!b.privateBrowsing) { IncognitoModeAvailability = 1; })   # 1: not available
          (lib.mkIf (!b.savePasswords) { PasswordManagerEnabled = false; })
        ];
      };
    })

    (lib.mkIf (cfg.apps.blocked != [ ]) {
      environment.etc."nexus/managed-apps.json".text = builtins.toJSON { apps = cfg.apps.blocked; };
      systemd.services.nexus-organisation-apps = {
        description = "Close the apps the organisation does not allow";
        path = [ pkgs.systemd pkgs.util-linux pkgs.libnotify ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.python3}/bin/python3 -I ${../../scripts/accounts/nexus_screen_time.py} organisation";
        };
      };
      systemd.timers.nexus-organisation-apps = {
        wantedBy = [ "timers.target" ];
        timerConfig = { OnCalendar = "minutely"; AccuracySec = "5s"; };
      };
    })

    (lib.mkIf (!cfg.nexus.cloud) {
      services.nexus-core.allowCloudEgress = lib.mkForce false;
    })
    (lib.mkIf (cfg.nexus.historyDays != null) {
      services.nexus-core.extraEnvironment.NEXUS_HISTORY_MAX_DAYS = toString cfg.nexus.historyDays;
    })
    (lib.mkIf (cfg.nexus.notes != "") {
      environment.etc."nexus/organisation-notes.md".text = cfg.nexus.notes;
    })
  ];
}
