-- Reads the aircraft's real state out of the engine and pushes the flight model's force and
-- torque back in. These are the only two places the flight code touches the vehicle's physics.
--
-- HOW LUA MOVES A VEHICLE WITHOUT JAVA (read from the 42.21 jar):
--   BaseVehicle.applyImpulseGeneric(x, y, z, dirX, dirY, dirZ, size) queues a push at a world
--   point - the channel a collision uses. Before the next physics step the engine adds the
--   queue up and hands Bullet  force = sum x 30  and  torque = sum(arm x push) x 30, for ONE
--   0.01 s step. So a force F held for a frame of dt seconds is a push of F x dt / 0.01 / 30,
--   and a push away from the centre also turns the body. Nothing is ever teleported, so the
--   aircraft keeps its speed through every turn.

require "JVPBell47/Config"
require "JVPBell47/Quat"
require "JVPBell47/FlightModel"

local C = JVPBell47.CFG
local Q = JVPBell47.Quat
local num = JVPBell47.num
local sqrt, abs = math.sqrt, math.abs

local P = {}
JVPBell47.Physics = P

-- Longest time between two samples used for a turn rate.
local SAMPLE = 0.04

-- SPEED IN MULTIPLAYER (2026-12-05, user: "the helicopter is not very smooth flying in multiplayer ... specifically
-- the bell"). Two things made the measured speed jump, and the speed hold answered every jump with full throttle or
-- full brake (console.txt: holding W, speed read 9 -> 25 -> 16 -> 10 m/s inside two seconds, the drive force
-- flipping between +18600 and -8100 N):
--   1. The position was read from getX/getY. On a server, BaseVehicle.checkPhysicsValidWithServer (once a second)
--      asks for a full update whenever the physics body and getX/getY differ by 5 cm - at flying speed that is
--      most seconds - and VehicleFullUpdatePacket.parse then calls VehicleManager.clientUpdateVehiclePos, which
--      sets getX/getY/getZ to the SERVER'S position (a round trip old) even for the pilot's own aircraft (only the
--      physics transform is left alone for a local driver). For a frame the aircraft "jumped back" metres, and the
--      next frame forward again. Now the position comes from the physics transform (getWorldPos: jniTransform),
--      the same place the height always came from, which no packet touches for the pilot.
--   2. One frame is 2 to 8 physics steps of 0.01 s, and the frame time does not say how many ran, so a speed
--      taken over one frame is off by up to a step in four. Now it is taken over a sliding window of the last
--      SPEED_WINDOW seconds (every frame, so the hold still reacts every frame), which averages that out.
local SPEED_WINDOW = 0.12
P.SPEED_WINDOW = SPEED_WINDOW

-- Body origin height in metres. getWorldPos gives the origin's height in tile levels.
function P.height(s)
    return num(s.vehicle:getWorldPos(0, 0, 0, s.vec):z()) * C.Z_METRES
end

-- Body origin from the physics transform: x, y in tiles (= metres), height in metres.
local function bodyPos(s)
    local w = s.vehicle:getWorldPos(0, 0, 0, s.vec)
    return num(w:x()), num(w:y()), num(w:z()) * C.Z_METRES
end
P._bodyPos = bodyPos

function P.observe(s, dt)
    local v, o = s.vehicle, s.obs
    local x, z, height = bodyPos(s)
    o.height = height
    v:getForwardVector(s.vec)
    local fx, fy, fz = num(s.vec:x()), num(s.vec:y()), num(s.vec:z(), 1)
    v:getUpVector(s.vec)
    local ux, uy, uz = num(s.vec:x()), num(s.vec:y(), 1), num(s.vec:z())
    o.upY = uy
    o.qw, o.qx, o.qy, o.qz = Q.fromBasis(fx, fy, fz, ux, uy, uz)
    -- The nose, flattened. Level flight only ever loses a few percent of its length; if the
    -- body is standing on end there is no heading to read, so the last one is kept.
    local flat = sqrt(fx * fx + fz * fz)
    if flat > 0.2 then
        o.fwdX, o.fwdZ = fx / flat, fz / flat
        o.heading = Q.atan2(o.fwdX, o.fwdZ)
    end

    -- Turn rate from how far the attitude moved. Sampled over a few frames: above 100 fps
    -- some frames run no physics step at all, and "did not move this frame" is not "stopped".
    local a = s.turn
    if not a then
        s.turn = { w = o.qw, x = o.qx, y = o.qy, z = o.qz, time = 0 }
        o.wx, o.wy, o.wz = 0, 0, 0
    else
        a.time = a.time + dt
        if a.time >= SAMPLE then
            o.wx, o.wy, o.wz = Q.rate(o.qw, o.qx, o.qy, o.qz, a.w, a.x, a.y, a.z, a.time)
            a.w, a.x, a.y, a.z, a.time = o.qw, o.qx, o.qy, o.qz, 0
        end
    end

    -- Speed from where the body actually went (physics transform), over the last SPEED_WINDOW
    -- seconds - see the top. The engine's own velocity reading is a copy refreshed once a frame
    -- and is only used until there are two samples. t.n samples kept, oldest first.
    local t = s.track
    if not t then
        v:getLinearVelocity(s.vec)
        o.vx, o.vy, o.vz = num(s.vec:x()), num(s.vec:y()), num(s.vec:z())
        s.track = { clock = 0, n = 1, { t = 0, x = x, y = height, z = z } }
        return
    end
    t.clock = t.clock + dt
    local last = t[t.n]
    if t.clock - last.t > 0 then
        -- A jump that size is a reload or a teleport, not flight: start the window again there.
        local gap = t.clock - last.t
        if abs(x - last.x) > 80 * gap + 0.5 or abs(z - last.z) > 80 * gap + 0.5 or abs(height - last.y) > 40 * gap + 0.5 then
            t.n = 1
            t[1] = { t = t.clock, x = x, y = height, z = z }
            for i = 2, #t do t[i] = nil end
            return
        end
        t.n = t.n + 1
        local e = t[t.n] or {}
        e.t, e.x, e.y, e.z = t.clock, x, height, z
        t[t.n] = e
    end
    -- drop the oldest while the next one still covers the whole window
    local drop = 0
    while t.n - drop >= 3 and t.clock - t[drop + 2].t >= SPEED_WINDOW do drop = drop + 1 end
    if drop > 0 then
        for i = 1, t.n - drop do t[i] = t[i + drop] end
        for i = t.n - drop + 1, t.n do t[i] = nil end
        t.n = t.n - drop
    end
    local a, b = t[1], t[t.n]
    local span = b.t - a.t
    if span >= SAMPLE then
        o.vx, o.vy, o.vz = (b.x - a.x) / span, (b.y - a.y) / span, (b.z - a.z) / span
    end
end

-- Forget the samples (after landing, or after anything moved the body by hand).
function P.reset(s)
    s.turn, s.track = nil, nil
end

-- applyImpulseGeneric (42.21) ends with an unconditional DebugType.General line in console.txt and the debug
-- log. Three pushes a frame: one evening on a server wrote 28,210 of them (2026-12-04), disk and string work on
-- the game thread every frame - a hitch source. As in the Cessna (C172Phys.impulse), the General log is turned
-- down to warnings for the length of the call only and put straight back.
local LOG_TYPE = DebugType and DebugType.General or nil
local LOG_QUIET = LogSeverity and LogSeverity.Warning or nil
local function impulse(v, px, py, pz, dx, dy, dz, size)
    if not (LOG_TYPE and LOG_QUIET) then
        v:applyImpulseGeneric(px, py, pz, dx, dy, dz, size)
        return
    end
    local keep = LOG_TYPE:getLogSeverity()
    LOG_TYPE:setLogSeverity(LOG_QUIET)
    v:applyImpulseGeneric(px, py, pz, dx, dy, dz, size)
    LOG_TYPE:setLogSeverity(keep)
end

-- One queued push at a point 1 tile from the centre (or at it). World force in newtons.
local function push(v, px, py, pz, fx, fup, fz, scale)
    local size = sqrt(fx * fx + fup * fup + fz * fz)
    if size > 1e-4 and size == size then
        -- argument order is the engine's: point x, y, z then direction x, y (world Y), z (up)
        impulse(v, px, py, pz, fx / size, fz / size, fup / size, size * scale)
    end
end

-- Apply force (fx, fy = up, fz) at the centre and torque (tx, ty, tz), all world axes.
-- Three pushes carry both: two a tile either side along world X and one a tile along world Y.
-- With arms r1 = (1,0,0), r2 = (-1,0,0), r3 = (0,0,1) in Bullet axes:
--   the three add up to the force, and  r1 x F1 + r2 x F2 + r3 x F3  is the torque.
-- The arms are horizontal and start at the vehicle's own Z, so no height units are involved.
function P.apply(s, dt)
    local v, m = s.vehicle, s.model
    v:setPhysicsActive(true)      -- a body at rest is asleep; wake it
    v:setBraking(false)
    local scale = dt / C.PHYSICS_STEP / C.IMPULSE_GAIN
    local x, y, z = num(v:getX()), num(v:getY()), num(v:getZ())
    local fx, fy, fz = m.fx, m.fy, m.fz
    local tx, ty, tz = m.tx, m.ty, m.tz
    local lift = fy + tx
    push(v, x + 1, y, z, fx / 2, (lift + tz) / 2, (fz - ty) / 2, scale)
    push(v, x - 1, y, z, fx / 2, (lift - tz) / 2, (fz + ty) / 2, scale)
    push(v, x, y + 1, z, 0, -tx, 0, scale)
    s.pushScale = scale
end


-- NEVER VERTICAL WITH SOMEONE ABOARD (10-06, ported from the Cessna: a save made in the air loaded it into
-- woods, the trees stood it on end and the game went to the main menu). Vanilla's "Forward Direction cannot
-- be zero length vector" comes from IsoPlayer.updateWhileInVehicle, which every frame turns a seated player to
-- the nose's bearing in the horizontal plane (getForwardVector x, z): a nose pointing straight up or down has
-- none, and the game exits. OnPlayerUpdate fires inside the same player update BEFORE updateWhileInVehicle
-- (IsoPlayer.updateInternal2, 42.21), and setAngles writes the transform that call reads at once
-- (BaseVehicle.setWorldTransform), so a nose past 75 degrees is put level here, heading kept, for whoever
-- sits in it. Rotation only: stood on end the body's centre is far above its level resting height, so it
-- drops onto its gear and never into the ground. Healthy flight never comes near (the hold keeps the nose
-- within a few degrees).
local VERTICAL_FLAT = 0.26      -- horizontal length of the nose vector at 75 degrees of pitch
P.VERTICAL_FLAT = VERTICAL_FLAT
local guardVec = nil

function P.guardVertical(player)
    local v = player and player:getVehicle()
    if not v or v:getScriptName() ~= JVPBell47.SCRIPT then return false end
    guardVec = guardVec or Vector3f.new()
    v:getForwardVector(guardVec)
    local fx, fy, fz = num(guardVec:x()), num(guardVec:y()), num(guardVec:z())
    local flat = sqrt(fx * fx + fz * fz)
    if flat >= VERTICAL_FLAT then return false end
    local h
    if flat > 1e-3 then
        h = Q.atan2(fx, fz)
    else
        -- exactly on end: the bearing is gone, but the roof points along it - backwards nose up, forwards nose down
        v:getUpVector(guardVec)
        local ux, uz = num(guardVec:x()), num(guardVec:z())
        if ux * ux + uz * uz > 1e-6 then
            h = (fy >= 0) and Q.atan2(-ux, -uz) or Q.atan2(ux, uz)
        else
            h = 0
        end
    end
    v:setAngles(0, math.deg(h), 0)
    JVPBell47.log(("aircraft %s had its nose %s (%.0f deg) with someone aboard - put level before the game could crash on it")
        :format(tostring(v:getId()), fy >= 0 and "up" or "down", math.deg(math.acos(math.min(flat, 1)))))
    return true
end

Events.OnPlayerUpdate.Add(function(player)
    if player and player:isLocalPlayer() then pcall(P.guardVertical, player) end
end)

return P
