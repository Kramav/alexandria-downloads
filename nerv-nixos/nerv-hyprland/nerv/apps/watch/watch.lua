-- The picture of Watch on top of the film: opening, bar, end and faults. Every number comes from mpv.
-- Units: 1080 high, and as wide as the window is.
local utils = require("mp.utils")
local HOME = os.getenv("HOME") or ""
local STATE = (os.getenv("XDG_STATE_HOME") or HOME .. "/.local/state") .. "/nerv/"
local ETC = os.getenv("NERV_ETC") or "/etc/nerv"

local function read(path)
    local f = io.open(path)
    if not f then return "" end
    local t = f:read("*a")
    f:close()
    return t
end

-- ---- colors and settings of the desktop ----
local C = { bg = "#000000", line = "#ff7a00", num = "#ffb000", ok = "#3cff6b", warn = "#ffd400", bad = "#ff2a1f", ink = "#e6e1d6" }
local motion, chinese = true, false
local WORD = { image = { "映像", "影像" }, stop = { "停止", "停止" }, over = { "終了", "剧终" }, fail = { "不能", "不能" }, wait = { "待機", "待机" } }
local function word(k) return WORD[k][chinese and 2 or 1] end
local function dress()
    for _, path in ipairs({ ETC .. "/look/orange/watch.json", STATE .. "look/watch.json" }) do
        for k, v in pairs(utils.parse_json(read(path)) or {}) do
            if C[k] and type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then C[k] = v end
        end
    end
    local start, mine = utils.parse_json(read(ETC .. "/defaults.json")) or {}, utils.parse_json(read(STATE .. "settings.json")) or {}
    motion = (mine.motion or start.motion) ~= "off"
    chinese = (mine.script or start.script) == "chinese"
end
dress()

local bar = 0             -- 0 hidden, 1 on the screen
local opened              -- when the opening began
local fault               -- { why, name, help }
local busy = false        -- something moves

-- ---- drawing ----
local W, H = 1920, 1080
local scene = {}
local function bgr(c) return c:sub(6, 7) .. c:sub(4, 5) .. c:sub(2, 3) end
local function alpha(o) return string.format("%02X", math.floor(255 * (1 - math.max(0, math.min(1, o))) + 0.5)) end
local function box(x, y, w, h, c, o)
    if w <= 0 or h <= 0 then return end
    scene[#scene + 1] = string.format("{\\an7\\pos(0,0)\\bord0\\shad0\\1c&H%s&\\1a&H%s&\\p4}m %d %d l %d %d %d %d %d %d", bgr(c), alpha(o or 1),
        x * 8, y * 8, (x + w) * 8, y * 8, (x + w) * 8, (y + h) * 8, x * 8, (y + h) * 8)
end
-- libass measures a font by its full line height. These factors turn that into the size of the letters.
local SERIF, NARROW, MONO = { "Noto Serif CJK JP", 1.437, 900 }, { "Barlow Condensed", 1.2, 600 }, { "IBM Plex Mono", 1.3, 400 }
-- (x, y) is the point on the line of the letters. at: 1 left, 2 middle, 3 right.
local function text(x, y, s, size, c, font, at, o, more)
    font = font or NARROW
    local name = font[1]
    if font == SERIF and chinese then name = "Noto Serif CJK SC" end
    local drop = font == SERIF and 0.286 or font == MONO and 0.275 or 0.2      -- part below that line
    scene[#scene + 1] = string.format("{\\an%d\\pos(%.1f,%.1f)\\bord0\\shad0\\q2\\fn%s\\b%d\\fs%.1f\\1c&H%s&\\1a&H%s&%s}%s", at or 1, x, y + size * drop, name, font[3], size * font[2], bgr(c), alpha(o or 1), more or "", mp.command_native({ "escape-ass", s }))
end
local function wide(s, size) return #s:gsub("[\128-\191]", "") * size * 0.43 end      -- about, for the narrow letters
local function short(s, size, room)
    local out = s
    while wide(out, size) > room and #out > 3 do out = out:gsub("[%z\1-\127\194-\244][\128-\191]*…?$", "") .. "…" end
    return out
end
local overlay = mp.create_osd_overlay("ass-events")
overlay.z = 20
local function put()
    overlay.res_x, overlay.res_y, overlay.data = W, H, table.concat(scene, "\n")
    overlay:update()
    -- For the tests: what is on the screen now.
    mp.set_property_native("user-data/nerv", { bar = bar, opening = opened ~= nil, fault = fault and fault.why or "", moves = busy })
end
local function hms(s)
    s = math.max(0, math.floor(s or 0))
    if s >= 3600 then return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60) end
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
local function ease(x) x = math.max(0, math.min(1, x)); return 1 - (1 - x) ^ 3 end

