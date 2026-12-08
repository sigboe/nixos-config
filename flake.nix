{
  description = "Ziggurat's Nix-Config";

  inputs = {
    #################### Official NixOS and HM Package Sources ####################

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";
    hardware.url = "github:nixos/nixos-hardware";
    home-manager.url = "github:nix-community/home-manager";

    #################### Utilities ####################

    # Declarative partitioning and formatting
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # TPM chip
    lanzaboote.url = "github:nix-community/lanzaboote";

    # Impermanence (nuke root on every boot)
    impermanence.url = "github:nix-community/impermanence";

    # Secrets management. See ./docs/secretsmgmt.md
    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Authenticate via ssh and use shallow clone
    nix-secrets.url = "git+ssh://git@gitlab.com/sigboe/nix-secrets.git?ref=main&shallow=1";

    nixvim-config.url = "github:sigboe/nixvim-config";

    # optional dependency for Comma
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jovian = {
      url = "github:Jovian-Experiments/Jovian-NixOS";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-code.url = "github:sadjow/claude-code-nix";
    codex-nix.url = "github:SecBear/codex-nix";
    t3code-flake = {
      url = "github:omarcresp/t3code-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };


  };

  outputs =
    { self
    , disko
    , nixpkgs
    , home-manager
    , stylix
    , impermanence
    , sops-nix
    , lanzaboote
    , jovian
    , zen-browser
    , claude-code
    , codex-nix
    , t3code-flake
    , antigravity-nix
    , ...
    } @ inputs:
    let
      inherit (self) outputs;
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        #"aarch64-darwin"
      ];
      lib = nixpkgs.lib.extend (self: super: { custom = import ./lib { inherit (nixpkgs) lib; }; });
      mkHost = host: {
        ${host} = lib.nixosSystem rec {
          specialArgs = { inherit inputs outputs self host; };
          modules = [
            ./hosts/${lib.removeSuffix "-bootstrap" host}
            ./modules
            home-manager.nixosModules.home-manager
            { home-manager.extraSpecialArgs = specialArgs; }
            stylix.nixosModules.stylix
            disko.nixosModules.disko
            impermanence.nixosModules.impermanence
            sops-nix.nixosModules.sops
            lanzaboote.nixosModules.lanzaboote
            jovian.nixosModules.jovian
            {
              home-manager.backupFileExtension = "backup";
              home-manager.sharedModules = [
                zen-browser.homeModules.twilight
              ];
              nixpkgs.overlays = [
                outputs.overlays.unstable-packages
                outputs.overlays.stable-packages
                outputs.overlays.additions
                outputs.overlays.workaround-437058
                claude-code.overlays.default
              ];
            }
          ];
        };
      };
      mkHostConfigs = hosts: lib.foldl (acc: set: acc // set) { } (lib.map mkHost (hosts ++ addSuffix "-bootstrap" hosts));
      readHosts = folder: builtins.attrNames (lib.filterAttrs (name: type: name != "common") (lib.filterAttrs (name: type: type == "directory") (builtins.readDir "${folder}")));
      addSuffix = suffix: arr: (map (x: "${x}${suffix}") arr);
    in
    {
      ## Custom modifications/overrides to upstream packages.
      overlays = import ./overlays { inherit inputs; };

      # Custom packages to be shared or upstreamed.
      packages = forAllSystems (system: import ./pkgs nixpkgs.legacyPackages.${system});

      #################### NixOS Configurations ####################

      nixosConfigurations = mkHostConfigs (readHosts ./hosts);

      homeConfigurations = {
        "deck" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs { system = "x86_64-linux"; };
          modules = [ ./home/deck ];
        };
      };
    };
}
