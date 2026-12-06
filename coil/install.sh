#!/bin/sh
# Coil installer — CachyOS / Arch + systemd. Symlinks everything so edits in
# this repo take effect immediately (quickshell hot-reloads).
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN="$HOME/.local/bin"

say()  { printf '\033[1;32m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

[ -d /run/systemd/system ] || die "Coil (this branch) needs systemd."
systemctl --user show-environment >/dev/null 2>&1 || die "systemd user manager unavailable (XDG_RUNTIME_DIR unset?)."

# ── dependencies ────────────────────────────────────────────
missing=""
need() { command -v "$1" >/dev/null 2>&1 || missing="$missing $2"; }
need quickshell    quickshell
need hyprsunset    hyprsunset
need nmcli         networkmanager
need pkexec        polkit
need magick        imagemagick
need rsvg-convert  librsvg
need notify-send   libnotify
need wf-recorder   wf-recorder
if [ -n "$missing" ]; then
	warn "missing packages:$missing"
	echo "   install with:  sudo pacman -S --needed$missing"
fi

# ── files ───────────────────────────────────────────────────
mkdir -p "$CFG/quickshell" "$CFG/systemd/user" "$CFG/coil" "$BIN" "$CFG/hypr" \
         "${XDG_STATE_HOME:-$HOME/.local/state}/coil"

link() { # src dst
	if [ -e "$2" ] && [ ! -L "$2" ]; then mv "$2" "$2.pre-coil"; warn "backed up $2 -> $2.pre-coil"; fi
	ln -sfn "$1" "$2"; say "linked $2"
}
link "$HERE/shell"                        "$CFG/quickshell/coil"
link "$HERE/systemd/coil.service"            "$CFG/systemd/user/coil.service"
link "$HERE/systemd/coil-nightlight.service" "$CFG/systemd/user/coil-nightlight.service"
link "$HERE/bin/coild"                    "$BIN/coild"
link "$HERE/bin/coil-eq"                  "$BIN/coil-eq"
link "$HERE/bin/coil-lyrics"              "$BIN/coil-lyrics"
link "$HERE/bin/coil-cava-theme"          "$BIN/coil-cava-theme"
link "$HERE/bin/coil-theme"                "$BIN/coil-theme"
link "$HERE/bin/coil-wall-add"             "$BIN/coil-wall-add"
link "$HERE/bin/coil-fade"                 "$BIN/coil-fade"
link "$HERE/bin/coil-cover-log"            "$BIN/coil-cover-log"
link "$HERE/bin/coil-clip"                 "$BIN/coil-clip"
link "$HERE/bin/coil-record"               "$BIN/coil-record"
link "$HERE/bin/coil-cursor"               "$BIN/coil-cursor"
link "$HERE/hypr/coil.lua"                "$CFG/hypr/coil.lua"
# config is user-tunable: copy once, never overwrite
for f in coil.conf nightlight.conf; do
	[ -e "$CFG/coil/$f" ] || { cp "$HERE/systemd/$f" "$CFG/coil/$f"; say "created coil/$f"; }
done
chmod +x "$HERE/bin/"*
systemctl --user daemon-reload && say "systemd --user reloaded"

case ":$PATH:" in *":$BIN:"*) ;; *) warn "$BIN is not in PATH — add it to your shell profile";; esac

cat <<EOF

Done. Last steps (by hand — your Hyprland config is yours):

  1. In ~/.config/hypr/hyprland.lua add near the top:   require("coil")
  2. In your hyprland.start block remove: mako, waybar, swaybg
     (Coil draws the bar, wallpaper and notifications itself)
  3. Remove your own SUPER+R wofi bind (coil.lua rebinds it)
  4. Log out/in, or run now:   coild start

  coild help      — all commands
EOF
