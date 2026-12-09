#!/bin/sh
# Coil installer — Gentoo + OpenRC only. Symlinks everything so edits in
# this repo take effect immediately (quickshell hot-reloads).
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN="$HOME/.local/bin"

say()  { printf '\033[1;32m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

[ -x /sbin/openrc-run ] || command -v openrc-run >/dev/null || die "Coil requires OpenRC."
[ -d /run/systemd/system ] && die "systemd detected — Coil is OpenRC only."
rc-status --user >/dev/null 2>&1 || die "OpenRC user services unavailable (need openrc >= 0.60 and XDG_RUNTIME_DIR)."

# ── dependencies ────────────────────────────────────────────
missing=""
need() { command -v "$1" >/dev/null 2>&1 || missing="$missing $2"; }
need quickshell  gui-apps/quickshell      # ::guru
need hyprsunset  gui-apps/hyprsunset      # ::guru / ::hyproverlay
need nmcli       net-misc/networkmanager
need pkexec      sys-auth/polkit
need loginctl    sys-auth/elogind
if [ -n "$missing" ]; then
	warn "missing packages:$missing"
	echo "   install with:  sudo emerge -av$missing"
	echo "   (quickshell is in ::guru — 'eselect repository enable guru && emaint sync -r guru')"
fi

# ── files ───────────────────────────────────────────────────
mkdir -p "$CFG/quickshell" "$CFG/rc/init.d" "$CFG/rc/conf.d" "$BIN" "$CFG/hypr" \
         "${XDG_STATE_HOME:-$HOME/.local/state}/coil"

link() { # src dst
	if [ -e "$2" ] && [ ! -L "$2" ]; then mv "$2" "$2.pre-coil"; warn "backed up $2 -> $2.pre-coil"; fi
	ln -sfn "$1" "$2"; say "linked $2"
}
link "$HERE/shell"                        "$CFG/quickshell/coil"
link "$HERE/openrc/init.d/coil"           "$CFG/rc/init.d/coil"
link "$HERE/openrc/init.d/coil-nightlight" "$CFG/rc/init.d/coil-nightlight"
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
link "$HERE/bin/coil-portage"              "$BIN/coil-portage"
link "$HERE/bin/coil-games"                "$BIN/coil-games"
link "$HERE/bin/coil-downloads"            "$BIN/coil-downloads"
link "$HERE/bin/coil-manga"                "$BIN/coil-manga"
link "$HERE/bin/coil-voice"                "$BIN/coil-voice"
link "$HERE/bin/coil-briefing"             "$BIN/coil-briefing"
link "$HERE/bin/coil-wallhaven"             "$BIN/coil-wallhaven"
link "$HERE/bin/coil-layout"                "$BIN/coil-layout"
link "$HERE/bin/coil-deals"                 "$BIN/coil-deals"
link "$HERE/bin/coil-screen"                "$BIN/coil-screen"
link "$HERE/bin/coil-stats"                 "$BIN/coil-stats"
link "$HERE/openrc/init.d/coil-voice"     "$CFG/rc/init.d/coil-voice"
link "$HERE/openrc/init.d/coil-downloads" "$CFG/rc/init.d/coil-downloads"
link "$HERE/hypr/coil.lua"                "$CFG/hypr/coil.lua"
# conf.d is user-tunable: copy once, never overwrite
for f in coil coil-nightlight; do
	[ -e "$CFG/rc/conf.d/$f" ] || { cp "$HERE/openrc/conf.d/$f" "$CFG/rc/conf.d/$f"; say "created rc/conf.d/$f"; }
done
chmod +x "$HERE/openrc/init.d/"* "$HERE/bin/"*

case ":$PATH:" in *":$BIN:"*) ;; *) warn "$BIN is not in PATH — add it in ~/.bash_profile";; esac

cat <<EOF

Done. Last steps (by hand — your Hyprland config is yours):

  1. In ~/.config/hypr/hyprland.lua add near the top:   require("coil")
  2. In your hyprland.start block remove: mako, waybar, swaybg
     (Coil draws the bar, wallpaper and notifications itself)
  3. Remove your own SUPER+R wofi bind (coil.lua rebinds it)
  4. Log out/in, or run now:   coild start

  coild help      — all commands
EOF
