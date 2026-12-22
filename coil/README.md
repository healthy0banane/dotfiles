# Coil

A Quickshell desktop shell for **Hyprland on Gentoo + OpenRC** — and on
**Arch / CachyOS (or any Arch-based distro) + systemd**. It takes inspiration
from ilyamiro's Serpantinum, but uses its own design and code.

| | Serpantinum | Coil |
|---|---|---|
| init | multi-distro / systemd | **OpenRC** user services on Gentoo, **systemd --user** units on Arch (`bin/coil-svc` talks to either) |
| launch | `serpantinumd` | `coild` → `~/.config/rc/init.d/coil` under `supervise-daemon` (auto-respawn) |
| blue light | serpantinum-gamma daemon | `coil-nightlight` OpenRC user service (hyprsunset), scheduled from the shell |
| extra | audio DSP engine | **OpenRC service manager panel**: user + system services, crashed-service alerts in the bar, start/stop/restart (system via polkit) |
| look | — | "Viper" palette: moss-black, jade, venom amber. The bar is a set of islands strung on a glowing spine, and workspaces are coil segments with a snake "head" |

## Features
- **Bar**: launcher button, coil workspaces, an OpenRC indicator (turns red when a service has crashed), media, clock, tray, DND, night light, network, volume, battery, and power
- **Launcher** (`SUPER+R`): fuzzy app search, `>cmd` runs a shell command, `=1+2` is a calculator, `rc` opens the services panel
- **Hub** (`SUPER+A`): quick tiles, volume, MPRIS media card, notification history, and a **listening streak** graph (18 weeks, one square per day, in `~/.local/state/coil/listening.json`)
- **Gentoo cursor**: the pointer is the Gentoo logo, in the theme colour, so it changes with every song (and with the wallpaper). Black-and-white themes get Gentoo lavender. `bin/coil-cursor '#ff6b9d'` paints it by hand; text, hand and resize cursors stay breeze
- **Window peek** (`SUPER+Tab`): every open window as a live thumbnail, across all workspaces. Type to filter, Tab or the arrow keys to move, Enter or a click to jump there
- **Workspace previews**: hover a workspace dot in the bar to see a live miniature of it
- **Clipboard history** (`SUPER+SHIFT+V`): the last 80 things you copied, text and images (`bin/coil-clip`, kept in `~/.local/share/coil/clips`). Type to search, Enter copies it back, Del forgets one. Copies that a password manager marks as secret are never saved
- **Screen recorder** (`SUPER+ALT+R`, again to stop): drag an area (Esc for the whole screen), and the bar shows a red timer; click it to stop. Saves an MP4 and a GIF to `~/Videos/coil` (`bin/coil-record`, needs wf-recorder and slurp)
- **Services** (`SUPER+O`): OpenRC panel
- **Game launcher** (`SUPER+G`): every Steam game (all libraries) plus `.desktop` games (Modrinth, Epic, emulators) in one place. The selected game's hero art fills the window, its logo, playtime and last-played sit on top, and covers run along the bottom, all from Steam's local cache, so it works offline. Arrows or Tab to pick, Enter to play, type to filter; `Ctrl+F` switches to **couch mode** (fullscreen, bigger). Steam playtime is read from every account on the PC; other games are timed by `bin/coil-games` itself. Shows which game is running and which ones Steam still has to update
  - **game mode**: while a game runs, the heavy effects (visualizer, beat borders, living wallpaper, pet, desktop lyrics, bounce, drop zoom, window flash) switch off and notifications go quiet; everything comes back when the game closes
