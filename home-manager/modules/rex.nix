# Rex terminal multiplexer + personal server (systemd user service).
# Imported only on the NixOS host (see flake.nix); services.rex is Linux-only.
# Linger is already on for this account, so the server survives logout.
# After an update, `systemctl --user restart rex` (switch keeps the old one).
{ ... }:

{
  programs.rex.enable = true;
  services.rex = {
    enable = true;
    # Reach the server from other tailnet devices (`rex -S dev-machine:7297`).
    # Goes through the host's tailscaled, so it works with headscale (the
    # embedded --tailscale node can't); only this node's owner is admitted.
    # Firewall port: nixos/modules/services.nix.
    extraListen = [ "tailnet://:7297" ];
  };

  # Rex's ssh guard goes into ~/.ssh/config, which home-manager only writes
  # with programs.ssh on, so the hand-written config is ported here.
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      # Default GitHub account (hyb175)
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
      };
      # Dedicated alias for the haku-dev-175 GitHub account
      "github-haku" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519_haku";
        IdentitiesOnly = true;
      };
    };
  };
}
