-- Where the crew look, and where the mouse points (10-17).
--
-- Jay, 10-17: "the police, ambulance, and little bird all have gun systems - none of them actually should have them".
-- So this aircraft has no guns and no rockets. Two things lived in the guns' file that it still needs, and they are
-- here now, unchanged:
--
--   THE CREW LOOK AHEAD of where the aircraft is DRAWN (the AH-1 SuperCobra's, 0.1.10). A tester (10-09): in the
--     normal view "you can't see targets ahead without holding right click". What a player sees is the game's vision
--     cone, from where he really is (the aircraft's ground point) along the way he faces - and seated, he faces the
--     nose (IsoPlayer.updateWhileInVehicle, every tick he is not aiming). The aircraft is DRAWN 3 tiles up the screen
--     per level of height, so in the air much of what is on screen around it was off the side of that cone, or behind
--     it: faded out, unseen. Right click turned him to the mouse, which is why holding it helped. Now, not aiming, he
--     faces LOOK_AHEAD tiles ahead of where the aircraft is drawn (projected to the ground): on the ground that is the
--     nose, as before. Set from OnTick, which runs after the vehicle update turned him back to the nose and before the
--     frame's lighting reads it (GameWindow.frameStep: logic, OnTick, render, then LightingThread.update), through
--     IsoGameCharacter.setTargetAndCurrentDirection - his facing and his animation's, which the lighting reads
--     (getLookVector). Seated, he is drawn in the aircraft's frame: nothing he looks like changes. Either seat, the
--     normal view only (PZ3D's top-down and the 3D views draw the aircraft where it is).
--     10-14, Jay (Cessna HEIGHT TEST): "any way to get the black load in to be better" - the way he faces also moves
--     the LOADED MAP: the game keeps a square of chunks loaded round the local player (IsoChunkMap.ProcessChunkPos)
--     and moves it AHEAD of anyone in a vehicle by speed/5 tiles along his facing - so facing the nose, the top of the
--     screen above a high aircraft ran past the loaded square and the ground came in black. Facing where the aircraft
--     is drawn, the loaded square leads toward what is on the screen.
--
--   WHERE THE MOUSE POINTS on the ground, for the search light (Lights.lua: it swings to the mouse, within
--     SPOT_ARC_DEG of the nose, out to SPOT_RANGE_TILES from where the aircraft is drawn - a police helicopter's
--     steerable light). PZ3D's top-down through PZ3D's own projection; a Project Viewpoint cursor gives its world
--     point; a 3D view without a cursor gives none (the light shines ahead of the nose).

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local R = JVPBell47.Runtime
local num = JVPBell47.num

local L = {}
JVPBell47.Look = L

local SPOT_RANGE_TILES = 40      -- from where the aircraft is drawn: the whole screen at the furthest zoom
local SPOT_ARC_DEG = 100         -- either side of the nose
local LOOK_AHEAD = 6
L.SPOT_RANGE_TILES, L.SPOT_ARC_DEG, L.LOOK_AHEAD = SPOT_RANGE_TILES, SPOT_ARC_DEG, LOOK_AHEAD

local VEC, BASE = nil, nil

-- The nose, flattened (world x, world y) - the flight model's own reading when it has one.
local function forwardVector(vehicle)
    local s = R.lookup(vehicle)
    if s then return s.obs.fwdX, s.obs.fwdZ end
    VEC = VEC or Vector3f.new()
    vehicle:getForwardVector(VEC)
    local fx, fz = num(VEC:x()), num(VEC:z())
    local len = math.sqrt(fx * fx + fz * fz)
    if len < 0.2 then return nil end
    return fx / len, fz / len
end

-- The body's real height, in tile levels.
local function vehicleZ(vehicle)
    BASE = BASE or Vector3f.new()
    return num(vehicle:getWorldPos(0, 0, 0, BASE):z())
end

-- What the screen is showing (View3D): "iso" the normal view, "top" PZ3D's top-down (its own projection), "pick" a
-- Project Viewpoint cursor over its 3D view (its world point), "none" a 3D view with no cursor.
local VIEW = "iso"
local function currentView()
    local V3 = JVPBell47.View3D
    VIEW = V3 and V3.aimView() or "iso"
    return VIEW
end
L.view = function() return VIEW end

-- Screen pixels -> world tiles on level z, and world -> screen, for the view the screen is showing.
local function toGround(sx, sy, z)
    if VIEW == "top" then return JVPBell47.View3D.topWorld(sx, sy, z) end
    local x, y = screenToIsoX(0, sx, sy, z), screenToIsoY(0, sx, sy, z)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y
end
local function toScreen(x, y, z)
    if VIEW == "top" then return JVPBell47.View3D.topScreen(x, y, z or 0) end
    return isoToScreenX(0, x, y, z or 0), isoToScreenY(0, x, y, z or 0)
end

-- Where the aircraft is drawn, on the ground (in the air it is drawn up the screen).
local function drawnGround(vehicle)
    local vx, vy = num(vehicle:getX()), num(vehicle:getY())
    local vz = vehicleZ(vehicle)
    if vz > 0 and VIEW ~= "pick" then
        local sx, sy = toScreen(vx, vy, vz)
        local gx, gy = toGround(sx, sy, 0)
        if gx then return gx, gy end
    end
    return vx, vy
end

-- The mouse on the ground, held to SPOT_RANGE_TILES from where the aircraft is drawn: x, y, and whether it was
-- held in; nil with no cursor (a 3D view without one).
function L.cursorPoint(vehicle)
    currentView()
    if VIEW == "none" then return nil end
    local ax, ay
    if VIEW == "pick" then
        ax, ay = JVPBell47.View3D.pick()
    else
        ax, ay = toGround(getMouseX(), getMouseY(), 0)
    end
    if not ax then return nil end
    local cx, cy = drawnGround(vehicle)
    local dx, dy = ax - cx, ay - cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d > SPOT_RANGE_TILES then
        return cx + dx / d * SPOT_RANGE_TILES, cy + dy / d * SPOT_RANGE_TILES, true, cx, cy
    end
    return ax, ay, false, cx, cy
end

-- Where the search light may go: the mouse, if it is within SPOT_ARC_DEG of the nose (close under the aircraft, any
-- direction); else nil - the light shines ahead of the nose.
function L.spotTarget(vehicle)
    local ax, ay, _, cx, cy = L.cursorPoint(vehicle)
    if not ax then return nil end
    local fx, fy = forwardVector(vehicle)
    if fx then
        local dx, dy = ax - cx, ay - cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d >= 1.5 and (dx * fx + dy * fy) / d < math.cos(math.rad(SPOT_ARC_DEG)) then return nil end
    end
    return ax, ay
end

-- LOOK_AHEAD tiles ahead of where the aircraft is drawn.
function L.lookPoint(vehicle)
    local fx, fy = forwardVector(vehicle)
    if not fx then return nil end
    local cx, cy = num(vehicle:getX()), num(vehicle:getY())
    local vz = vehicleZ(vehicle)
    if vz > 0 and VIEW == "iso" then
        local sx, sy = toScreen(cx, cy, vz)
        local gx, gy = toGround(sx, sy, 0)
        if gx then cx, cy = gx, gy end
    end
    return cx + fx * LOOK_AHEAD, cy + fy * LOOK_AHEAD
end

local function faceAhead()
    local player = getSpecificPlayer(0)
    local vehicle = player and player:getVehicle()
    if not vehicle or not JVPBell47.isAircraft(vehicle) then return end   -- nobody in any other vehicle is touched
    if player:isAiming() or currentView() ~= "iso" then return end
    local lx, ly = L.lookPoint(vehicle)
    if not lx then return end
    local dx, dy = lx - num(player:getX()), ly - num(player:getY())
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 0.5 then return end
    player:setTargetAndCurrentDirection(dx / d, dy / d)
end

-- its own switch: a failure here turns off the looking, nothing else
function L.face()
    if L.faceOff then return end
    local ok, err = pcall(faceAhead)
    if not ok then
        L.faceOff = true
        JVPBell47.log("crew look-ahead off: " .. tostring(err))
    end
end

Events.OnTick.Add(L.face)
Events.OnGameStart.Add(function() L.faceOff = false end)

return L
