# For developers, on every NexusOS computer:
#  - per-project tools: direnv (with nix-direnv) loads a project's flake
#    development shell when you enter its folder; `nexus-dev init LANGUAGE`
#    writes one (Python, Node, Rust, Go, Java, .NET, C/C++);
#  - containers without root: Podman's per-person socket, with DOCKER_HOST
#    pointing at it, so `docker`, `docker compose` and tools that talk to
#    Docker (VS Code Dev Containers, Testcontainers) work;
#  - SSH keys held by the login keyring (gcr-ssh-agent), so a key's
#    passphrase is asked once; Settings, Developer creates and copies keys;
#  - USB serial boards (Arduino, ESP32, Raspberry Pi Pico) for the person
#    (dialout), and Android phones for adb (android-tools);
#  - manuals offline: man pages for the system's commands, the C library
#    and POSIX (man-pages, man-pages-posix), with the index `man -k` and
#    `apropos` search;
#  - the everyday command-line tools (ripgrep, fd, jq, yq, bat, fzf, btop,
#    tmux, lazygit, gh, glab, delta, httpie, mkcert...) and programming fonts;
#  - a command that is not installed says which package has it, and
#    `, command` runs it once without installing (nix-index, comma; the index
#    is downloaded once a week);
#  - virtual machines (KVM, QEMU, virt-manager), off until turned on in
#    Settings, Developer, through Guardian (nexusos.developer.virtualMachines).
{ config, lib, pkgs, ... }:
let
  cfg = config.nexusos.developer;
  dev = pkgs.writeShellApplication {
    name = "nexus-dev";
    runtimeInputs = with pkgs; [ coreutils git direnv ];
    text = builtins.readFile ../../scripts/desktop/nexus-dev.sh;
  };
  # nix-index-database's weekly index, into ~/.cache/nix-index (where nix-locate and comma look).
  indexUpdate = pkgs.writeShellApplication {
    name = "nexus-nix-index-update";
    runtimeInputs = with pkgs; [ curl coreutils ];
    text = ''
      dir="''${XDG_CACHE_HOME:-$HOME/.cache}/nix-index"
      mkdir -p "$dir"
      curl -fsSL --retry 3 -o "$dir/files.new" \
        https://github.com/nix-community/nix-index-database/releases/latest/download/index-x86_64-linux
      mv -f "$dir/files.new" "$dir/files"
      echo "The command index is up to date."
    '';
  };
  windowsVm = pkgs.writeShellApplication {
    name = "nexus-windows-vm";
    runtimeInputs = with pkgs; [ libvirt virt-manager virt-viewer zenity libnotify gawk coreutils ];
    text = builtins.readFile ../../scripts/desktop/nexus-windows-vm.sh;
  };