- **Screen tools** (select part of the screen): **translate** (`SUPER+SHIFT+T`, any language → English; `coil-screen set translate_to German`), **copy the text** (`SUPER+SHIFT+O`, OCR, also from images / videos / games), **explain this** (`SUPER+SHIFT+E`: errors, maths problems, memes; Claude answers in the language on screen), **colour picker** (`SUPER+SHIFT+P`, hex to the clipboard + shades / matching colours). By voice: *"translate this"*, *"explain this"*, *"copy the text"*, *"pick a colour"*. Reading uses Claude (only allowed to read that one screenshot), Tesseract when offline
- **Game overlay** (`SUPER+SHIFT+H`): a small click-through box with CPU / GPU load + temperatures (hotspot, watts), VRAM, RAM, the time, the song and the last Discord message; shows by itself while a game runs (`quickshell -c coil ipc call overlay auto|toggle`). FPS: install MangoHud (GURU overlay, `games-util/mangohud`)
- **Patch notes + free games**: tabs in the Steam deals window. Updates of the Steam games you played this month, summed up in a few points by Claude, with a notification for new ones (*"what's new in THE FINALS"*); games free to keep on Epic / Steam / GOG plus Epic's next ones, with a notification when a new one is free (*"any free games?"*)
- **Rain radar** (`SUPER+ALT+W`, *"will it rain?"*): the last 2 hours of radar (RainViewer) over a map, rain in the next 3 hours in 15-minute steps, and a notification when rain starts within ~45 minutes
- **Quick notes**: *"note: buy headphones"*, *"what are my notes"*; a checklist in `~/Notes/Quick notes.md` (open the folder as an Obsidian vault if you like), tick off / delete in the chat window
- **Chat with coil** (`SUPER+X`): type anything you'd say to *hey coil*. Shows everything coil did (by voice or typed) with **undo** and **again** buttons; *"undo"* and *"do that again"* work by voice too (volume, songs skipped, wallpaper, workspace, night light, reminders). The side has your reminders, routines and window layouts
- **Reminders**: *"remind me at 6 to call grandma"*, *"in 20 minutes take the pizza out"*, *"tomorrow at 7:30 am …"*, *"erinnere mich um 18 Uhr an …"*; *"what are my reminders"*. A notification (and spoken, if speech is on) when they're due, even after a restart; today's ones are in the briefing
- **Routines**: one sentence runs several commands: *"gaming time"* (Discord, Steam, volume, do not disturb), *"school time"*, *"good night"*. Edit them or add your own in the chat window
- **Conversation mode**: after a spoken answer coil listens ~5 s more for a follow-up (*"and how long until then?"*), which Claude answers with the earlier sentences in mind. `"followup": false` in `voice.json` turns it off
- **Window layouts**: *"save this workspace as coding"*, then *"coding layout"* starts the missing apps and arranges them again (tiled order, floating size + place); `coil-layout save|apply|list|delete`
- **Screen time** (`SUPER+K`, *"screen time"*): which app had focus while you were active (idle after 3 min doesn't count; games do), today and the last 7 days
- **Wallpaper studio** (`SUPER+W`, then **N** or *"new from Wallhaven"*): search wallhaven.cc (safe for work, at least your screen size), click to download + set; *"give me a cyberpunk wallpaper"* does it by voice. **match time & weather** makes the rotation pick dark wallpapers at night, brighter ones by day, rain / snow ones when it rains / snows
- **Steam deals** (`SUPER+SHIFT+G`, *"what's on sale"*): every Steam sale that's worth it — loved on Steam (85 %+ positive), 50 %+ off or 33 %+ at the lowest price ever, prices in euros; a notification when a 93 %+ game hits its lowest price ever. Data from CheapShark + Steam, no account
- **Desktop lyrics** are on by default (karaoke, also for SoundCloud's slowed edits); *"lyrics off"* / *"show the lyrics"*
- **Daily briefing** (`SUPER+U`, or say *hey coil, good morning*): pops up once each morning (5–12 h, not while a game runs) with the weather (Open-Meteo, no account; city from the time zone, change it with `coil-briefing city <name>`), today's line of the study plan in the Obsidian vault (`~/school`, a note called `Lernplan …`) and the countdown to the test named in it, open homework (`- [ ]`), the trading bot (equity, today, orders for the open), new manga chapters, crashed services, Gentoo news, disk space and your music streak. **Read it to me** speaks it (espeak-ng); the voice command reads it out too. Turn the morning pop-up off in the window
- **Voice control** (`SUPER+Y`, then speak): fully offline — Whisper (faster-whisper, `base`) understands the command, Vosk listens for the optional **"hey coil"** wake word (`SUPER+SHIFT+Y`, off by default; the bar shows 🎙 while the mic is open). **Gaming mode**: while a game runs (with game mode on in the game launcher), "hey coil" sleeps and the mic is closed, so it can't go off mid-match; `SUPER+Y` still works, and the wake word comes back when the game closes (by hand: `coil-voice gaming on|off`). Nothing is recorded to disk. Says: *open <app>*, *play <game>*, *open settings / games / manga / trading / downloads*, *volume 40*, *louder*, *mute*, *next song*, *pause*, *what's playing*, *workspace 3*, *close this window*, *set a timer for 5 minutes*, *what time is it*, *search for …*, *search YouTube for …*, *open youtube*, *take a screenshot*, *next wallpaper*, *night light on*, *do not disturb*, *lock the screen*, *how's the bot doing* — and simple German (*öffne die Einstellungen*, *lauter*, *nächstes Lied*, *Timer für 10 Minuten*). A bubble under the bar shows what it heard and did. **Claude Code by voice**: *let Claude code me an anime app* opens Claude Code in a new kitty window in a fresh `~/Projects/<name>` folder with your sentence as the first message; *ask Claude …* opens it in your home folder; *tell Claude to continue* resumes the last session (German: *lass Claude mir … programmieren*, *frag Claude …*). When Claude Code is already running in a terminal, it's typed into that session instead (the one you used last; you press Enter) — say *… in a new session* to get a new terminal anyway. Otherwise it opens a visible terminal with your normal permission settings. For 2.6 s you can say *cancel* (or press `SUPER+Y`) to stop it. **Claude app by voice**: say *Claude app*, *Claude chat* or *Claude window* instead (*ask the Claude app to make me a workout plan*, *Claude chat, write me a poem*, *frag die Claude-App …*) and it opens a new chat in your Claude app (`claude-app`, claude.ai in a Brave window) with the message typed in — into the Claude window that's already open if there is one, else a new one (typed by the extension in `extras/soundcloud-voice`); nothing is sent until you press Enter, and only one Claude window stays open. `coil-voice claude-chat <link>` makes it always use the same chat or project (a claude.ai chat, project or Claude Code project), `coil-voice claude-chat off` goes back to a new chat each time. **Smart mode**: anything the fast offline patterns don't know — or several requests in one sentence (*turn it down and skip this song*, *mach die Musik aus und öffne Discord*) — is sent to Claude (Haiku, through your Claude Code login, no tools, nothing saved), which plans up to 4 of the same actions or just answers (*how many days until Christmas?*). Only those sentences leave the PC; the bubble says "understood by Claude" when it happened. Turn it off with `"smart": false` in `voice.json`. **Songs**: *play Everlong*, *play something by Foo Fighters*, *play … on SoundCloud* open the track in your SoundCloud Brave app (`~/.local/bin/soundcloud`, same profile and login) and close the old SoundCloud window; the small extension in `extras/soundcloud-voice` (load it once in `brave://extensions` → Developer mode → Load unpacked) presses Play when the link ends in `#coil-play`. **Screenshot → Claude**: *screenshot my screen and ask Claude what this error means* opens Claude Code with the screenshot and your question. Set up once with `coil-voice setup` (~650 MB: venv + models in `~/.local/share/coil/voice`), runs as the `coil-voice` OpenRC user service (~430 MB RAM). `coil-voice parse "…"` shows what a sentence would do; settings in `~/.local/state/coil/voice.json` (`lang`, `model`, `speak`)
- **Manga** (`SUPER+B`): one library for your own files and MangaDex. Put a folder per series in `~/Manga` (chapters as `.cbz` / `.cbr` / `.zip` / `.pdf` or image folders; `cover.jpg` is used if present); search and follow series on MangaDex in English or German (chapters that are only on the publisher's site open in the browser). **Continue reading** remembers the chapter and page of every series, read chapters get a tick, and followed series are checked for new chapters every few hours (notification + NEW badge). The full-screen reader has manga (right-to-left), comic (left-to-right) and webtoon scroll modes, two-page spreads, fit width / height, click or keys to turn (`H` lists them) and fetches the next chapter in the background. Pages are cached in `~/.cache/coil/manga` (trimmed to 3 GB). Needs `bsdtar` (libarchive), `pdftoppm` (poppler) and ImageMagick
- **Downloads** (`SUPER+D`): the `coil-downloads` OpenRC user service sorts finished downloads into folders inside `~/Downloads` (Images, Videos, Audio, Documents, Archives, Programs, Code, Fonts, Torrents, Other) and sends a notification. It skips files that are still downloading (`.part`, `.crdownload`, open files, anything changed in the last 20 s), hidden files and folders, and clashing names become `name (2).ext`. The window lists what was sorted, with **undo** per file (an undone file is left where you put it), the folder counts, and files not opened for 30/90/180/365 days to tick and **move to the Trash** (recoverable). Once a week a notification points out old files. Nothing is ever deleted outright. `coil-downloads sort --dry-run` shows what it would do
- **Trading dashboard** (`SUPER+T`): for a paper-first trading bot in `~/trading-bot` (or `$TRADING_BOT_DIR`) that has a `bot.cli dashboard` command. Shows equity, today's and 3-month P/L, drawdown against the kill switch, the backtest summary, an equity chart, positions, the bot's latest decision (orders, stops, alerts) and recent orders, with buttons to pause the automatic runs and to halt / resume buying. A **bar badge** next to the clock shows today's P/L (red border when halted, ⚠ on alerts); hide it from the dashboard. Hidden entirely when no bot is installed
- **Settings** (`SUPER+I`): the rice and the system in one window
  - **Look**: wallpaper, the live palette, transition style, automatic wallpaper changes
  - **Effects**: every effect below as a tile, night light and its schedule, shell shortcuts
  - **Gentoo**: last sync, pending changes (`emerge -puDN @world`, on demand), installed / world counts, and one-click **Sync**, **Update everything** and **Clean up**, with live progress in the window
  - **Packages**: search the repositories, see versions and licence, install / rebuild / remove, and switch **USE flags** (written to `/etc/portage/package.use/zz-coil`, then the package is rebuilt)
  - **Config files**: pending `._cfg` files with a coloured diff and a warning on files that affect boot or login; **Keep mine** or **Use new**
  - **News**: read Gentoo news, mark all read
  - reading needs no privileges; every change opens kitty with the exact command and `sudo` asks for your password there (`bin/coil-portage`). Output is logged to `~/.local/state/coil/portage-job.log`, so progress shows even though `/var/log/emerge.log` is root-only
- **Notifications**: built-in daemon that replaces mako
- **Wallpaper**: drawn by Coil itself with a crossfade. Pick one with `SUPER+W`; it reads `~/Pictures/Wallpapers`
- **Power menu** (`SUPER+Esc`): actions go through `loginctl` (elogind) or `systemctl` (systemd). Suspend locks the screen first. Reboot and shutdown need a second press to confirm
- **Volume OSD**
- **Shortcut sheet** (`SUPER+/` or `SUPER+F1`): live from Hyprland. A category sidebar follows the section you're scrolled to, keys for the same action merge into one row, and you can type to search. A keyboard map lights up a shortcut's keys when you hover it; click a key to list only the shortcuts that use it
- **Music** (SoundCloud or any MPRIS player):
  - spinning cover disc (`SUPER+ALT+D`), EQ (double-click the disc), lyrics (`SUPER+ALT+L`)
  - **song colours** (`SUPER+ALT+T`): while music plays, the whole theme (bar, borders, kitty, Wofi, cava) follows the cover art, then fades back to the wallpaper. Black-and-white wallpapers get recoloured with the song too (a gradient map, `shell/shaders/tint.frag`)
  - **wallpaper visualizer** (`SUPER+ALT+G`): bars rise from the bottom of the wallpaper, behind your windows
  - **beat borders** (`SUPER+ALT+P`): the focused window's border flashes on the kick and turns with the beat
  - **desktop lyrics** (`SUPER+ALT+Y`): the current line floats over the wallpaper, behind your windows, karaoke-style: the words light up as they're sung
  - **crossfade**: SoundCloud's stream fades out over a track's last seconds and back in on the next (`bin/coil-fade`; system volume untouched)
  - **drop zoom**: a small zoom bump when the music suddenly gets much louder
  - **cover history**: every cover you play is kept (`~/.local/share/coil/covers`), and after 6 they become a collage wallpaper, `coil-history.jpg`
  - **now-playing card** (`SUPER+ALT+N`): cover, title, artist and the current lyric as a 1080×1350 PNG in `~/Pictures/coil-cards`, copied to the clipboard
  - **bar bounce**: the workspace dots bounce with the music
  - audio levels come from cava (`share/cava-raw.conf`), which only runs while music plays
- **Effects** (Hub → Effects, or `quickshell -c coil ipc call fx toggle <name>`): every effect above, plus
  - **daylight**: the wallpaper turns golden before sunset, rosy at dusk, cool and dim at night, and pink at dawn, following the night-light hours
  - **living wallpaper**: film grain and drifting dust on black-and-white wallpapers (GPU shader, `shell/shaders/living.frag`)
  - **window flash**: new windows pop in with an accent-coloured border flash
  - **desktop pet**: Coily, a small pixel blob, lives on the top edge of your focused window. It wanders, hops over when you switch windows, dances to the music, watches your mouse, falls asleep after a while, and shows hearts when you click it
  - **login intro**: once per session, a coil spiral draws itself and "coil" pops in, then it fades out and the bar slides in. Replay it with `quickshell -c coil ipc call intro play`
- **Auto-lock**: with `hypridle` installed the screen locks after 15 idle minutes and before every suspend (`hypr/hypridle.conf`)
- **Lock screen** (`SUPER+L`): blurred wallpaper, the spinning disc, the current lyric line, and media controls. It unlocks through PAM. `quickshell -c coil ipc call lock preview` shows it in a window. If the shell ever crashes while locked, switch to a TTY (`Ctrl+Alt+F2`), log in, run `WAYLAND_DISPLAY=wayland-1 hyprlock`, then switch back to the desktop's TTY

## Install
Gentoo (OpenRC):
```sh
sudo emerge -av gui-apps/quickshell gui-apps/hyprsunset   # ::guru
./install.sh
```
Arch / CachyOS (systemd):
```sh
./install.sh        # finds what's missing and offers to install it (pacman, or paru / yay for the AUR)
```
What differs on Arch: services are systemd user units (`systemd/user/`, linked to
`~/.config/systemd/user`; icon theme and night-light temperature in `~/.config/coil/*.env`),
the services window shows systemd, and the system page in Settings uses `bin/coil-pacman`:
pending updates (`checkupdates` + AUR via paru / yay), **Update everything** (`-Syu`), **Clean up**
(orphans), package search incl. AUR, `.pacnew` files instead of `._cfg` files, and Arch Linux news.
USE flags don't exist there, so that part is hidden. Everything else is the same.
Then add `require("coil")` to `~/.config/hypr/hyprland.lua`, and remove
mako, waybar and swaybg from your `hyprland.start` block.

## Commands
```
coild start|stop|restart|status|log|reload
coild enable                      # rc-update --user add coil default
coild launcher|hub|services|walls|power
coild nightlight on|off|auto
coild wall next | coild wall ~/Pictures/x.png
```
