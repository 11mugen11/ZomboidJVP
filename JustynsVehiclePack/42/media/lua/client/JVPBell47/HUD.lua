-- The VX-9's cockpit display (0.2.4).
--
-- Jay: "make the heli hud look way better, like working buttons for lights, radio", then, on the
-- first try (0.2.3: a green helmet display with tapes down both sides, the map in a box of its
-- own): "i don't like the green bars on sides, takes much out of the game view; i like bottom
-- hud ... want this type of design for my minimized hud version and also be able to pull up a
-- bigger version with old school digital screen and buttons, a simple heli cluster built for my
-- heli" - "mini bottom hud should have a little screen and show fuel too" - "map built into hud
-- not separate" - "mini hud version should have map too".
--
-- So it is ONE panel at the bottom of the screen, in two sizes, the PANEL button switching them.
-- Nothing is drawn over the world.
--
--   MINI - a compact unit: a little digital screen (SPD, ALT, HDG, FUEL - segment digits over the
--     faint unlit "8"s of an old LCD; FUEL turns amber, then red and blinking, as it runs low),
--     the lit push-buttons under it, and the moving map built in on its right:
--       LIGHT  the search light (the same switch as F)
--       RADIO  the aircraft's radio: with it off a press opens its window, with it on a press
--              switches it off - what the car dashboard's radio button does
--       MAP    the map on / off (as K) - off, its screen is gone and the panel closes up
--       PANEL  pull up the cluster
--     Warnings (BUILDING AHEAD, ENGINE OUT, TYPING ...) show in a small screen just above it.
--   CLUSTER - the heli's own instrument cluster: a metal panel of digital screens - rotor and fuel
--     bars, airspeed, altitude with the climb rate, heading with its tape - a message screen (flight state, warnings), a row of hard buttons, and a big map
--     screen on its right.
--   0.21.1 (Jay: "the map looks bad when someone turns it off, it's just a 'no map' box"): with the
--     map off - or if the game's map data cannot be built - there is no map screen at all; both
--     sizes close up around their screens and buttons, and open up again when it comes back.
--
-- FONT-AWARE: everything is sized from UIFont.Small's real line height (u = height / 19); the
-- digits are drawn segment by segment, so they scale with it. Too big for the screen, the digits,
-- map and spacing shrink first; text never does.
-- Speed and height are INDICATED (display only, as on the Java VX-9): the airspeed reads the
-- real speed x 3.6 and the altimeter real feet x 3 - 45 mph reads ~162, 13.6 m reads ~134 ft.
--
-- Also here, because it is part of sitting in the pilot seat: the camera pulls out two zoom
-- steps while you fly it and gives exactly those back when you leave (Java VX-9), and the car
-- dashboard is kept out of the way.

require "ISUI/ISPanel"
require "ISUI/ISUIElement"
require "JVPBell47/Config"
require "JVPBell47/Runtime"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime
local num, clamp = JVPBell47.num, JVPBell47.clamp
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

local Panel = ISPanel:derive("JVPBell47Cockpit")
local Notice = ISUIElement:derive("JVPBell47Notice")
local HUD = { panel = nil, notice = nil, Panel = Panel, Notice = Notice, zoomHeld = 0, expanded = false }
JVPBell47.HUD = HUD

-- ---------------------------------------------------------------- colours
local C_GOOD = { 0.35, 0.95, 0.45 }
local C_WARN = { 1.00, 0.75, 0.25 }
local C_BAD  = { 1.00, 0.40, 0.35 }
local LCD_ON = { 0.48, 1.00, 0.50 }          -- lit segments, LCD text
local LCD_DIM = { 0.30, 0.62, 0.36 }         -- LCD labels
local C_LBL  = { 0.80, 0.84, 0.82 }          -- engraved labels on the metal, button text
local C_OFFL = { 0.48, 0.53, 0.51 }
HUD.colours = { good = C_GOOD, warn = C_WARN, bad = C_BAD, lcd = LCD_ON }

local function band(value, warnBelow, badBelow)
    if value < badBelow then return C_BAD end
    if value < warnBelow then return C_WARN end
    return C_GOOD
end
local function lcdBand(value, warnBelow, badBelow)
    local c = band(value, warnBelow, badBelow)
    return c == C_GOOD and LCD_ON or c
end

-- ---------------------------------------------------------------- what it shows
function HUD.fuel(v)
    local tank = v:getPartById("GasTank")
    if tank then
        local cap = num(tank:getContainerCapacity())
        if cap > 0 then return clamp(num(tank:getContainerContentAmount()) / cap * 100, 0, 100) end
    end
    return clamp(num(v:getRemainingFuelPercentage()), 0, 100)
end

