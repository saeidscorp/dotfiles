# dotfiles

[![CI](https://github.com/saeidscorp/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/saeidscorp/dotfiles/actions/workflows/ci.yml)

My [Home Manager](https://github.com/nix-community/home-manager) setup, the same on every
machine: bash and zsh with starship, direnv + nix-direnv and lsd, plus bat, git, vim, less,
htop, jq, devenv and make. It runs standalone (on NixOS too, without the NixOS module) on:

- `aarch64-darwin`: Apple Silicon Macs
- `x86_64-linux`: Linux and WSL2
- `aarch64-linux`: ARM Linux and WSL2 on Windows-on-ARM

The account is `Saeid` everywhere. The home is `/Users/Saeid` on macOS and `/home/Saeid`
on Linux. `home.nix` is the profile. `flake.nix` pins nixos-26.11 and Home Manager 26.11,
adds the standalone settings (user, home, `stateVersion`, backups, the CLI's link to the
clone) and defines the checks. A NixOS or nix-darwin host can import the profile as
`homeModules.default` instead; the host must then set `home.stateVersion`.

## Prerequisites

### The `Saeid` account (Linux and WSL)

Activation stops unless `$USER` is exactly `Saeid`, and Linux user names are case-sensitive.
As root or another admin (the admin group is `sudo` or `wheel`, depending on the distro):

```sh
sudo useradd -m -s /bin/bash -G "$(getent group sudo >/dev/null && echo sudo || echo wheel)" Saeid
sudo passwd Saeid
```

- WSL Ubuntu: its first-run prompt rejects capitals, so create the user before the first
  launch. The setup then adopts it as the default user. In PowerShell:

  ```powershell
  wsl --install Ubuntu-26.04 --no-launch
  wsl -d Ubuntu-26.04 -u root -- useradd -m -s /bin/bash -G sudo Saeid
  wsl -d Ubuntu-26.04 -u root -- passwd Saeid
  wsl -d Ubuntu-26.04
  ```

  On WSL Debian or Fedora, type `Saeid` at the first-run prompt.
- NixOS: declare the account in `/etc/nixos/configuration.nix`, run
  `sudo nixos-rebuild switch`, and set a password with `sudo passwd Saeid` (or
  `hashedPassword`, where `users.mutableUsers = false`):

  ```nix
  users.users.Saeid = { isNormalUser = true; extraGroups = [ "wheel" ]; shell = pkgs.zsh; };
  programs.zsh.enable = true; # zsh in /etc/shells, NixOS's environment in /etc/zshenv
  programs.zsh.enableGlobalCompInit = false; # ~/.zshrc runs compinit itself
  ```

  If zsh shows its new-user menu at the first login, press `q`; the bootstrap installs
  `~/.zshrc`.
- To rename an old `saeid` account instead, run this as root or another admin, from a
  session that isn't `saeid`'s. On WSL, run `wsl --terminate <distro>` first, then these
  lines, minus `sudo`, in a `wsl -d <distro> -u root` shell.

  ```sh
  sudo pkill -KILL -u saeid
  sudo usermod -l Saeid -d /home/Saeid -m saeid
  getent group saeid >/dev/null && sudo groupmod -n Saeid saeid
  sudo ln -s Saeid /home/saeid
  ```

  NixOS recreates declared users on every rebuild, so there rename `users.users.saeid` to
  `users.users.Saeid` in `configuration.nix` instead, add `uid = <the output of id -u saeid>;`
  so the files keep their owner, change `home` if it is set, add the `shell = pkgs.zsh;` and
  `programs.zsh` lines from above, and run as root:

  ```sh
  pkill -KILL -u saeid
  mv /home/saeid /home/Saeid
  ln -s Saeid /home/saeid
  nixos-rebuild switch
  ```

  Keep the `/home/saeid` link: Nix's garbage-collector roots, `~/.nix-profile` and other
  links still name the old home. Without it, the next garbage collection deletes the
  pre-rename generations (and with single-user Nix, Nix itself). On WSL, if
  `/etc/wsl.conf` has `default=saeid`, change it to `default=Saeid`.

Then log in as `Saeid` (log out and back in, or `sudo -iu Saeid`) and do everything below
as that user. `ssh saeid@host` refers to a different user, so put `User Saeid` in
`~/.ssh/config`.

### zsh (Linux)

macOS already uses zsh, and on NixOS `shell = pkgs.zsh` above does it. Elsewhere, install
the distro's zsh before Nix, so its `/etc` files are in place first (otherwise Fedora's
`/etc/zshrc` lands in `/etc/zshrc.rpmnew`, next to the one the Nix installer created):

```sh
sudo apt update && sudo apt install zsh # or: sudo dnf install zsh
```

If Nix came first on Fedora, run `sudo sh -c 'cat /etc/zshrc.rpmnew >> /etc/zshrc'`. zsh
becomes your login shell after the bootstrap.

### WSL2: systemd, and where to clone

`wsl --install`'s Ubuntu has systemd. For other distros, add this to `/etc/wsl.conf`, then
run `wsl --shutdown` from Windows:

```ini
[boot]
systemd=true
```

Optionally, add `appendWindowsPath=false` under `[interop]` there too. That keeps Windows'
PATH, and its slow lookups under `/mnt/c`, out of Linux shells.

Clone with the Linux `git` into `~`, not `/mnt/c`. `.gitattributes` keeps line endings LF.

### Nix

On NixOS, Nix is already installed; skip this section.

[Determinate Nix](https://docs.determinate.systems/) is recommended. It is multi-user and
enables flakes:

```sh
curl -fsSL https://install.determinate.systems/nix | sh -s -- install
```

On Linux it needs systemd. Don't use `--init none`, which leaves Nix usable only by root.

Upstream Nix also works. It needs `curl` and `xz`
(`sudo apt update && sudo apt install curl xz-utils`):

```sh
curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install | sh -s -- --daemon
```

Use `--daemon` on macOS or with systemd, and `--no-daemon` (single-user) otherwise.
Single-user Nix lets you write to the store, so never edit a managed dotfile in place (for
example with vim's `:w!`); put changes in the local files below. If one was changed,
`nix-store --verify --check-contents --repair` restores it.

Upstream Nix still treats flakes as experimental. That's why the commands below pass
`--extra-experimental-features` and the Makefile does too. After the first activation,
`~/.config/nix/nix.conf` enables flakes for good.

Then do what the installer's last lines say, so that your shell finds `nix`: after a
multi-user install a new terminal is enough; after `--no-daemon`, log in again or source the
file it names.

## Bootstrap

Activation renames the files it replaces (see below). To keep settings of your own, such as
the Mac's `~/.zshrc`, `~/.zshenv`, `~/.zprofile` and `~/.profile`, first move them into the
local hooks described below. This skips files that are still the distro's `/etc/skel`
copies (give or take the line the Nix installer adds), which this config replaces anyway. It
needs `diff`, which only minimal Fedora images lack (`sudo dnf install diffutils`):

```sh
for f in .profile .bashrc .zshenv .zprofile .zshrc; do if [ -f ~/$f ] && [ ! -L ~/$f ] && ! diff -B -I 'added by Nix installer' /etc/skel/$f ~/$f >/dev/null 2>&1; then mv -n ~/$f ~/$f.local; fi; done
```

It moves only regular files and never overwrites one, so it is safe to run again. Then trim
what it moved, since each local file is read after the managed config and overrides it:

- A moved file that is the distro's skeleton plus lines of your own (say, Ubuntu's
  `~/.bashrc`): keep only your lines. `diff /etc/skel/.bashrc ~/.bashrc.local` lists them.
- Otherwise drop the prompt and `compinit` lines, the `ls` aliases and history sizes, PATH
  lines for `~/.local/bin`, `~/bin` or Nix, anything that loads Nix, and every line or block
  (with its `if`/`fi` or `for`/`done`) that sources a file the managed files already read:
  `~/.bashrc`, `/etc/bashrc`, `~/.bash_aliases`, `~/.bashrc.d/*`. Keep PATH lines for other
  tools, such as Homebrew or cargo.
- A `~/.bash_profile` of your own is replaced too, and a `~/.bash_login` is no longer read.
  Move their lines, except the one that sources `~/.bashrc`, into `~/.profile.local`, and
  wrap bash-only ones in `if [ -n "$BASH_VERSION" ]; then ... fi`.

Then:

```sh
git clone https://github.com/saeidscorp/dotfiles ~/.dotfiles
cd ~/.dotfiles
nix --extra-experimental-features 'nix-command flakes' run .
```

If `~/.dotfiles` already exists, run `git -C ~/.dotfiles pull` instead of the clone. If git
isn't installed yet, replace `git` with
`nix --extra-experimental-features 'nix-command flakes' run nixpkgs#git --`. Where make is
installed, `make switch` does the same as the last line.

To apply `main` without cloning, use
`nix --extra-experimental-features 'nix-command flakes' run github:saeidscorp/dotfiles`.
You need a clone at `~/.dotfiles` to make changes later, and for bare `home-manager`
commands; without one, add `--flake github:saeidscorp/dotfiles` to them.

Open a new terminal afterwards. On Linux (not NixOS), make zsh your login shell now, then
log out and back in:

```sh
sudo usermod -s /usr/bin/zsh "$USER"
```

On macOS the interactive bash setup is for the bash on PATH (Home Manager's 5.x); Apple's
`/bin/bash` 3.2 gets only the environment. To make bash the login shell there:

```sh
echo "$HOME/.nix-profile/bin/bash" | sudo tee -a /etc/shells && chsh -s "$HOME/.nix-profile/bin/bash"
```

### What gets replaced

The managed files are `~/.profile`, `~/.bash_profile`, `~/.bashrc`, `~/.zshenv`,
`~/.zprofile`, `~/.zshrc`, `~/.config/git/config`, `~/.config/nix/nix.conf`,
`~/.config/home-manager/flake.nix` (a link to the clone's), and a few files Home Manager
uses internally. On Linux those include `~/.config/environment.d/10-home-manager.conf`.
On macOS they include `~/Library/Fonts/.home-manager-fonts-version` and the folders
`~/Library/Fonts/HomeManager` and `~/Applications/Home Manager Apps`, which stay empty until
the profile has fonts or GUI apps.

If a managed file already exists, it is renamed to `<file>.hm-backup-<timestamp>`, never
deleted, whichever command runs the activation. Each run uses a new timestamp, so an
earlier backup is never overwritten. If one of them is a symlink from another tool (stow,
chezmoi), activation stops before changing anything. Remove that symlink and run again.

Machine-local settings go in untracked files. Each one is read after the managed config, so
it can override it:

| File                               | Read by                                      |
| ---------------------------------- | -------------------------------------------- |
| `~/.profile.local`                 | login sh and bash                            |
| `~/.bash_aliases`, `~/.bashrc.d/*` | interactive bash 4.2+ (not Apple's 3.2)      |
| `~/.bashrc.local`                  | the same, after those two                    |
| `~/.zshenv.local`                  | every zsh                                    |
| `~/.zprofile.local`                | login zsh                                    |
| `~/.zshrc.local`                   | interactive zsh                              |
| `~/.config/nix/nix.local.conf`     | Nix (put an old `nix.conf` backup here)      |
| `~/.gitconfig`                     | git, after `~/.config/git/config`            |
| `~/.vimrc`                         | vim, after the managed vimrc                 |

Every shell's PATH starts with `~/.local/bin`, `~/bin`, the Home Manager profile and Nix's
default profile (on NixOS, right after its setuid wrappers in `/run/wrappers/bin`). Login
shells restore that order after the system's login files (macOS's path_helper,
`/etc/profile.d`), so PATH entries that must come first go in `~/.profile.local`,
`~/.zprofile.local` or `~/.zshrc.local`. What `~/.zshenv.local` prepends comes first only in
non-login zsh.

Activation creates an empty `~/.gitconfig` if there is none, so `git config --global` writes
there rather than to the managed file. `~/.gitconfig` overrides the managed git identity: if
it sets `user.email`, that email wins until you remove it with
`git config --global --unset user.email`. Check the identity in effect with
`git config user.email`; with `--global`, git reads only `~/.gitconfig`. Vim options belong
in `programs.vim` in `home.nix`.

## Day to day

Run `make` in the clone to list the targets:

| Target         | Does                                                                                   |
| -------------- | -------------------------------------------------------------------------------------- |
| `make switch`  | apply the config; the same as the bootstrap `nix run .`                                |
| `make update`  | update `flake.lock`                                                                    |
| `make upgrade` | update, then switch                                                                    |
| `make check`   | build this system's checks and evaluate every system's                                 |
| `make fmt`     | format the Nix files                                                                   |
| `make gc`      | delete generations older than 30 days, except the one in use then, and collect garbage |

`home-manager switch` does the same as `make switch` from any directory, backups included,
and picks this system's config automatically. Home Manager's CLI finds the clone through
`~/.config/home-manager/flake.nix`, a link to `~/.dotfiles/flake.nix`; for a clone
elsewhere, add `--flake <clone>`. `home-manager switch --rollback` goes back one
generation, and `home-manager news` lists Home Manager's change notes. Flakes only see files
that git tracks, so `git add` new files before switching.

devenv comes from `programs.devenv` (nixos-26.11's, 2.4.0). If a new project pulls newer
devenv modules, `devenv shell` may say it is out of date; that's harmless until the next
release upgrade. Projects activate through direnv (`use devenv` in `.envrc`), so devenv's own
shell hook is off.

CI builds the config and runs `nix flake check` on all three systems. Every Monday a
workflow opens a PR that updates `flake.lock` and starts CI on it. That workflow needs one
repository setting: turn on *Settings → Actions → General → Allow GitHub Actions to create
and approve pull requests*. GitHub turns the schedule off after 60 days without repository
activity; turn it back on in the Actions tab.

## Release upgrades

nixos-26.11 gets updates until 2027-06-30. Once 27.05 is out:

1. In `flake.nix`, change `nixos-26.11` to `nixos-27.05` and `release-26.11` to
   `release-27.05`.
2. Run `make upgrade`, and read the Home Manager release notes for renamed options.
3. Keep `home.stateVersion = "26.05"`. It records when these homes were first set up,
   not the current release.
