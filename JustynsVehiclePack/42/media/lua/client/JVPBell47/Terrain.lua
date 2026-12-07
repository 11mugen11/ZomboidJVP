-- Seeing tall buildings before flying into them.
--
-- Over open ground the aircraft is held under CEILING (13.6 m): higher than that the game stops
-- drawing it. A building taller than that - or just taller than wherever the pilot is flying -
-- was a wall it flew straight into.
--
-- Four times a second this looks along the way the aircraft is going (or being steered, while it
-- is still slow): a strip as wide as the airframe is across that way, from its nose to
-- TERRAIN_LOOKAHEAD seconds of flight ahead. For every map tile in the strip it reads how high
-- the PHYSICS will stop it there, from the same square flags the game builds its collision
-- blocks from (IsoChunk.calcPhysics: walls and windows, solid / solidtrans, solid floors), from
-- level 1 up. Level 0 - fences, trees, walls one storey high - stays the pilot's business, as in
-- a car. From that the flight model gets:
--   o.terrainTarget  body height that clears everything ahead by TERRAIN_CLEARANCE
--   o.terrainSpeed   fastest it may go and still be TERRAIN_MARGIN over the top TERRAIN_BUFFER
--                    short of the building (it only slows when climbing alone is not enough)
--   o.terrainCeil    a ceiling above that roof, so UP can take it over a tall building - also
--                    raised by a tall building right beside it, for hovering up a wall
-- and climbs by itself while the pilot is not holding DOWN (FlightModel).
--
-- Tile tops are cached: buildings do not move. Only the aircraft's own state is touched, so any
-- number of them can fly at once.

require "JVPBell47/Config"

local C = JVPBell47.CFG
local num = JVPBell47.num
local floor, ceil, abs, max, sqrt = math.floor, math.ceil, math.abs, math.max, math.sqrt
local Z = C.Z_METRES

local T = { cache = {}, cached = 0, cacheClock = 0 }
JVPBell47.Terrain = T

local function walled(sq)
    return sq:has(IsoFlagType.collideW) or sq:has(IsoFlagType.collideN)
        or sq:has(IsoFlagType.solid) or sq:has(IsoFlagType.solidtrans)
        or sq:has(IsoFlagType.windowW) or sq:has(IsoFlagType.windowN)
end