-- One word for the flight state (the Java VX-9's words), from the flight model's state.
function HUD.flightState(s, v)
    local m, o = s.model, s.obs
    if m.armed then
        if m.engineOut then return "ENGINE OUT" end
        if m.phase == "TAKEOFF" then return "LIFTING" end
        if m.phase == "LANDING" then return "LANDING" end
        if o.vy < -0.3 then return "DESCENDING" end
        if o.vx * o.vx + o.vz * o.vz > 9 then return "AIRBORNE" end
        return "HOVER"
    end
    if not o.engine then
        if HUD.fuel(v) <= 0.5 then return "NO FUEL" end
        return "ENGINE OFF"
    end
    if m.rpm < C.RPM_READY then return "STARTING" end
    return "READY"
end

-- What to do next; nil in normal flight. Second value: a warning.
function HUD.hint(s, v)
    local m, o = s.model, s.obs
    if s.typing then return "CONTROLS PAUSED - TYPING", true end
    if m.armed then
        if m.engineOut then return "ENGINE OUT - AUTOROTATING DOWN", true end
        if m.terrainSlow then return "BUILDING AHEAD - SLOWING", true end
        if m.terrain then return "BUILDING AHEAD - CLIMBING", true end
        if m.perched then return "TILTED ON AN OBSTACLE - CLIMB OFF", true end
        return nil, false
    end
    if o.upY < C.TIP_LIMIT then return "TIPPED OVER - RADIAL MENU: FIX FAULTY POSITION", true end
    if not o.engine then
        if m.rpm > 0.02 then return "ROTOR STOPPING", false end
        return "PRESS W OR N TO START", false
    end
    if m.rpm < C.RPM_READY then
        return string.format("ROTOR SPOOLING UP %d%%", floor(m.rpm * 100)), false
    end
    return "READY - HOLD UP ARROW TO LIFT OFF", false
end

-- The numbers, display-scaled. Speed is smoothed (the measured velocity jitters a little) and
-- dead-banded so a hover reads 0. `holder` keeps the smoothing between frames.
function HUD.readouts(holder, s, v, dt)
    local m, o = s.model, s.obs
    local raw = 0
    if m.armed then raw = math.sqrt(o.vx * o.vx + o.vz * o.vz) end
    if raw < 0.15 then raw = 0 end
    local k = clamp(dt * 8, 0, 1)
    holder.spdShown = (holder.spdShown or raw) + (raw - (holder.spdShown or raw)) * k
    local agl = m.armed and math.max(0, m.agl) or 0
    -- compass heading: 0 = map north (world -y), 90 = east (+x), as the map shows it
    local hdg = math.deg(JVPBell47.Quat.atan2(o.fwdX, -o.fwdZ))
    hdg = hdg - floor(hdg / 360) * 360
    local d = holder.readout or {}          -- one table per holder, refilled every frame
    holder.readout = d
    d.mph = holder.spdShown * 2.23694 * C.HUD_AIRSPEED_MULT
    d.feet = agl * 3.28084 * C.HUD_ALT_MULT
    d.fpm = m.armed and o.vy * 3.28084 * 60 or 0
    d.hdg = hdg
    d.rpm = m.rpm * 100
    d.fuel = HUD.fuel(v)
    d.powered = o.engine and o.health > 0
    d.dead = o.health <= 0
    d.state = HUD.flightState(s, v)
    d.lit = v:getHeadlightsOn()
    return d
end

-- The radio set, if the aircraft has one fitted.
function HUD.radioPart(v)
    local part = v and v:getPartById("Radio")
    if part and part:getInventoryItem() and part:getDeviceData() then return part end
    return nil
end

-- The buttons, in both sizes.
local BUTTONS = {
    { id = "LIGHT", label = "LIGHT" },
    { id = "RADIO", label = "RADIO" },
    { id = "MAP",   label = "MAP" },
    { id = "PANEL", label = "PANEL" },
}
HUD.BUTTONS = BUTTONS

-- ---------------------------------------------------------------- layout
-- Built afresh by computeLayout (screen and font can change at any time). L.rects / L.map / L.W /
-- L.H are the size showing now; L.mini and L.cluster are both sizes.
local L = { u = 1 }
HUD.L = L

local function textW(s) return num(getTextManager():MeasureStringX(UIFont.Small, s), #s * 7 * L.u) end

-- Segment digits: width of n digits of height h (with their gaps).
local function digitW(h) return floor(h * 0.56 + 0.5) end
local function digitsW(n, h) return n * digitW(h) + (n - 1) * max(1, floor(h * 0.18 + 0.5)) end

local function buttonW(b, s)
    return max(s(58), textW(b.label) + s(20))
end

-- MINI. k shrinks everything that is not text.
local MINI_FIELDS = { { id = "SPD", n = 3 }, { id = "ALT", n = 3 }, { id = "HDG", n = 3 }, { id = "FUEL", n = 3, unit = "%" } }
local function miniLayout(k, withMap)
    local u = L.u * k
    local fh = L.fh
    local function s(n) return max(2, floor(n * u + 0.5)) end
    local M = { k = k }
    M.pad, M.gap, M.inner = s(7), s(6), s(6)
    M.dh = max(10, floor(18 * u + 0.5))                      -- digit height
    -- the screen's fields at their natural widths
    local fields, lcdNatural = {}, M.inner * 2
    for _, f in ipairs(MINI_FIELDS) do
        local unitW = f.unit and textW(f.unit) + 2 or 0
        local w = max(textW(f.id), digitsW(f.n, M.dh) + unitW) + s(12)
        fields[#fields + 1] = { id = f.id, n = f.n, unit = f.unit, w = w }
        lcdNatural = lcdNatural + w
    end
    -- the button row at its natural width
    local btnNatural = M.gap * (#BUTTONS - 1)
    for _, b in ipairs(BUTTONS) do btnNatural = btnNatural + buttonW(b, s) end
    -- both stretched to the wider of the two
    local colW = max(lcdNatural, btnNatural)
    M.sh = fh + M.dh + s(12)
    M.screen = { x = M.pad, y = M.pad, w = colW, h = M.sh }
    local extra = floor((colW - lcdNatural) / #fields)
    local x = M.pad + M.inner
    for _, f in ipairs(fields) do
        f.w = f.w + extra
        f.x = x
        x = x + f.w
    end
    M.fields = fields
    M.bh = fh + s(14)
    local by = M.pad + M.sh + M.gap
    local bextra = floor((colW - btnNatural) / #BUTTONS)
    M.rects = {}
    x = M.pad
    for _, b in ipairs(BUTTONS) do
        local w = buttonW(b, s) + bextra
        M.rects[b.id] = { x = x, y = by, w = w, h = M.bh }
        x = x + w + M.gap
    end
    -- the map screen on the right, as tall as the screen and buttons together
    local mh = M.sh + M.gap + M.bh
    if withMap then
        M.map = { x = M.pad + colW + M.gap + s(2), y = M.pad, w = floor(mh * 1.5 + 0.5), h = mh }
        M.W = M.map.x + M.map.w + M.pad
    else
        M.map = nil
        M.W = M.pad + colW + M.pad
    end
    M.H = M.pad + mh + M.pad
    return M
end

-- CLUSTER.
local function clusterLayout(k, withMap)
    local u = L.u * k
    local fh = L.fh
    local function s(n) return max(2, floor(n * u + 0.5)) end
    local K = { k = k }
    K.pad, K.gap, K.inner = s(10), s(8), s(8)
    K.title = fh + s(4)
    K.dhBig = max(14, floor(36 * u + 0.5))
    K.dhSmall = max(9, floor(13 * u + 0.5))
    local inner = K.inner
    local bigW = digitsW(3, K.dhBig) + inner * 2
    local unitPad = max(textW("MPH"), textW("FT")) + s(6)
    local screens = {
        { id = "ROTOR", label = "ROTOR  FUEL", w = max(textW("ROTOR  FUEL") + s(4), digitsW(3, K.dhSmall) * 2 + s(14) + inner * 2) },
        { id = "SPD",   label = "AIRSPEED", w = max(textW("AIRSPEED") + s(4), bigW + unitPad, textW("DESCENDING") + inner * 2) },
        { id = "ALT",   label = "ALTITUDE", w = max(textW("ALTITUDE") + s(4), bigW + unitPad, textW("VS +8888") + inner * 2) },
        { id = "HDG",   label = "HEADING",  w = max(textW("HEADING") + s(4), bigW + textW("NW") + s(6)) },
    }
    K.screenY = K.pad + K.title + fh + s(2)                      -- under the labels
    K.screenH = K.dhBig + fh + s(18)
    local x = K.pad
    K.screens = {}
    for _, sc in ipairs(screens) do
        K.screens[sc.id] = { x = x, y = K.screenY, w = sc.w, h = K.screenH, label = sc.label }
        K.screens[#K.screens + 1] = sc.id
        x = x + sc.w + K.gap
    end
    local innerW = x - K.gap - K.pad
    -- the buttons stretched under the screens (wider than the screens at a big font: screens
    -- spread out to match)
    local natural = K.gap * (#BUTTONS - 1)
    for _, b in ipairs(BUTTONS) do natural = natural + buttonW(b, s) end
    if natural > innerW then
        local grow = floor((natural - innerW) / #screens) + 1
        x = K.pad
        for _, id in ipairs(K.screens) do
            local r = K.screens[id]
            r.x, r.w = x, r.w + grow
            x = x + r.w + K.gap
        end
        innerW = x - K.gap - K.pad
    end
    -- the message screen across the width, then the buttons
    K.msg = { x = K.pad, y = K.screenY + K.screenH + K.gap, w = innerW, h = fh + s(8) }
    local by = K.msg.y + K.msg.h + K.gap
    local bh = fh + s(14)
    local extra = floor((innerW - natural) / #BUTTONS)
    K.rects = {}
    x = K.pad
    for _, b in ipairs(BUTTONS) do
        local w = buttonW(b, s) + extra
        K.rects[b.id] = { x = x, y = by, w = w, h = bh }
        x = x + w + K.gap
    end
    -- the map screen: square, on the right, from the label row down to the bottom of the buttons
    local top = K.pad + K.title
    local side = by + bh - top
    if withMap then
        K.map = { x = K.pad + innerW + K.gap + s(4), y = top, w = side, h = side }
        K.W = K.map.x + K.map.w + K.pad
    else
        K.map = nil
        K.W = K.pad + innerW + K.pad
    end
    K.H = by + bh + K.pad
    return K
end

-- Is there a map screen? Only while the map is wanted (MAP / K) and the game's map data could be built.
function HUD.mapOn()
    local Nav = JVPBell47.Nav
    return Nav ~= nil and Nav.isWanted() and not Nav.failed
end

function HUD.computeLayout()
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local tm = getTextManager()
    local fh = num(tm:getFontHeight(UIFont.Small), 19)
    if fh <= 0 then fh = 19 end
    L.fh = fh
    L.u = math.max(1.0, math.min(2.6, fh / 19))
    L.sw, L.sh = sw, sh
    local availW = floor(sw * 0.96)
    -- each size shrinks (digits, map, spacing - never text) until it fits
    local k = 1
    local withMap = HUD.mapOn()
    L.mapOn = withMap
    local M = miniLayout(k, withMap)
    while (M.W > availW or M.H > sh * 0.3) and k > 0.5 do
        k = k - 0.05
        M = miniLayout(k, withMap)
    end
    L.mini = M
    k = 1
    local K = clusterLayout(k, withMap)
    while (K.W > availW or K.H > sh * 0.55) and k > 0.4 do
        k = k - 0.05
        K = clusterLayout(k, withMap)
    end
    L.cluster = K
    local Lay = HUD.expanded and K or M
    L.rects, L.map, L.W, L.H = Lay.rects, Lay.map, Lay.W, Lay.H
end

-- ---------------------------------------------------------------- drawing kit
-- Segment display. "8" in every place, faint (the unlit segments of an old LCD), then the lit ones.
local SEG = { ["0"] = "abcdef", ["1"] = "bc", ["2"] = "abged", ["3"] = "abgcd", ["4"] = "fgbc",
              ["5"] = "afgcd", ["6"] = "afgedc", ["7"] = "abc", ["8"] = "abcdefg", ["9"] = "abcdfg",
              ["-"] = "g", [" "] = "" }
HUD.SEG = SEG
local SEG_ORDER = { "a", "b", "c", "d", "e", "f", "g" }
local function segRects(x, y, w, h, t)
    local hh = floor(h / 2)
    local ht = floor(t / 2)
    return {
        a = { x + t, y, w - 2 * t, t },
        b = { x + w - t, y + t, t, hh - t },
        c = { x + w - t, y + hh + ht, t, h - hh - t - ht },
        d = { x + t, y + h - t, w - 2 * t, t },
        e = { x, y + hh + ht, t, h - hh - t - ht },
        f = { x, y + t, t, hh - t },
        g = { x + t, y + hh - ht, w - 2 * t, t },
    }
end

-- `str` right-aligned in `n` places ending at xr; returns its left edge.
function Panel:segments(str, n, xr, y, h, c)
    local w = digitW(h)
    local gap = max(1, floor(h * 0.18 + 0.5))
    local t = max(1, floor(h * 0.13 + 0.5))
    local left = xr - digitsW(n, h)
    local x = left
    local pad = n - #str
    for i = 1, n do
        local ch = i > pad and str:sub(i - pad, i - pad) or " "
        local rects = segRects(x, y, w, h, t)
        for _, id in ipairs(SEG_ORDER) do
            local r = rects[id]
            self:drawRect(r[1], r[2], r[3], r[4], 0.07, LCD_ON[1], LCD_ON[2], LCD_ON[3])
        end
        local litSegs = SEG[ch] or ""
        for j = 1, #litSegs do
            local r = rects[litSegs:sub(j, j)]
            self:drawRect(r[1], r[2], r[3], r[4], 1, c[1], c[2], c[3])
        end
        x = x + w + gap
    end
    return left
end

-- an LCD window: dark green glass in a black frame, a faint shine along its top
function Panel:lcd(x, y, w, h)
    self:drawRect(x - 2, y - 2, w + 4, h + 4, 0.95, 0.015, 0.018, 0.02)
    self:drawRect(x, y, w, h, 0.97, 0.03, 0.065, 0.035)
    self:drawRect(x + 1, y + 1, w - 2, 1, 0.12, 0.6, 1, 0.6)
end

-- a metal plate with screws in its corners
function Panel:plate(x, y, w, h)
    self:drawRect(x, y, w, h, 0.95, 0.115, 0.125, 0.135)
    self:drawRect(x, y, w, 1, 0.5, 0.42, 0.45, 0.47)
    self:drawRect(x, y + h - 1, w, 1, 0.8, 0.02, 0.02, 0.02)
    self:drawRectBorder(x, y, w, h, 0.9, 0.03, 0.035, 0.04)
    local sr = max(2, floor(3 * L.u + 0.5))
    local m = max(2, floor(2 * L.u + 0.5))
    for _, c in ipairs({ { x + m, y + m }, { x + w - m - sr, y + m }, { x + m, y + h - m - sr }, { x + w - m - sr, y + h - m - sr } }) do
        self:drawRect(c[1], c[2], sr, sr, 0.9, 0.34, 0.36, 0.37)
    end
end

-- Is it on? (LED lit) and what colour.
function HUD.buttonState(id, s, v)
    if id == "LIGHT" then return v:getHeadlightsOn(), C_GOOD end
    if id == "RADIO" then
        local part = HUD.radioPart(v)
        if not part then return false, C_BAD end
        return part:getDeviceData():getIsTurnedOn(), C_GOOD
    end
    if id == "MAP" then return JVPBell47.Nav ~= nil and JVPBell47.Nav.isWanted(), C_GOOD end
    if id == "PANEL" then return HUD.expanded, C_WARN end
    return false, C_GOOD
end

-- One lit push-button: a dark cap with a bevel, an LED strip along its top, the label.
function Panel:button(b, r, s, v)
    local SMALL, fh = UIFont.Small, L.fh
    local on, lc = HUD.buttonState(b.id, s, v)
    local hover = self.hoverX and self.hoverX >= r.x and self.hoverX <= r.x + r.w
        and self.hoverY >= r.y and self.hoverY <= r.y + r.h
    local face = hover and 0.16 or 0.085
    self:drawRect(r.x, r.y, r.w, r.h, 0.96, face, face + 0.012, face + 0.02)
    self:drawRect(r.x + 1, r.y + 1, r.w - 2, 1, 0.45, 0.55, 0.60, 0.62)
    self:drawRect(r.x + 1, r.y + r.h - 2, r.w - 2, 2, 0.6, 0, 0, 0)
    self:drawRectBorder(r.x, r.y, r.w, r.h, 0.9, 0.02, 0.025, 0.03)
    local lw, lh = floor(r.w * 0.42), max(2, floor(3 * L.u + 0.5))
    local lx, ly = r.x + floor((r.w - lw) / 2), r.y + max(3, floor(4 * L.u + 0.5))
    if on then
        self:drawRect(lx - 2, ly - 1, lw + 4, lh + 2, 0.25, lc[1], lc[2], lc[3])
        self:drawRect(lx, ly, lw, lh, 1, lc[1], lc[2], lc[3])
    else
        self:drawRect(lx, ly, lw, lh, 0.9, lc[1] * 0.18, lc[2] * 0.18, lc[3] * 0.18)
    end
    local ty = r.y + floor((r.h - fh) / 2) + floor(lh / 2) + 1
    local tc = on and C_LBL or C_OFFL
    self:drawTextCentre(b.label, r.x + r.w / 2, ty, tc[1], tc[2], tc[3], 1, SMALL)
end

-- The map screen. The map itself is the game's minimap (Nav.lua), a CHILD of this panel placed on
-- the screen's glass, so it is drawn over it. No map screen (`m` nil): the map is hidden.
function Panel:mapScreen(m)
    local Nav = JVPBell47.Nav
    self.mapShown = false
    if not m then
        if Nav then Nav.setVisible(false) end
        return
    end
    self:lcd(m.x, m.y, m.w, m.h)
    if Nav.attach(self, m.x, m.y, m.w, m.h) ~= nil then
        Nav.setVisible(true)
        Nav.update()
        self.mapShown = true
    end
    -- could not be built: Nav.failed is set, and the next frame lays the panel out without it
end

-- ---------------------------------------------------------------- the panel
function Panel:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.moveWithMouse = false
    return o
end

function Panel:relayout()
    HUD.computeLayout()
    self:setWidth(L.W)
    self:setHeight(L.H)
    self:setX(max(0, floor((L.sw - L.W) / 2)))
    self:setY(L.sh - L.H - floor(10 * L.u + 0.5))
end

function HUD.press(id, p, v)
    if id == "LIGHT" then
        if ISVehicleMenu and ISVehicleMenu.onToggleHeadlights then
            ISVehicleMenu.onToggleHeadlights(p)
        else
            v:setHeadlightsOn(not v:getHeadlightsOn())
        end
    elseif id == "RADIO" then
        local radio = HUD.radioPart(v)
        if not radio then return false end
        getSoundManager():playUISound("VehicleRadioButton")
        local d = radio:getDeviceData()
        if d:getIsTurnedOn() then
            d:setIsTurnedOn(false)
            if ISRadioWindow.isActive(p, radio) then ISRadioWindow.closeIfActive(p, radio) end
        elseif ISRadioWindow.isActive(p, radio) then
            ISRadioWindow.closeIfActive(p, radio)
        else
            ISRadioWindow.activate(p, radio)
        end
    elseif id == "MAP" then
        if JVPBell47.Nav then JVPBell47.Nav.toggle() end
        if HUD.panel then HUD.panel:relayout() end      -- the map screen comes or goes at once
    elseif id == "PANEL" then
        HUD.setExpanded(not HUD.expanded)
    end
    return true
end

function HUD.setExpanded(on)
    HUD.expanded = on
    if HUD.panel then HUD.panel:relayout() end
end

function Panel:onMouseUp(x, y)
    local s, p, v = R.current()
    if s and L.rects then
        for _, b in ipairs(BUTTONS) do
            local r = L.rects[b.id]
            if r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
                local ok, err = pcall(HUD.press, b.id, p, v)
                if not ok then JVPBell47.log("HUD button " .. b.id .. ": " .. tostring(err)) end
                return true
            end
        end
    end
    return ISPanel.onMouseUp(self, x, y)
end

function Panel:onMouseMove(dx, dy)
    self.hoverX, self.hoverY = self:getMouseX(), self:getMouseY()
end
function Panel:onMouseMoveOutside(dx, dy)
    self.hoverX, self.hoverY = nil, nil
end

-- Everything is drawn before the panel's children, so the map lands on its screen's glass.
function Panel:prerender()
    if HUD.disabled then return end
    local ok, err = pcall(Panel.draw, self)
    if not ok then HUD.fail(err) end
end

function Panel:render() end

function Panel:draw()
    local s, _, v = R.current()
    if not s then return end
    local now = getTimestampMs()
    local dt = self.drawnAt and (now - self.drawnAt) / 1000 or 0
    self.drawnAt = now
    if L.mapOn ~= HUD.mapOn() then self:relayout() end
    local d = HUD.readouts(self, s, v, dt)
    if HUD.expanded then self:drawCluster(d, s, v, now) else self:drawMini(d, s, v, now) end
end

-- FUEL's colour: amber under 25 %, red under 10 % - and blinking.
local function fuelColour(fuel, now)
    local c = lcdBand(fuel, 25, 10)
    if c == C_BAD and (now % 1000) >= 600 then return LCD_DIM end
    return c
end

-- MINI
function Panel:drawMini(d, s, v, now)
    local M = L.mini
    local SMALL, fh = UIFont.Small, L.fh
    self:plate(0, 0, self.width, self.height)
    local sc = M.screen
    self:lcd(sc.x, sc.y, sc.w, sc.h)
    local values = {
        SPD = { string.format("%d", floor(d.mph + 0.5)), LCD_ON },
        ALT = { string.format("%d", floor(min(d.feet, 999) + 0.5)), LCD_ON },
        HDG = { string.format("%03d", floor(d.hdg + 0.5) % 360), LCD_ON },
        FUEL = { string.format("%d", floor(d.fuel + 0.5)), fuelColour(d.fuel, now) },
    }
    local u = L.u * M.k
    local labelY = sc.y + max(1, floor(2 * u))
    local digitY = sc.y + sc.h - M.dh - max(3, floor(5 * u + 0.5))
    for i, f in ipairs(M.fields) do
        local val = values[f.id]
        local unitW = f.unit and textW(f.unit) + 2 or 0
        local right = f.x + f.w - max(3, floor(6 * u + 0.5)) - unitW
        -- the label over the digits' left edge, never out of its own field
        local lx = max(f.x + max(2, floor(3 * u + 0.5)), right - max(textW(f.id), digitsW(f.n, M.dh)))
        self:drawText(f.id, lx, labelY, LCD_DIM[1], LCD_DIM[2], LCD_DIM[3], 1, SMALL)
        self:segments(val[1], f.n, right, digitY, M.dh, val[2])
        if f.unit then
            self:drawText(f.unit, right + 2, digitY + M.dh - fh, val[2][1], val[2][2], val[2][3], 1, SMALL)
        end
        if i > 1 then
            self:drawRect(f.x - 1, sc.y + 4, 1, sc.h - 8, 0.35, LCD_DIM[1], LCD_DIM[2], LCD_DIM[3])
        end
    end
    for _, b in ipairs(BUTTONS) do self:button(b, M.rects[b.id], s, v) end
    self:mapScreen(M.map)
end

local CARD = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

-- CLUSTER
function Panel:drawCluster(d, s, v, now)
    local K = L.cluster
    local SMALL, fh = UIFont.Small, L.fh
    local u = L.u * K.k
    local function us(n) return max(1, floor(n * u + 0.5)) end
    self:plate(0, 0, self.width, self.height)
    local titleY = K.pad + floor((K.title - fh) / 2) - us(4)
    self:drawText(JVPBell47.NAME, K.pad + us(4), titleY, C_LBL[1], C_LBL[2], C_LBL[3], 0.85, SMALL)
    if K.map then
        self:drawTextCentre("NAV", K.map.x + K.map.w / 2, titleY, C_LBL[1], C_LBL[2], C_LBL[3], 1, SMALL)
    end
    for _, id in ipairs(K.screens) do
        local r = K.screens[id]
        self:drawTextCentre(r.label, r.x + r.w / 2, r.y - fh - us(2), C_LBL[1], C_LBL[2], C_LBL[3], 1, SMALL)
        self:lcd(r.x, r.y, r.w, r.h)
    end
    local inner = K.inner
    -- ROTOR and FUEL: two bar gauges with their figures under them
    do
        local r = K.screens.ROTOR
        local colW = floor((r.w - inner * 2 - us(10)) / 2)
        local barTop, barBot = r.y + inner, r.y + r.h - inner - K.dhSmall - us(6)
        local items = { { d.rpm, lcdBand(d.rpm, 55, 15) }, { d.fuel, fuelColour(d.fuel, now) } }
        for i, it in ipairs(items) do
            local cx = r.x + inner + (i - 1) * (colW + us(10))
            local bw = max(4, floor(colW * 0.42))
            local bx = cx + floor((colW - bw) / 2)
            local bh = barBot - barTop
            self:drawRect(bx, barTop, bw, bh, 0.12, LCD_ON[1], LCD_ON[2], LCD_ON[3])
            -- a stack of bar segments, like the old LCD bar graphs
            local f = clamp(it[1] / 100, 0, 1)
            local segs = 10
            local sh = bh / segs
            for k2 = 0, segs - 1 do
                if (k2 + 1) / segs <= f + 0.05 then
                    self:drawRect(bx, barBot - (k2 + 1) * sh + 1, bw, max(1, sh - 2), 1, it[2][1], it[2][2], it[2][3])
                end
            end
            self:segments(string.format("%d", floor(it[1] + 0.5)), 3, cx + floor((colW + digitsW(3, K.dhSmall)) / 2),
                r.y + r.h - inner - K.dhSmall, K.dhSmall, it[2])
        end
    end
    -- AIRSPEED, with the flight state under it
    do
        local r = K.screens.SPD
        local right = r.x + r.w - inner - textW("MPH") - us(4)
        self:segments(string.format("%d", floor(d.mph + 0.5)), 3, right, r.y + inner, K.dhBig, LCD_ON)
        self:drawText("MPH", right + us(4), r.y + inner + K.dhBig - fh, LCD_DIM[1], LCD_DIM[2], LCD_DIM[3], 1, SMALL)
        self:drawText(d.state, r.x + inner, r.y + r.h - fh - us(3), LCD_DIM[1], LCD_DIM[2], LCD_DIM[3], 1, SMALL)
    end
    -- ALTITUDE and the climb rate
    do
        local r = K.screens.ALT
        local right = r.x + r.w - inner - textW("MPH") - us(4)
        self:segments(string.format("%d", floor(min(d.feet, 999) + 0.5)), 3, right, r.y + inner, K.dhBig, LCD_ON)
        self:drawText("FT", right + us(4), r.y + inner + K.dhBig - fh, LCD_DIM[1], LCD_DIM[2], LCD_DIM[3], 1, SMALL)
        local vs = floor(d.fpm / 10 + 0.5) * 10
        local vc = vs < -60 and C_WARN or LCD_ON
        self:drawText(string.format("VS %+d", vs), r.x + inner, r.y + r.h - fh - us(3), vc[1], vc[2], vc[3], 1, SMALL)
    end
    -- HEADING and its tape
    do
        local r = K.screens.HDG
        local hdgW = floor(d.hdg + 0.5) % 360
        local card = CARD[(floor((hdgW + 22.5) / 45) % 8) + 1]
        local right = r.x + r.w - inner - textW("NW") - us(4)
        self:segments(string.format("%03d", hdgW), 3, right, r.y + inner, K.dhBig, LCD_ON)
        self:drawText(card, right + us(4), r.y + inner + K.dhBig - fh, LCD_ON[1], LCD_ON[2], LCD_ON[3], 1, SMALL)
        local ty = r.y + r.h - us(6)
        local tx0, tx1 = r.x + inner, r.x + r.w - inner
        local cx = (tx0 + tx1) / 2
        local per = (tx1 - tx0) / 80
        local first = floor((d.hdg - 40) / 10) * 10
        for mark = first, first + 90, 10 do
            local off = mark - d.hdg
            if abs(off) <= 40 then
                local m = mark - floor(mark / 360) * 360
                local th = (m % 90 == 0) and us(8) or us(4)
                self:drawRect(cx + off * per, ty - th, 1, th, 0.9, LCD_ON[1], LCD_ON[2], LCD_ON[3])
            end
        end
        self:drawRect(cx - 1, ty - us(11), 2, us(11), 1, C_WARN[1], C_WARN[2], C_WARN[3])
    end
    -- the message screen: the warning if there is one, else what to do next, else all is well
    do
        local r = K.msg
        self:lcd(r.x, r.y, r.w, r.h)
        local hint, warn = HUD.hint(s, v)
        local text, c = hint or "SYSTEMS NORMAL", LCD_DIM
        if warn then c = C_WARN elseif hint then c = LCD_ON end
        if d.state == "ENGINE OUT" or d.state == "NO FUEL" then c = C_BAD end
        if not (warn and (now % 900) >= 600) then
            self:drawText(text, r.x + inner, r.y + floor((r.h - fh) / 2), c[1], c[2], c[3], 1, SMALL)
        end
    end
    for _, b in ipairs(BUTTONS) do self:button(b, K.rects[b.id], s, v) end
    self:mapScreen(K.map)
end

-- ---------------------------------------------------------------- the notice (MINI): warnings in a
-- small screen above the panel. Click-through; drawn only while there is something to say.
function Notice:new()
    local o = ISUIElement.new(self, 0, 0, 10, 10)
    return o
end
function Notice:onMouseDown() return false end
function Notice:onMouseUp() return false end
function Notice:onRightMouseDown() return false end
function Notice:onRightMouseUp() return false end
function Notice:onMouseWheel() return false end

function Notice:render()
    if HUD.disabled or HUD.expanded then return end
    local ok, err = pcall(Notice.draw, self)
    if not ok then HUD.fail(err) end
end

function Notice:draw()
    local s, _, v = R.current()
    if not (s and HUD.panel) then return end
    local hint, warn = HUD.hint(s, v)
    self.shown = hint
    if not hint then return end
    local now = getTimestampMs()
    if warn and (now % 900) >= 600 then return end
    local fh = L.fh
    local w = textW(hint) + floor(20 * L.u + 0.5)
    local h = fh + floor(8 * L.u + 0.5)
    local x = floor((L.sw - w) / 2)
    local y = HUD.panel.y - h - floor(8 * L.u + 0.5)
    self:drawRect(x - 2, y - 2, w + 4, h + 4, 0.92, 0.015, 0.018, 0.02)
    self:drawRect(x, y, w, h, 0.95, 0.03, 0.065, 0.035)
    local c = warn and C_WARN or LCD_ON
    self:drawTextCentre(hint, x + w / 2, y + floor((h - fh) / 2), c[1], c[2], c[3], 1, UIFont.Small)
end

-- ---------------------------------------------------------------- lifecycle
function HUD.fail(err)
    HUD.disabled = true
    HUD.lastError = tostring(err)
    JVPBell47.log("HUD ERROR, cockpit display switched off: " .. HUD.lastError)
end

local function create()
    HUD.computeLayout()
    local panel = Panel:new(0, 0, L.W, L.H)
    panel:initialise()
    panel:addToUIManager()
    panel:setVisible(false)
    HUD.panel = panel
    panel:relayout()
    local notice = Notice:new()
    notice:initialise()
    notice:addToUIManager()
    notice.javaObject:setConsumeMouseEvents(false)
    notice:backMost()
    notice:setVisible(false)
    HUD.notice = notice
    return panel
end

local function zoomOut()
    if C.PILOT_ZOOM_STEPS <= 0 or HUD.zoomHeld ~= 0 then return end
    -- PZ3D drawing in 3D: the 2D camera is not on screen (View3D scrolls PZ3D's own instead)
    if JVPBell47.View3D and JVPBell47.View3D.pzMode() ~= 0 then return end
    local core = getCore()
    -- already all the way out: scrolling out does nothing, and giving the steps back on the
    -- way out would leave the player zoomed in further than they started
    if num(core:getZoom(0)) >= num(core:getMaxZoom()) - 0.01 then
        HUD.zoomHeld = -1
        return
    end
    for _ = 1, C.PILOT_ZOOM_STEPS do core:doZoomScroll(0, 1) end     -- +1 = out
    HUD.zoomHeld = C.PILOT_ZOOM_STEPS
end

local function zoomBack()
    if HUD.zoomHeld > 0 then
        local core = getCore()
        for _ = 1, HUD.zoomHeld do core:doZoomScroll(0, -1) end
    end
    HUD.zoomHeld = 0
end

-- The car dashboard is put back by vanilla whenever it likes; take it away again, only while
-- flying this aircraft and only when it is actually showing.
local function hideDashboard()
    local dash = getPlayerVehicleDashboard and getPlayerVehicleDashboard(0)
    if dash and dash:getIsVisible() then
        dash:setVisible(false)
        dash:removeFromUIManager()
    end
end

local function refresh()
    local p = getSpecificPlayer(0)
    local v = p and p:getVehicle()
    local pilot = v ~= nil and JVPBell47.isAircraft(v) and v:isDriver(p) and R.current() ~= nil
    local show = pilot and (not ISUIHandler or ISUIHandler.allUIVisible ~= false)
    if show and not HUD.panel then create() end
    local panel = HUD.panel
    if panel then
        if show and not panel:getIsVisible() then
            panel:relayout()
            panel:setVisible(true)
            panel:bringToTop()
        elseif not show and panel:getIsVisible() then
            panel:setVisible(false)
        end
        if HUD.notice and HUD.notice:getIsVisible() ~= show then HUD.notice:setVisible(show) end
    end
    if pilot then
        zoomOut()
        hideDashboard()
    else
        zoomBack()
    end
end

function HUD.refresh()
    if HUD.disabled then
        for _, piece in ipairs({ HUD.panel, HUD.notice }) do
            if piece and piece:getIsVisible() then pcall(function() piece:setVisible(false) end) end
        end
        if JVPBell47.Nav then JVPBell47.Nav.setVisible(false) end
        return
    end
    local ok, err = pcall(refresh)
    if not ok then HUD.fail(err) end
end

Events.OnTickEvenPaused.Add(HUD.refresh)
Events.OnResolutionChange.Add(function()
    if HUD.panel then pcall(HUD.panel.relayout, HUD.panel) end
end)
Events.OnMainMenuEnter.Add(function()
    for _, piece in ipairs({ HUD.panel, HUD.notice }) do
        if piece then pcall(function() piece:removeFromUIManager() end) end
    end
    HUD.panel, HUD.notice = nil, nil
    HUD.zoomHeld = 0
    HUD.disabled, HUD.lastError = false, nil
end)

return HUD
