require "Cessna172/C172Variants"
require "Cessna172/C172Phys"
require "Cessna172/C172Parking"
require "Cessna172/C172Altitude"
require "Cessna172/C172Util"
--[[
    C172Floatplane - the blue Cessna's amphibious floats on water.

    WHY IT IS NOT JUST "LAND ON THE LAKE". The game gives every water tile a solid collision block
    for vehicles (IsoChunk.calcPhysics makes a Solid shape of any "solidtrans" square, and the water
    tiles are solidtrans) - a lake is a field of invisible one-storey blocks. A body the physics
    library is simulating can neither roll onto it nor come down onto it. So while this aircraft is
    on, entering or leaving water it is held STATIC and moved by this file, with the same calls the
    parking brake uses to pin an aircraft (C172Phys.setPose). On land it is an ordinary Cessna on
    its float wheels, and in the air an ordinary Cessna.

    The flight controller (C172Flight.onTick) calls tick() every frame for the aircraft the local
    player is flying. st.afloat is this file's state; st.mode stays "GROUND" the whole time it is on
    the water, so the HUD, the door and the multiplayer flight state all treat a floating aircraft
    as one that is down.

    PHASES (st.afloat.phase)
      ALIGHT   the last metres of an approach: carried down to the surface at the approach's own
               speed and heading
      SURFACE  on the water AND on the strip of shore beside it. W power, S slow / back up, A and D
               steer. One set of rules whichever way it is going and however fast: the body rides
               at float height over water and at wheel height over ground, blended by how much of
               the float length is over each, so running up a shore, backing onto one, rolling off
               one into the water and a landing run that reaches the bank are all the same motion.
               It is handed back to the wheels only once it is wholly on ground and clear of the
               water's collision blocks, and taken from them as soon as it heads for water.
      LIFTOFF  off the step and climbing until the airframe is clear, then handed to the flight model

    Stopped with no power it drops anchor: the Cessna's own parking brake, set by this file, holds
    it there with nobody aboard and across a save. W with the engine running weighs it.

    Only Base.Cessna172Blue (C172Variants.floats). Every other Cessna returns from tick() at once.
]]

C172Floatplane = {}
local F, P, V = C172Floatplane, C172Phys, C172Variants
local sin, cos, abs, max, min = math.sin, math.cos, math.abs, math.max, math.min

F.T = {
    SPLASH_BODY_H   = 3.9,    -- m; a descending floatplane over water this low is carried the rest of the way
    CLEAR_BODY_H    = 4.0,    -- m; a water takeoff is handed to the flight model at this body height
    SINK_MAX        = 1.6,    -- m/s; alighting
    CLIMB           = 2.2,    -- m/s; lift-off
    RAMP            = 0.9,    -- m/s; slowest body height change between float and wheel height
    RAMP_PER_MS     = 0.5,    -- ... and this much faster per m/s of speed, so a fast shore crossing keeps up
    ACCEL           = 1.9,    -- m/s^2 at full power
    DRAG_C          = 0.45,   -- m/s^2 on water, plus
    DRAG_K          = 0.55,   -- 1/s x speed: the floats stop it within a few lengths
    BRAKE           = 2.2,    -- m/s^2 extra on water with S held
    LAND_DRAG       = 0.6,    -- m/s^2 rolling on the shore strip
    LAND_BRAKE      = 3.5,    -- m/s^2 extra there with S held
    REVERSE_MS      = 1.4,    -- m/s backing up with S (engine running)
    TURN_SLOW_DEG   = 38,     -- deg/s at taxi speed
    TURN_FAST_DEG   = 13,     -- deg/s near takeoff speed
    BOW_M           = 1.75,   -- m ahead of the centre: the float bows
    STERN_M         = 1.75,   -- m behind it
    SIDE_M          = 1.2,    -- m either side: the collision box's half width and a margin
    ENTER_M         = 2.3,    -- water this far along its path takes a taxiing floatplane off its wheels
    ENTER_PER_MS    = 0.12,   -- ... looking this much further per m/s
    EXIT_M          = 2.8,    -- no water within this of the centre, fore and aft, before it goes back on them
    ANCHOR_SEC      = 1.0,    -- stopped this long with no power: anchor
    ANCHOR_RETRY_SEC = 3.0,
    PLANE_RISE_M    = 0.10,   -- the floats ride higher on the step
    PLANE_PITCH     = 0.035,  -- rad nose-up on the step
    LIFT_PITCH      = 0.09,   -- rad nose-up leaving the water
    BOB_M           = 0.018,  -- m
}
local T = F.T

