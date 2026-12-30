# Shared base configuration for all homelab nodes.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./lockout-guard.nix ];

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "homelab-control:EXAMPLE_SIGNING_PUBKEY_REPLACE_IN_PRODUCTION="
    ];
  };

  # Automatic weekly store garbage collection
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nixpkgs.config.allowUnfreePredicate =
    pkg: builtins.elem (lib.getName pkg) [ "tailscale" ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Keep the boot menu visible for 30s for easy console rollback / break-glass
  boot.loader.timeout = 30;

  networking = {
    nameservers = [
      "192.168.0.1"
      "1.1.1.1"
    ];
    firewall = {
      enable = true;
      allowedTCPPorts = [ 22 ];
      # Traffic arriving over the encrypted Tailscale mesh is trusted
      trustedInterfaces = [ "tailscale0" ];
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Automatic Tailscale enrollment at boot via sops-encrypted reusable auth key
  sops.secrets.tailscale-auth-key = {
    sopsFile = ../secrets/tailscale-auth-key.yaml;
  };
  services.tailscale = {
    enable = true;
    authKeyFile = config.sops.secrets.tailscale-auth-key.path;
    useRoutingFeatures = "none";
  };

  users.users.host = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExamplePublicKeyPlaceholderForSnapshot ops@homelab.local"
    ];
  };

  # Passwordless sudo enables non-interactive CI/CD switches over Tailscale
  security.sudo.wheelNeedsPassword = false;

  environment.systemPackages = with pkgs; [
    age
    curl
    git
    htop
    jq
    sops
    vim
  ];

  time.timeZone = "Etc/UTC";
  system.stateVersion = "25.05";
}
