{
  description = "Saeid's Home Manager configuration for macOS and Linux (incl. WSL)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
    }:
    let
      username = "Saeid";

      # The supported systems. Nothing is looked up per system: whatever
      # differs is derived from pkgs.
      eachSystem =
        f:
        nixpkgs.lib.genAttrs [
          "aarch64-darwin"
          "x86_64-linux"
          "aarch64-linux"
        ] (system: f nixpkgs.legacyPackages.${system});

      # Standalone-only settings. A NixOS / nix-darwin host importing
      # homeModules.default fills in username and home, and must set
      # home.stateVersion itself.
      standalone =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        {
          home = {
            inherit username;
            homeDirectory = "${if pkgs.stdenv.hostPlatform.isDarwin then "/Users" else "/home"}/${username}";
            # Every home starts fresh on 26.05; keep this across release upgrades.
            stateVersion = "26.05";
            # Whatever runs the activation (nix run ., make switch, home-manager
            # switch), files in the way get a fresh per-run suffix, so no backup
            # is clobbered. `home-manager switch -b <ext>` still wins.
            activation.backupExt = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
              export HOME_MANAGER_BACKUP_EXT="''${HOME_MANAGER_BACKUP_EXT:-hm-backup-$(date +%Y%m%d-%H%M%S)}"
            '';
          };
          programs.home-manager.enable = true; # the CLI: generations, rollback, news
          news.display = "silent"; # `home-manager news` still lists them
          # The CLI reads ~/.config/home-manager/flake.nix; linked to the clone,
          # `home-manager switch`, `news` etc. need no --flake.
          xdg.configFile."home-manager/flake.nix".source =
            config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/flake.nix";
        };

      activationOf =
        pkgs:
        self.legacyPackages.${pkgs.stdenv.hostPlatform.system}.homeConfigurations.${username}.activationPackage;

      # Runs a linter over the flake source; passes iff it exits 0.
      lint =
        pkgs: name: tools: cmd:
        pkgs.runCommandLocal "check-${name}" { nativeBuildInputs = tools; } ''
          cd ${self}
          ${cmd}
          touch $out
        '';
    in
    {
      homeModules.default = ./home.nix;

      # `home-manager switch --flake .` builds homeConfigurations.$USER, which
      # Nix finds under legacyPackages.<this system>.
      legacyPackages = eachSystem (pkgs: {
        homeConfigurations.${username} = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            self.homeModules.default
            standalone
          ];
        };
      });

      packages = eachSystem (pkgs: {
        default = activationOf pkgs;
      });

      # `nix run .` (and `make switch`): activate, also before the
      # home-manager CLI exists.
      apps = eachSystem (pkgs: {
        default = {
          type = "app";
          program = "${activationOf pkgs}/activate";
          meta.description = "Activate the home configuration";
        };
      });

      formatter = eachSystem (pkgs: pkgs.nixfmt-tree);

      checks = eachSystem (pkgs: {
        home = activationOf pkgs;
        format = lint pkgs "format" [ pkgs.nixfmt ] "find . -name '*.nix' -exec nixfmt --check {} +";
        actionlint = lint pkgs "actionlint" [
          pkgs.actionlint
          pkgs.shellcheck
        ] "actionlint .github/workflows/*.yml";
      });
    };
}
