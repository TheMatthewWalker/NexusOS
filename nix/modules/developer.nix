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
                                     pkgs.man-pages pkgs.man-pages-posix ];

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
