{
  description = "RAGton KDE Workstation - NixOS + Flakes + Home Manager + Plasma Manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      # Mantém o nixpkgs próprio do hermes-agent para evitar conflito de patch no patchelf
      # e reconstrução local de ffmpeg/node/pnpm.
    };

    microsip-nixos = {
      url = "github:RAGton/microsip-nixos";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    smartconnect-nixos = {
      url = "github:RAGton/smartconnect-nixos";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Canonical source remains GitHub. For an uncommitted local validation,
    # use: nh os switch --override-input auradesk path:/home/ragton/Projetos/auradesk ~/.config-rag
    # The override is ephemeral and intentionally does not rewrite flake.lock.
    auradesk = {
      url = "github:RAGton/aura-desk";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    netbird-kvm-gateway = {
      url = "github:RAGton/netbird-kvm-gateway";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hindsight-auradesk = {
      url = "github:RAGton/hindsight-auradesk/ca2ba748f05753d07c5f299fda143a6efb6690ff";
      flake = false;
    };

    nix-cachyos-kernel = {
      url = "github:xddxdd/nix-cachyos-kernel/release";
    };
  };

  outputs = inputs@{ self, nixpkgs, home-manager, plasma-manager, zen-browser, antigravity-nix, hermes-agent, microsip-nixos, smartconnect-nixos, auradesk, hindsight-auradesk, nix-cachyos-kernel, ... }:
  let
    system = "x86_64-linux";
    armSystem = "aarch64-linux";
    username = "mateus";

    galaxyConfig = nixpkgs.lib.nixosSystem {
      system = armSystem;
      specialArgs = { inherit inputs username; };
      modules = [
        ./hosts/galaxy
        {
          environment.variables.CONFIG_RAG_VERSION = (import ./lib/version.nix).version;
        }
      ];
    };

    galaxyIsoConfig = nixpkgs.lib.nixosSystem {
      system = armSystem;
      specialArgs = { inherit inputs username; };
      modules = [
        ./hosts/galaxy/iso.nix
        {
          environment.variables.CONFIG_RAG_VERSION = (import ./lib/version.nix).version;
        }
      ];
    };

    glacierConfig = nixpkgs.lib.nixosSystem {
      inherit system;

      specialArgs = { inherit inputs username; };

      modules = [
        { nixpkgs.overlays = [ nix-cachyos-kernel.overlays.pinned ]; }
        ./hosts/workstation
        auradesk.nixosModules.${system}.default

        {
          # Versão SemVer do dotfiles, exposta no ambiente do sistema.
          environment.variables.CONFIG_RAG_VERSION = (import ./lib/version.nix).version;
        }

        {
          programs.auradesk = {
            enable = true;
            mcp.enable = true;
            # Brings in podman; the app starts the voice containers itself.
            voice.enable = true;
            # The knowledge service is declared at install time too: the
            # toolchain, the shared libraries its wheels need and the
            # folders it indexes. The app picks the declaration up and the
            # reader can still override it in Settings.
            raglight = {
              enable = true;
              folders = [ "/home/${username}/Documentos" ];
            };
          };
        }

        home-manager.nixosModules.home-manager

        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "hm-backup";
            extraSpecialArgs = { inherit inputs username; };
            sharedModules = [
              plasma-manager.homeModules.plasma-manager
            ];
            users.${username} = import ./home/ragton;
          };
        }
      ];
    };
  in {
    formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt;
    formatter.${armSystem} = nixpkgs.legacyPackages.${armSystem}.nixfmt;

    packages.${armSystem} = {
      galaxy-iso = galaxyIsoConfig.config.system.build.isoImage;
    };

    nixosConfigurations = {
      galaxy = galaxyConfig;
      GALAXY = galaxyConfig;
      galaxy-iso = galaxyIsoConfig;
      Glacier = glacierConfig;
      workstation = glacierConfig;
    };
  };
}
