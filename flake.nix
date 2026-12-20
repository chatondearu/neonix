{
  description = "NixOS configuration with niri and waybar";

  inputs = {
    # NixOS official package sources
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Alejandra formatter
    alejandra.url = "github:kamadorueda/alejandra/4.0.0";
    alejandra.inputs.nixpkgs.follows = "nixpkgs";

    # nix-maid (migrated from GitHub → Codeberg)
    nix-maid.url = "git+https://codeberg.org/viperML/nix-maid";
    agenix.url = "github:ryantm/agenix";

    # quickshell
    quickshell.url = "git+https://git.outfoxxed.me/quickshell/quickshell";
    quickshell.inputs.nixpkgs.follows = "nixpkgs";

    # dms (Dux Modular Shell; AvengeMedia URLs 301 here)
    dms.url = "github:duxlabs-dev/dux-shell/stable";
    dms.inputs.nixpkgs.follows = "nixpkgs";

    # dms-plugin-registry
    dms-plugin-registry.url = "github:duxlabs-dev/dux-plugin-registry";
    dms-plugin-registry.inputs.nixpkgs.follows = "nixpkgs";

    # dux-files (flake module; needs unstable Go/Qt, not 26.05)
    dfiles.url = "github:duxlabs-dev/dux-files";
    dfiles.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # dux-calendar (no 26.05 NixOS module; flake ships programs.dank-calendar)
    dcal.url = "github:duxlabs-dev/dux-calendar";
    dcal.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # Affinity v3 (Designer, Photo, Publisher) via Wine
    affinity-nix.url = "github:mrshmllow/affinity-nix";

    # nixpkgs-xr
    nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";

    zen-browser.url = "github:youwen5/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";

    nirinit.url = "github:amaanq/nirinit";
    nirinit.inputs.nixpkgs.follows = "nixpkgs";

    # Pinned on purpose (maintainer order): guarantees an up-to-date cdamux.
    ai-dev-kit.url = "github:chatondearu/ai-dev-kit/7a5474dd79f782b1341f322f04e2cdb436efe51e";
    ai-dev-kit.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # Workstation daemon (nixosModules.neomind). Follow main; no v* pin.
    # git+ssh: repo is private; github: 404s without an access token.
    neomind.url = "git+ssh://git@github.com/chatondearu/neomind.git";
  };

  outputs = {
    self,
    nixpkgs,
    alejandra,
    nix-maid,
    agenix,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {inherit system;};
    pkgsCuda = import nixpkgs {
      inherit system;
      config.allowUnfree = true;
      config.cudaSupport = true;
    };
  in {
    packages.${system} = {
      # Build separately: nix build .#llama-cpp-cuda  (slow CUDA compile)
      llama-cpp-cuda = pkgsCuda.callPackage ./pkgs/llama-cpp/default.nix {
        inherit (pkgsCuda) llama-cpp;
      };
    };

    nixosConfigurations = {
      neo-nix = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs self;
        };
        modules = [
          # Alejandra formatter
          {
            environment.systemPackages = [
              alejandra.defaultPackage.${system}
              agenix.packages.${system}.default
              #self.packages.${system}.rtk
            ];
          }

          nix-maid.nixosModules.default
          agenix.nixosModules.default

          # NixOS configuration
          ./configuration.nix
        ];
      };

      # 15-inch MacBook Pro A1707 (T1). Modules: hosts/mbp.
      mbp = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs self;
        };
        modules = [
          nix-maid.nixosModules.default
          ./hosts/mbp
        ];
      };
    };
  };
}
