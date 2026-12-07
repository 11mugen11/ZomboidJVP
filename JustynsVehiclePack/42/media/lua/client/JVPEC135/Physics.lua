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

require "JVPEC135/Config"
require "JVPEC135/Quat"
require "JVPEC135/FlightModel"

local C = JVPEC135.CFG
local Q = JVPEC135.Quat
local num = JVPEC135.num
local sqrt, abs = math.sqrt, math.abs

local P = {}
JVPEC135.Physics = P

-- Longest time between two samples used for a speed or a turn rate.
local SAMPLE = 0.04

-- Body origin height in metres. getWorldPos gives the origin's height in tile levels.
function P.height(s)
    return num(s.vehicle:getWorldPos(0, 0, 0, s.vec):z()) * C.Z_METRES
end

function P.observe(s, dt)
    local v, o = s.vehicle, s.obs
    o.height = P.height(s)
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

    -- Speed the same way, from where the body actually went. The engine's own velocity
    -- reading is a copy refreshed once a frame and is only used until the first sample.
    local x, z = num(v:getX()), num(v:getY())
    local t = s.track
    if not t then
        v:getLinearVelocity(s.vec)
        o.vx, o.vy, o.vz = num(s.vec:x()), num(s.vec:y()), num(s.vec:z())
        s.track = { x = x, y = o.height, z = z, time = 0 }
        return
    end
    t.time = t.time + dt
    if t.time >= SAMPLE then
        local vx, vy, vz = (x - t.x) / t.time, (o.height - t.y) / t.time, (z - t.z) / t.time
        -- A jump that size is a reload or a teleport, not flight: keep the last good speed.
        if abs(vx) < 80 and abs(vz) < 80 and abs(vy) < 40 then
            o.vx, o.vy, o.vz = vx, vy, vz
        end
        t.x, t.y, t.z, t.time = x, o.height, z, 0
    end
end

-- Forget the samples (after landing, or after anything moved the body by hand).
function P.reset(s)
    s.turn, s.track = nil, nil
end

-- One queued push at a point 1 tile from the centre (or at it). World force in newtons.
local function push(v, px, py, pz, fx, fup, fz, scale)
    local size = sqrt(fx * fx + fup * fup + fz * fz)
    if size > 1e-4 and size == size then
        -- argument order is the engine's: point x, y, z then direction x, y (world Y), z (up)
        v:applyImpulseGeneric(px, py, pz, fx / size, fz / size, fup / size, size * scale)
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
    if not v or v:getScriptName() ~= JVPEC135.SCRIPT then return false end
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
    JVPEC135.log(("aircraft %s had its nose %s (%.0f deg) with someone aboard - put level before the game could crash on it")
        :format(tostring(v:getId()), fy >= 0 and "up" or "down", math.deg(math.acos(math.min(flat, 1)))))
    return true
end

Events.OnPlayerUpdate.Add(function(player)
    if player and player:isLocalPlayer() then pcall(P.guardVertical, player) end
end)

return P