local function floatH(v, spec)      -- body height afloat, m above the water (level 0)
    return spec.draftY * P.num(v:getScript():getModelScale(), 2.1)
end
local function wheelH(v)            -- body height standing on the float wheels
    return P.restingHeight(v, 0) + 0.02
end

local function headingOf(v)
    local fx, fy = P.forward(v)
    if fx * fx + fy * fy < 0.04 then return nil end
    return P.atan2(fx, fy)
end

local function parked(v) return C172Parking.isParked(v) end

-- While this file is MOVING the aircraft its body is static, so to the parking brake it looks
-- stopped and it would anchor itself in the middle of a landing run. The saved flight state reads
-- "WATER" for as long as it is under way (the brake treats anything but "GROUND" as flying) and
-- "GROUND" once it lies still, which is also what lets the brake anchor it.
-- MULTIPLAYER: the server decides the parking brake from ITS copy of that state, which it only
-- gets from the flight update this client sends - so the same answer is published (env.publish,
-- throttled to twice a second; "AIR" is the mode name the server accepts for "not down").
local function underWay(v, moving, env, st)
    C172Util.setFlightState(v, 0, moving and "WATER" or "GROUND")
    if env and st and env.publish then env.publish(v, st, moving and "AIR" or "GROUND") end
end

-- Water under the centre, the bows and the sterns (true / false / nil = not loaded).
local function probes(x, y, fx, fy)
    return P.isWater(x, y),
           P.isWater(x + fx * T.BOW_M, y + fy * T.BOW_M),
           P.isWater(x - fx * T.STERN_M, y - fy * T.STERN_M)
end

-- The body height that fits what is under it: float height over water, wheel height over ground,
-- in between by how much of the float length is on each.
local function fitH(v, fh, c, b, s)
    local dry = (c == false and 1 or 0) + (b == false and 1 or 0) + (s == false and 1 or 0)
    return fh + (wheelH(v) - fh) * dry / 3
end

-- Put the aircraft where the float state says it is.
local function pose(v, a)
    P.setPose(v, a.x, a.y, a.h + (a.bob or 0), a.heading, a.pitch or 0)
end

local function begin(v, st, phase, speed)
    local a = {
        phase = phase,
        x = v:getX(), y = v:getY(),
        h = P.c172GetBodyHeight(v) or 0,
        heading = headingOf(v) or st.heading or 0,
        v = speed or 0, pitch = 0, t = 0,
    }
    st.afloat = a
    st.rollout = nil
    -- the wheels stay out of the physics while this file moves the aircraft
    if P.c172SetTiresRemoved(v, true) then st.tiresRemoved = true end
    F.current = v
    F.orphans[v] = nil
    P.afloat[v:getId()] = v
    return a
end

-- Back onto the float wheels, rolling (either way) at the speed it had.
local function toWheels(v, st, a, env, why)
    a.h = wheelH(v)
    a.pitch, a.bob = 0, 0
    pose(v, a)
    if P.c172SetTiresRemoved(v, false) then st.tiresRemoved = false end
    underWay(v, false, env, st)
    P.kick(v, sin(a.heading) * a.v, cos(a.heading) * a.v)
    st.afloat = nil
    st.groundSurfaceH = 0
    st.touchdownAt = nil
    P.afloat[v:getId()] = nil
    if F.current == v then F.current = nil end
    env.log(("floatplane: on the wheels (%s, %.0f km/h)"):format(tostring(why), a.v * 3.6))
end

-- Clear of the water and flying.
local function toFlight(v, st, a, cfg, env, spec)
    a.bob = 0
    pose(v, a)
    P.kick(v, sin(a.heading) * a.v, cos(a.heading) * a.v)
    st.afloat = nil
    st.groundSurfaceH = 0
    P.afloat[v:getId()] = nil
    if F.current == v then F.current = nil end
    env.enterAirMode(v, st, a.v * 3.6, cfg)
    -- the flight model measures from where the airframe rests on its gear, not from the height
    -- it was handed over at (4.0 m)
    st.gearDatum = min(P.restingHeight(v, 0), spec.gearDatumMax)
    C172Altitude.resync(st, a.h, env.TUNE)
    env.log(("floatplane: off the water at %.0f km/h"):format(a.v * 3.6))
end

local function mayFly()
    if C172Aviation and C172Aviation.canFly then
        local ok = C172Aviation.canFly(getPlayer())
        return ok ~= false
    end
    return true
end

