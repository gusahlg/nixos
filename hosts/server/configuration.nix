{ config, lib, pkgs, ... }:

{
  imports = [
    # Generate this on the target machine with: nixos-generate-config --show-hardware-config
    ./hardware-configuration.nix
    ../../modules/hc-tui.nix
    ../../modules/wakeonlan.nix
  ];

  # Headless Vulkan compute still needs Mesa's ICDs exposed under
  # /run/opengl-driver; this does not start a display server or compositor.
  hardware.graphics.enable = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Keep the Nix store from growing without bound on an always-on box:
  # deduplicate automatically and garbage-collect old generations weekly.
  nix.settings = {
    auto-optimise-store = true;
    # CUDA packages (ollama-cuda, cudatoolkit, libcublas) are unfree and not
    # on cache.nixos.org; fetch them from cache.nixos-cuda.org instead of
    # building them from source.
    substituters = [ "https://cache.nixos-cuda.org" ];
    trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Headless laptop-server: blank the built-in console/backlight after 60s of
  # inactivity so the screen is normally off. (Adjust the seconds as desired;
  # 0 disables blanking.)
  boot.kernelParams = [ "consoleblank=60" ];

  networking.hostName = "sighurt-server";
  networking.networkmanager.enable = true;
  # Wake-on-LAN is configured in ../../modules/wakeonlan.nix (via NetworkManager).
  # It matches every Ethernet NIC by type, so both enp4s0 and enp2s0 are covered.
  networking.firewall = {
    enable = true;
    # Allow all traffic over the Tailscale interface (incl. SSH via 100.x addrs).
    trustedInterfaces = [ "tailscale0" ];
    # SSH reachable on all interfaces (LAN + Tailscale).
    allowedTCPPorts = [ 22 ];
    # Tailscale's UDP port for establishing direct (non-relayed) connections.
    allowedUDPPorts = [ config.services.tailscale.port ];
    # Loose reverse-path filtering so Tailscale's NAT-traversal packets aren't
    # dropped (recommended for hosts running Tailscale).
    checkReversePath = "loose";
  };

  time.timeZone = "Europe/Stockholm";

  console = {
    font = "Lat2-Terminus16";
    keyMap = "sv-latin1";
  };

  # This is a laptop repurposed as an always-on headless server: never suspend
  # when the lid is closed, regardless of AC/battery/dock state.
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };

  # Don't let the system suspend/hibernate on its own (no desktop to do it, but
  # belt-and-suspenders for an always-on server).
  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AuthenticationMethods = "publickey";
    };
  };

  services.playit = {
    enable = true;
    secretPath = "/etc/playit/secret.toml";
  };

  services.tailscale.enable = true;

  users.users.gusahlg = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "render"
      "video"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3n+0ub5N5WkzhLOq0ZPZcjeDVBMrjIFDyruOEwSEcm gustav@Fredriks-Air.localdomain"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIjkDOw36d9LqkJ6luwXicOou/zBniUHNZNoRH4OycrY nixos-pc"
    ];
  };

  security.sudo.wheelNeedsPassword = true;

  environment.systemPackages = with pkgs; [
    # Updates and builds all PWC repositories before restarting watt-server.
    (import ../../scripts/pwc-update.nix { inherit pkgs; })
    vim
    neovim
    claude-code
    # Minimal Wayland compositor, disabled for a headless server. Uncomment
    # this (and `hardware.graphics.enable` above) if a GUI is ever needed.
    # weston
    git
    wget
    curl
    htop
    fastfetch
    ripgrep
    fzf
    tmux
    fish

    # Headless Vulkan inference/runtime diagnostics.
    vulkan-loader
    vulkan-tools

    # CUDA
    cudatoolkit
    cudaPackages.libcublas

    # `ollama` CLI on PATH for interactive use (`ollama run`, `ollama list`).
    # The always-on daemon itself is configured via services.ollama below.
    jq
  ];

  programs.fish.enable = true;

  # --------------------------------------------------------------------------
  # Local "house manager" AI
  #
  # A small always-on Ollama daemon plus a periodic job that asks the model to
  # review the box and suggest maintenance. Kept deliberately lightweight so it
  # can idle in the background 24/7 on this repurposed laptop.
  # --------------------------------------------------------------------------
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cuda;
    # Bind to localhost only. Nothing outside the box should hit the API; reach
    # it over Tailscale by SSH-ing in, not by exposing the port.
    host = "127.0.0.1";
    port = 11434;
    # Pull + keep these small models available. llama3.2:1b is ~1.3GB and runs
    # comfortably as an always-resident manager; add more here if desired.
    loadModels = [ "llama3.2:1b" ];
  };

  # Periodic "manager" pass: feed the model a status snapshot of the machine and
  # log its suggestions to the journal (view with `journalctl -u ai-manager`).
  # This is intentionally read-only/advisory — it reports, it does not act.
  systemd.services.ai-manager = {
    description = "Local AI house-manager maintenance pass";
    after = [ "ollama.service" "network-online.target" ];
    wants = [ "ollama.service" "network-online.target" ];
    path = with pkgs; [ ollama coreutils systemd nix jq curl ];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      # Ollama listens on localhost; tell the CLI where to find it.
      Environment = "OLLAMA_HOST=127.0.0.1:11434";
    };
    script = ''
      set -euo pipefail

      # Collect a compact status snapshot of the machine.
      snapshot="$(
        {
          echo "== uptime =="
          uptime || true
          echo
          echo "== disk =="
          df -h / /nix 2>/dev/null || df -h /
          echo
          echo "== memory =="
          free -h
          echo
          echo "== failed systemd units =="
          systemctl --failed --no-legend || true
          echo
          echo "== nix generations to gc =="
          nix-env --list-generations -p /nix/var/nix/profiles/system 2>/dev/null | tail -n 5 || true
        } 2>&1
      )"

      prompt="You are the always-on manager of a headless NixOS home server.
Below is a status snapshot. In a short bulleted list, flag anything that needs
attention (low disk, failed services, high memory, stale generations) and
suggest concrete maintenance commands. If everything looks healthy, say so
briefly.

$snapshot"

      echo "Running AI manager pass..."
      ollama run llama3.2:1b "$prompt" || {
        echo "ollama run failed" >&2
        exit 1
      }
    '';
  };

  systemd.timers.ai-manager = {
    description = "Run the local AI house-manager periodically";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      # If the box was off at the scheduled time, run shortly after boot.
      Persistent = true;
      RandomizedDelaySec = "10m";
    };
  };

  system.stateVersion = "25.11";
}
