# dotfiles

[![CI](https://github.com/saeidscorp/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/saeidscorp/dotfiles/actions/workflows/ci.yml)

Standalone [Home Manager](https://github.com/nix-community/home-manager) config: bash and zsh with
starship, direnv + nix-direnv, devenv, lsd, bat, git, vim, less, htop, jq, make. Systems:
`aarch64-darwin`, `x86_64-linux`, `aarch64-linux` (WSL2 included). Pins nixos-26.11 and
Home Manager 26.11.

`home.nix` is the profile; `flake.nix` adds the standalone settings. NixOS and nix-darwin hosts
can import `homeModules.default` instead and must set `home.stateVersion`.

## SteamOS

The flake also has a `deck` account (`make switch` picks the config by `$USER`; `deck.nix` adds a
bash-to-zsh hand-off, so don't `usermod` the login shell: SteamOS updates rewrite `/etc`; the
hand-off drops `~/.bashrc.local`, so put interactive setup in `~/.zshrc.local`). Put
Nix's store on `/home` (Determinate's `steam-deck` planner) so image updates don't wipe it. Use
Flatpak and home directory installs so they survive SteamOS image updates.

- Run ChatGPT (including Codex) and Claude Desktop in separate Ubuntu 24.04 Distroboxes.
  Update with `apt` inside each box. Export the vendor launcher by full path, for example
  `distrobox-export --app /usr/share/applications/chatgpt.desktop`.
  [ChatGPT Linux setup](https://learn.chatgpt.com/docs/linux/linux-app) · [Claude Linux setup](https://support.claude.com/en/articles/10065433-install-claude-desktop)
- Open Gemini in a Vivaldi Flatpak app window. Extract Antigravity's Linux archive under
  `~/.local/opt/google-antigravity` and add a KDE launcher with its bundled icon.
  [Antigravity downloads](https://antigravity.google/download/?os=linux)
- For desktop deep links, pass the URL with `%U` in the host launcher's `Exec` and
  declare `MimeType=x-scheme-handler/<scheme>;`. Check defaults with
  `xdg-mime query default x-scheme-handler/<scheme>`. For the ChatGPT box above, use
  `xdg-mime default chatgpt-chatgpt.desktop x-scheme-handler/codex`.
- Use the official user installs for `codex`, `claude`, `agy`, `grok`, and `copilot`.
  Put `~/.local/bin` on `PATH` in the stock shell.

## Prerequisites

- **User `Saeid`** (case-sensitive; activation refuses a `$USER` that has no config in
  `flake.nix`: `Saeid`, `deck`). Home is `/home/Saeid` or `/Users/Saeid`.

  ```sh
  sudo useradd -m -s /bin/bash -G sudo Saeid && sudo passwd Saeid   # wheel on Fedora
  ```

  WSL Ubuntu rejects capitals at first run, so create the user from PowerShell first:
  `wsl -d <distro> -u root -- useradd -m -s /bin/bash -G sudo Saeid`. To rename an old
  `saeid` instead: `usermod -l Saeid -d /home/Saeid -m saeid`, then
  `ln -s Saeid /home/saeid` (Nix's GC roots still point there).
- **zsh** from the distro, installed before Nix: `sudo apt install zsh`.
- **WSL2**: systemd on (`[boot] systemd=true` in `/etc/wsl.conf`); clone into `~`, not `/mnt/c`.
- **Nix**: [Determinate Nix](https://docs.determinate.systems/) (skip on NixOS):

  ```sh
  curl -fsSL https://install.determinate.systems/nix | sh -s -- install
  ```

## Bootstrap

Existing `~/.profile`, `~/.bashrc`, `~/.zsh*` are replaced. Move anything you want to keep into
`<file>.local` (see below) first. Then:

```sh
git clone https://github.com/saeidscorp/dotfiles ~/.dotfiles && cd ~/.dotfiles
nix --extra-experimental-features 'nix-command flakes' run .#"$USER"
sudo usermod -s /usr/bin/zsh "$USER"   # Linux, not NixOS (use `users.users.Saeid.shell = pkgs.zsh`) and not the Deck; then log in again
```

Replaced files are kept as `<file>.hm-backup-<timestamp>`. Activation stops on symlinks from
other tools (stow, chezmoi); remove them and rerun.

## Local overrides

Untracked, read after the managed config:

| File                                | Read by                |
| ----------------------------------- | ---------------------- |
| `~/.profile.local`                  | login sh/bash          |
| `~/.bash_aliases`, `~/.bashrc.d/*`  | interactive bash 4.2+  |
| `~/.bashrc.local`                   | interactive bash 4.2+  |
| `~/.zshenv.local`                   | every zsh              |
| `~/.zprofile.local`                 | login zsh              |
| `~/.zshrc.local`                    | interactive zsh        |
| `~/.config/nix/nix.local.conf`      | Nix                    |
| `~/.gitconfig`                      | git (wins on identity) |
| `~/.vimrc`                          | vim                    |

PATH that must come first goes in `~/.profile.local` or `~/.zprofile.local`.

## Day to day

`make` lists targets: `switch`, `update`, `upgrade`, `check`, `fmt`, `gc`. `home-manager switch`
also works from anywhere. Flakes only see tracked files, so `git add` new ones first.

CI builds all three systems; a weekly workflow opens a `flake.lock` update PR (needs *Allow
GitHub Actions to create and approve pull requests* in repo settings).

## Release upgrades

In `flake.nix`, bump `nixos-26.11` and `release-26.11`, then `make upgrade`. Keep
`home.stateVersion = "26.05"`.
