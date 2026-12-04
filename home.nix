# The portable profile: shells, prompt and CLI tools, the same on macOS and
# Linux/WSL. flake.nix adds username, home, stateVersion and the rest of the
# standalone settings. A NixOS / nix-darwin host fills in username and home, and
# must set home.stateVersion itself.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  nixDefault = "/nix/var/nix/profiles/default";

  # Every shell's PATH starts with the personal overrides, then the Nix
  # profiles; NixOS's setuid wrappers (sudo, mount) stay ahead of them. Drops
  # duplicates (POSIX: sh, bash 3.2, zsh).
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

  # A UTF-8 locale where none is set (env -i, launchd, some ssh clients), for
  # bash-completion and the prompt's width. Runs after the system's files, so
  # a system locale wins.
  langFallback = ''export LANG="''${LANG:-C.UTF-8}"'';

  # Untracked, machine-local escape hatch for a managed rc file, sourced last
  # (POSIX: sh, bash 3.2, zsh). Never recursively: a managed file moved there
  # would otherwise source itself.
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

  # ~/.profile and ~/.zprofile: login shells, after the system's login files,
  # which can reorder PATH (macOS path_helper, /etc/profile.d) or reset it
  # (Debian's /etc/profile).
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

    # hm-session-vars runs once per session, from ~/.profile, ~/.bashrc and
    # ~/.zshenv. Installers hook Nix into only some shells' /etc files, and
    # single-user Nix into none, so load it here unless the profile is already
    # on PATH.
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

    # `git config --global` writes to ~/.gitconfig if it exists, else into
    # the managed ~/.config/git/config, a store file that single-user Nix
    # lets it rewrite. Keep an untracked ~/.gitconfig as its target.
    activation.gitconfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e "$HOME/.gitconfig" ] && [ ! -L "$HOME/.gitconfig" ]; then run touch "$HOME/.gitconfig"; fi
    '';
  };

  programs = {
    bash = {
      enable = true;
      bashrcExtra = lib.mkMerge [
        # Fedora's skeleton ~/.bashrc, replaced here, sourced /etc/bashrc for
        # its non-login shells. Login shells get it from /etc/profile, and
        # Nix-built bashes read it by themselves. Non-login bash gets the
        # session variables too.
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
      # The login zsh is the system's, `zsh` on PATH is Home Manager's newer
      # one: each version keeps its own completion dump and help.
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
      # direnv's `use devenv` already activates projects; devenv's own shell
      # hook would activate them a second time.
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

  # Flakes for this repo, direnv and devenv on upstream Nix; harmless where
  # they're already on. Machine-local settings go in nix.local.conf.
  xdg.configFile."nix/nix.conf".text = ''
    extra-experimental-features = nix-command flakes
    !include nix.local.conf
  '';

  # home-configuration.nix(5) is built locally on every update and triggers an
  # options.json context warning on Determinate Nix; `home-manager --help` and
  # the online option reference remain.
  manual.manpages.enable = false;
}
