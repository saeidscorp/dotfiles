# Steam Deck only. SteamOS updates rewrite /etc, so the login shell stays bash and
# interactive bash hands over to the Nix zsh; bash still works if the profile is gone.
# Skipped for `bash -ic cmd` (exec would drop cmd) and for bash started from zsh (the
# exported marker; zsh doesn't export ZSH_VERSION). A non-login bash never read
# ~/.profile.local, so its PATH is added before the exec; ~/.bashrc.local is bash-only
# and is dropped by the exec, so interactive extras go in ~/.zshrc.local.
{ lib, ... }:

{
  programs.bash.initExtra = lib.mkOrder 2100 ''
    if [ -z "''${__HM_ZSH_HANDOFF-}" ] && [ -z "''${BASH_EXECUTION_STRING-}" ] \
      && [ -x "$HOME/.nix-profile/bin/zsh" ]; then
      export __HM_ZSH_HANDOFF=1
      if shopt -q login_shell; then
        exec "$HOME/.nix-profile/bin/zsh" -l
      fi
      if [ -r "$HOME/.profile.local" ]; then . "$HOME/.profile.local"; fi
      exec "$HOME/.nix-profile/bin/zsh"
    fi
  '';
}
