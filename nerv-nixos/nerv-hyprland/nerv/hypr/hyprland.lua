-- NERV desktop: Hyprland settings. Installed read-only at /etc/nerv/hypr/hyprland.lua.
-- Your own changes go in ~/.config/nerv/user.lua, which is read last and wins.
local home  = os.getenv("HOME")
local state = (os.getenv("XDG_STATE_HOME") or home .. "/.local/state") .. "/nerv"

local function exists(path)
    local f = io.open(path)
    if f then f:close() end
    return f ~= nil
end
local function text(path)
    local f = io.open(path)
    if not f then return "" end
    local t = f:read("a")
    f:close()
    return t
end

local look = dofile(exists(state .. "/look/hypr.lua") and state .. "/look/hypr.lua" or "/etc/nerv/look/orange/hypr.lua")
local site = dofile("/etc/nerv/site.lua")          -- keyboard layout, from nerv.nix
local motion = not text(state .. "/settings.json"):find('"motion": "off"', 1, true)

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- nwg-displays writes this file when you arrange your screens.
if exists(home .. "/.config/hypr/monitors.lua") then dofile(home .. "/.config/hypr/monitors.lua") end

for k, v in pairs({
    XCURSOR_THEME = "Bibata-Modern-Amber", XCURSOR_SIZE = "24",
    QT_QPA_PLATFORM = "wayland;xcb", QT_QPA_PLATFORMTHEME = "gtk3",
    NIXOS_OZONE_WL = "1", MOZ_ENABLE_WAYLAND = "1",
}) do hl.env(k, v) end

hl.on("hyprland.start", function() hl.exec_cmd("nerv-session-start") end)

hl.config({
    general = {
        gaps_in = 0, gaps_out = 0, border_size = 2, layout = "dwindle", resize_on_border = true,
        col = { active_border = look.active, inactive_border = look.inactive },
    },
    decoration = {
        rounding = 0, dim_around = 0.72,           -- the wall steps back behind a menu
        shadow = { enabled = false },
        blur = { enabled = false },
    },
    animations = { enabled = motion },
    dwindle = { preserve_split = true },
    input = {
        kb_layout = site.layout, kb_variant = site.variant, kb_options = site.options,
        numlock_by_default = true, touchpad = { natural_scroll = true },
    },
    misc = {
        disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0,
        background_color = look.bg,
        allow_session_lock_restore = true,         -- a second lock program may take over a locked screen
        key_press_enables_dpms = true, mouse_move_enables_dpms = true,
    },
})
hl.curve("snap", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.animation({ leaf = "global",     enabled = true, speed = 4, bezier = "snap" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "snap", style = "popin 92%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "snap", style = "slide" })
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

hl.window_rule({ name = "no-maximize", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ name = "small-tools", float = true, center = true, match = {
    class = "^(org\\.pulseaudio\\.pavucontrol|nm-connection-editor|\\.?blueman-manager(-wrapped)?|nwg-displays|com\\.gabm\\.satty|org\\.gnome\\.FileRoller|nerv-float|nerv-btop)$" } })
hl.window_rule({ name = "small-tools-size", size = "1100 700", match = { class = "^nerv-(float|btop)$" } })
hl.window_rule({ name = "video-corner", float = true, pin = true, match = { title = "^Picture-in-Picture$" } })
hl.layer_rule({ name = "wall-still", match = { namespace = "^nerv-(wall|vote|alarm|rows|rule|keys|level|permit)$" }, no_anim = true })
hl.layer_rule({ name = "menus", match = { namespace = "^rofi$" }, dim_around = true, animation = "slide left" })
hl.layer_rule({ name = "messages", match = { namespace = "^swaync-.*$" }, animation = "slide right" })

-- A window that starts to float gets two thirds of the screen, in the middle. Hyprland alone would keep it full size.
local function float_toggle()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    local w, m = hl.get_active_window(), hl.get_active_monitor()
    if w and m and w.floating then
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(m.width / m.scale * 0.66), y = math.floor(m.height / m.scale * 0.66) }))
        hl.dispatch(hl.dsp.window.center())
    end
end

-- Keys. A key with a description appears on the key sheet (Super + F1).
local function key(combo, what, action, more)
    local o = more or {}
    o.description = what
    hl.bind(combo, type(action) == "string" and hl.dsp.exec_cmd(action) or action, o)
