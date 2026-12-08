# Portable profile for macOS and Linux/WSL. Standalone settings live in flake.nix.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  nixDefault = "/nix/var/nix/profiles/default";

  # PATH: NixOS wrappers, personal bins, Nix profiles, then the rest, deduped (POSIX).
  pathFront = ''
    case ":$PATH:" in *:/run/wrappers/bin:*) __hm_rest=/run/wrappers/bin: ;; *) __hm_rest= ;; esac
    __hm_rest="$__hm_rest$HOME/.local/bin:$HOME/bin:${config.home.profileDirectory}/bin:${nixDefault}/bin''${PATH:+:$PATH}:"
    __hm_path=
    while [ -n "$__hm_rest" ]; do
      __hm_dir=''${__hm_rest%%:*}
      __hm_rest=''${__hm_rest#*:}
      case ":$__hm_path:" in *":$__hm_dir:"*) ;; *) __hm_path=''${__hm_path:+$__hm_path:}$__hm_dir ;; esac
    done
    export PATH="$__hm_path"
    unset __hm_rest __hm_dir __hm_path
  '';

  # UTF-8 fallback when no locale is set (env -i, launchd, some ssh clients).
  langFallback = ''export LANG="''${LANG:-C.UTF-8}"'';

  # Source ~/<file>.local last, guarded against a managed file moved there sourcing itself.
  sourceLocal =
    file:
    let
      guard = "__hm_local_${lib.removePrefix "." file}";
    in
    lib.mkOrder 2000 ''
      if [ -r "$HOME/${file}.local" ] && [ -z "''${${guard}-}" ]; then
        ${guard}=1
        . "$HOME/${file}.local"
        unset ${guard}
      fi
    '';

  # Login shells: restore PATH order after path_helper or /etc/profile mess with it.
  loginProfile =
    file:
    lib.mkMerge [
      (lib.mkBefore pathFront)
      (sourceLocal file)
    ];
in
{
  home = {
    packages = [ pkgs.gnumake ];

    # Load Nix here unless already on PATH: installers hook only some shells.
    sessionVariablesExtra = ''
      case ":$PATH:" in
        *":${config.home.profileDirectory}/bin:"*) ;;
        *)
          for __hm_nix in ${nixDefault}/etc/profile.d/nix-daemon.sh "${config.home.profileDirectory}/etc/profile.d/nix.sh"; do
            if [ -r "$__hm_nix" ]; then . "$__hm_nix"; break; fi
          done
          unset __hm_nix
          ;;
      esac
      ${pathFront}
    '';

    # Give `git config --global` an untracked target instead of the managed file.
    activation.gitconfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e "$HOME/.gitconfig" ] && [ ! -L "$HOME/.gitconfig" ]; then run touch "$HOME/.gitconfig"; fi
    '';
  };

  programs = {
    bash = {
      enable = true;
      bashrcExtra = lib.mkMerge [
        # Stand in for Fedora's skeleton: /etc/bashrc for non-login system bash.
        (lib.mkBefore ''
          if [ -f /etc/bashrc ] && ! shopt -q login_shell; then
            case "$(readlink -f "$BASH")" in /nix/store/*) ;; *) . /etc/bashrc ;; esac
          fi
          . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
          ${langFallback}
        '')
        # The rest needs bash >= 4.2; stop here for Apple's /bin/bash 3.2.
        (lib.mkOrder 600 ''
          if [ "''${BASH_VERSINFO[0]}" -lt 4 ] || { [ "''${BASH_VERSINFO[0]}" -eq 4 ] && [ "''${BASH_VERSINFO[1]}" -lt 2 ]; }; then return; fi
        '')
      ];
      profileExtra = loginProfile ".profile";
      initExtra = lib.mkMerge [
        # The drop-ins the distros' skeleton ~/.bashrc read (Debian, Fedora).
        (lib.mkOrder 2000 ''
          for rc in "$HOME/.bash_aliases" "$HOME"/.bashrc.d/*; do
            if [ -f "$rc" ]; then . "$rc"; fi
          done
          unset rc
        '')
        (sourceLocal ".bashrc") # after starship's hook (1900)
      ];
    };

    zsh = {
      enable = true;
      envExtra = lib.mkMerge [
        # Debian/Ubuntu's /etc/zsh/zshrc would run compinit a second time.
        "skip_global_compinit=1"
        (sourceLocal ".zshenv")
      ];
      profileExtra = loginProfile ".zprofile";
      # System and Nix zsh differ in version: separate completion dumps.
      completionInit = ''autoload -U compinit && compinit -d "''${ZDOTDIR:-$HOME}/.zcompdump-$ZSH_VERSION"'';
      initContent = lib.mkMerge [
        (lib.mkOrder 521 "[[ -d $HELPDIR ]] || unset HELPDIR") # after HM sets it
        (lib.mkOrder 522 langFallback)
        (sourceLocal ".zshrc")
      ];
    };

    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };

    devenv = {
      enable = true;
      # direnv's `use devenv` activates projects already.
      enableBashIntegration = false;
      enableZshIntegration = false;
    };

    starship.enable = true;
    lsd.enable = true;
    htop.enable = true;
    jq.enable = true;
    less.enable = true; # git's and bat's pager; minimal hosts have none

    bat = {
      enable = true;
      extraPackages = with pkgs.bat-extras; [
        batdiff
        batman
        batgrep
        batwatch
      ];
    };

    git = {
      enable = true;
      settings.user = {
        name = "Saeid Akbari";
        email = "saeidscorp@yahoo.com";
      };
    };

    vim = {
      enable = true;
      defaultEditor = true;
      packageConfigurable = pkgs.vim; # not vim-full and its GUI closure
      # vim runs with -u <this vimrc>, so ~/.vimrc stays the machine-local layer.
      extraConfig = ''
        if filereadable(expand('~/.vimrc')) | source ~/.vimrc | endif
      '';
    };
  };

  # Flakes on upstream Nix; machine-local settings go in nix.local.conf.
  xdg.configFile."nix/nix.conf".text = ''
    extra-experimental-features = nix-command flakes
    !include nix.local.conf
  '';

  # Slow to build and warns on Determinate Nix.
  manual.manpages.enable = false;
}
