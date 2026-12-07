-- The flight controller. Pure Lua: numbers in, numbers out, no game calls - so the whole thing
-- runs in a desktop Lua against a simulated rigid body (tools/tests) before it ever runs in game.
--
-- Each tick it turns what it measured (o) and what the pilot holds (u) into:
--   a force through the body's centre  - lift (straight up) and drive (horizontal)
--   a torque                           - holds the heading the pilot steers and a small lean
-- The aircraft flies on the force alone. The lean is for show and never steers it, so a badly
-- tuned attitude hold can look wrong but cannot send the aircraft somewhere else.
--
-- THE ONE FLIGHT STATE. Every other system (collisions, drawing, sound, lights, HUD, guards)
-- reads these three and never works out "is it flying?" for itself:
--   m.phase  GROUNDED  sitting on something; nothing is pushed
--            TAKEOFF   lifted off, not yet HOVER_HEIGHT up
--            AIRBORNE  flying
--            LANDING   coming down, under LANDING_HEIGHT
--   m.clear  high enough that nothing standing on the ground can touch it (with hysteresis)
--   m.engineOut  in the air with the engine stopped (autorotation)
--
-- o (observed): mass, height, ground, rest, vx, vy, vz, fwdX, fwdZ, heading, upY,
--               qw..qz (attitude), wx, wy, wz (turn rate, world axes), engine, health,
--               and from the terrain look-ahead (all optional): terrainTarget (height that
--               clears the buildings ahead), terrainSpeed (fastest that still climbs over them
--               in time), terrainCeil (a ceiling above a tall building's roof)
-- u (pilot):    fwd, strafe, yaw, vertical  each -1..1   (yaw +1 = turn right)

require "JVPBell47/Config"
require "JVPBell47/Quat"

local C = JVPBell47.CFG
local Q = JVPBell47.Quat
local clamp = JVPBell47.clamp
local abs, sqrt, min, max, rad, exp = math.abs, math.sqrt, math.min, math.max, math.rad, math.exp

local F = {}
JVPBell47.FlightModel = F

function F.new(heading, height)
    return {
        armed = false,          -- true from lift-off until it has settled back on the ground
        phase = "GROUNDED",
        clear = false,
        engineOut = false,
        rpm = 0,                -- rotor speed 0..1
        heading = heading,      -- heading the pilot has steered to (rad)
        yawRate = 0,            -- rad/s
        pitch = 0, roll = 0,    -- lean being asked for (rad)
        heightTarget = height,  -- altitude held while the collective is centred (m)
        trim = 0,               -- m/s^2 added to the hover lift
        climb = 0,              -- vertical speed being asked for (m/s)
        climbWas = 0,           -- what was asked for last tick (for the feed-forward)
        vMode = 0, vModeClock = 0, -- what the collective / engine last asked for, and for how long
        fx = 0, fy = 0, fz = 0, -- force (N): x, up, z
        tx = 0, ty = 0, tz = 0, -- torque (N m), world axes
        agl = 0,
        ceiling = height,       -- the ceiling worked out on the last tick (m)
        avoid = false,          -- the terrain look-ahead may climb / slow it this tick
        terrain = false,        -- climbing over a building ahead by itself
        terrainSlow = false,    -- held back to climb over it in time
        landClock = 0, settleClock = 0,
        perched = false,        -- held down on an edge, tilted: not landed (updateArmed)
        status = "PARKED",
    }
end

local function approach(x, target, step)
    if x < target then return min(target, x + step) end
    return max(target, x - step)
end

-- Rotor spool. Returns whether the engine is turning it. In the air with the engine stopped the
-- rotor windmills - autorotation - so it only spins down to AUTOROTATION_RPM until it is down.
local function spool(m, o, dt)
    local powered = o.engine and o.health > 0
    if powered then
        m.rpm = min(1, m.rpm + dt / C.SPOOL_UP_SEC)
    elseif m.armed then
        m.rpm = max(min(m.rpm, C.AUTOROTATION_RPM), m.rpm - dt / C.SPOOL_DOWN_SEC)
    else
        m.rpm = max(0, m.rpm - dt / C.SPOOL_DOWN_SEC)
    end
    return powered
end

local function liftOff(m, o)
    m.armed = true
    m.heading = o.heading
    m.yawRate = 0
    m.pitch, m.roll = 0, 0
    m.heightTarget = o.height
    m.trim = 0
    m.climb, m.vModeClock = 0, 0
    m.climbWas = 0
    m.landClock, m.settleClock = 0, 0
end

-- Lift-off and touchdown. The aircraft never sets itself down: it lands only while the pilot
-- holds the collective down (the runtime holds it down for an aircraft nobody is flying), or
-- when the engine has stopped and it has come down on its own.
local function updateArmed(m, o, u, dt, powered)
    if not m.armed then
        if u.vertical > 0 and powered and m.rpm >= C.RPM_READY and o.upY >= C.TIP_LIMIT then
            liftOff(m, o)
        end
        return
    end
    local slow = o.vx * o.vx + o.vz * o.vz < 0.25
    local down = m.agl < 0.15 and abs(o.vy) < 0.6 and (u.vertical < 0 or not powered)
    if down then m.landClock = m.landClock + dt else m.landClock = 0 end
    -- Held down but going nowhere: it is sitting on something that is not the floor below
    -- (a car roof, a ledge). That is a landing too - if it sits LEVEL on it. 10-17 (Jay, AH-64: "landing weird ...
    -- while i had alt something made me tip"): 1.75-2.45 m up over a parking lot it hung on a fence or wall top (in
    -- PZ's physics a wall square is a whole storey high, 2.45 m, whatever is drawn), tilted 14 degrees, and was
    -- counted landed there - ground mode, nothing holding it level - and stayed perched on it. Tilted past
    -- PERCH_LEVEL it is perched on an edge, not landed: it flies on and the panel says so (m.perched). With the engine
    -- stopped it settles wherever it is, as before.
    local stuck = (u.vertical < 0 or not powered) and abs(o.vy) < 0.15 and slow
    m.perched = stuck and powered and o.upY < C.PERCH_LEVEL and m.agl > 0.3
    if stuck and (o.upY >= C.PERCH_LEVEL or not powered) then m.settleClock = m.settleClock + dt else m.settleClock = 0 end
    if m.landClock > C.LAND_SECONDS or m.settleClock > 1.5 then
        m.armed = false
        m.yawRate = 0
        m.heightTarget = o.height
    end
end

-- The flight phase, from the flight model's own state - never guessed from height alone, so an
-- aircraft parked on a roof is GROUNDED and one hovering a metre up is not.
local function updatePhase(m, u, powered)
    if not m.armed then
        m.phase, m.clear, m.engineOut = "GROUNDED", false, false
        return
    end
    local p = m.phase
    if p == "GROUNDED" then p = "TAKEOFF" end
    if p == "TAKEOFF" and m.agl >= C.HOVER_HEIGHT then p = "AIRBORNE" end
    if p == "AIRBORNE" and m.agl < C.LANDING_HEIGHT and (u.vertical < 0 or not powered) then
        p = "LANDING"
    end
    if p == "LANDING" and m.agl >= C.HOVER_HEIGHT + 0.3 then p = "AIRBORNE" end
    m.phase = p
    if m.clear then
        m.clear = m.agl > C.CLEAR_EXIT
    else
        m.clear = m.agl > C.CLEAR_HEIGHT
    end
    m.engineOut = not powered
end

-- Fastest it may go this close to the ground. Full speed needs a few metres of air under it;
-- by touchdown it is down to a crawl. A helicopter that meets the ground at speed digs its
-- rails in and goes over, and a vehicle standing on its nose is a crash in this engine.
local function speedLimit(agl)
    return C.LOW_SPEED + (C.SPEED_CAP - C.LOW_SPEED) * clamp((agl - 0.5) / C.LOW_BAND, 0, 1)
end

-- Vertical speed to ask for, then the lift (m/s^2) that gets it.
local function vertical(m, o, u, dt, powered)
    local ceiling = o.ground + o.rest + (((isClient ~= nil and isClient()) or (isServer ~= nil and isServer())) and C.CEILING_SERVER or C.CEILING)   -- 17 m on a server
    if m.avoid and o.terrainCeil and o.terrainCeil > ceiling then ceiling = o.terrainCeil end
    m.ceiling = ceiling
    local climb
    if not powered then
        -- Autorotation: whatever is held, it comes down at a steady, survivable rate that eases
        -- off over the last two metres (the flare). The pilot still steers and slows it.
        climb = -C.ENGINE_OUT_DESCENT * clamp(m.agl / 2, 0.35, 1)
    elseif u.vertical > 0 then
        climb = C.CLIMB_RATE * u.vertical * clamp((ceiling - o.height) / 3, 0, 1)
    elseif u.vertical < 0 then
        -- full rate up high; near the ground 0.2.3's approach, easing off to a gentle touchdown
        local low = C.DESCEND_LOW_RATE * clamp(m.agl / C.DESCEND_EASE, C.DESCEND_MIN, 1)
        -- braking evenly at DESCEND_DECEL from the full rate down to DESCEND_FAST_FROM
        local fast = 0
        if m.agl > C.DESCEND_FAST_FROM then
            fast = min(C.DESCEND_RATE, sqrt(2 * C.DESCEND_DECEL * (m.agl - C.DESCEND_FAST_FROM)))
        end
        climb = max(low, fast) * u.vertical
        -- Too fast for this height: hold the height until the speed has come off. It never
        -- reaches the ground faster than the crawl it is allowed there.
        local speed = sqrt(o.vx * o.vx + o.vz * o.vz)
        climb = climb * clamp(1 - (speed - speedLimit(m.agl)), 0, 1)
    end
    if climb then
        -- Follow the aircraft, a little ahead of it, so letting go stops it there - but never
        -- lower than a low hover: letting go of DOWN must not finish the landing by itself.
        m.heightTarget = max(o.height + o.vy * 0.35, o.ground + o.rest + C.HOVER_FLOOR)
    else
        climb = clamp((m.heightTarget - o.height) * C.KH_HOLD, -2, 2)
    end
    -- A building ahead sticks up above it: go over, at the full climb rate, and stay up there
    -- once over (it never comes down by itself, any more than it lands by itself).
    m.terrain = false
    local target = m.avoid and o.terrainTarget
    if target then
        if m.heightTarget < target then m.heightTarget = target end
        if o.height < target then
            -- full rate until the last 1.5 m, then easing into the height hold (no overshoot)
            climb = max(climb, C.CLIMB_RATE * clamp((target - o.height) / 1.5, 0, 1))
            m.terrain = target - o.height > 0.3
        end
    end
    if m.heightTarget > ceiling then m.heightTarget = ceiling end
    if o.height > ceiling then
        climb = min(climb, clamp((ceiling - o.height) * 0.85, -2, 0))
    end
    m.climb = climb
    -- Feed-forward: while the collective shapes the vertical speed (braking into the landing,
    -- easing off a climb) ask the lift for that change of speed at once instead of waiting for a
    -- speed error to build. 0.21.0 had none: braking from 3 m/s the lift lagged, the trim took the
    -- lag for a heavy body (+0.87), and the last metre stalled at 0.6 m and floated back up when DOWN
    -- was let go (Jay: "landing the last few feet seem glitchy"). The height hold (collective
    -- centred) is left as it was.
    local ff = 0
    if u.vertical ~= 0 and powered then
        ff = clamp((climb - m.climbWas) / max(dt, 1e-4), -C.CLIMB_FF_MAX, C.CLIMB_FF_MAX)
    end
    m.climbWas = climb

    local short = climb - o.vy
    local want = C.GRAVITY + m.trim + C.KV_VERTICAL * short + ff
    local most
    if powered then
        most = C.GRAVITY * C.LIFT_MARGIN * m.rpm * m.rpm * (0.45 + 0.55 * clamp(o.health, 0, 1))
    else
        most = C.GRAVITY * C.AUTOROTATION_LIFT
    end
    local lift = clamp(want, 0, most)
    -- Trim: a steady shortfall in vertical speed means the hover lift is off (the body weighs
    -- more or less than the game says, say), so lean on it until the shortfall is gone. Only
    -- while the shortfall is small, only while the rotor can deliver it, and not for a moment
    -- after the collective or the engine changes what is asked - otherwise it soaks up that
    -- change and spends seconds unwinding it (an engine-out descent ran at 1.3 m/s, not 0.94).
    local mode = (not powered) and 2 or (u.vertical > 0 and 1 or (u.vertical < 0 and -1 or 0))
    if mode ~= m.vMode then
        m.vMode, m.vModeClock = mode, 0
    else
        m.vModeClock = m.vModeClock + dt
    end
    if m.agl > 0.3 and lift == want and abs(short) < 1.5 and m.vModeClock > 0.8 then
        m.trim = clamp(m.trim + C.KI_TRIM * short * dt, -C.TRIM_MAX, C.TRIM_MAX)
    end
    return lift
end

-- One axis of the speed hold: acceleration toward the speed asked for. Speeding up takes
-- rotor power and clear air (`power`, 0..1); slowing down is always available at full strength,
-- so it can still stop when it is skimming the ground or the rotor is winding down.
local function drive(target, speed, power)
    if target ~= 0 and (target > 0) == (speed >= 0) and abs(target) > abs(speed) then
        return clamp(C.KV_DRIVE * (target - speed), -C.ACCEL, C.ACCEL) * power
    end
    return clamp(C.KV_DRIVE * (target - speed), -C.DECEL, C.DECEL)
end

-- Steering: D / yaw +1 turns right, and a right turn is a FALLING heading in this frame
-- (heading = atan2(nose.x, nose.z); the Java VX-9 found the same sign in flight).
-- A turn builds at YAW_ACCEL and is let go of at YAW_DECEL, as on the Java VX-9.
local function steer(m, o, u, dt, air)
    local target = -u.yaw * rad(C.YAW_RATE) * air
    if C.INVERT_YAW then target = -target end
    local building = target ~= 0 and (target > 0) == (m.yawRate >= 0) and abs(target) > abs(m.yawRate)
    m.yawRate = approach(m.yawRate, target, rad(building and C.YAW_ACCEL or C.YAW_DECEL) * dt)
    m.heading = Q.wrap(m.heading + m.yawRate * dt)
    -- Never let the heading asked for run far ahead of the real nose (a knock, a slow body):
    -- it would unwind as a spin later.
    local lead = Q.wrap(m.heading - o.heading)
    if lead > 0.6 then m.heading = Q.wrap(o.heading + 0.6) end
    if lead < -0.6 then m.heading = Q.wrap(o.heading - 0.6) end
end

-- Horizontal acceleration (world x, z) from the pilot's speed demand, measured along the REAL
-- nose so W always goes where the nose points.
local function horizontal(m, o, u, dt, air, power)
    local fX, fZ = o.fwdX, o.fwdZ
    local rX, rZ = -fZ, fX                      -- the aircraft's right
    if C.INVERT_STRAFE then rX, rZ = fZ, -fX end
    local vF = o.vx * fX + o.vz * fZ
    local vR = o.vx * rX + o.vz * rZ
    local tF = u.fwd * C.FWD_SPEED
    -- 10-14 (Jay: "reverse should not be option for aircraft while in air"): S backs it up only while it is
    -- on (or just off) the ground - fading out as it lifts (air 0 -> 1 by ~0.85 m); in the air S asks for no
    -- forward speed at all, so it brakes to a hover and never flies tail first.
    if u.fwd < 0 then tF = u.fwd * C.BACK_SPEED * (1 - air) end
    local tR = u.strafe * C.STRAFE_SPEED
    local both, most = sqrt(tF * tF + tR * tR), speedLimit(m.agl)
    -- Cannot climb over the building ahead in time at this speed: slow down until it can.
    m.terrainSlow = false
    if m.avoid and o.terrainSpeed and o.terrainSpeed < most then
        most = max(o.terrainSpeed, 0)
        m.terrainSlow = true
    end
    if both > most then tF, tR = tF * most / both, tR * most / both end

    local aF, aR = drive(tF, vF, power), drive(tR, vR, power)
    local ax = aF * fX + aR * rX
    local az = aF * fZ + aR * rZ
    -- Carry the speed round with the nose in a turn: the rate a vector of this size swings at.
    ax = ax + C.TURN_CARRY * m.yawRate * o.vz
    az = az - C.TURN_CARRY * m.yawRate * o.vx
    -- Over the limit for this height (it came down faster than it slowed down): brake hard,
    -- straight against the way it is going.
    local speed = sqrt(o.vx * o.vx + o.vz * o.vz)
    if speed > most then
        local brake = min(C.DECEL, (speed - most) * C.KV_OVERSPEED)
        ax, az = ax - brake * o.vx / speed, az - brake * o.vz / speed
    end
    local size = sqrt(ax * ax + az * az)
    if size > C.ACCEL_LIMIT then ax, az = ax * C.ACCEL_LIMIT / size, az * C.ACCEL_LIMIT / size end

    -- The lean that goes with it. Pitch positive = nose down, roll positive = right side down.
    local pitch = clamp(aF / C.ACCEL, -1, 1) * rad(C.LEAN_PITCH)
    local roll = clamp(aR / C.ACCEL, -1, 1) * rad(C.LEAN_ROLL)
    if C.INVERT_STRAFE then roll = -roll end
    if C.INVERT_LEAN then pitch, roll = -pitch, -roll end
    -- into the turn: a right turn (falling heading) leans right
    roll = roll - clamp(m.yawRate / rad(C.YAW_RATE), -1, 1) * clamp(vF / 10, -1, 1) * rad(C.LEAN_TURN)
    local k = 1 - exp(-dt / C.LEAN_TAU)
    m.pitch = m.pitch + (pitch * air - m.pitch) * k
    m.roll = m.roll + (roll * air - m.roll) * k
    return ax, az
end

-- Torque (world axes) that turns the body toward the heading and lean asked for.
-- A plain spring and damper per body axis, limited to a fixed angular acceleration.
local function attitude(m, o, authority)
    local dw, dx, dy, dz = Q.fromYawPitchRoll(m.heading, m.pitch, m.roll)
    local cw, cx, cy, cz = Q.conj(o.qw, o.qx, o.qy, o.qz)
    -- what is left to turn, and the turn rates, all in the body's own axes
    local ex, ey, ez = Q.rotationVector(Q.mul(cw, cx, cy, cz, dw, dx, dy, dz))
    local wx, wy, wz = Q.rotate(cw, cx, cy, cz, o.wx, o.wy, o.wz)
    local rx, ry, rz = Q.rotate(cw, cx, cy, cz, 0, m.yawRate, 0)
    local lim, ylim = C.ATT_ACCEL_MAX, C.YAW_ACCEL_MAX
    local ax = clamp(C.KP_ATT * ex + C.KD_ATT * (rx - wx), -lim, lim)
    local ay = clamp(C.KP_ATT * ey + C.KD_ATT * (ry - wy), -ylim, ylim)
    local az = clamp(C.KP_ATT * ez + C.KD_ATT * (rz - wz), -lim, lim)
    local k = o.mass * authority
    return Q.rotate(o.qw, o.qx, o.qy, o.qz,
        ax * C.INERTIA[1] * k, ay * C.INERTIA[2] * k, az * C.INERTIA[3] * k)
end

F._attitude = attitude      -- for tools/tests

local function describe(m, o, u, powered)
    if not powered then return "ENGINE OUT" end
    if m.phase == "TAKEOFF" then return "LIFTING" end
    if m.phase == "LANDING" then return "LANDING" end
    if m.terrain or m.terrainSlow then return "TERRAIN CLIMB" end
    if o.height >= m.ceiling - 0.4 and u.vertical >= 0 then return "CEILING" end
    if u.vertical > 0 then return "CLIMBING" end
    if u.vertical < 0 then return "DESCENDING" end
    return "ALTITUDE HOLD"
end

function F.step(m, o, u, dt)
    dt = clamp(dt, 0, 0.1)
    local powered = spool(m, o, dt)
    m.agl = o.height - o.ground - o.rest
    updateArmed(m, o, u, dt, powered)
    updatePhase(m, u, powered)
    -- The terrain look-ahead acts only in proper flight, with the engine to climb on, and never
    -- against a pilot holding the collective down.
    m.avoid = C.TERRAIN_AVOID and m.phase == "AIRBORNE" and powered and u.vertical >= 0
    if not m.avoid then m.terrain, m.terrainSlow = false, false end
    if not m.armed then
        m.fx, m.fy, m.fz = 0, 0, 0
        m.tx, m.ty, m.tz = 0, 0, 0
        m.pitch, m.roll, m.climb = 0, 0, 0
        m.heading = o.heading
        if not powered then
            m.status = m.rpm > 0.02 and "ROTOR STOPPING" or "PARKED"
        elseif m.rpm < C.RPM_READY then
            m.status = "ROTOR SPOOLING UP"
        else
            m.status = "READY"
        end
        return m
    end
    -- 0 on the ground, 1 once it is clear: nothing drives or twists it against the ground.
    local air = clamp((m.agl - 0.05) / 0.8, 0, 1)
    local rotor = clamp(m.rpm * m.rpm, 0, 1)
    steer(m, o, u, dt, air)
    local ax, az = horizontal(m, o, u, dt, air, air * rotor)
    local lift = vertical(m, o, u, dt, powered)
    m.fx, m.fy, m.fz = ax * o.mass, lift * o.mass, az * o.mass
    -- The attitude hold lets go on the ground - unless it is still moving: a body sliding on
    -- its rails is exactly the one that must be held level. In autorotation the windmilling
    -- rotor still holds it level.
    local moving = clamp(sqrt(o.vx * o.vx + o.vz * o.vz) / 3, 0, 1)
    m.tx, m.ty, m.tz = attitude(m, o, max(air, moving) * max(rotor, powered and 0 or 0.5))
    m.status = describe(m, o, u, powered)
    return m
end

return F
