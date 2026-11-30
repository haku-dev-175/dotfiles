{
  description = "Multi-platform Nix configuration (NixOS + macOS + WSL)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # For macOS
    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # For NixOS on WSL
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # tmux-native fleet manager for coding agents (own flake, wrapped with its
    # runtime deps incl. bash 5 — no host bash 4 needed).
    agent-fleet = {
      url = "github:hyb175/agent-fleet";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Rex terminal multiplexer (prebuilt, snapshot channel)
    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
  };

  outputs = { self, nixpkgs, home-manager, nix-darwin, nixos-wsl, rex, ... }@inputs:
    let
      localConfig =
        if builtins.pathExists ./local.nix then import ./local.nix
        else throw "local.nix not found: copy local.nix.example to local.nix and build with --flake path:.#<target>";

      machineConfig = {
        username = localConfig.username;
        homeDirectory = localConfig.homeDirectory;
        extraFishPaths = localConfig.extraFishPaths;
        gitUserName = localConfig.gitUserName or "Yingbai He";
        gitUserEmail = localConfig.gitUserEmail or "haku.dev@outlook.com";
        extraFishInit = localConfig.extraFishInit or "";
        gitUrlRewrites = localConfig.gitUrlRewrites or { };
        wtJj = localConfig.wtJj or false;
      };
    in
    {
      # ========================================
      # NixOS Configuration (Linux)
      # ========================================
      nixosConfigurations = {
        nixos = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit localConfig; };
          modules = [
            ./nixos/configuration.nix

            # Integrate home-manager as NixOS module
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.users.${localConfig.username} = import ./home-manager/home.nix;
              home-manager.sharedModules = [
                rex.homeManagerModules.default
                ./home-manager/modules/rex.nix
              ];
              home-manager.extraSpecialArgs = {
                inherit machineConfig inputs;
              };
            }
          ];
        };

        # NixOS on WSL
        nixos-wsl = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit localConfig; };
          modules = [
            nixos-wsl.nixosModules.default
            ./nixos/configuration-wsl.nix

            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.users.${localConfig.username} = import ./home-manager/home.nix;
              home-manager.extraSpecialArgs = {
                inherit machineConfig inputs;
              };
            }
          ];
        };
      };

      # ========================================
      # macOS Configuration (nix-darwin)
      # ========================================
      darwinConfigurations = {
        mac = nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          specialArgs = { inherit localConfig self; };
          modules = [
            ./darwin/configuration.nix

            # Integrate home-manager
            home-manager.darwinModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.users.${localConfig.username} = import ./home-manager/home.nix;
              home-manager.extraSpecialArgs = {
                inherit machineConfig inputs;
              };
            }
          ];
        };
      };

      # ========================================
      # WSL Configuration (home-manager standalone)
      # ========================================
      homeConfigurations = {
        wsl = home-manager.lib.homeManagerConfiguration {
          # Not legacyPackages: this path has no NixOS/darwin module to carry
          # nixpkgs.config, and home.packages holds unfree ones (terraform,
          # vault are BUSL).
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
          modules = [
            ./home-manager/home.nix
          ];
          extraSpecialArgs = {
            inherit machineConfig inputs;
          };
        };
      };
    };
}
