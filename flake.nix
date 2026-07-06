{
  description = "My home config to carry between machines if needed";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-25.11";
    nixpkgs-unstable.url = "nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixpkgs-unstable, home-manager, ... }:
    let
      system = "x86_64-linux";

      overlay-unstable = final: prev: {
        unstable = import nixpkgs-unstable {
          inherit system;
          config.allowUnfree = prev.config.allowUnfree or false;
        };
      };

      pkgs = import nixpkgs {
        inherit system;
        overlays = [ overlay-unstable ];
      };
    in {
      homeConfigurations.main = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
      };

      # Fresh-machine bootstrap: `nix run .` activates the configuration
      # without needing the home-manager CLI preinstalled; activation then
      # installs the CLI via programs.home-manager.enable. Pre-existing
      # dotfiles the config wants to own (e.g. Ubuntu's stock ~/.bashrc and
      # ~/.profile) are moved aside with a .backup suffix, equivalent to
      # `home-manager switch -b backup`.
      apps.${system}.default = {
        type = "app";
        program = "${pkgs.writeShellScript "bootstrap-main" ''
          export HOME_MANAGER_BACKUP_EXT="''${HOME_MANAGER_BACKUP_EXT:-backup}"
          exec ${self.homeConfigurations.main.activationPackage}/activate
        ''}";
        meta.description = "Activate the 'main' home configuration";
      };
    };
}
