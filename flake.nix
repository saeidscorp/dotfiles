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
      usernames = [
        "Saeid"
        "deck" # Steam Deck
      ];
      defaultUser = "Saeid";
      # Extra modules for one account only.
      hostModules.deck = [ ./deck.nix ];

      eachSystem =
        f:
        nixpkgs.lib.genAttrs [
          "aarch64-darwin"
          "x86_64-linux"
          "aarch64-linux"
        ] (system: f nixpkgs.legacyPackages.${system});

      # Standalone only; hosts importing homeModules.default set these themselves.
      standalone =
        username:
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
            # Timestamped backups for every activation path; `-b <ext>` still wins.
            activation.backupExt = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
              export HOME_MANAGER_BACKUP_EXT="''${HOME_MANAGER_BACKUP_EXT:-hm-backup-$(date +%Y%m%d-%H%M%S)}"
            '';
          };
          programs.home-manager.enable = true; # the CLI: generations, rollback, news
          news.display = "silent"; # `home-manager news` still lists them
          # Lets `home-manager` find the clone without --flake.
          xdg.configFile."home-manager/flake.nix".source =
            config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/flake.nix";
        };

      activationOf =
        pkgs: username:
        self.legacyPackages.${pkgs.stdenv.hostPlatform.system}.homeConfigurations.${username}.activationPackage;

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

      # Where `home-manager switch` looks for homeConfigurations.$USER.
      legacyPackages = eachSystem (pkgs: {
        homeConfigurations = nixpkgs.lib.genAttrs usernames (
          username:
          home-manager.lib.homeManagerConfiguration {
            inherit pkgs;
            modules = [
              self.homeModules.default
              (standalone username)
            ]
            ++ hostModules.${username} or [ ];
          }
        );
      });

      packages = eachSystem (pkgs: {
        default = activationOf pkgs defaultUser;
      });

      # `nix run .#<user>` (default Saeid): activate before the home-manager CLI exists.
      apps = eachSystem (
        pkgs:
        let
          app = username: {
            type = "app";
            program = "${activationOf pkgs username}/activate";
            meta.description = "Activate the home configuration of ${username}";
          };
        in
        nixpkgs.lib.genAttrs usernames app // { default = app defaultUser; }
      );

      formatter = eachSystem (pkgs: pkgs.nixfmt-tree);

      checks = eachSystem (pkgs: {
        home = activationOf pkgs defaultUser;
        home-deck = activationOf pkgs "deck";
        format = lint pkgs "format" [ pkgs.nixfmt ] "find . -name '*.nix' -exec nixfmt --check {} +";
        actionlint = lint pkgs "actionlint" [
          pkgs.actionlint
          pkgs.shellcheck
        ] "actionlint .github/workflows/*.yml";
      });
    };
}
