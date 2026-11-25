-- Coil integration for Hyprland (Lua config).
-- Loaded from ~/.config/hypr/hyprland.lua with:   require("coil")
-- Startup lives in hyprland.lua's hyprland.start block (`coild start`).
-- Every bind falls back to something sane when Coil isn't running.
--
-- Descriptions use "Category: text" — Coil's keybind cheat sheet
-- (SUPER + /) groups binds by that category.

local home = os.getenv("HOME") or ""
local coild = home .. "/.local/bin/coild"
local qs = "quickshell -c coil ipc call "

local function ipc(args, fallback)
    local cmd = qs .. args .. " 2>/dev/null"
    if fallback then cmd = cmd .. " || " .. fallback end
    return hl.dsp.exec_cmd(cmd)
end

local function d(text) return { description = "Coil: " .. text } end

local mod = "SUPER"
hl.bind(mod .. " + R",         ipc("panel toggle launcher", "wofi --show drun"), d("App launcher"))
hl.bind(mod .. " + SPACE",     ipc("panel toggle launcher", "wofi --show drun"), d("App launcher"))
hl.bind(mod .. " + A",         ipc("panel toggle hub"),                          d("Control hub"))
hl.bind(mod .. " + O",         ipc("panel toggle services"),                     d("OpenRC services"))
local function wd(text) return { description = "Wallpaper: " .. text } end
hl.bind(mod .. " + W",         ipc("panel toggle walls"), wd("Open wallpaper switcher"))
hl.bind(mod .. " + SHIFT + W", ipc("wallpaper random"),   wd("Random wallpaper"))
hl.bind(mod .. " + ALT + RIGHT", ipc("wallpaper next"),   wd("Next wallpaper"))
hl.bind(mod .. " + ALT + LEFT",  ipc("wallpaper prev"),   wd("Previous wallpaper"))
hl.bind(mod .. " + ESCAPE",    ipc("panel toggle power"),                        d("Power menu"))
hl.bind(mod .. " + SLASH",     ipc("panel toggle keys"),                         d("Keybind cheat sheet"))
hl.bind(mod .. " + F1",        ipc("panel toggle keys"),                         d("Keybind cheat sheet"))
hl.bind(mod .. " + N",         ipc("nightlight toggle"),                         d("Toggle night light"))
hl.bind(mod .. " + SHIFT + N", ipc("notifs clear"),                              d("Clear notifications"))
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd(coild .. " env && " .. coild .. " restart"), d("Restart shell"))

-- Volume keys stay in hyprland.lua (wpctl); Coil's OSD reacts to any
-- PipeWire volume change, so it shows up anyway.

-- blur the shell's floating layers
hl.layer_rule({
    name  = "coil-blur",
    match = { namespace = "^coil-(bar|notifications|osd)$" },
    blur  = true,
    ignore_alpha = 0.3,
})
hl.layer_rule({
    name  = "coil-no-anim-wallpaper",
    match = { namespace = "^coil-wallpaper$" },
    no_anim = true,
})
