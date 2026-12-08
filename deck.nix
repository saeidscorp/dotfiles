# Steam Deck only. SteamOS updates rewrite /etc, so the login shell stays bash and
# interactive bash hands over to the Nix zsh; bash still works if the profile is gone.
{ lib, ... }:

{
  programs.bash.initExtra = lib.mkOrder 2100 ''
    if [ -z "''${ZSH_VERSION-}" ] && [ -x "$HOME/.nix-profile/bin/zsh" ]; then
      exec "$HOME/.nix-profile/bin/zsh"
    fi
  '';
}
