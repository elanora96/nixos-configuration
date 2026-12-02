{
  description = "elanora96's flake based nixos config(s)";

  inputs = {
    # (Unstable) Nixpkgs Tarball
    # https://discourse.nixos.org/t/psa-use-nixos-org-tarballs-for-your-flake-inputs/79950
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    # NixOS modules covering hardware quirks
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Manage a user environment using Nix
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Simplify Nix Flakes with the module system
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # nixvim - Configure Neovim with Nix!
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # treefmt for nix
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Atomic secret provisioning based on sops
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Integration of pre-commit git hooks with Nix
    git-hooks-nix = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Non-blocking direnv integration daemon with zellij support
    direnv-instant = {
      url = "github:Mic92/direnv-instant";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    # Declarative media server configuration manager for NixOS
    nixflix = {
      url = "github:kiriwalawren/nixflix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    # Weekly updated nix-index database
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Theming framework for NixOS, Home Manager, nix-darwin, and Nix-on-Droid
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Nix packages and modules for Gram extensions
    # Don't follow nixpkgs so cache can be used
    nix-gram-extensions.url = "git+https://codeberg.org/niklaskorz/nix-gram-extensions";

    # AI coding agents and development tools. Automatically updated daily.
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      # Don't follow nixpkgs so cache can be used
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    # Portable file server with accelerated resumable uploads, dedup, WebDAV, SFTP, FTP, TFTP, zeroconf, media indexer, thumbnails++ all in one file
    copyparty = {
      url = "github:9001/copyparty";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      { withSystem, lib, ... }:
      let
        util = import ./lib/util.nix { inherit lib; };
      in
      {
        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];
        imports = [
          inputs.git-hooks-nix.flakeModule
          inputs.home-manager.flakeModules.home-manager
          inputs.treefmt-nix.flakeModule
        ];
        perSystem =
          {
            config,
            pkgs,
            system,
            ...
          }:
          let
            hmUtil = import ./lib/hmUtil.nix { inherit inputs lib pkgs; };
            userModuleDir = ./home-manager/el;
            homeConfigurations =
              let
                hmCfgs = hmUtil.readHMUserModuleDir userModuleDir;
              in
              lib.mapAttrs (_name: value: hmUtil.mkHMCfg value) hmCfgs;
          in
          {
            debug = true;
            # pkgs config
            _module.args.pkgs = import inputs.nixpkgs {
              inherit system;
              overlays = [ inputs.copyparty.overlays.default ];
              config.allowUnfree = true;
              config.allowUnfreePredicate = _: true;
            };
            legacyPackages = {
              inherit homeConfigurations;
            };
            pre-commit = {
              check.enable = true;
              settings.hooks = {
                treefmt.enable = true;
              };
            };
            treefmt = {
              projectRootFile = "flake.nix";
              programs = {
                # keep-sorted start block=yes
                deadnix.enable = true;
                just.enable = true;
                keep-sorted.enable = true;
                mdformat.enable = true;
                nixfmt.enable = true;
                statix.enable = true;
                taplo.enable = true;
                typos.enable = true;
                yamlfmt.enable = true;
                # keep-sorted end
              };
            };
            devShells.default = pkgs.mkShell {
              name = "nixos-configurations-shell";
              inputsFrom = [
                config.treefmt.build.devShell
                config.pre-commit.devShell
              ];
              packages = [
                pkgs.just
                pkgs.sops
              ];
            };
          };
        flake =
          let
            nixosModules =
              let
                dir = util.readModuleDir ./nixos/modules;
              in
              {
                hosts = {
                  inanna = {
                    system = ./nixos/hosts/inanna;
                    home.home-manager.users.el = import ./home-manager/hosts/inanna.nix;
                  };
                };
                perSystem-pkgs =
                  { config, ... }:
                  let
                    inherit (config.nixpkgs.hostPlatform) system;
                  in
                  {
                    nixpkgs.pkgs = withSystem system (
                      { pkgs, ... }: # perSystem module arguments
                      pkgs
                    );
                  };
              }
              // dir;
          in
          {
            nixosConfigurations = {
              # keep-sorted start block=yes
              # My primary desktop system
              inanna = inputs.nixpkgs.lib.nixosSystem {
                specialArgs = { inherit inputs; };
                modules = with nixosModules; [
                  # keep-sorted start
                  audio
                  avahi
                  bluetooth
                  common-nix
                  copyparty
                  flatpak
                  forgejo
                  freshrss
                  home-assistant
                  home-manager
                  homelab
                  hosts.inanna.home
                  hosts.inanna.system
                  kde
                  lix
                  llama-cpp
                  nixflix
                  openssh
                  paperless
                  patches
                  perSystem-pkgs
                  printing
                  protonmail
                  region
                  romm
                  scx
                  sops
                  stylix
                  syncthing
                  tailscale
                  # keep-sorted end
                ];
              };
              # keep-sorted end
            };
          };
      }
    );
}
