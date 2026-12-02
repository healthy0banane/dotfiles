pragma Singleton
import QtQuick
import Quickshell

// Time-of-day grade for the wallpaper (Fx.daylight): normal by day, golden
// before sunset, rosy at dusk, cool and dim at night, soft pink at dawn.
// Night follows the night-light hours (NightLight.startHour / endHour).
Singleton {
    id: root

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property real hour: clock.hours + clock.minutes / 60

    // [hour, r, g, b, strength, dim]
    readonly property var keys: {
        const s = NightLight.startHour, e = NightLight.endHour;
        const night  = [0.62, 0.72, 1.00, 0.55, 0.72];
        const dawn   = [1.00, 0.78, 0.80, 0.40, 0.86];
        const day    = [1.00, 1.00, 1.00, 0.00, 1.00];
        const golden = [1.00, 0.80, 0.55, 0.45, 0.98];
        const dusk   = [0.95, 0.70, 0.78, 0.45, 0.86];
        return [[e - 1.5, ...night], [e - 0.5, ...dawn], [e + 1, ...day],
                [s - 3, ...day], [s - 1.5, ...golden], [s - 0.3, ...dusk], [s + 1, ...night]]
            .map(k => [((k[0] % 24) + 24) % 24, ...k.slice(1)])
            .sort((a, b) => a[0] - b[0]);
    }
    readonly property var now: {
        const k = keys, h = hour;
        let i = k.findIndex(x => x[0] > h);
        if (i < 0) i = 0;
        const b = k[i], a = k[(i - 1 + k.length) % k.length];
        const span = ((b[0] - a[0]) + 24) % 24 || 24;
        const t = (((h - a[0]) + 24) % 24) / span;
        const s = t * t * (3 - 2 * t);
        return a.map((v, j) => j === 0 ? h : v + (b[j] - v) * s);
    }

    readonly property bool on: Fx.daylight
    readonly property color grade: on ? Qt.rgba(now[1], now[2], now[3], now[4]) : Qt.rgba(1, 1, 1, 0)
    readonly property real dim: on ? now[5] : 1
    readonly property bool active: on && (now[4] > 0.005 || now[5] < 0.995)
    readonly property string phase: !on ? "off" : now[4] < 0.05 ? "day"
        : (hour >= NightLight.startHour + 0.5 || hour < NightLight.endHour - 1) ? "night"
        : hour < 12 ? "dawn" : "sunset"
}
