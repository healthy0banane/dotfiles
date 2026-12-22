#!/bin/sh
# Coil installer — Gentoo + OpenRC, or Arch / CachyOS (and other Arch-based) + systemd.
# Symlinks everything so edits in this repo take effect immediately
# (quickshell hot-reloads).
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN="$HOME/.local/bin"

say()  { printf '\033[1;32m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# ── which system ────────────────────────────────────────────
. /etc/os-release 2>/dev/null || true
case " ${ID:-} ${ID_LIKE:-} " in
	*" arch "*) DISTRO=arch ;;
	*" gentoo "*) DISTRO=gentoo ;;
	*) DISTRO=other ;;
esac
if [ -d /run/systemd/system ]; then MGR=systemd
elif command -v openrc-run >/dev/null 2>&1; then MGR=openrc
else die "Coil needs OpenRC (Gentoo) or systemd (Arch / CachyOS)."; fi
say "${PRETTY_NAME:-$DISTRO} with $MGR"
[ "$MGR" = openrc ] && { rc-status --user >/dev/null 2>&1 || die "OpenRC user services unavailable (need openrc >= 0.60 and XDG_RUNTIME_DIR)."; }

# ── dependencies ────────────────────────────────────────────
if [ "$DISTRO" = arch ]; then
	# program → Arch package
	missing=""
	need() { command -v "$1" >/dev/null 2>&1 || missing="$missing $2"; }
	need quickshell   quickshell
	need hyprsunset   hyprsunset
	need hyprlock     hyprlock
	need hypridle     hypridle
	need jq           jq
	need rsvg-convert librsvg
	need nmcli        networkmanager
	need pkexec       polkit
	need kitty        kitty
	need grim         grim
	need slurp        slurp
	need wl-copy      wl-clipboard
	need wf-recorder  wf-recorder
	need ffmpeg       ffmpeg
	need cava         cava
	need playerctl    playerctl
	need wpctl        wireplumber
	need parecord     libpulse
	need notify-send  libnotify
	need curl         curl
	need python3      python
	need espeak-ng    espeak-ng
	need tesseract    tesseract
	need magick       imagemagick
	need script       util-linux
	need checkupdates pacman-contrib
	need yt-dlp       yt-dlp
	[ -d /usr/share/tessdata ] && ls /usr/share/tessdata/eng.* >/dev/null 2>&1 || missing="$missing tesseract-data-eng"
	[ -d /usr/share/icons/breeze-dark ] || missing="$missing breeze-icons"
	if [ -n "$missing" ]; then
		warn "missing packages:$missing"
		helper=""; for h in paru yay; do command -v $h >/dev/null 2>&1 && { helper=$h; break; }; done
		printf '   install them now%s? [Y/n] ' "${helper:+ (with $helper, so AUR packages work too)}"
		read -r ans || ans=n
		case "$ans" in
			n*|N*) echo "   later:  sudo pacman -S --needed$missing" ;;
			*) if [ -n "$helper" ]; then $helper -S --needed $missing
			   else
			       repo=""; aur=""
			       for p in $missing; do pacman -Si "$p" >/dev/null 2>&1 && repo="$repo $p" || aur="$aur $p"; done
			       [ -n "$repo" ] && sudo pacman -S --needed $repo
			       [ -n "$aur" ] && warn "not in your repos (AUR):$aur — install paru or yay, then: paru -S$aur"
			   fi ;;
		esac
	fi
elif [ "$DISTRO" = gentoo ]; then
	missing=""
	need() { command -v "$1" >/dev/null 2>&1 || missing="$missing $2"; }
	need quickshell  gui-apps/quickshell      # ::guru
	need hyprsunset  gui-apps/hyprsunset      # ::guru / ::hyproverlay
	need hyprlock    gui-apps/hyprlock
	need hypridle    gui-apps/hypridle
	need jq          app-misc/jq
	need nmcli       net-misc/networkmanager
	need pkexec      sys-auth/polkit
	need loginctl    sys-auth/elogind
	if [ -n "$missing" ]; then
		warn "missing packages:$missing"
		echo "   install with:  sudo emerge -av$missing"
		echo "   (quickshell is in ::guru — 'eselect repository enable guru && emaint sync -r guru')"
	fi
