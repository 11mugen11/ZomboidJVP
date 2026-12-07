-- The per-tick loop: finds every JVPBell47 aircraft, reads the pilot's keys, runs the
-- flight model and applies its result.
--
-- MULTIPLAYER (0.1.8 / Jay 10-12: "make them fly on servers"): each game flies only the aircraft its
-- own player is the pilot of (the driver's game moves the physics body; the game sends the rest), and
-- reports the flight's state (Net.lua). Every other aircraft it sees is OBSERVED (R.observe): kept in
-- step from those reports, never pushed. Single player flies everything, as before.
--
-- CONTROLS (the Java VX-9's layout)
--   W / S          forward / back          A / D          turn left / right
--   LEFT / RIGHT   slide left / right      UP / DOWN      climb / descend (hold UP to lift off)
--   F              search light            K              navigation map on / off
--   W on the ground with the engine off starts it (as N does)
--   F9             print a diagnostics block to console.txt
--
-- STATE. One table per aircraft, keyed by vehicle id AND checked against the vehicle object:
-- the game hands a reloaded vehicle a new object and reuses ids, so an id alone can point a new
-- aircraft at an old one's flight state. Nothing here assumes there is only one VX-9.

require "JVPBell47/Config"
require "JVPBell47/Quat"
require "JVPBell47/FlightModel"
require "JVPBell47/Physics"
require "JVPBell47/Terrain"

local C = JVPBell47.CFG
local F = JVPBell47.FlightModel
local P = JVPBell47.Physics
local num, clamp = JVPBell47.num, JVPBell47.clamp

local R = { states = {}, scanClock = 1, telemetry = true }
JVPBell47.Runtime = R

local function keyAxis(positive, negative)
    local a = 0
    if isKeyDown(positive) then a = a + 1 end
    if isKeyDown(negative) then a = a - 1 end
    return a
end

-- Keys only count while the pilot is actually flying: not typing, not in a dialog, not dead.
local function controlsAllowed(p)
    if p:isDead() then return false end
    return not JVPBell47.typing()
end

-- Height (m) and level of the highest solid floor under the aircraft, at or below it.
local function groundBelow(s, cell)
    local v, o = s.vehicle, s.obs
    local x, y = math.floor(num(v:getX())), math.floor(num(v:getY()))
    local top = math.floor(math.max(0, o.height - o.rest + 0.15) / C.Z_METRES)
    if top > 31 then top = 31 end
    for z = top, 1, -1 do
        local sq = cell:getGridSquare(x, y, z)
        if sq and sq:TreatAsSolidFloor() then return z * C.Z_METRES, z end
    end
    return 0, 0
end

-- What a reload needs to carry on: rotor speed and whether it was flying. Written only when
-- one of them has changed, so a parked aircraft costs nothing.
local function store(s)
    local m = s.model
    if s.storedRpm == m.rpm and s.storedArmed == m.armed then return end
    s.storedRpm, s.storedArmed = m.rpm, m.armed
    s.vehicle:getModData().JVPBell47 = { version = 1, rpm = m.rpm, armed = m.armed }
end

function R.state(v)
    local id = v:getId()
    local s = R.states[id]
    if s and s.vehicle == v and not v:isRemovedFromWorld() then return s end
    if s and s.vehicle ~= v then
        JVPBell47.log("id " .. tostring(id) .. " now belongs to another aircraft - fresh state")
        if JVPBell47.Lights then JVPBell47.Lights.forget(s) end
    end
    s = {
        vehicle = v, id = id, vec = Vector3f.new(),
        input = { fwd = 0, strafe = 0, yaw = 0, vertical = 0 },
        obs = { mass = C.MASS, ground = 0, rest = C.REST_HEIGHT, height = 0,
                vx = 0, vy = 0, vz = 0, wx = 0, wy = 0, wz = 0,
                fwdX = 0, fwdZ = 1, heading = 0, upY = 1, qw = 1, qx = 0, qy = 0, qz = 0,
                engine = false, health = 1 },
        groundLevel = 0,
        groundClock = 1, restClock = 0, storeClock = 0, logClock = 0,
    }
    P.observe(s, 0)
    s.model = F.new(s.obs.heading, s.obs.height)
    local saved = v:getModData().JVPBell47
    if saved then
        s.model.rpm = clamp(num(saved.rpm), 0, 1)
        -- saved in the air: carry on flying instead of dropping out of the sky
        if saved.armed == true and s.obs.height > C.REST_HEIGHT + 1 then
            s.model.armed = true
            s.model.phase = "AIRBORNE"
        end
    end
    s.wasArmed = s.model.armed
    s.lastPhase = s.model.phase
    R.states[id] = s
    JVPBell47.log("tracking aircraft id " .. tostring(id))
    return s
end

local function readInput(s, p)
    local v, u, m = s.vehicle, s.input, s.model
    u.fwd, u.strafe, u.yaw, u.vertical = 0, 0, 0, 0
    local driver = v:getDriver()
    s.hasPilot = driver ~= nil and not driver:isDead()
    s.piloting = v:isDriver(p) and not p:isDead()
    s.typing = s.piloting and not controlsAllowed(p)
    if s.piloting and not s.typing then
        u.fwd = keyAxis(Keyboard.KEY_W, Keyboard.KEY_S)
        u.yaw = keyAxis(Keyboard.KEY_D, Keyboard.KEY_A)
        u.strafe = keyAxis(Keyboard.KEY_RIGHT, Keyboard.KEY_LEFT)
        u.vertical = keyAxis(Keyboard.KEY_UP, Keyboard.KEY_DOWN)
    elseif m.armed and not s.hasPilot then
        -- nobody at the controls: set it down rather than hang there for ever
        u.vertical = -1
    end
end

-- Learn how high the body really sits when parked, so "on the ground" is measured and not
-- assumed from the script.
local function learnRest(s, dt)
    local o = s.obs
    local above = o.height - o.ground
    local still = o.vx * o.vx + o.vy * o.vy + o.vz * o.vz < 0.01
    if s.model.armed or not still or o.upY < 0.95 or above < 0.25 or above > 1.2 then
        s.restClock = 0
        return
    end
    s.restClock = s.restClock + dt
    if s.restClock > 1 then o.rest = above end
end

local function hardLanding(s, p)
    local m, o = s.model, s.obs
    if s.lastAgl and s.lastAgl > 0.2 and m.agl <= 0.2 and s.lastVy < -3 then
        local engine = s.vehicle:getPartById("Engine")
        if engine then
            local damage = math.floor(clamp((-s.lastVy - 3) * 12, 0, 80))
            if isClient() then
                -- multiplayer: part condition is the server's (Server.lua checks we are the pilot)
                if s.piloting and JVPBell47.Net then JVPBell47.Net.hardLanding(s, p, damage) end
            else
                engine:setCondition(math.max(0, engine:getCondition() - damage))
            end
            JVPBell47.log(string.format("hard landing at %.1f m/s, engine -%d", -s.lastVy, damage))
        end
    end
    s.lastAgl, s.lastVy = m.agl, o.vy
end

R._hardLanding = hardLanding         -- for tools/tests

local function telemetry(s, dt)
    local m, o, u = s.model, s.obs, s.input
    if m.armed ~= s.wasArmed then
        JVPBell47.log(string.format("%s  height %.2f  ground %.2f  rest %.2f  mass %.0f",
            m.armed and "LIFT-OFF" or "LANDED", o.height, o.ground, o.rest, o.mass))
        s.wasArmed = m.armed
    end
    if m.phase ~= s.lastPhase then
        JVPBell47.log(string.format("phase %s -> %s  agl %.2f%s", s.lastPhase, m.phase, m.agl,
            m.engineOut and "  (engine out)" or ""))
        s.lastPhase = m.phase
    end
    -- one line when a terrain climb starts, one when it has been over for a second
    local terrain = m.terrain or m.terrainSlow
    if terrain then s.terrainQuiet = 0 else s.terrainQuiet = (s.terrainQuiet or 0) + dt end
    if terrain ~= (s.lastTerrain or false) and (terrain or s.terrainQuiet > 1) then
        s.lastTerrain = terrain
        if terrain then
            JVPBell47.log(string.format("TERRAIN: building top %.1f m ahead, climbing from %.1f to %.1f%s",
                num(s.terrTop), o.height, num(o.terrainTarget),
                m.terrainSlow and string.format(", slowed to %.1f m/s", num(o.terrainSpeed)) or ""))
        else
            JVPBell47.log(string.format("TERRAIN: clear at %.1f m", o.height))
        end
    end
    if not (R.telemetry and m.armed) then return end
    s.logClock = s.logClock + dt
    if s.logClock < 0.5 then return end
    s.logClock = 0
    -- extra draws since the last line: how often the engine skipped drawing it (Presentation)
    local drawn = s.extraDraws or 0
    local extra = drawn - (s.loggedDraws or 0)
    s.loggedDraws = drawn
    JVPBell47.log(string.format(
        "T agl %.2f vy %+.2f climb %+.2f | spd %.1f v %+.1f,%+.1f | hdg %.0f want %.0f rate %+.0f | up %.3f w %+.2f,%+.2f,%+.2f | in %d,%d,%d,%d | F %.0f,%.0f,%.0f T %.0f,%.0f,%.0f | trim %+.2f dt %.4f | %s%s z%s | h %.1f ceil %.1f ter %s lim %s xd %d",
        m.agl, o.vy, m.climb, math.sqrt(o.vx * o.vx + o.vz * o.vz), o.vx, o.vz,
        math.deg(o.heading), math.deg(m.heading), math.deg(m.yawRate),
        o.upY, o.wx, o.wy, o.wz, u.fwd, u.strafe, u.yaw, u.vertical,
        m.fx, m.fy, m.fz, m.tx, m.ty, m.tz, m.trim, dt,
        m.phase, m.clear and " clear" or "", tostring(s.groundLevel),
        o.height, num(m.ceiling), s.terrTop and string.format("%.1f", s.terrTop) or "-",
        o.terrainSpeed and string.format("%.1f", o.terrainSpeed) or "-", extra))
end

-- The terrain look-ahead (Terrain.lua). An error in it switches the look-ahead off for the
-- session and leaves the aircraft flying as it did without one - never the flight loop.
local function terrain(s, cell, dt)
    if not R.terrainOff then
        local ok, err = pcall(JVPBell47.Terrain.update, s, cell, dt)
        if ok then return end
        R.terrainOff = true
        JVPBell47.log("TERRAIN ERROR, look-ahead switched off: " .. tostring(err))
    end
    local o = s.obs
    o.terrainTarget, o.terrainSpeed, o.terrainCeil = nil, nil, nil
end

function R.update(s, p, cell, dt)
    local v, m, o = s.vehicle, s.model, s.obs
    P.observe(s, dt)
    o.mass = math.max(100, num(v:getFudgedMass(), C.MASS))
    o.engine = v:isEngineRunning()
    o.health = clamp(num(v:getEngineCondition(), 100) / 100, 0, 1)
    s.groundClock = s.groundClock + dt
    if s.groundClock >= 0.2 then
        s.groundClock = 0
        o.ground, s.groundLevel = groundBelow(s, cell)
    end
    learnRest(s, dt)
    readInput(s, p)
    terrain(s, cell, dt)
    local wasArmed = m.armed
    F.step(m, o, s.input, dt)
    if m.armed then
        P.apply(s, dt)
    elseif wasArmed then
        P.reset(s)
        store(s)
    end
    if s.piloting then
        -- Shift is vanilla cruise control; an aircraft has none.
        v:setRegulator(false)
        v:setRegulatorSpeed(0)
    end
    hardLanding(s, p)
    telemetry(s, dt)
    if isClient() and s.piloting then
        if JVPBell47.Net then JVPBell47.Net.publish(s, p, dt) end
    end
    if JVPBell47.Audio then JVPBell47.Audio.update(s, dt) end
    if JVPBell47.Lights then JVPBell47.Lights.update(s, dt) end
    s.storeClock = s.storeClock + dt
    if s.storeClock >= 1 then
        s.storeClock = 0
        store(s)
    end
end

-- ---- multiplayer: an aircraft this game does not fly ----
-- Somebody else is its pilot, or nobody is. The game moves it from the network; this keeps what this
-- game's own systems read in step - its height and turn as measured (Physics.observe), engine, the
-- ground under it, and from the pilot's latest report (Net.lua): in the air, clear of the ground, phase,
-- height above the ground and rotor speed (eased toward the reported one, so the rotor turns smoothly
-- between reports). No report, or a stale one: an aircraft on the ground, its rotor following its engine.
-- Nothing is ever pushed, and its zombie noise is the pilot's game's to make.

local function easeRpm(m, target, dt)
    if m.rpm < target then
        m.rpm = math.min(target, m.rpm + dt / C.SPOOL_UP_SEC)
    else
        m.rpm = math.max(target, m.rpm - dt / C.SPOOL_DOWN_SEC)
    end
end

function R.observe(s, p, cell, dt)
    local v, m, o = s.vehicle, s.model, s.obs
    P.observe(s, dt)
    o.engine = v:isEngineRunning()
    s.groundClock = s.groundClock + dt
    if s.groundClock >= 0.2 then
        s.groundClock = 0
        o.ground, s.groundLevel = groundBelow(s, cell)
    end
    local driver = v:getDriver()
    s.hasPilot = driver ~= nil and not driver:isDead()
    s.piloting, s.typing = false, false
    local r = JVPBell47.Net and JVPBell47.Net.fresh(s, getTimestampMs()) or nil
    if r then
        m.armed, m.clear, m.phase, m.agl = r.armed, r.clear, r.phase, r.agl
        easeRpm(m, r.rpm, dt)
    else
        m.armed, m.clear, m.phase = false, false, "GROUNDED"
        m.agl = math.max(0, o.height - o.ground - o.rest)
        easeRpm(m, o.engine and 1 or 0, dt)
    end
    m.engineOut = m.armed and not o.engine
    if JVPBell47.Lights then JVPBell47.Lights.update(s, dt) end
end

-- ---- what every other system asks ----
local function lookup(v)
    if not JVPBell47.isAircraft(v) then return nil end
    local s = R.states[v:getId()]
    if s and s.vehicle == v then return s end
    return nil
end
R.lookup = lookup

function R.isAirborne(v)
    local s = lookup(v)
    return s ~= nil and s.model.armed
end
function R.isClear(v)
    local s = lookup(v)
    return s ~= nil and s.model.clear
end
function R.phase(v)
    local s = lookup(v)
    return s and s.model.phase or "GROUNDED"
end

-- The state of the aircraft the local player is sitting in, if it is one of ours.
function R.current()
    local p = getSpecificPlayer(0)
    local v = p and p:getVehicle()
    if not v or not JVPBell47.isAircraft(v) then return nil end
    return lookup(v), p, v
end

local function discover(p, cell, dt)
    local v = p:getVehicle()
    if v and JVPBell47.isAircraft(v) then R.state(v) end
    R.scanClock = R.scanClock + dt
    if R.scanClock < 1 then return end
    R.scanClock = 0
    -- IsoCell.getVehicles() is a java.util.Set: walk it with its iterator.
    local it = cell:getVehicles():iterator()
    while it:hasNext() do
        local a = it:next()
        if JVPBell47.isAircraft(a) and not a:isRemovedFromWorld() then R.state(a) end
    end
end

local function tick()
    if isServer() then return end
    -- The drawing pass borrowed each aircraft's level and square for the last frame; hand them
    -- back before the world updates (and before anything below reads them).
    if JVPBell47.Presentation then JVPBell47.Presentation.unpin() end
    -- Likewise the footprint length lent to a 3D camera mod's camera (View3D).
    if JVPBell47.View3D then JVPBell47.View3D.giveBack() end
    if isGamePaused() then return end
    local p = getSpecificPlayer(0)
    if not p then return end
    local cell = getCell()
    if not cell then return end
    local dt = num(getGameTime():getPhysicsSecondsSinceLastUpdate())
    if dt <= 0 then return end
    if dt > 0.1 then dt = 0.1 end
    discover(p, cell, dt)
    local mp = isClient()
    for id, s in pairs(R.states) do
        if s.vehicle:isRemovedFromWorld() then
            if JVPBell47.Lights then JVPBell47.Lights.forget(s) end
            R.states[id] = nil
        elseif mp and not s.vehicle:isDriver(p) then
            R.observe(s, p, cell, dt)
        else
            R.update(s, p, cell, dt)
        end
    end
    if JVPBell47.Collision then JVPBell47.Collision.update() end
end

-- An error must not stop the game, and must not repeat sixty times a second either (a debug
-- launch opens the error window for every one, caught or not). Five failed ticks in a row and
-- the flight loop switches itself off for the rest of the session.
function R.tick()
    if R.disabled then return end
    local ok, err = pcall(tick)
    if ok then
        R.failures = 0
        return
    end
    R.failures = (R.failures or 0) + 1
    if R.lastError ~= tostring(err) then
        R.lastError = tostring(err)
        JVPBell47.log("TICK ERROR: " .. R.lastError)
    end
    if R.failures >= 5 then
        R.disabled = true
        JVPBell47.log("flight loop SWITCHED OFF after repeated errors - send console.txt")
    end
end

function R.dump(s)
    local m, o = s.model, s.obs
    local v = s.vehicle
    JVPBell47.log("---- diagnostics " .. JVPBell47.VERSION .. " ----")
    JVPBell47.log(string.format("status %s  phase %s  clear %s  armed %s  rpm %.2f  engine %s  pilot %s",
        tostring(m.status), tostring(m.phase), tostring(m.clear), tostring(m.armed), m.rpm,
        tostring(o.engine), tostring(s.hasPilot)))
    JVPBell47.log(string.format("height %.3f  ground %.3f (level %d)  rest %.3f  agl %.3f  logicalZ %s",
        o.height, o.ground, s.groundLevel, o.rest, m.agl, tostring(v:getZ())))
    JVPBell47.log(string.format("velocity %.2f, %.2f, %.2f  turn %.3f, %.3f, %.3f  up.y %.3f  mass %.0f",
        o.vx, o.vy, o.vz, o.wx, o.wy, o.wz, o.upY, o.mass))
    JVPBell47.log(string.format("force %.0f, %.0f, %.0f  torque %.0f, %.0f, %.0f  scale %s",
        m.fx, m.fy, m.fz, m.tx, m.ty, m.tz, tostring(s.pushScale)))
    local X, V = JVPBell47.Collision, JVPBell47.Presentation
    JVPBell47.log(string.format("ground contacts off: %s   drawn on level %s   last error: %s   rotor: %s",
        tostring(X and X.small), tostring(s.pinLevel), tostring(R.lastError),
        s.rotorFailed and "NOT SPINNING (private part failed)" or (s.rotor and "own part" or "not started")))
    JVPBell47.log(string.format("ceiling %.2f  terrain top %s  climb to %s  speed limit %s  tiles cached %d",
        num(m.ceiling), tostring(s.terrTop), tostring(o.terrainTarget), tostring(o.terrainSpeed),
        JVPBell47.Terrain.cached))
    JVPBell47.log(string.format("render: %s   lights: %s   extra draws %s",
        tostring(V and (V.lastError or (V.disabled and "off") or "ok")),
        tostring(JVPBell47.Lights and (JVPBell47.Lights.lastError or "ok")), tostring(s.extraDraws or 0)))
    if JVPBell47.View3D then JVPBell47.log("3D view: " .. JVPBell47.View3D.status()) end
end

local function onKey(key)
    if key ~= Keyboard.KEY_F9 then return end
    local s = R.current()
    if s then R.dump(s) end
end

local function reset()
    R.states = {}
    R.scanClock = 1
    R.lastError, R.failures, R.disabled, R.terrainOff = nil, 0, false, false
end

-- OnTickEvenPaused fires before the world (and its physics step) updates, so a push queued
-- here is applied in this same frame. tick() still does nothing while the game is paused.
Events.OnTickEvenPaused.Add(R.tick)
Events.OnKeyPressed.Add(onKey)
Events.OnSave.Add(function() for _, s in pairs(R.states) do store(s) end end)
Events.OnMainMenuEnter.Add(reset)
Events.OnGameStart.Add(function()
    local info = getModInfoByID(JVPBell47.MOD_ID)
    JVPBell47.log("v" .. JVPBell47.VERSION .. " loaded from: " .. tostring(info and info:getDir()))
    if isClient() then
        JVPBell47.log("multiplayer session: this game flies the JVPBell47 its player pilots and reports it (Net.lua)")
    end
end)

return R
