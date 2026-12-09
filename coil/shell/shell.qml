//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1

// Coil — a Quickshell desktop shell for Hyprland, run by OpenRC.
import QtQuick
import Quickshell
import qs.services
import qs.modules

ShellRoot {
    // per-screen layers
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Scope {
                id: screenScope
                required property var modelData
                Wallpaper { screen: screenScope.modelData }
                Bar { screen: screenScope.modelData }
            }
        }
    }

    // single-instance overlays (follow the focused monitor)
    Launcher {}
    Hub {}
    ServicesPanel {}
    PowerMenu {}
    WallpaperPicker {}
    Keybinds {}
    Settings {}
    GameLauncher {}
    TradingPanel {}
    DownloadsPanel {}
    MangaPanel {}
    MangaReader {}
    VoicePill {}
    BriefingPanel {}
    ChatPanel {}
    UsagePanel {}
    DealsPanel {}
    ScreenToolPanel {}
    GameOverlay {}
    RadarPanel {}
    Peek {}
    ClipboardPanel {}
    Pet {}
    Intro {}
    NotificationPopups {}
    Osd {}
    Lock {}

    // music windows (SUPER+ALT+D, or `coild disk`)
    LazyLoader { active: Music.diskOpen;   MusicDisk {} }
    LazyLoader { active: Music.eqOpen;     MusicEq {} }
    LazyLoader { active: Music.lyricsOpen; MusicLyrics {} }
    LazyLoader { active: Music.cardOpen;   ShareCard {} }

    Component.onCompleted: {
        // touch singletons so they start immediately
        Notifs.count;
        NightLight.enabled;
        OpenRC.systemServices;
        Eq.enabled;   // restores the equalizer if it was on
        MusicPalette.accent;   // keeps cava in the wallpaper colours
        Fx.pulse;              // music effects (visualizer, pulsing borders, …)
        Clipboard.entries;     // starts the clipboard watcher
        Listening.streak;
        Startup.revealed;      // login intro (once per session)
        CursorTheme.hex;       // Gentoo pointer in the theme colour
        Daylight.dim;
        Portage.overview;      // Gentoo counts for Settings
        Games.gameMode;        // game library + game mode
        Trading.available;     // trading bot dashboard + bar badge
        Manga.lang;            // manga library + new-chapter checks
        Voice.state;           // voice control status
        Deals.deals;           // Steam sales worth buying
        AppUsage.current;      // screen time (counts the focused app)
        Assistant.reminders;   // chat window, reminders, routines
        Briefing.auto;         // daily briefing (pops up once each morning)
    }
}