end
key("SUPER + Return",         "Terminal",              "kitty")
key("SUPER + space",          "Start a program",       "nerv-menu apps")
key("SUPER + E",              "Files",                 "thunar")
key("SUPER + B",              "Web browser",           "xdg-open https://")
key("SUPER + V",              "Clipboard history",     "nerv-menu clipboard")
key("SUPER + N",              "Messages",              "swaync-client -t -sw")
key("SUPER + L",              "Lock the screen",       "nerv-lock")
key("SUPER + Escape",         "Power menu",            "nerv-menu power")
key("SUPER + A",              "Alarm: ways to solve it", "nerv-menu act")
key("SUPER + I",              "Alarm: ignore it",      "nerv-menu ignore")
key("SUPER + Tab",            "Alarm: show the next",  "nerv-menu next")
hl.bind("SUPER + SHIFT + Tab", hl.dsp.exec_cmd("nerv-menu before"))
key("SUPER + F1",             "This key sheet",        "nerv-menu keys")
key("SUPER + F2",             "Settings: limits and times", "nerv-menu settings")
key("SUPER + SHIFT + T",      "Change the look",       "nerv-ctl look toggle")
key("SUPER + SHIFT + C",      "Change the clock",      "nerv-ctl clock toggle")
key("SUPER + SHIFT + L",      "Old-screen lines",      "nerv-ctl lines toggle")
key("SUPER + SHIFT + G",      "See-through terminals", "nerv-ctl glass toggle")
key("SUPER + SHIFT + N",      "Night light on or off", "nerv-menu night")
key("SUPER + SHIFT + S",      "Picture of an area",    "nerv-menu shot area")
key("Print",                  "Picture of the screen", "nerv-menu shot screen")
key("SUPER + SHIFT + P",      "Pick a color",          "hyprpicker -a")
key("SUPER + SHIFT + Q",      "Close the window",      hl.dsp.window.close())
key("SUPER + F",              "Full screen",           hl.dsp.window.fullscreen())
key("SUPER + SHIFT + space",  "Float or tile",         float_toggle)
key("SUPER + T",              "Turn the split",        hl.dsp.layout("togglesplit"))
key("ALT + Tab",              "Next window",           hl.dsp.window.cycle_next())
key("SUPER + minus",          "Show the side space",   hl.dsp.workspace.toggle_special("side"))
key("SUPER + SHIFT + minus",  "Send to the side space", hl.dsp.window.move({ workspace = "special:side" }))

-- Return minimizes a large alarm. The key is off, and every program gets its Return as usual, until the wall switches it
-- on for the seconds in which an alarm waits for an answer. It switches itself off again, also when the wall has stopped.
local answer = hl.bind("Return", hl.dsp.exec_cmd("nerv-menu minimize"))
answer:set_enabled(false)
local stop
function nerv_return(seconds)
    if stop then stop:set_enabled(false); stop = nil end
    answer:set_enabled(seconds > 0)
    if seconds > 0 then stop = hl.timer(function() answer:set_enabled(false) end, { timeout = math.min(seconds, 20) * 1000, type = "oneshot" }) end
end

-- Small tools have no title bar. Escape closes them; every other window gets the key as usual.
hl.bind("Escape", function()
    local w = hl.get_active_window()
    local c = w and w.class or ""
    if c == "org.pulseaudio.pavucontrol" or c == "nm-connection-editor" or c:find("blueman-manager", 1, true) then
        hl.dispatch(hl.dsp.window.close())
    end
end, { non_consuming = true })

for i, d in ipairs({ "left", "right", "up", "down" }) do
    local first = i == 1
    local n = ({ { x = -60, y = 0 }, { x = 60, y = 0 }, { x = 0, y = -60 }, { x = 0, y = 60 } })[i]
    hl.bind("SUPER + " .. d,         hl.dsp.focus({ direction = d }),       { description = first and "Arrows: choose a window" or nil })
    hl.bind("SUPER + SHIFT + " .. d, hl.dsp.window.move({ direction = d }), { description = first and "Arrows: move the window" or nil })
    hl.bind("SUPER + CTRL + " .. d,  hl.dsp.window.resize({ x = n.x, y = n.y, relative = true }), { repeating = true, description = first and "Arrows: change the size" or nil })
end
for i = 1, 10 do
    local k = tostring(i % 10)
    hl.bind("SUPER + " .. k,         hl.dsp.focus({ workspace = i }),       { description = i == 1 and "1 to 0: go to workspace" or nil })
    hl.bind("SUPER + SHIFT + " .. k, hl.dsp.window.move({ workspace = i }), { description = i == 1 and "1 to 0: send to workspace" or nil })
end
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind("SUPER + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Media keys. They also work on the lock screen.
for k, cmd in pairs({
    XF86AudioRaiseVolume = "nerv-level volume up", XF86AudioLowerVolume = "nerv-level volume down",
    XF86AudioMute = "nerv-level volume mute", XF86AudioMicMute = "nerv-level mic mute",
    XF86MonBrightnessUp = "nerv-level bright up", XF86MonBrightnessDown = "nerv-level bright down",
    XF86AudioNext = "nerv-menu music next", XF86AudioPrev = "nerv-menu music previous", XF86AudioPlay = "nerv-menu music play", XF86AudioPause = "nerv-menu music play",
}) do hl.bind(k, hl.dsp.exec_cmd(cmd), { locked = true, repeating = cmd:find(" up") ~= nil or cmd:find(" down") ~= nil }) end

-- Separate modules, such as seele.nix, put their keys in /etc/nerv-add. A broken file there is left out.
local names = io.popen("ls /etc/nerv-add/*.lua 2>/dev/null")
for file in names and names:lines() or function() end do
    local good, why = pcall(dofile, file)
    if not good then print("NERV: " .. file .. " is left out: " .. tostring(why)) end
end
if names then names:close() end

if exists(home .. "/.config/nerv/user.lua") then dofile(home .. "/.config/nerv/user.lua") end