in
{
  options.nexusos.developer = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Project tools (direnv, nexus-dev), rootless Docker-compatible containers, SSH keys in the keyring, serial boards.";
    };
    tailscale.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Tailscale: reach your own computers and development servers from anywhere, over WireGuard.";
    };
    lowPorts.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Let programs that are not root use ports from 80 up (net.ipv4.ip_unprivileged_port_start), so rootless containers can publish 80 and 443.";
    };
    virtualMachines.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Virtual machines: KVM with libvirt, QEMU and virt-manager (Windows or other systems in a window).";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      programs.direnv = { enable = lib.mkDefault true; nix-direnv.enable = lib.mkDefault true; };
      environment.systemPackages = [ dev pkgs.android-tools pkgs.openssh pkgs.nodejs pkgs.pipx
                                     (pkgs.python3.withPackages (ps: [ ps.pip ps.virtualenv ]))
                                     pkgs.man-pages pkgs.man-pages-posix
                                     # The tools developers reach for on any system.
                                     pkgs.ripgrep pkgs.fd pkgs.jq pkgs.yq-go pkgs.bat pkgs.fzf pkgs.btop pkgs.tree
                                     pkgs.tmux pkgs.lazygit pkgs.gh pkgs.glab pkgs.delta pkgs.eza pkgs.zoxide
                                     pkgs.shellcheck pkgs.httpie pkgs.wget pkgs.unzip pkgs.mkcert
                                     pkgs.comma indexUpdate pkgs.mise pkgs.chezmoi ];

      # A prompt that shows the git branch and changes, the project's language
      # version and how long the last command took (Starship), in bash, and in
      # zsh and fish for those who switch with `chsh -s $(which zsh)` or fish.
      programs.starship = { enable = lib.mkDefault true; settings = { add_newline = false; command_timeout = 400; }; };
      programs.zsh = { enable = lib.mkDefault true; autosuggestions.enable = true; syntaxHighlighting.enable = true; };
      # Completions from packages' man pages are made at build time by a tool
      # that is not part of the installed system, so an offline install could
      # not rebuild them; packages' own fish completions are used as they are.
      programs.fish = { enable = lib.mkDefault true; generateCompletions = lib.mkDefault false; };

      # mise, for projects that pin their tools with .tool-versions, .nvmrc,
      # .python-version or mise.toml (`mise install`); its downloads run
      # through nix-ld. Nothing changes in a folder without those files.
      programs.bash.interactiveShellInit = lib.mkAfter ''
        if command -v mise >/dev/null; then eval "$(mise activate bash)"; fi
      '';

      # Fonts for code: JetBrains Mono and Fira Code (with ligatures), and the
      # Nerd Font symbols prompts and file managers in the terminal use.
      fonts.packages = [ pkgs.jetbrains-mono pkgs.fira-code pkgs.nerd-fonts.symbols-only ];

      # git: "main" for new repositories, readable diffs (delta), and the
      # three-way view of merge conflicts.
      programs.git.config = {
        init.defaultBranch = lib.mkDefault "main";
        core.pager = lib.mkDefault "delta";
        interactive.diffFilter = lib.mkDefault "delta --color-only";
        delta.navigate = lib.mkDefault true;
        merge.conflictStyle = lib.mkDefault "zdiff3";
      };

      # "command not found" says which package has it (nix-index), and
      # `, command` runs it once (comma). The index comes ready-made from
      # nix-index-database, each week, per person.
      programs.command-not-found.enable = lib.mkForce false;
      programs.nix-index = { enable = true; enableBashIntegration = true; enableZshIntegration = true; enableFishIntegration = true; };
      systemd.user.services.nexus-nix-index = {
        description = "Download the index of which package has which command";
        serviceConfig = { Type = "oneshot"; Nice = 15; IOSchedulingClass = "idle"; ExecStart = "${indexUpdate}/bin/nexus-nix-index-update"; };
      };
      systemd.user.timers.nexus-nix-index = {
        wantedBy = [ "timers.target" ];
        timerConfig = { OnStartupSec = "15min"; OnUnitActiveSec = "7d"; Persistent = true; RandomizedDelaySec = "1h"; };
      };

      # Manuals with no internet: every command's man page, the C library's
      # and POSIX's, and the index that `man -k` and `apropos` search.
      documentation.man.enable = lib.mkDefault true;
      documentation.dev.enable = lib.mkDefault true;
      documentation.man.cache.enable = lib.mkDefault true;

      # `pip install --user`, `pipx install` and `npm install -g` work as
      # elsewhere: into ~/.local, whose bin folder is on PATH (NixOS's own
      # folders are read-only, so npm's default prefix would fail).
      environment.localBinInPath = lib.mkDefault true;
      environment.sessionVariables.NPM_CONFIG_PREFIX = lib.mkDefault "$HOME/.local";

      # Podman's socket for each person, and Docker clients pointed at it.
      systemd.user.sockets.podman.wantedBy = [ "sockets.target" ];
      environment.extraInit = ''
        if [ -z "''${DOCKER_HOST:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ]; then
          export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
        fi
      '';

      services.gnome.gcr-ssh-agent.enable = lib.mkDefault true;
      programs.ssh.startAgent = lib.mkForce false;

      users.users.${config.nexusos.user}.extraGroups = [ "dialout" ];
    }
    (lib.mkIf cfg.tailscale.enable {
      services.tailscale.enable = true;
      # The person signs in from Settings, Developer (`tailscale up`, as them:
      # they are its operator), once; after that it connects at every start.
      systemd.services.nexus-tailscale-operator = {
        description = "Let the computer's person sign in to Tailscale";
        after = [ "tailscaled.service" ];
        requires = [ "tailscaled.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = { Type = "oneshot"; Restart = "on-failure"; RestartSec = 10; };
        script = "${config.services.tailscale.package}/bin/tailscale set --operator=${lib.escapeShellArg config.nexusos.user}";
      };
      networking.firewall.trustedInterfaces = [ "tailscale0" ];
      networking.firewall.checkReversePath = lib.mkDefault "loose";
    })
    (lib.mkIf cfg.lowPorts.enable {
      boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 80;
    })
    (lib.mkIf cfg.virtualMachines.enable {
      virtualisation.libvirtd.enable = true;
      # The TPM Windows 11 asks for, emulated (swtpm).
      virtualisation.libvirtd.qemu.swtpm.enable = true;
      programs.virt-manager.enable = true;
      # Windows in a window, set up by a guide (nexus-windows-vm), in the apps.
      environment.systemPackages = [ windowsVm pkgs.virt-viewer
        (pkgs.makeDesktopItem {
          name = "nexus-windows-vm"; desktopName = "Windows (in a window)"; exec = "nexus-windows-vm";
          icon = "computer"; categories = [ "System" ];
          comment = "Programs that need Windows, in a window beside your apps";
          keywords = [ "windows" "virtual machine" "vm" "office" "adobe" ];
        }) ];
      users.users.${config.nexusos.user}.extraGroups = [ "libvirtd" "kvm" ];
    })
  ]);
}
