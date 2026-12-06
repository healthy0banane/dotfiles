# dotfiles

Hyprland (Lua config) + **Coil**, a Quickshell desktop shell.

- **`master`** — Gentoo / OpenRC
- **`cachyos`** — CachyOS / Arch / systemd (this branch)

## Install (CachyOS)
```sh
sudo pacman -S --needed quickshell hyprsunset playerctl cava imagemagick libnotify wf-recorder
git clone -b cachyos https://github.com/healthy0banane/dotfiles.git ~/dotfiles
~/dotfiles/install.sh            # Hyprland config + Coil
~/dotfiles/install.sh --no-coil  # Hyprland config only
```

Also installs a SoundCloud desktop app (Brave `--app` window, SUPER+ALT+S)
and a cava visualizer config (SUPER+ALT+V).

Everything is symlinked, so edits in the repo apply immediately. Existing
files are backed up as `*.bak.<timestamp>`. See `coil/README.md` for Coil
commands.

### systemd port
Coil runs as systemd user services instead of OpenRC ones:

| OpenRC (`master`)                    | systemd (`cachyos`)                          |
|------------------------------------|----------------------------------------------|
| `~/.config/rc/init.d/coil`         | `~/.config/systemd/user/coil.service`        |
| `~/.config/rc/init.d/coil-nightlight` | `~/.config/systemd/user/coil-nightlight.service` |
| `~/.config/rc/conf.d/*`            | `~/.config/coil/{coil,nightlight}.conf`      |
| `rc-service --user coil …`         | `systemctl --user … coil` (or `coild …`)     |
| Services panel: OpenRC             | Services panel: systemd (system + user)      |
| Power menu: `loginctl` (elogind)   | `systemctl suspend/reboot/poweroff`          |
