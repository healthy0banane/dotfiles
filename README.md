# dotfiles

Hyprland (Lua config) + **Coil**, a Quickshell desktop shell — Gentoo / OpenRC.

## Install
```sh
git clone https://github.com/healthy0banane/dotfiles.git ~/dotfiles
~/dotfiles/install.sh            # Hyprland config + Coil
~/dotfiles/install.sh --no-coil  # Hyprland config only
```
Or download a release tarball, extract it, and run `./install.sh`.

Everything is symlinked, so edits in the repo apply immediately. Existing
files are backed up as `*.bak.<timestamp>`. See `coil/README.md` for Coil
dependencies and commands.
