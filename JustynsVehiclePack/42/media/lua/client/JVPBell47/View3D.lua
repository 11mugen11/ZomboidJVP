-- The aircraft in the 3D camera mods, PZ3D and Project Viewpoint. OPTIONAL: neither is needed,
-- and without them nothing in this file does anything.
--
-- Nothing here touches the flight. It decides what the DRAWING and the MOUSE POINT may do while a 3D
-- view is on, and it frames PZ3D's camera. Every call into either mod goes through a check, made
-- once per game, that the function is there; any error switches this file off for the session and
-- the aircraft carries on exactly as it does without these mods.
--
-- WHAT THEY DO WITH A VEHICLE (read out of PZ3D 0.6.0 and Viewpoint 0.1.5a-hotfix, not guessed):
--   PZ3D       draws every vehicle itself, from its PHYSICS body (BaseVehicle.jniTransform) and
--              its part models' own transforms: the real height, pitch and roll, the turning
--              rotor. The 2D world is not drawn at all. Its vehicle camera rides on the chassis,
--              max(4, 0.85 x L + 2) m x zoom behind it, L being the SCRIPT footprint's length.
--              In first person in a vehicle it takes W/A/S/D, UP/DOWN, SPACE, E and V from the
--              game (GameKeyboard.isKeyDown reads false) and drives the car itself; in third
--              person every key reaches the vehicle again. With the pointer captured the game
--              gets no mouse buttons. Lua API: the PZ3D table. Single player only.
--   Viewpoint  draws the vehicles itself too, from the game's own render data (the same height
--              the 2D view uses), and lets the game's 2D model draws through - a BaseVehicle.render
--              made by a mod is drawn flat over its 3D view. Its camera is its own (5 m behind when
--              seated, or the eyes). Lua cannot ask it which view is on; what it does show: with
--              the mouse captured it pins the game's mouse to the screen centre every frame, and
--              with its cursor out, Viewpoint.Mouse.worldX/Y is the world point under the cursor.
--
-- SO, WHILE A 3D VIEW IS ON:
--   * Presentation's extra 2D draw is off - and with Viewpoint loaded at all, since its view
--     cannot be told for sure (that draw has never fired in a logged flight: it is a fallback).
--   * PZ3D: inside the aircraft, its first person becomes its third person. The airframe has no
--     cockpit - from the seat you would look out through the hull - and PZ3D's first person
--     would take the flight keys. You are put back in first person when you get out.
--     Its camera is scrolled out on boarding and back on leaving, as the 2D camera is.
--   * PZ3D: between ticks (after the world update, before the next) the script footprint is
--     handed the airframe's drawn length (PZ3D_CAMERA_LENGTH), so the camera sits behind the
--     aircraft and not inside it. It is given back before the world updates, so every collision,
--     zombie, fence and pathfinding check sees exactly what it always does. The searchlight
--     beam is re-anchored with it (vehicle lights are placed at offset x footprint / 2).
--   * The mouse points (the search light, the crew's look - Look.lua) only where that can be done
--     truly: the normal view, PZ3D top-down (PZ3D's own projection), a Viewpoint cursor (its world
--     point). PZ3D first / third person and Viewpoint mouse-look have no cursor: the light shines
--     ahead of the nose.
--
-- Multiplayer: PZ3D is single player only and is never looked for there; Viewpoint is detected on a client too
-- (2026-12-05), so the extra 2D draw stays off under its 3D view on a server as well.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime
local num = JVPBell47.num
local floor = math.floor

local V3 = { pz = nil, vp = nil, off = false }
JVPBell47.View3D = V3

-- PZ3D keeps its third-person zoom in the player's mod data, 0.15 a wheel step (Camera.wheel).
local PZ3D_DISTANCE_KEY = "PZ3D.CameraDistance"
local PZ3D_DEFAULT_DISTANCE = 1.4
local PZ3D_STEP = 0.15
V3.NOTICE_THIRD = "Bell 47: third-person camera (it has no cockpit view)"

local S = {}
V3.state = S
local function reset()
    S.checked, S.pzMode, S.inside, S.switched = false, 0, false, false
    S.zoomHeld, S.zoomTries, S.zoomAt = 0, 0, -1e9
    S.noticed, S.lent = false, false
    S.pinned, S.pickAt, S.pickX, S.pickY, S.vp3d, S.lastMs = 0, -1e9, nil, nil, false, nil
end
reset()

function V3.fail(err)
    V3.off = true
    V3.lastError = tostring(err)
    JVPBell47.log("3D VIEW ERROR, camera-mod support switched off: " .. V3.lastError)
end

-- ---- finding them ----
-- Only what the code below calls is required, so a renamed function turns support off instead of
-- erroring later. The globals are the mods' own Lua tables, present only when their Java loaded.
-- Project Viewpoint loaded at all, whatever its Lua API looks like this version: its global table is there
-- (2026-12-05). (The line naming the global is the one the Workshop build's reference check allows.)
local function camModLoaded()
    local vp = Viewpoint
    return vp ~= nil
end

local function detect()
    S.checked = true
    V3.pz, V3.vp = nil, nil
    V3.vpLoaded = camModLoaded()
    local pz = PZ3D
    -- PZ3D is single player only: on a server it is never looked for (its camera length lending would touch the
    -- footprint every client's collisions use).
    if not isClient() and pz ~= nil and pz.cameraMode ~= nil and pz.cameraWheel ~= nil and pz.topDownScreenX ~= nil
            and pz.topDownScreenY ~= nil and pz.topDownWorldX ~= nil and pz.topDownWorldY ~= nil then
        local ok, mode = pcall(pz.cameraMode)
        if ok and type(mode) == "number" then V3.pz = pz end
    end
    local vp = Viewpoint
    local mouse = vp ~= nil and vp.Mouse or nil
    if mouse ~= nil and mouse.worldX ~= nil and mouse.worldY ~= nil then
        local ok = pcall(mouse.worldX)
        if ok then V3.vp = mouse end
    end
    if V3.pz or V3.vp or V3.vpLoaded then
        JVPBell47.log("3D camera mods: PZ3D " .. (V3.pz and "found" or "not loaded")
            .. ", 3D camera " .. (V3.vp and "found" or (V3.vpLoaded and "loaded (no cursor API)" or "not loaded"))
            .. (isClient() and " (multiplayer)" or ""))
    end
end

-- ---- what is on screen ----
-- The PZ3D camera mode: 0 off (the normal view), 1 first person, 2 third person, 3 top-down.
function V3.pzMode() return S.pzMode end

-- A 3D renderer is drawing the world in place of the game.
function V3.drawn3D()
    return S.pzMode ~= 0 or S.vp3d
end

-- Presentation's extra 2D draw: never while PZ3D draws, never with Viewpoint loaded.
-- 2026-12-05 (user, on a server: "in viewpoint in the heli, ill see my iso self floating on my screen, or the iso
-- model of the heli flying layered on top of my screen"): tick() used to return at once in multiplayer, so
-- Viewpoint was never detected there and the extra 2D draw of the airframe and the seated crew landed flat on its
-- 3D view. Detection now runs on a client too, and Viewpoint being loaded blocks the draw even if this file has
-- switched itself off after an error.
function V3.blocksExtraDraw()
    if not S.checked and not V3.off then detect() end
    if V3.vpLoaded then return true end
    if V3.off then return false end
    return S.pzMode ~= 0 or V3.vp ~= nil
end

-- Where the mouse may point right now (the search light and the crew's look, Look.lua):
--   "iso"  the normal view (the game's own projection)
--   "top"  PZ3D top-down (PZ3D's projection)
--   "pick" a Viewpoint cursor over its 3D view (its world point)
--   "none" a 3D view without a cursor
function V3.aimView()
    if V3.off then return "iso" end
    local m = S.pzMode
    if m == 3 then return "top" end
    if m ~= 0 then return "none" end
    if S.vp3d then
        if S.pickX then return "pick" end
        return "none"
    end
    return "iso"
end

-- Viewpoint's world point under its cursor (tiles), while there is one.
function V3.pick() return S.pickX, S.pickY end

-- PZ3D top-down: world (tiles, tiles, levels) -> screen pixels, and back onto level z.
-- PZ3D answers 0, 0 when the ray misses (no map point is at 0, 0).
function V3.topScreen(x, y, z)
    local pz = V3.pz
    return num(pz.topDownScreenX(x, y, z or 0)), num(pz.topDownScreenY(x, y, z or 0))
end
function V3.topWorld(sx, sy, z)
    local pz = V3.pz
    local x, y = num(pz.topDownWorldX(sx, sy, z or 0)), num(pz.topDownWorldY(sx, sy, z or 0))
    if x == 0 and y == 0 then return nil end
    return x, y
end

-- ---- PZ3D: the camera while you are inside ----
local function camDistance(p)
    local d = p:getModData()[PZ3D_DISTANCE_KEY]
    if type(d) == "number" then return d end
    return nil
end

-- All the way out. PZ3D only scrolls its third person while it may (no window over it), and
-- writes the distance down each time it does - so the steps really taken are read back from that.
local function zoomOut(p, now)
    S.zoomAt = now
    S.zoomTries = S.zoomTries + 1
    local had = camDistance(p)
    local before = had or PZ3D_DEFAULT_DISTANCE
    local wheel = V3.pz.cameraWheel
    for _ = 1, C.PZ3D_ZOOM_STEPS do wheel(-1) end
    local after = camDistance(p)
    if after == nil then return end                       -- it did not scroll: try again later
    -- whole steps only: the last one out may have been cut short at the far limit, and giving it
    -- back in full would leave the camera nearer than the player had it
    local steps = floor((after - before) / PZ3D_STEP + 0.01)
    S.zoomHeld = math.max(0, steps)
    S.zoomTries = 99                                      -- done (also if it was out already)
end

local function zoomBack()
    local wheel = V3.pz.cameraWheel
    for _ = 1, S.zoomHeld do wheel(1) end
    S.zoomHeld = 0
end

local function pzCamera(p, now)
    local v = p:getVehicle()
    local inAircraft = v ~= nil and JVPBell47.isAircraft(v)
    local mode = S.pzMode
    if inAircraft then
        if not S.inside then
            S.inside, S.noticed, S.zoomTries, S.zoomHeld = true, false, 0, 0
        end
        if mode == 1 and C.PZ3D_THIRD_PERSON then
            V3.pz.cameraMode(2)
            S.switched = true
            if not S.noticed then
                S.noticed = true
                HaloTextHelper.addText(p, V3.NOTICE_THIRD)
                JVPBell47.log("PZ3D: first person -> third person inside the aircraft")
            end
            return                                        -- the mode is read again next tick
        end
        if mode == 2 and C.PZ3D_ZOOM_OUT and S.zoomTries < 5 and now - S.zoomAt > 1000 then
            zoomOut(p, now)
        end
    elseif S.inside then
        S.inside = false
        if S.zoomHeld > 0 and mode == 2 then zoomBack() end
        S.zoomHeld, S.zoomTries = 0, 0
        if S.switched and mode == 2 then
            V3.pz.cameraMode(1)
            JVPBell47.log("PZ3D: back to first person")
        end
        S.switched = false
    end
end

-- ---- Viewpoint: which view ----
local function cam3dView(p, dt, now)
    local mouse = V3.vp
    local x = mouse.worldX()
    local y = x ~= nil and mouse.worldY() or nil
    if x ~= nil and y ~= nil then
        S.pickX, S.pickY, S.pickAt = num(x), num(y), now
    else
        S.pickX, S.pickY = nil, nil
    end
    local core = getCore()
    if getMouseX() == floor(core:getScreenWidth() / 2) and getMouseY() == floor(core:getScreenHeight() / 2) then
        S.pinned = S.pinned + dt
    else
        S.pinned = 0
    end
    S.vp3d = S.pinned >= C.CAM3D_PINNED_SEC or now - S.pickAt < C.CAM3D_CURSOR_SEC * 1000
end

-- ---- PZ3D: the camera length, lent between ticks ----
-- OnTick: the world has updated. Every aircraft's pathfinding outline is brought up to date with
-- the real footprint first (BaseVehicle.getPoly rebuilds it from the script's extents when it is
-- stale, and PZ3D asks for it before the next tick), then the footprint takes the drawn length.
local function lend()
    if S.lent or S.pzMode == 0 then return end
    local X = JVPBell47.Collision
    if not X or not X.extents or not X.full then return end
    for _, s in pairs(R.states) do
        if not s.vehicle:isRemovedFromWorld() then s.vehicle:getPoly() end
    end
    X.extents:set(X.full[1], X.full[2], C.PZ3D_CAMERA_LENGTH)
    S.lent = true
    if JVPBell47.Lights then JVPBell47.Lights.reanchorAll() end
end

-- Before the world updates (the Runtime calls this first thing, and so does this file's own
-- OnTickEvenPaused, whichever runs first). Paused, the world does not update and nothing is lent
-- again, so it stays lent and the paused frame stays framed.
function V3.giveBack()
    if not S.lent or isGamePaused() then return end
    S.lent = false
    local X = JVPBell47.Collision
    if X and X.reapply then X.reapply() end
    if JVPBell47.Lights then JVPBell47.Lights.reanchorAll() end
end
function V3.isLent() return S.lent end

-- ---- every tick ----
local function tick()
    if isServer() then return end              -- (a client runs it too since 2026-12-05: see blocksExtraDraw)
    if not S.checked then detect() end
    if not V3.pz and not V3.vp then return end
    local now = getTimestampMs()
    local dt = S.lastMs and (now - S.lastMs) / 1000 or 0
    S.lastMs = now
    if dt < 0 or dt > 1 then dt = 0 end
    local p = getSpecificPlayer(0)
    if V3.pz then
        local mode = V3.pz.cameraMode()
        S.pzMode = type(mode) == "number" and mode or 0
        if p then pzCamera(p, now) end
        lend()
    end
    if V3.vp and p then
        local v = p:getVehicle()
        if v ~= nil and JVPBell47.isAircraft(v) then
            cam3dView(p, dt, now)
        else
            S.vp3d, S.pinned, S.pickX, S.pickY = false, 0, nil, nil
        end
    end
end

function V3.tick()
    if V3.off then return end
    local ok, err = pcall(tick)
    if not ok then
        V3.fail(err)
        pcall(V3.giveBack)
    end
end

function V3.tickEvenPaused()
    if V3.off and not S.lent then return end
    local ok, err = pcall(V3.giveBack)
    if not ok then V3.fail(err) end
end

-- One line for the F9 diagnostics.
function V3.status()
    if not S.checked then return "not checked yet" end
    if not V3.pz and not V3.vp then return "no 3D camera mod loaded" end
    return string.format("PZ3D %s mode %d  cam3d %s 3D %s pick %s  cursor %s  camera length lent %s%s",
        V3.pz and "yes" or "no", S.pzMode, V3.vp and "yes" or "no", tostring(S.vp3d),
        S.pickX and "yes" or "no", V3.aimView(), tostring(S.lent),
        V3.lastError and ("  ERROR " .. V3.lastError) or "")
end

Events.OnTick.Add(V3.tick)
Events.OnTickEvenPaused.Add(V3.tickEvenPaused)
Events.OnGameStart.Add(function() S.checked = false end)
-- (The footprint itself is put back by Collision's own OnMainMenuEnter.)
Events.OnMainMenuEnter.Add(function()
    reset()
    V3.pz, V3.vp, V3.off, V3.lastError = nil, nil, false, nil
end)

return V3
