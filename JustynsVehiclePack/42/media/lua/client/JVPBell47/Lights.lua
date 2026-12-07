-- The search light (F) - the Java VX-9's, without Java.
--
-- ONE SOURCE OF TRUTH: the vehicle's own headlight switch. F (vanilla's headlight key), the
-- radial menu and the dashboard all flip it; this file only reads it. While it is on:
--
--   1. THE BEAM. A vehicle spotlight is always a cone along the heading (the engine hard-codes
--      the cone and gives it no downward tilt), so once the aircraft is a storey up the ground
--      is below the cone and goes dark. As it climbs the cone is widened (lower dot), reaches
--      further and dims - from height that reads as a broad, soft wash ahead. Reshaped with
--      VehiclePart.createSpotLightColor, which reuses the part's existing light, for a SMOOTHED
--      height in small steps, so it never jumps. The engine moves it with the aircraft itself,
--      every frame. The beam sits LIGHT_FORWARD ahead of the body; the engine places it at
--      offset x half the script footprint, and Collision flips that footprint while flying
--      clear, so the offset is recomputed from the footprint the engine currently sees (anchor).
--
--   2. THE SPOT (0.2.2 - Jay: "light at night looks kinda bad and ... jumping around"). Before,
--      five big world lights (radius 9-20) were laid along the nose and each was re-laid a
--      whole tile at a time: a wash of overlapping circles that hopped as it flew and turned.
--      Now there is ONE searchlight spot, tight and bright, and it GLIDES. A world light can
--      only stand on a whole tile, so the spot is four of them, on the four tiles round the point
--      it is aimed at, each as bright as that point is close to it (bilinear weights). As the
--      point moves the weights move with it - the brightness is changed in place
--      (IsoLightSource:setR/G/B, which the lighting engine picks up every frame) - so the pool
--      slides instead of hopping. A light is only added or taken away when its weight is next to
--      nothing, and then ADD THE NEW ONE FIRST, THEN REMOVE THE OLD: the other order, and
--      clearInfluence() at all, throw from the native lighting code (356 times in one Java VX-9
--      flight).
--      It is aimed where the mouse points (Look.lua: within 100 degrees of the nose, 40 tiles out - the
--      steerable light of a police or rescue helicopter) or, with the mouse further round (or
--      SPOT_FOLLOWS_AIM off), ahead of the nose, further the higher it flies. It eases there and never slews faster than SPOT_SLEW. It lands on
--      whatever surface is there - a roof, not the floor inside. The aircraft you fly only.
--
-- A failure in either switches that part off for the session; the aircraft flies on.

require "JVPBell47/Config"
require "JVPBell47/Runtime"
require "JVPBell47/Look"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime
local num, clamp = JVPBell47.num, JVPBell47.clamp
local floor, sqrt, exp = math.floor, math.sqrt, math.exp

local L = { spot = nil, owner = nil, spotClock = 0 }
JVPBell47.Lights = L

local PARTS = { "HeadlightLeft", "HeadlightRight" }

local function halfLength()
    if JVPBell47.Collision then return JVPBell47.Collision.halfLength() end
    return C.EXTENTS[3] / 2
end

-- Shape both headlights for this height. `force` reshapes even if nothing has changed much.
local function shape(s, force, dt)
    local agl = math.max(0, s.model.armed and s.model.agl or 0)
    -- the height the beam is shaped for follows the real one softly: no step when it lifts off
    if force or not s.lightEase then
        s.lightEase = agl
    else
        s.lightEase = s.lightEase + (agl - s.lightEase) * (1 - exp(-(dt or 0) / C.LIGHT_EASE))
    end
    local h = s.lightEase
    local half = halfLength()
    if not force and s.lightAgl and math.abs(h - s.lightAgl) < C.LIGHT_STEP and s.lightHalf == half then
        return
    end
    s.lightAgl, s.lightHalf = h, half
    L.apply(s, h, half)
end

