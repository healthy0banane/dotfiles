# dotfiles

Hyprland (Lua config) + **Coil**, a Quickshell desktop shell — Gentoo / OpenRC or Arch / CachyOS / systemd.

## Install
Gentoo (OpenRC):
```sh
git clone https://github.com/healthy0banane/dotfiles.git ~/dotfiles
~/dotfiles/install.sh            # Hyprland config + Coil
~/dotfiles/install.sh --no-coil  # Hyprland config only
```
Arch / CachyOS (systemd), one command:
```sh
sudo pacman -S --needed git && git clone https://github.com/healthy0banane/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
```
It offers to install what's missing (with paru / yay if you have one, for the AUR packages like Quickshell).

Or download a release tarball, extract it, and run `./install.sh`.

Also installs a SoundCloud desktop app (Brave `--app` window, SUPER+ALT+S),
a Claude app (claude.ai in its own window, `claude-app`)
and a cava visualizer config (SUPER+ALT+V). Needs playerctl and cava
(`media-sound/playerctl`, `media-sound/cava` on Gentoo).

Everything is symlinked, so edits in the repo apply immediately. Existing
files are backed up as `*.bak.<timestamp>`. See `coil/README.md` for Coil
dependencies and commands.
