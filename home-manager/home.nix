{ config, pkgs, lib, machineConfig, ... }:

{
  imports = [
    ./modules/fish.nix
    ./modules/tmux.nix
    ./modules/neovim.nix
    ./modules/git.nix
    ./modules/tide.nix
    ./modules/development.nix
    ./modules/anthropic-cli.nix
    ./modules/agent-fleet.nix
    ./modules/wt.nix
    ./modules/ghostty.nix
  ];

  home = {
    username = machineConfig.username;
    homeDirectory = machineConfig.homeDirectory;
    stateVersion = "24.05";

    # Packages without special config
    packages = with pkgs; [
      # Search & File Tools
      ripgrep fd fzf bat zoxide

      # Git ecosystem
      gh git-lfs lazygit diff-so-fancy

      # DevOps
      awscli2 terraform terraform-ls vault docker-compose
      colima  # Docker runtime (lightweight alternative to Docker Desktop)

      # Kubernetes
      kubectl k9s helmfile

      # Tmux tools
      sesh tmuxinator

      # Utilities
      jq httpie atuin imagemagick gnupg certbot
      helix watchman glow htop

      # Cloud Native
      pack  # Cloud Native Buildpacks

      # Networking
      dnsmasq

      # Container
      podman

      # Messaging
      signal-cli

      # AI coding agents
      opencode
      pi-coding-agent

      # Additional tools
      gnutls openssl libfido2 krb5 qrencode

    ] ++ lib.optionals stdenv.hostPlatform.isLinux [
      # Clipboard — X11/Wayland only
      xclip
      wl-clipboard

      # On darwin these come from fonts.packages, which registers them with
      # the OS; installing them here as well duplicated every face.
      nerd-fonts.jetbrains-mono
      nerd-fonts.fira-code
    ] ++ lib.optionals stdenv.hostPlatform.isDarwin [
      # NixOS gets its client from virtualisation.docker.
      docker-client
    ];
  };

  programs.home-manager.enable = true;
}