-- The beam for height h, placed LIGHT_FORWARD ahead for a footprint whose half length is `half`.
function L.apply(s, h, half)
    local f = clamp(h / C.CEILING, 0, 1)
    local dist = C.LIGHT_DIST_LOW + (C.LIGHT_DIST_HIGH - C.LIGHT_DIST_LOW) * f
    local dot = C.LIGHT_DOT_LOW + (C.LIGHT_DOT_HIGH - C.LIGHT_DOT_LOW) * f
    local power = C.LIGHT_INT_LOW + (C.LIGHT_INT_HIGH - C.LIGHT_INT_LOW) * f
    local ahead = C.LIGHT_FORWARD / half      -- engine: position = offset x footprint / 2
    local rgb = C.LIGHT_RGB
    for _, id in ipairs(PARTS) do
        local part = s.vehicle:getPartById(id)
        if part then
            part:createSpotLightColor(0, ahead, dist, power, dot, C.LIGHT_FOCUSING, rgb[1], rgb[2], rgb[3])
        end
    end
end

local function safeShape(s, force, dt)
    if L.beamOff then return end
    local ok, err = pcall(shape, s, force, dt)
    if not ok then
        L.beamOff = true
        L.lastError = tostring(err)
        JVPBell47.log("LIGHT ERROR, beam shaping switched off: " .. L.lastError)
    end
end

-- The footprint changed (Collision): put every tracked aircraft's beam back where it belongs.
function L.anchorAll()
    for _, s in pairs(R.states) do
        if not s.vehicle:isRemovedFromWorld() then safeShape(s, true) end
    end
end