-- Height (m, the physics' up axis) of the top of what stands on tile x, y from level 1 up:
-- a wall or solid fills its storey, a bare floor or flat roof is its level, a roof with things on
-- it (slopes, vents) is TERRAIN_ROOF more. 0 if nothing; nil while the map there is not loaded.
local function tileTop(cell, x, y)
    local key = x * 100000 + y
    local hit = T.cache[key]
    if hit then return hit end
    local ground = cell:getGridSquare(x, y, 0)
    if not ground then return nil end
    local chunk = ground:getChunk()
    local high = chunk and chunk:getMaxLevel() or 0
    if high > 31 then high = 31 end
    local top = 0
    for z = 1, high do
        local sq = cell:getGridSquare(x, y, z)
        if sq then
            local n = sq:getObjects():size()
            if n > 0 then
                if walled(sq) then
                    top = max(top, (z + 1) * Z)
                elseif n == 1 and sq:has(IsoFlagType.solidfloor) then
                    top = max(top, z * Z)
                else
                    top = max(top, z * Z + C.TERRAIN_ROOF)
                end
            end
        end
    end
    T.cache[key] = top
    T.cached = T.cached + 1
    return top
end
T._tileTop = tileTop        -- for tools/tests

-- Which way it is going: where it is moving, or where the pilot is steering it while it is
-- still slow (stopped short of a wall with W held, the wall is still ahead). Unit x, y and the
-- speed to scan for; nil when it is going nowhere.
local function heading(o, u)
    local speed = sqrt(o.vx * o.vx + o.vz * o.vz)
    local fX, fZ = o.fwdX, o.fwdZ
    local cx = u.fwd * fX - u.strafe * fZ          -- the aircraft's right is (-fZ, fX)
    local cz = u.fwd * fZ + u.strafe * fX
    local cl = sqrt(cx * cx + cz * cz)
    local cmd = 0
    if cl > 0 then cmd = u.fwd > 0 and C.FWD_SPEED or C.STRAFE_SPEED end
    if speed >= 1.5 then return o.vx / speed, o.vz / speed, max(speed, cmd) end
    if cl > 0 then return cx / cl, cz / cl, cmd end
    return nil
end

-- How far the airframe reaches from its origin toward where it is going: `along` is that
-- direction's component along the nose (negative = flying backwards, tail first). The JVPBell47's
-- origin is its rotor axis: the nose is 1.84 m ahead of it, the tail 5.05 m behind (the AH-1's way).
local function reach(along)
    if along < 0 then return C.BODY_REAR end
    return C.BODY_FRONT
end
T._reach = reach            -- for tools/tests

-- The strip ahead. Returns the highest top in it (above the floor it is flying over) and the
-- obstacle that leaves the least room to climb: the room left to climb in (m past the leading
-- end, less TERRAIN_BUFFER) and how much higher the rails must go to be TERRAIN_MARGIN over it.
local function scanAhead(cell, x0, y0, o, dx, dz, speed)
    local signed = dx * o.fwdX + dz * o.fwdZ
    local along = abs(signed)
    local across = abs(-dx * o.fwdZ + dz * o.fwdX)
    -- the leading end's reach; sideways, the strip is as wide as the longer end reaches
    local front = reach(signed) * along + C.BODY_SIDE * across
    local half = max(C.BODY_FRONT, C.BODY_REAR) * across + C.BODY_SIDE * along
    local px, pz = -dz, dx
    local lanes = ceil(2 * half / 1.5)
    local rails = o.height - o.rest
    local floorTop = o.ground + 0.5
    local best, worstRatio, worstRoom, worstNeed = 0, nil, nil, nil
    local reach = front + speed * C.TERRAIN_LOOKAHEAD
    local a = front - 1
    while a <= reach do
        for i = 0, lanes do
            local b = -half + 2 * half * i / lanes
            local top = tileTop(cell, floor(x0 + a * dx + b * px), floor(y0 + a * dz + b * pz))
            if top and top > floorTop then
                if top > best then best = top end
                local need = top + C.TERRAIN_MARGIN - rails
                if need > 0 then
                    local room = max(0, a - front - C.TERRAIN_BUFFER)
                    local ratio = need / (room + 0.01)
                    if not worstRatio or ratio > worstRatio then
                        worstRatio, worstRoom, worstNeed = ratio, room, need
                    end
                end
            end
        end
        a = a + 1
    end
    return best, worstRoom, worstNeed
end

-- The highest top within TERRAIN_RADIUS of the body (for the ceiling only).
local function scanAround(cell, x0, y0, o)
    local r = C.TERRAIN_RADIUS
    local floorTop = o.ground + 0.5
    local best = 0
    local a = -r
    while a <= r do
        local b = -r
        while b <= r do
            if a * a + b * b <= r * r then
                local top = tileTop(cell, floor(x0 + a), floor(y0 + b))
                if top and top > floorTop and top > best then best = top end
            end
            b = b + 1.5
        end
        a = a + 1.5
    end
    return best
end

local function clearOut(s, o)
    o.terrainTarget, o.terrainSpeed, o.terrainCeil = nil, nil, nil
    s.terrWorst, s.terrCeil, s.terrTop = nil, nil, nil
end

local function scan(s, cell)
    local o, v = s.obs, s.vehicle
    local x0, y0 = num(v:getX()), num(v:getY())
    local top, room, need = 0, nil, nil
    local dx, dz, speed = heading(o, s.input)
    if dx then
        top, room, need = scanAhead(cell, x0, y0, o, dx, dz, speed)
    end
    local beside = scanAround(cell, x0, y0, o)
    s.terrTop = top > 0 and top or nil
    -- climb target: everything in the strip ahead, cleared
    if top > 0 then
        o.terrainTarget = top + C.TERRAIN_CLEARANCE + o.rest
    else
        o.terrainTarget = nil
    end
    -- the speed limit is worked out again every tick from how far it has come since (update)
    if need then
        local w = s.terrWorst or {}
        w.room, w.need, w.rails = room, need, o.height - o.rest
        w.x, w.y, w.dx, w.dz = x0, y0, dx, dz
        s.terrWorst = w
    else
        s.terrWorst = nil
    end
    -- The raised ceiling outlasts the building leaving the scan by TERRAIN_HOLD before it follows
    -- it down (or off) - so it does not sag between two towers, or as the aircraft turns past one.
    local high = max(top, beside)
    local ceiling = nil
    if high > 0 then ceiling = high + C.TERRAIN_CLEARANCE + C.TERRAIN_HEADROOM + o.rest end
    if ceiling and (not s.terrCeil or ceiling >= s.terrCeil) then
        s.terrCeil, s.terrCeilClock = ceiling, 0
    elseif s.terrCeil and s.terrCeilClock > C.TERRAIN_HOLD then
        s.terrCeil, s.terrCeilClock = ceiling, 0
    end
end

-- Fastest it may go now and still climb over the worst obstacle of the last scan in time.
local function speedLimit(s, o)
    local w = s.terrWorst
    if not w then return nil end
    local v = s.vehicle
    local came = (num(v:getX()) - w.x) * w.dx + (num(v:getY()) - w.y) * w.dz
    local need = w.need - ((o.height - o.rest) - w.rails)
    if need <= 0 then return nil end
    local room = max(0, w.room - came)
    return C.CLIMB_RATE * 0.8 * room / need
end
T._speedLimit = speedLimit  -- for tools/tests

function T.update(s, cell, dt)
    local o = s.obs
    if not (C.TERRAIN_AVOID and s.model.armed) then
        clearOut(s, o)
        return
    end
    T.cacheClock = T.cacheClock + dt
    if T.cacheClock > 30 or T.cached > 6000 then
        T.cache, T.cached, T.cacheClock = {}, 0, 0
    end
    s.terrClock = (s.terrClock or C.TERRAIN_SCAN) + dt
    if s.terrClock >= C.TERRAIN_SCAN then
        s.terrClock = 0
        scan(s, cell)
    end
    s.terrCeilClock = (s.terrCeilClock or 0) + dt
    o.terrainCeil = s.terrCeil
    o.terrainSpeed = speedLimit(s, o)
end

-- Forget every cached tile (a building was put up or pulled down, a new map).
function T.forget()
    T.cache, T.cached, T.cacheClock = {}, 0, 0
end

Events.OnMainMenuEnter.Add(T.forget)

return T