-- ---- what goes on ----
local last = -99          -- the last key or movement of the mouse
local ours_paused         -- the opening holds the film; you did not
local volume_at = -99
local zones = {}          -- what a click does: { x1, y1, x2, y2, do }
local over                -- the place on the scale under the mouse, 0 to 1

local function get(p, d) return mp.get_property_native(p, d) end
local function title()
    local t = get("media-title") or ""
    if t == get("filename") then t = get("filename/no-ext") or t end
    return t
end
local function lang(kind)
    for _, t in ipairs(get("track-list", {})) do
        if t.type == kind and t.selected then return (t.lang or t.title or tostring(t.id)):upper(), true end
    end
    return "OFF", false
end
local function has(kind)
    local n = 0
    for _, t in ipairs(get("track-list", {})) do if t.type == kind and not t.albumart then n = n + 1 end end
    return n
end

-- Shutters that open: the word first, then the picture.
local function draw_opening(t)
    local open = ease((t - 1.5) / 0.8)
    box(0, 0, W, H / 2 * (1 - open), C.bg); box(0, H - H / 2 * (1 - open), W, H / 2 * (1 - open), C.bg)
    if t < 1.55 then
        local w = W * ease(t / 0.6)
        box((W - w) / 2, H / 2, w, 1.6, C.line)
        text(W / 2, H / 2 - 50, word("image"), 190, C.line, SERIF, 2, ease(t / 0.4))
        local s = short(title():upper(), 54, W - 160)
        local n = math.floor(#s * math.min(1, math.max(0, (t - 0.35) / 0.6)))
        while n < #s and s:byte(n + 1) >= 128 and s:byte(n + 1) < 192 do n = n + 1 end
        text(W / 2, H / 2 + 84, s:sub(1, n), 54, C.num, NARROW, 2)
    else
        box(0, H / 2 * (1 - open) - 1.6, W, 1.6, C.line); box(0, H - H / 2 * (1 - open), W, 1.6, C.line)
    end
end

local function key(x, y, k, what, act)
    local a, b = wide(k, 22) + 18, wide(what, 27)
    box(x, y - 25, a, 32, C.line)
    text(x + a / 2, y - 1, k, 22, C.bg, NARROW, 2)
    text(x + a + 12, y, what, 27, C.ink, NARROW)
    zones[#zones + 1] = { x - 6, y - 40, x + a + 12 + b, y + 20, act }
    return x + a + b + 46
end

local function draw_bar(v)
    local drop = (1 - v) * 230
    for i = 0, 23 do box(0, H - 290 + i * 9, W, 290 - i * 9, "#050302", v * 0.13) end        -- each one reaches the bottom, so no seams
    local pos, len = get("time-pos", 0), get("duration", 0)
    local paused = get("pause") and not ours_paused
    local ended = get("eof-reached")
    local x0, x1, y = 60, W - 60, H - 144 + drop
    local part = len > 0 and math.max(0, math.min(1, pos / len)) or 0
    -- the scale: a real chapter is a long mark
    for i = 0, 188 do
        local gone = i / 188 < part
        box(x0 + (x1 - x0) * i / 188 - (gone and 1.2 or 0.6), y - (i % 10 == 0 and 20 or 9), gone and 2.4 or 1.2, i % 10 == 0 and 20 or 9, gone and C.num or C.line, v * (gone and 1 or 0.5))
    end
    box(x0, y, x1 - x0, 1.4, C.line, v * 0.6)
    local chapters, now = get("chapter-list", {}), get("chapter", -1)
    for _, c in ipairs(chapters) do if len > 0 and c.time > 0 then box(x0 + (x1 - x0) * c.time / len - 1, y - 34, 2, 34, C.ink, v * 0.9) end end
    box(x0 + (x1 - x0) * part - 1.5, y - 38, 3, 50, C.ink, v)
    if over and len > 0 then
        local s, x = hms(over * len), x0 + (x1 - x0) * over
        for i = #chapters, 1, -1 do if chapters[i].time <= over * len then s = s .. "   " .. (chapters[i].title or ""):upper(); break end end
        local half = wide(s, 30) / 2
        box(x - 0.8, y - 44, 1.6, 44, C.num, v)
        text(math.max(x0 + half, math.min(x1 - half, x)), y - 54, s, 30, C.num, NARROW, 2, v, "\\bord2\\3c&H000000&")
    end
    zones[#zones + 1] = { x0 - 10, y - 50, x1 + 10, y + 20, "seek" }
    -- time, title, keys
    local by = H - 60 + drop
    text(x0, by, hms(pos), 56, C.num, SERIF, 1, v)
    local after = x0 + #hms(pos) * 32 + 20
    text(after, by, ended and "" or "-" .. hms(len - pos), 28, C.line, NARROW, 1, v)
    if v < 0.98 then return end
    local x = W - 60
    local keys = { { "SPACE", paused and "Play" or "Stop", "stop" }, { "← →", "10 s", "ahead" } }
    if has("sub") > 0 then keys[#keys + 1] = { "C", "Subtitles " .. lang("sub"), "sub" } end
    if has("audio") > 1 then keys[#keys + 1] = { "A", "Sound " .. lang("audio"), "audio" } end
    keys[#keys + 1] = { "F", get("fullscreen") and "Window" or "Full screen", "full" }
    keys[#keys + 1] = { "ESC", "Close", "close" }
    for _, k in ipairs(keys) do x = x - (wide(k[1], 22) + wide(k[2], 27) + 76) end
    local name = now >= 0 and chapters[now + 1] and chapters[now + 1].title or ""
    if name ~= "" and name:match("^%d+$") == nil and not name:lower():match("^chapter %d+$") then name = (now + 1) .. "  " .. name elseif now >= 0 then name = "CHAPTER " .. (now + 1) end
    local tx = after + wide("-" .. hms(len), 28) + 50
    if x - tx > 160 then text(tx, by, short((name ~= "" and name or title()):upper(), 32, x - tx - 40), 32, C.ink, NARROW) end
    for _, k in ipairs(keys) do x = key(x, by - 4, k[1], k[2], k[3]) end
end

local function draw_top(v)
    box(0, 0, W, 54 * v, "#050302", 0.9)
    if v < 0.5 then return end
    local p, facts = get("video-params", {}) or {}, {}
    if p.w then facts[1] = p.w .. " × " .. p.h end
    facts[#facts + 1] = (get("current-tracks/video/codec") or ""):upper()
    local fps = get("container-fps")
    if fps then facts[#facts + 1] = string.format("%.4g PICTURES A SECOND", fps) end
    if (get("speed") or 1) ~= 1 then facts[#facts + 1] = string.format("SPEED %.3g", get("speed")) end
    local right = table.concat(facts, "   ")
    text(60, 36 * v, short(title():upper(), 26, W - 240 - #right * 11), 26, C.ink, NARROW)
    text(W - 60, 36 * v, right, 18, C.line, MONO, 3)
end

local function draw_volume()
    local v, m, x = get("volume", 0), get("mute"), W - 420
    box(x, H * 0.46, 420, 150, C.bg, 0.92); box(x, H * 0.46, 420, 1.4, C.line); box(x, H * 0.46 + 149, 420, 1.4, C.line)
    text(x + 30, H * 0.46 + 48, "WATCH", 22, C.line, MONO)
    text(W - 24, H * 0.46 + 80, m and "OFF" or string.format("%d", v), 78, C.num, NARROW, 3)
    box(x + 30, H * 0.46 + 108, 390, 14, C.line, 0.2)
    local w = 390 * math.min(1, v / 100)
    box(W - w, H * 0.46 + 108, w, 14, v > 100 and C.warn or C.line, m and 0.4 or 1)
end

-- A fault, in the form of the other fault pages: the real name of the fault, then the file.
local function draw_fault()
    box(0, 0, W, H, C.bg)
    text(150, 180, "CODE: " .. fault.why:upper(), math.min(74, (W - 300) / math.max(8, #fault.why + 6) / 0.43), C.bad)
    text(150, 236, "FILE      : " .. short(fault.name, 24, W * 0.62), 24, C.bad, MONO)
    text(150, 272, "EXTENSION : " .. (fault.name:match("%.([%w]+)$") or "NONE"):upper(), 24, C.bad, MONO)
    text(W / 2, H / 2 + 130, word("fail"), 250, C.bad, SERIF, 2)
    text(W / 2, H / 2 + 230, fault.help, 36, C.ink, NARROW, 2)
    zones = {}
    key(150, H - 60, "ESC", "Close", "close")
end

local function draw_empty()
    box(0, 0, W, H, C.bg)
    text(W / 2, H / 2 - 20, word("wait"), 210, C.line, SERIF, 2)
    text(W / 2, H / 2 + 80, "NO FILM.  DROP A FILE HERE, OR OPEN ONE FROM THE FILES WINDOW.", 36, C.ink, NARROW, 2)
    zones = {}
    key(60, H - 60, "ESC", "Close", "close")
end

local function tick()
    local size = get("osd-dimensions", {})
    if not size.w or size.w < 1 then return end
    W = math.max(1500, 1080 * size.w / size.h); H = W * size.h / size.w
    scene, zones = {}, {}
    local now = mp.get_time()
    local paused, ended = get("pause") and not ours_paused, get("eof-reached")
    busy = false
    if fault then draw_fault(); put(); return end
    if get("idle-active") then draw_empty(); put(); return end
    if opened then
        local t = now - opened
        if t >= 1.5 and ours_paused then ours_paused = nil; mp.set_property_native("pause", false) end
        if t < 2.35 then draw_opening(t); busy = true; put(); return end
        opened = nil
    end
    local want = (now - last < 3 or paused or ended or over) and 1 or 0
    if not motion then bar = want elseif bar ~= want then bar = want > bar and math.min(1, bar + 0.09) or math.max(0, bar - 0.06); busy = true end
    -- Subtitles make room for the bar.
    local up = math.floor(100 - 26 * ease(bar))
    if get("sub-pos") ~= up and (bar > 0 or get("sub-pos") ~= 100) then mp.set_property_native("sub-pos", up) end
    if bar > 0 then draw_bar(ease(bar)); draw_top(ease(bar)) end
    if ended and not fault then
        local len, pos = get("duration", 0), get("time-pos", 0)
        text(W / 2, H / 2 + 30, word("over"), 190, C.line, SERIF, 2, 1, "\\bord3\\3c&H000000&")
        -- A file that was cut off says so. A second or two at the end are normal.
        if len > 30 and len - pos > math.max(5, len * 0.03) then text(W / 2, H / 2 + 110, "THE FILE STOPS HERE.  " .. hms(len - pos) .. " OF " .. hms(len) .. " ARE MISSING.", 40, C.warn, NARROW, 2, 1, "\\bord2\\3c&H000000&") end
    elseif paused then
        text(W / 2, H / 2 + 30, word("stop"), 120, C.num, SERIF, 2, 0.95, "\\bord3\\3c&H000000&")
    end
    if now - volume_at < 1.5 then draw_volume(); busy = true end
    put()
end

-- One clock: 25 pictures a second while something moves, four while the bar stands, none while you only see the film.
local clock
local function pace()
    tick()
    local want = busy and 0.04 or (bar > 0 or mp.get_time() - last < 3.5) and not get("pause") and 0.25 or nil
    if clock then clock:kill(); clock = nil end
    if want then clock = mp.add_timeout(want, pace) end
end
local function wake() last = mp.get_time(); dress(); pace() end
mp.observe_property("osd-dimensions", "native", pace)
mp.observe_property("pause", "bool", pace)
mp.observe_property("eof-reached", "bool", pace)
mp.observe_property("idle-active", "bool", pace)
mp.observe_property("focused", "bool", function(_, on) if on then dress(); pace() end end)
local first = true
for _, p in ipairs({ "volume", "mute" }) do mp.observe_property(p, "native", function() if not first then volume_at = mp.get_time(); pace() end end) end
mp.add_timeout(0.5, function() first = false end)

-- ---- keys and mouse ----
local did = {}
function did.stop()
    if get("eof-reached") then mp.commandv("no-osd", "seek", 0, "absolute"); mp.set_property_native("pause", false) else mp.command("no-osd cycle pause") end
end
function did.ahead() mp.commandv("no-osd", "seek", 10) end
function did.back() mp.commandv("no-osd", "seek", -10) end
function did.sub() mp.command("no-osd cycle sub") end
function did.audio() mp.command("no-osd cycle audio") end
function did.full() mp.command("no-osd cycle fullscreen") end
function did.close() mp.command("quit") end
local function skip() if opened then opened = nil; if ours_paused then ours_paused = nil; mp.set_property_native("pause", false) end; return true end end
local function bind(keys, name, more)
    for k in keys:gmatch("%S+") do
        mp.add_forced_key_binding(k, "nerv-" .. name .. k, function() if not skip() then did[name]() end; wake() end, more)
    end
end
bind("SPACE p", "stop"); bind("ENTER", "stop"); bind("RIGHT", "ahead", { repeatable = true }); bind("LEFT", "back", { repeatable = true })
bind("c", "sub"); bind("a", "audio"); bind("f", "full")
mp.add_forced_key_binding("ESC", "nerv-esc", function() if get("fullscreen") and not fault then mp.set_property_native("fullscreen", false); wake() else mp.command("quit") end end)
for k, n in pairs({ UP = 5, DOWN = -5, WHEEL_UP = 5, WHEEL_DOWN = -5 }) do
    mp.add_forced_key_binding(k, "nerv-volume" .. k, function() mp.commandv("no-osd", "add", "volume", n) end, { repeatable = true })
end
local function at()
    local m, s = get("mouse-pos", {}), get("osd-dimensions", {})
    if not m.x or not s.w or s.w < 1 then return 0, 0, false end
    return m.x * W / s.w, m.y * H / s.h, m.hover
end
local function under(x, y) for _, z in ipairs(zones) do if x >= z[1] and x <= z[3] and y >= z[2] and y <= z[4] then return z[5] end end end
local function place(x) return math.max(0, math.min(1, (x - 60) / (W - 120))) end
local mx, my
mp.observe_property("mouse-pos", "native", function()
    local x, y, hover = at()
    if mx and (math.abs(x - mx) > 2 or math.abs(y - my) > 2) then
        over = hover and bar > 0.9 and under(x, y) == "seek" and place(x) or nil
        last = mp.get_time(); pace()
    end
    mx, my = x, y
end)
mp.add_forced_key_binding("MBTN_LEFT", "nerv-click", function()
    local x, y = at()
    if skip() then wake(); return end
    local what = under(x, y)
    if what == "seek" then mp.commandv("no-osd", "seek", place(x) * 100, "absolute-percent+exact")
    elseif what then did[what]()
    elseif not fault and not get("idle-active") and y < H - 250 then did.stop() end
    wake()
end)
mp.add_forced_key_binding("MBTN_LEFT_DBL", "nerv-double", function() local _, y = at(); if y < H - 250 then did.full(); wake() end end)

-- ---- files ----
local path = ""
mp.register_event("start-file", function() fault = nil; over = nil; path = get("path") or "" end)
mp.register_event("file-loaded", function()
    if has("video") == 0 and has("audio") == 0 then return end
    if motion and not get("pause") then opened = mp.get_time(); ours_paused = true; mp.set_property_native("pause", true) end
    wake()
end)
mp.register_event("end-file", function(e)
    if e.reason ~= "error" then return end
    local why = e.file_error or "unknown fault"
    local name = path:match("([^/]+)$") or path
    local help = why:find("recognized") and "THIS IS NOT A FILM, OR ITS BEGINNING IS DAMAGED."
        or why:find("no audio or video") and "THERE IS NO PICTURE AND NO SOUND IN THIS FILE THAT CAN PLAY."
        or why:find("loading") and "THE FILE IS NOT THERE, OR YOU MAY NOT READ IT." or "THE FILE CANNOT PLAY."
    fault = { why = why, name = name, help = help }
    wake()
end)
mp.add_timeout(0.05, pace)