-- The footprint is lent or given back between ticks (View3D, for PZ3D's camera): move each lit
-- beam's anchor to match, keeping the shape it has - the same spot in the world either way.
local function reanchor()
    local half = halfLength()
    for _, s in pairs(R.states) do
        if s.lightOn and s.lightAgl and s.lightHalf ~= half and not s.vehicle:isRemovedFromWorld() then
            s.lightHalf = half
            L.apply(s, s.lightAgl, half)
        end
    end
end
function L.reanchorAll()
    if L.beamOff then return end
    local ok, err = pcall(reanchor)
    if not ok then
        L.beamOff = true
        L.lastError = tostring(err)
        JVPBell47.log("LIGHT ERROR, beam shaping switched off: " .. L.lastError)
    end
end

-- ---- the spot ----
local function removeSpot()
    local sp = L.spot
    L.spot = nil
    if not sp then return end
    local cell = getCell()
    for _, e in pairs(sp.lights) do
        -- removeLamppost alone is the full teardown (never clearInfluence - see the header)
        if cell and e.light then pcall(function() cell:removeLamppost(e.light) end) end
    end
end

-- Highest solid floor at (x, y) at or below `top`; 0 = the ground.
local function surfaceAt(cell, x, y, top)
    for z = top, 1, -1 do
        local sq = cell:getGridSquare(x, y, z)
        if sq and sq:TreatAsSolidFloor() then return z end
    end
    return 0
end

-- Where the spot wants to be: where the mouse points, or ahead of the nose.
local function aimPoint(s)
    local v, o = s.vehicle, s.obs
    local Look = JVPBell47.Look
    if C.SPOT_FOLLOWS_AIM and Look and Look.spotTarget then
        local ax, ay = Look.spotTarget(v)
        if ax then return ax, ay end
    end
    local agl = math.max(0, s.model.agl)
    local ahead = clamp(C.SPOT_AHEAD_MIN + agl * C.SPOT_AHEAD_PER_M, C.SPOT_AHEAD_MIN, C.SPOT_AHEAD_MAX)
    return num(v:getX()) + o.fwdX * ahead, num(v:getY()) + o.fwdZ * ahead
end
L._aimPoint = aimPoint      -- for tools/tests

-- The four lights round (px, py) on level z, with their weights.
local CORNERS = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }
local function weights(px, py)
    local gx, gy = px - 0.5, py - 0.5
    local x0, y0 = floor(gx), floor(gy)
    local fx, fy = gx - x0, gy - y0
    return x0, y0, { (1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy }
end
L._weights = weights

local function moveSpot(s, dt)
    local cell = getCell()
    if not cell then return end
    local sp = L.spot
    local tx, ty = aimPoint(s)
    if not sp then
        sp = { x = tx, y = ty, lights = {} }
        L.spot = sp
    else
        -- ease toward it, never faster than SPOT_SLEW
        local k = 1 - exp(-dt / C.SPOT_EASE)
        local dx, dy = (tx - sp.x) * k, (ty - sp.y) * k
        local d = sqrt(dx * dx + dy * dy)
        local most = C.SPOT_SLEW * dt
        if d > most then dx, dy = dx * most / d, dy * most / d end
        sp.x, sp.y = sp.x + dx, sp.y + dy
    end
    -- the surface under the spot's centre; looked up only when that tile, or the level the
    -- aircraft is at (which caps the search), changes
    local top = math.min(31, floor(num(s.obs.height) / C.Z_METRES))
    local tile = (floor(sp.x) * 100003 + floor(sp.y)) * 64 + top
    if sp.tile ~= tile then
        sp.tile = tile
        sp.z = surfaceAt(cell, floor(sp.x), floor(sp.y), top)
    end
    local x0, y0, w = weights(sp.x, sp.y)
    local rgb, power = C.LIGHT_RGB, C.SPOT_POWER
    local want = {}
    for i, c in ipairs(CORNERS) do
        local x, y = x0 + c[1], y0 + c[2]
        local key = (x * 100003 + y) * 64 + sp.z
        local e = sp.lights[key]
        local r, g, b = rgb[1] * power * w[i], rgb[2] * power * w[i], rgb[3] * power * w[i]
        if e then
            e.light:setR(r); e.light:setG(g); e.light:setB(b)
        else
            local light = IsoLightSource.new(x, y, sp.z, r, g, b, C.SPOT_RADIUS)
            cell:addLamppost(light)                                -- ADD FIRST
            e = { light = light }
            sp.lights[key] = e
        end
        want[key] = true
    end
    local gone = {}
    for key in pairs(sp.lights) do
        if not want[key] then gone[#gone + 1] = key end
    end
    for _, key in ipairs(gone) do                                  -- THEN REMOVE
        cell:removeLamppost(sp.lights[key].light)
        sp.lights[key] = nil
    end
end

-- Per aircraft, every tick (from the Runtime).
function L.update(s, dt)
    local v = s.vehicle
    local on = v:getHeadlightsOn()
    if on ~= s.lightOn then
        s.lightOn = on
        if on then safeShape(s, true) end
    elseif on then
        safeShape(s, false, dt)
    end
    -- the spot: only for the aircraft the local player is flying
    if not s.piloting then
        if L.owner == s then L.owner = nil; removeSpot() end
        return
    end
    if not on or L.spotOff then
        if L.owner == s then removeSpot() end
        return
    end
    if L.owner ~= s then removeSpot(); L.owner = s end
    L.spotClock = L.spotClock + dt
    if L.spotClock < C.SPOT_TICK then return end
    local step = L.spotClock
    L.spotClock = 0
    local ok, err = pcall(moveSpot, s, step)
    if not ok then
        L.spotOff = true
        L.lastError = tostring(err)
        removeSpot()
        JVPBell47.log("LIGHT ERROR, search light spot switched off: " .. L.lastError)
    end
end

-- An aircraft stops being tracked (gone from the world, or its id taken by another).
function L.forget(s)
    if L.owner == s then
        L.owner = nil
        removeSpot()
    end
end

Events.OnMainMenuEnter.Add(function()
    L.spot, L.owner, L.spotClock = nil, nil, 0
    L.beamOff, L.spotOff, L.lastError = false, false, nil
end)

return L