-- One frame on, into or out of the water. Returns false when the aircraft went back to its wheels
-- or to the flight model (the caller's normal paths run again from the next tick).
local function update(v, st, cfg, dt, env, spec, thrust, engineOn)
    local a = st.afloat
    local now = env.nowSec()
    local player = getPlayer()
    local fh = floatH(v, spec)
    local vTO = env.takeoffKmh(cfg) / 3.6
    dt = max(0, min(dt or 0.016, 0.1))
    a.t = a.t + dt
    st.airSpeed = abs(a.v) * 3.6
    st.groundSurfaceH = 0

    -- AT ANCHOR: the parking brake holds the aircraft; this file only waits for power.
    if a.phase == "SURFACE" and parked(v) then
        underWay(v, false, env, st)
        a.x, a.y = v:getX(), v:getY()
        a.v = 0
        if thrust and engineOn then
            C172Parking.request(player, v, false)
            a.stoppedAt, a.anchorAskedAt = nil, now
        end
        return true
    end

    local slow = env.keyDown(env.S_KEY)
    local power = thrust and engineOn

    -- power, drag, brake: one rule on the water and on the shore strip, forwards and backwards
    if a.phase == "SURFACE" or a.phase == "LIFTOFF" then
        if power then
            a.v = min(vTO * 1.15, a.v + T.ACCEL * dt)
        else
            local wet = P.isWater(a.x, a.y) ~= false
            local drag = wet and (T.DRAG_C + T.DRAG_K * abs(a.v)) or T.LAND_DRAG
            if slow then drag = drag + (wet and T.BRAKE or T.LAND_BRAKE) end
            drag = drag * dt
            if a.v > 0 then a.v = max(0, a.v - drag) elseif a.v < 0 then a.v = min(0, a.v + drag) end
            if slow and engineOn and a.v <= 0 and a.phase == "SURFACE" then a.v = -T.REVERSE_MS end
        end
    elseif a.h <= fh + 0.25 then
        -- alighting, floats in the water
        local drag = (T.DRAG_C + T.DRAG_K * abs(a.v)) * dt
        a.v = max(0, a.v - drag)
    end

    -- steering
    if a.phase ~= "ALIGHT" and (engineOn or abs(a.v) > 0.5) then
        local turn = (env.keyDown(env.D_KEY) and 1 or 0) - (env.keyDown(env.A_KEY) and 1 or 0)
        if turn ~= 0 then
            local k = min(1, abs(a.v) / max(vTO, 1))
            local rate = math.rad(T.TURN_SLOW_DEG + (T.TURN_FAST_DEG - T.TURN_SLOW_DEG) * k)
            -- a right turn is a falling heading; backing up, the same key swings the tail instead
            a.heading = a.heading - turn * rate * dt * (a.v < 0 and -1 or 1)
        end
    end

    -- where this frame would take it, and what is under it there
    local fx, fy = sin(a.heading), cos(a.heading)
    local nx, ny = a.x + fx * a.v * dt, a.y + fy * a.v * dt
    local c, b, s = probes(nx, ny, fx, fy)

    if a.phase == "ALIGHT" then
        local target = fitH(v, fh, c, b, s)
        local sink = min(T.SINK_MAX, 0.9 * (a.h - target) + 0.25)
        a.h = max(target, a.h - sink * dt)
        a.pitch = T.PLANE_PITCH
        a.x, a.y = nx, ny
        if a.h <= target + 0.001 then
            a.phase = "SURFACE"
            st.touchdownAt = now
            env.log(("floatplane: down at %.0f km/h"):format(a.v * 3.6))
        end

    elseif a.phase == "SURFACE" then
        -- the leading end (bows going ahead, sterns backing up) stops at the edge of the loaded
        -- map and at anything solid standing on the shore; open ground and open water are free
        if a.v ~= 0 then
            local d = (a.v > 0) and T.BOW_M or -T.STERN_M
            local lead = b
            if a.v < 0 then lead = s end
            if lead == nil or (lead == false and P.isShoreBlocked(nx + fx * d, ny + fy * d)) then
                a.v = 0
                c, b, s = probes(a.x, a.y, fx, fy)
            else
                a.x, a.y = nx, ny
            end
        end
        local allWet = (c == true and b == true and s == true)
        local k = min(1, abs(a.v) / max(vTO, 1))
        local want = fitH(v, fh, c, b, s) + (allWet and T.PLANE_RISE_M * k or 0)
        local rate = (T.RAMP + T.RAMP_PER_MS * abs(a.v)) * dt
        a.h = a.h + max(-rate, min(rate, want - a.h))
        a.pitch = allWet and T.PLANE_PITCH * k or 0
        a.bob = allWet and T.BOB_M * sin(a.t * 1.7) * (1 - k) or 0

        if c == false and b == false and s == false and abs(a.h - wheelH(v)) < 0.04
           and P.isWater(a.x + fx * T.EXIT_M, a.y + fy * T.EXIT_M) == false
           and P.isWater(a.x - fx * T.EXIT_M, a.y - fy * T.EXIT_M) == false
           and P.isWater(a.x + fy * T.SIDE_M, a.y - fx * T.SIDE_M) == false
           and P.isWater(a.x - fy * T.SIDE_M, a.y + fx * T.SIDE_M) == false then
            -- wholly on ground and clear of the water's blocks: the wheels have it
            toWheels(v, st, a, env, "ashore"); return false
        end

        if power and a.v >= vTO and c == true and mayFly() then
            a.phase = "LIFTOFF"
        elseif abs(a.v) < 0.05 and not power and not slow then
            -- stopped: anchor (the parking brake; it asks the server in multiplayer)
            a.stoppedAt = a.stoppedAt or now
            if now - a.stoppedAt >= T.ANCHOR_SEC and now - (a.anchorAskedAt or -99) >= T.ANCHOR_RETRY_SEC then
                a.anchorAskedAt = now
                a.bob = 0
                pose(v, a)
                underWay(v, false, env, st)
                C172Parking.request(player, v, true)
                return true
            end
        else
            a.stoppedAt = nil
        end

    elseif a.phase == "LIFTOFF" then
        a.x, a.y = nx, ny
        a.h = a.h + T.CLIMB * dt
        a.pitch = min(T.LIFT_PITCH, (a.pitch or 0) + 0.25 * dt)
        a.bob = 0
        if a.h >= T.CLEAR_BODY_H then
            toFlight(v, st, a, cfg, env, spec); return false
        end
    end

    underWay(v, not (a.phase == "SURFACE" and abs(a.v) < 0.05 and not power), env, st)
    pose(v, a)
    return true
end

-- Called by C172Flight.onTick for the aircraft the local player is flying, before its own flight
-- and ground paths. true = this file moved the aircraft this tick.
function F.tick(v, st, cfg, dt, env, thrust, engineOn)
    local spec = V.floatSpec(v)
    if not (spec and env) then return false end

    if st.afloat then
        if st.isAirborne then st.afloat = nil; P.afloat[v:getId()] = nil; return false end     -- (a recovery put it back in the air)
        return update(v, st, cfg, dt, env, spec, thrust, engineOn)
    end

    local x, y = v:getX(), v:getY()
    local h = P.c172GetBodyHeight(v)
    if not h then return false end

    if st.isAirborne then
        -- coming down over water: take it before the airframe reaches the water tiles' blocks
        if st.mode ~= "TAKEOFF" and h <= T.SPLASH_BODY_H and (st.lastTargetH or h) < h - 0.02
           and P.isWater(x, y) == true then
            local vx, _, vy = P.velocity(v)
            local speed = math.sqrt(vx * vx + vy * vy)
            local heading = (speed > 2) and P.atan2(vx, vy) or headingOf(v) or st.heading or 0
            env.enterGroundMode(v, st, "floatplane alighting on water")
            local a = begin(v, st, "ALIGHT", speed)
            a.h, a.heading = h, heading
            return update(v, st, cfg, dt, env, spec, thrust, engineOn)
        end
        return false
    end
    if h >= T.SPLASH_BODY_H then return false end

    local heading = headingOf(v)
    if not heading then return false end
    local fx, fy = sin(heading), cos(heading)
    local vx, _, vy = P.velocity(v)
    local along = vx * fx + vy * fy            -- m/s along the nose; negative = rolling backwards

    -- already over water: boarded at anchor, loaded from a save, or nosed / backed up to the edge
    local c, b, s = probes(x, y, fx, fy)
    if c == true or b == true or s == true then
        local a = begin(v, st, "SURFACE", parked(v) and 0 or along)
        a.heading = heading
        local fit = fitH(v, floatH(v, spec), c, b, s)
        if abs(a.h - fit) > 0.6 then a.h = fit end
        env.log("floatplane: off the wheels (at the water)")
        return update(v, st, cfg, dt, env, spec, thrust, engineOn)
    end

    -- on the wheels and heading for water, forwards or backwards, at any speed: take it before the
    -- collision box reaches the water's blocks
    if not parked(v) then
        local back = env.keyDown(env.S_KEY)
        local dir = 0
        if along > 0.4 or (thrust and engineOn and along > -0.4) then dir = 1
        elseif along < -0.4 or (back and engineOn and along < 0.4) then dir = -1 end
        if dir ~= 0 then
            local reach = (T.ENTER_M + T.ENTER_PER_MS * abs(along)) * dir
            if P.isWater(x + fx * reach, y + fy * reach) == true then
                local a = begin(v, st, "SURFACE", along)
                a.heading = heading
                env.log(("floatplane: off the wheels (%s toward the water, %.0f km/h)")
                    :format(dir > 0 and "ahead" or "astern", along * 3.6))
                return update(v, st, cfg, dt, env, spec, thrust, engineOn)
            end
        end
    end
    return false
end

-- Under way on the water or the shore strip (the local pilot's aircraft only): nobody gets out
-- then. Left moving with nobody at the controls it would have no anchor, and on a server the
-- game would start simulating it in the middle of the water's collision blocks.
function F.isUnderWay(v)
    local st = C172Flight and C172Flight.getState and C172Flight.getState(v)
    local a = st and st.afloat
    return a ~= nil and (a.phase ~= "SURFACE" or abs(a.v) > 0.3)
end

function F.isAfloat(v)
    local st = C172Flight and C172Flight.getState and C172Flight.getState(v)
    return st ~= nil and st.afloat ~= nil
end

-- THE PILOT LEFT THE CONTROLS WHILE THIS FILE HAD THE AIRCRAFT AND IT WAS NOT YET ANCHORED. Nothing
-- drives tick() any more, so it is kept where it lies from here until the anchor takes over (the
-- parking brake sets itself once the engine is off) or somebody takes the controls.
F.orphans = setmetatable({}, { __mode = "k" })

local function letGo()
    local v = F.current
    F.current = nil
    if not v or v:isRemovedFromWorld() then return end
    local st = C172Flight and C172Flight.getState and C172Flight.getState(v)
    local a = st and st.afloat
    if not a then return end
    st.afloat = nil
    P.afloat[v:getId()] = nil
    if parked(v) then return end
    local spec = V.floatSpec(v)
    if spec then
        local fx, fy = sin(a.heading), cos(a.heading)
        a.h = fitH(v, floatH(v, spec), probes(a.x, a.y, fx, fy))
    end
    a.v, a.bob, a.pitch = 0, 0, 0
    pose(v, a)
    underWay(v, false)
    if isClient() then
        -- the server owns the parking brake; ask it to anchor the aircraft nobody is flying
        sendClientCommand(getPlayer(), "cessna172", "floatAnchor", { vehicleId = v:getId() })
    else
        C172Parking.set(v, true, true)
    end
    if not parked(v) then F.orphans[v] = a end
end

local function onExitVehicle(character)
    if instanceof(character, "IsoPlayer") and character:isLocalPlayer() then letGo() end
end

local function keepOrphans()
    -- moved to another seat without getting out: nobody is at the controls either
    local cur = F.current
    if cur and (cur:isRemovedFromWorld() or cur:getDriver() ~= getPlayer()) then letGo() end
    for v, a in pairs(F.orphans) do
        if v:isRemovedFromWorld() or parked(v) or v:getDriver() ~= nil then
            F.orphans[v] = nil
        else
            pose(v, a)
        end
    end
end

local function installExitGuard()
    if not (ISExitVehicle and ISVehicleMenu) or ISExitVehicle.__c172FloatExit then return end
    ISExitVehicle.__c172FloatExit = true
    local baseValid = ISExitVehicle.isValid
    function ISExitVehicle:isValid()
        local v = self.character and self.character:getVehicle()
        if v and F.isUnderWay(v) then return false end
        return baseValid(self)
    end
    local baseOnExit = ISVehicleMenu.onExit
    ISVehicleMenu.onExit = function(playerObj, seatFrom, ...)
        local v = playerObj and playerObj:getVehicle()
        if v and F.isUnderWay(v) then
            pcall(function() HaloTextHelper.addBadText(playerObj, "Stop the aircraft before you get out") end)
            return
        end
        return baseOnExit(playerObj, seatFrom, ...)
    end
end
Events.OnGameBoot.Add(installExitGuard)
Events.OnGameStart.Add(installExitGuard)

Events.OnExitVehicle.Add(onExitVehicle)
Events.OnTick.Add(keepOrphans)
Events.OnGameStart.Add(function()
    F.current = nil
    for id in pairs(P.afloat) do P.afloat[id] = nil end
    F.orphans = setmetatable({}, { __mode = "k" })
end)

return F
