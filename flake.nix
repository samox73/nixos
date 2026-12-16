{
  description = "NixOS config of Samuel Recker";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nvim-config = {
      url = "github:samox73/nvim/main";
      flake = false;
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rust-overlay.url = "github:oxalica/rust-overlay";
    # Local checkout, only present on umbreon; switch to a github: URL once pushed.
    qmk-viewer = {
      url = "git+file:///home/samox/Downloads/zsa-layouts/qmk-viewer";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, nixpkgs-unstable, nvim-config, home-manager, rust-overlay, qmk-viewer, ... }:
    let
      system = "x86_64-linux";
      pkgs-unstable = import nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };
    in {
    nixosConfigurations.alakazam = nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit pkgs-unstable; };
      modules = [
        ({ ... }: { nixpkgs.overlays = [ rust-overlay.overlays.default ]; })
        ./hardware-configuration-alakazam.nix
        ./configuration.nix
        { networking.hostName = "alakazam";
          boot.resumeDevice = "/dev/disk/by-uuid/e19d076a-d3e1-4031-8ad3-cb81085e4499";
        }
	home-manager.nixosModules.home-manager
	{
	  home-manager.useGlobalPkgs = true;
	  home-manager.useUserPackages = true;
	  home-manager.users.samox = import ./home.nix;
	  home-manager.extraSpecialArgs = { inherit pkgs-unstable nvim-config qmk-viewer; hostname = "alakazam"; };
	}
      ];
    };

    nixosConfigurations.umbreon = nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit pkgs-unstable; };
      modules = [
        ({ ... }: { nixpkgs.overlays = [ rust-overlay.overlays.default ]; })
        ./hardware-configuration-umbreon.nix
        ./configuration.nix
        { networking.hostName = "umbreon"; }
	home-manager.nixosModules.home-manager
	{
	  home-manager.useGlobalPkgs = true;
	  home-manager.useUserPackages = true;
	  home-manager.users.samox = import ./home.nix;
	  home-manager.extraSpecialArgs = { inherit pkgs-unstable nvim-config qmk-viewer; hostname = "umbreon"; };
	}
      ];
    };
  };
}