else
	warn "unknown distro — install quickshell, hyprsunset, kitty, grim, slurp, wl-clipboard, cava, playerctl yourself"
fi

# ── files ───────────────────────────────────────────────────
mkdir -p "$CFG/quickshell" "$BIN" "$CFG/hypr" \
         "${XDG_STATE_HOME:-$HOME/.local/state}/coil"
chmod 700 "${XDG_STATE_HOME:-$HOME/.local/state}/coil"       # voice history, reminders, logs

link() { # src dst
	if [ -e "$2" ] && [ ! -L "$2" ]; then
		bak="$2.pre-coil"; [ ! -e "$bak" ] || bak="$bak.$(date +%Y%m%d%H%M%S)"     # keep an earlier backup
		mv "$2" "$bak"; warn "backed up $2 -> $bak"
	fi
	ln -sfn "$1" "$2"; say "linked $2"
}
link "$HERE/shell"                        "$CFG/quickshell/coil"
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
link "$HERE/hypr/coil.lua"                "$CFG/hypr/coil.lua"
link "$HERE/bin/coil-svc"                   "$BIN/coil-svc"
link "$HERE/bin/coil-gamenews"              "$BIN/coil-gamenews"
link "$HERE/bin/coil-pacman"                "$BIN/coil-pacman"

# ── services ────────────────────────────────────────────────
if [ "$MGR" = openrc ]; then
	mkdir -p "$CFG/rc/init.d" "$CFG/rc/conf.d"
	for f in coil coil-nightlight coil-voice coil-downloads; do
		link "$HERE/openrc/init.d/$f" "$CFG/rc/init.d/$f"
	done
	# conf.d is user-tunable: copy once, never overwrite
	for f in coil coil-nightlight; do
		[ -e "$CFG/rc/conf.d/$f" ] || { cp "$HERE/openrc/conf.d/$f" "$CFG/rc/conf.d/$f"; say "created rc/conf.d/$f"; }
	done
	chmod +x "$HERE/openrc/init.d/"*
else
	mkdir -p "$CFG/systemd/user" "$CFG/coil"
	for f in coil coil-nightlight coil-voice coil-downloads; do
		link "$HERE/systemd/user/$f.service" "$CFG/systemd/user/$f.service"
	done
	# overrides (icon theme, night light temperature): created once, never overwritten
	[ -e "$CFG/coil/coil.env" ] || printf '# QS_ICON_THEME=Papirus-Dark\n# COIL_ARGS=--verbose\n' > "$CFG/coil/coil.env"
	[ -e "$CFG/coil/nightlight.env" ] || printf 'COIL_NIGHT_TEMP=4200\n' > "$CFG/coil/nightlight.env"
	systemctl --user daemon-reload
	say "systemd user units installed (coild start runs them)"
fi
chmod +x "$HERE/bin/"*

case ":$PATH:" in *":$BIN:"*) ;; *) warn "$BIN is not in PATH — add it in ~/.bash_profile";; esac

cat <<EOF

Done. Last steps (by hand — your Hyprland config is yours):

  1. In ~/.config/hypr/hyprland.lua add near the top:   require("coil")
  2. In your hyprland.start block remove: mako, waybar, swaybg
     (Coil draws the bar, wallpaper and notifications itself)
  3. Remove your own SUPER+R wofi bind (coil.lua rebinds it)
  4. Log out/in, or run now:   coild start
  5. Optional: voice control   coil-voice setup && coil-svc enable coil-voice
               download sorter coil-svc enable coil-downloads

  coild help      — all commands
EOF
