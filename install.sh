#!/bin/sh
# Dotfiles installer — Hyprland + Coil (Gentoo/OpenRC or Arch/CachyOS/systemd).
#
# Usage:
#   git clone https://github.com/healthy0banane/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
# or, from a release tarball: extract it anywhere and run ./install.sh
#
# Flags:
#   --no-coil   only link the Hyprland config, skip the Coil shell
#   --dir DIR   where to clone the repo when run standalone (default ~/dotfiles)
set -eu

REPO_URL="https://github.com/healthy0banane/dotfiles.git"
DEST="$HOME/dotfiles"
WITH_COIL=1

while [ $# -gt 0 ]; do
	case "$1" in
		--no-coil) WITH_COIL=0 ;;
		--dir) shift; DEST="$1" ;;
		-h|--help) sed -n '2,10p' "$0"; exit 0 ;;
		*) printf 'unknown option: %s\n' "$1" >&2; exit 2 ;;
	esac
	shift
done

say()  { printf '\033[1;32m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# ── locate (or fetch) the repo ──────────────────────────────
HERE="$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")"
if [ -z "$HERE" ] || [ ! -f "$HERE/hypr/hyprland.lua" ]; then
	command -v git >/dev/null || die "git is required (Gentoo: sudo emerge -av dev-vcs/git · Arch: sudo pacman -S git)"
	if [ -d "$DEST/.git" ]; then
		say "updating $DEST"; git -C "$DEST" pull --ff-only
	else
		say "cloning into $DEST"
		git clone "$REPO_URL" "$DEST"
	fi
	if [ "$WITH_COIL" = 1 ]; then exec sh "$DEST/install.sh"; else exec sh "$DEST/install.sh" --no-coil; fi
fi

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

link() { # src dst
	if [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ]; then say "ok     $2"; return; fi
	if [ -e "$2" ] || [ -L "$2" ]; then
		bak="$2.bak.$(date +%Y%m%d%H%M%S)"
		mv "$2" "$bak"; warn "backed up $2 -> $bak"
	fi
	ln -sfn "$1" "$2"; say "linked $2"
}

# .desktop files need absolute paths: linked when the repo's fit, else written with your home
desktop() { # src dst
	if [ "$HOME" = /home/healthy ]; then link "$1" "$2"; return; fi
	sed "s|/home/healthy/|$HOME/|" "$1" > "$2.tmp" && mv -f "$2.tmp" "$2"; say "wrote  $2"
}

# ── Hyprland ────────────────────────────────────────────────
command -v Hyprland >/dev/null 2>&1 || command -v hyprland >/dev/null 2>&1 \
	|| warn "Hyprland not found — install it (Gentoo: gui-wm/hyprland · Arch: hyprland)"
mkdir -p "$CFG/hypr"
link "$HERE/hypr/hyprland.lua" "$CFG/hypr/hyprland.lua"
# auto-lock; your own hypridle.conf stays if you have one
if [ -L "$CFG/hypr/hypridle.conf" ] || [ ! -e "$CFG/hypr/hypridle.conf" ]; then
	link "$HERE/hypr/hypridle.conf" "$CFG/hypr/hypridle.conf"
fi
command -v hypridle >/dev/null 2>&1 || warn "hypridle not found — the screen won't lock by itself (Gentoo: gui-apps/hypridle · Arch: hypridle)"

# ── SoundCloud app (Brave --app) + cava ─────────────────────
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "$HOME/.local/bin" "$DATA/applications" "$DATA/icons/hicolor/scalable/apps" "$CFG/cava"
link "$HERE/apps/soundcloud/soundcloud"         "$HOME/.local/bin/soundcloud"
desktop "$HERE/apps/soundcloud/soundcloud.desktop" "$DATA/applications/soundcloud.desktop"
link "$HERE/apps/soundcloud/soundcloud.svg"     "$DATA/icons/hicolor/scalable/apps/soundcloud.svg"
# cava/config is a template: Coil writes ~/.config/cava/config from it with the
# wallpaper's colours (coil-cava-theme). Without Coil, use the template as is.
if [ -L "$CFG/cava/config" ] || [ ! -e "$CFG/cava/config" ]; then
	cp -f "$HERE/cava/config" "$CFG/cava/config.tmp" && mv -f "$CFG/cava/config.tmp" "$CFG/cava/config"
	say "wrote  $CFG/cava/config"
fi
link "$HERE/apps/coil-disk/coil-disk.desktop"   "$DATA/applications/coil-disk.desktop"
link "$HERE/apps/claude/claude-app"              "$HOME/.local/bin/claude-app"
desktop "$HERE/apps/claude/claude-app.desktop"      "$DATA/applications/claude-app.desktop"
link "$HERE/apps/claude/claude-app.svg"          "$DATA/icons/hicolor/scalable/apps/claude-app.svg"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DATA/applications" || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -f -t "$DATA/icons/hicolor" || true
command -v playerctl >/dev/null 2>&1 || warn "playerctl not found — media keys need playerctl"
command -v cava >/dev/null 2>&1 || warn "cava not found — SUPER+ALT+V needs cava"

# ── Coil shell ──────────────────────────────────────────────
if [ "$WITH_COIL" = 1 ]; then
	say "installing Coil"
	if ! sh "$HERE/coil/install.sh"; then
		warn "Coil install failed (see above). Hyprland config is linked; it falls back to waybar/mako/swaybg."
		warn "Re-run later with: $HERE/coil/install.sh"
	fi
fi

say "done — reload Hyprland (hyprctl reload) or log out/in"
