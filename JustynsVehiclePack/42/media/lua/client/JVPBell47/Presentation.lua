-- Drawing the aircraft right while it flies, without Java.
--
-- WHY IT WENT BLACK OVER BUILDINGS (42.21 source):
--   A vehicle model's light is NOT the colour passed to render(). ModelSlotRenderData.initModel
--   sets the model's ambient from  vehicle.getCurrentSquare().interpolateLight(...)  every frame.
--   BaseVehicle.update() puts an aircraft high over a building on logical level 0 (or on a
--   floor of that building), so its "current square" is the dark room INSIDE the building - and
--   the whole airframe was lit like that room: black at night or with the power out.
--   Its shadow is drawn on level floor(getZ()) - inside, under the roof, so it vanished too.
--   (The Java VX-9 swaps the light and pins the level with two patches.)
--
-- THE FIX, LUA ONLY. OnTick fires after the world has updated and before it is drawn. There,
-- for each airborne aircraft:
--   * the current square is pointed at an OUTDOOR square - the roof (or open air) at the
--     surface level under it, or failing that the nearest outdoor ground - so it is lit by the
--     sky, as it should be;
--   * the logical level the AIRCRAFT is drawn on is 0 (0.1.4 - it used to be the roof's level,
--     so the shadow landed on the roof). Every moving object is drawn in one pass after all the
--     tile levels (FBORenderCell.renderMovingObjects), so the level picks nothing but the shadow's
--     floor - over a building the shadow is now under the roof, out of sight. WHY: a seated
--     character is drawn from the aircraft's level PLUS its full physics height, so on the roof's
--     level the crew drew that many storeys high and PilotView re-seated them against it - every
--     tick while banking over a tall building - and each re-seat of the local player makes the game
--     rebuild what he can see for ~40 frames (setCharacterPosition -> dirtyRecalcGridStackTime).
--     Jay (on the AH-1, same code): "glitchy or laggy when flying over buildings".
--     The model is placed from (level, physics height) together, so it does not move.
--   * the pilot (a player seated in it) gets the same level and square. The game works out what
--     the player can SEE (LightingJNI.updatePlayer, after the frame is drawn) from the player's
--     logical position - and a pilot over a building is logically standing in the room under
--     it, so the whole outside went dark behind that room's walls. From the roof it is open
--     sky, as it should be. (The Java VX-9 does this half with Patch_RoofVisibility.)
-- All of it is handed back at the start of the next tick (Presentation.unpin, called first
-- thing by the Runtime), BEFORE the world updates, so nothing in the game's update - collisions,
-- zombies, the pilot's own movement, chunk bookkeeping - ever sees them. Over open ground none
-- of this does anything: the engine's own square already is the right one.
-- (Order, 42.21 GameWindow.frameStep: logic [OnTickEvenPaused, world update, OnTick] ->
-- render [OnPostRender] -> LightingThread.update [what each player can see].)
--
-- WHY IT STILL WENT BLACK OVER TREES, AND IN MULTIPLAYER (10-13, Jay: "aircraft goes black when going over
-- trees or building sometimes still"). The light the engine reads is the square's four CORNER lights for this
-- player (IsoGridSquare.interpolateLight -> getVertLight(corner, player)), and the game's lighting bakes the
-- player's SIGHT into them: a square he cannot see now - behind him, past his vision cone, behind trees or a
-- wall - is drawn dark. The aircraft's square is the ground under it, which from the cockpit often is exactly
-- that. And in multiplayer only the aircraft this game flies was lent a square at all. Now:
--   * of the outdoor squares round the aircraft (SEEK_R tiles) on the level it is drawn on, the BRIGHTEST
--     lights it - read from those same corner lights, so whatever darkened its own square is stepped round;
--     the one in use stays while it is nearly as bright as the best, so it does not flicker between equals;
--   * every airborne aircraft gets it, not only ours. Somebody else's keeps the engine's level (packets move
--     it) and is lent only the square - which BaseVehicle.postupdate works out afresh every tick anyway.
--
-- STILL ON SCREEN AT HEIGHT: the engine only draws a vehicle whose GROUND footprint is on
-- screen; zoomed right in near the ceiling it is not. Then, and only then, this repeats the
-- engine's own draw call after the world is drawn (BaseVehicle.render is public). No second
-- aircraft, nothing moved.
--
-- The 3D camera mods (View3D.lua): PZ3D draws from the physics body and needs none of this;
-- Viewpoint draws from the same render data as the 2D view, roof square and all. The extra draw is
-- 2D only, so it is off while either could be drawing the world.
--
-- The two cockpit seats are drawn (0.1.3, client/JVPBell47/PilotView.lua): it runs after this file's
-- OnTick pin, and reads the level pinned here as the level the crew are drawn on.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime
local num = JVPBell47.num
local floor, abs = math.floor, math.abs

local V = {}
JVPBell47.Presentation = V

-- An outdoor square to light the aircraft by: the surface it is over and the levels just above
-- (open air over a flat roof), then the ground straight below, then the nearest outdoor ground
-- square. The Java VX-9's outdoorSquareNear, square for square.
local function skySquare(cell, x, y, level, top)
    local last = math.min(level + 3, top + 1)
    for z = level, last do
        local sq = cell:getGridSquare(x, y, z)
        if sq and sq:isOutside() then return sq end
    end
    local g = cell:getGridSquare(x, y, 0)
    if g and g:isOutside() then return g end
    for r = 1, 6 do
        for dx = -r, r do
            for dy = -r, r do
                if abs(dx) == r or abs(dy) == r then
                    local q = cell:getGridSquare(x + dx, y + dy, 0)
                    if q and q:isOutside() then return q end
                end
            end
        end
    end
    return nil
end
V._skySquare = skySquare      -- for tools/tests

V.SEEK_R = 2            -- tiles round the aircraft searched for a brighter outdoor square
V.SEEK_MS = 150         -- how often that search runs while the aircraft stays on one tile
V.SEEK_KEEP = 0.9       -- the square in use stays while at least this bright as the best (no flicker)
V.FAR_R = 6             -- somebody else's over a building: the nearest outdoor square on its level, this far out
V.SKY_MS = 1000         -- the surface square is looked for again this often while hovering (chunks load in)

-- How bright a square lights a model for this player: its four corner lights (what interpolateLight blends),
-- r + g + b summed. Each is an ABGR int; Lua sees the top bit as a sign. Bytes by floored division, not %
-- (Kahlua's % keeps the dividend's sign - [[pz-kahlua-modulo-differs-from-lua54]]).
local function byte(n) return n - floor(n / 256) * 256 end
local function bright(sq, index)
    local sum = 0
    for corner = 0, 3 do
        local c = num(sq:getVertLight(corner, index))
        if c < 0 then c = c + 4294967296 end
        sum = sum + byte(c) + byte(floor(c / 256)) + byte(floor(c / 65536))
    end
    return sum
end
V._bright = bright

-- The brightest outdoor square on `level` within SEEK_R tiles of (x, y), `base` and `extra` included; `keep`
-- (the one in use) stays while it is still that close by and nearly as bright.
local function brightest(cell, x, y, level, base, keep, extra, index)
    local best, bestB = nil, -1
    local function consider(sq)
        if sq and sq:isOutside() then
            local b = bright(sq, index)
            if b > bestB then best, bestB = sq, b end
        end
    end
    consider(base)
    if extra and extra:getZ() == level then consider(extra) end
    local r = V.SEEK_R
    for dx = -r, r do
        for dy = -r, r do
            if dx ~= 0 or dy ~= 0 then consider(cell:getGridSquare(x + dx, y + dy, level)) end
        end
    end
    if keep and keep ~= best and keep:isOutside() and keep:getZ() == level
        and abs(keep:getX() - x) <= r and abs(keep:getY() - y) <= r and bright(keep, index) >= bestB * V.SEEK_KEEP then
        return keep
    end
    return best
end
V._brightest = brightest

-- Somebody else's aircraft, its own level: the nearest outdoor square there (rings out to FAR_R).
local function outdoorOnLevel(cell, x, y, level)
    local sq = cell:getGridSquare(x, y, level)
    if sq and sq:isOutside() then return sq end
    for r = 1, V.FAR_R do
        for dx = -r, r do
            for dy = -r, r do
                if abs(dx) == r or abs(dy) == r then
                    local q = cell:getGridSquare(x + dx, y + dy, level)
                    if q and q:isOutside() then return q end
                end
            end
        end
    end
    return nil
end


-- The level the aircraft itself is drawn on (see the top: the crew needs 0).
local DRAW_LEVEL = 0
V.DRAW_LEVEL = DRAW_LEVEL

-- own: this game flies it (single player, or its driver here). Somebody else's keeps its level.
local function pinOne(s, cell, own, p, index)
    local v = s.vehicle
    local x, y = floor(num(v:getX())), floor(num(v:getY()))
    local engineZ, engineSq = v:getZ(), v:getCurrentSquare()
    local level = own and (s.groundLevel or 0) or floor(num(engineZ))
    local top = floor(num(s.obs.height) / C.Z_METRES)
    -- The surface square: searched again when the aircraft moves onto another tile or level, and every
    -- SKY_MS while it hovers over one (a square that was not loaded yet is there now).
    local now = getTimestampMs()
    local key = x * 1000003 + y * 64 + level + (own and 0 or 0.5)
    if s.skyKey ~= key or now - (s.skyAt or 0) >= V.SKY_MS or now < (s.skyAt or 0) then
        s.skyKey, s.skyAt = key, now
        if own then s.skySq = skySquare(cell, x, y, level, top) else s.skySq = outdoorOnLevel(cell, x, y, level) end
        s.seekAt = nil
    end
    local base = s.skySq
    -- the level the pilot sees from: the surface square's (skySquare may answer with the ground beside a
    -- building - his level and square must agree); for somebody else's, the engine's
    if base then level = base:getZ() end
    local mine = p ~= nil and p:getVehicle() == v
    if V.seekOff then
        s.litSq = nil
    elseif s.seekAt == nil or now - s.seekAt >= V.SEEK_MS then
        s.seekAt = now
        local ok, sq = pcall(brightest, cell, x, y, level, base or engineSq, s.litSq, mine and p:getCurrentSquare() or nil, index)
        if ok then
            s.litSq = sq
        else
            V.seekOff = true
            s.litSq = nil
            JVPBell47.log("the brightest-square search is off: " .. tostring(sq))
        end
    end
    local sq = s.litSq or base
    local moveSq = sq ~= nil and sq ~= engineSq
    local moveZ = own and floor(num(engineZ)) ~= DRAW_LEVEL
    -- the local player in our own aircraft sees from the surface square (the roof), as before - only the
    -- aircraft's LIGHT moves to the brightest. (Somebody else's keeps its level, so there is no roof to lend.)
    local movePlayer = own and mine and base ~= nil
        and (base ~= p:getCurrentSquare() or floor(num(p:getZ())) ~= level)
    s.pinLevel = level
    if not (moveSq or moveZ or movePlayer) then return end
    local pin = s.pinSlot or {}           -- reused: this runs every tick
    s.pinSlot = pin
    pin.z, pin.sq, pin.player, pin.pz, pin.psq = engineZ, engineSq, nil, nil, nil
    s.pin = pin
    if moveZ then v:setZ(DRAW_LEVEL) end
    if moveSq then v:setCurrent(sq) end
    if movePlayer then
        pin.player, pin.pz, pin.psq = p, p:getZ(), p:getCurrentSquare()
        p:setZ(level)
        p:setCurrent(base)
    end
end

-- MULTIPLAYER (0.1.8): the level is lent only to the aircraft THIS game flies. Somebody else's is moved by
-- packets the game applies before the next unpin, which would then put back a stale level (proven from the jar
-- for the Cessna 1.10.3 - [[pz-render-pin-between-tick-and-draw]]). 10-13: it is lent a square on its own level
-- (BaseVehicle.postupdate sets current = findCurrentGridSquare() every tick, so nothing stale can stay).
local function pin()
    if isServer() or R.disabled then return end
    local cell = getCell()
    if not cell then return end
    local mp, p = isClient(), getSpecificPlayer(0)
    local index = p and p:getPlayerNum() or 0
    for _, s in pairs(R.states) do
        if s.model.armed and not s.pin and not s.vehicle:isRemovedFromWorld() then
            pinOne(s, cell, not mp or (p ~= nil and s.vehicle:isDriver(p)), p, index)
        end
    end
end

-- Give every aircraft back the level and square the engine gave it. Called by the Runtime at
-- the very start of each tick. While the game is paused the world does not update and nothing
-- is re-pinned, so the borrowed ones stay and the paused frame still looks right.
-- force (Heli Pack 0.5.2, Resume.lua): the game is being SAVED - hand them back even though it is paused (quitting
-- from the pause menu saved the lent level 0, and the load put a running JVPBell47 on a roof inside the building).
-- ---- the Tenere carried on the right bench (shared/JVPBell47Carrier.lua, 2026-12-03) ----
-- 2026-12-04: NOT USED ANY MORE. The carried bike is now hidden and drawn as fixed parts of the Bell (BikeDisplay.lua),
-- so nothing calls V.pinBike and V.bikes stays empty (the extra draw below skips it). Kept for a visible-bike carrier.
-- The carrier re-places the real bike on the bench every tick and every render frame (its true height, its own
-- square). In the air that is the airframe's problem all over again: lit by the dark room under it, its shadow on
-- the wrong floor, skipped by the engine at height. So right after each placement it is lent what the aircraft is
-- lent this frame - the same draw level and the same light square - and handed back with the aircraft at the
-- start of the next tick (V.unpin). Parked (nothing lent to the aircraft) it is left exactly as placed.
V.bikes = {}            -- aircraft id -> { car =, bike =, at =, lent =, z =, sq = }
function V.pinBike(car, bike)
    if V.disabled or isServer() or car == nil or bike == nil then return end
    local id = car:getId()
    local rec = V.bikes[id] or {}
    V.bikes[id] = rec
    rec.car, rec.bike, rec.at = car, bike, getTimestampMs()
    local s = R.lookup(car)
    if not (s and s.pin) then return end
    if not rec.lent then rec.z, rec.sq, rec.lent = bike:getZ(), bike:getCurrentSquare(), true end
    if floor(num(car:getZ())) == DRAW_LEVEL and floor(num(s.pin.z)) ~= DRAW_LEVEL then bike:setZ(DRAW_LEVEL) end
    local sq = car:getCurrentSquare()
    if sq then bike:setCurrent(sq) end
end

local function unpinBikes()
    local now = getTimestampMs()
    for id, rec in pairs(V.bikes) do
        if rec.lent then
            rec.lent = false
            if not rec.bike:isRemovedFromWorld() then
                rec.bike:setZ(rec.z)
                if rec.sq then rec.bike:setCurrent(rec.sq) end
            end
        end
        if now - rec.at > 5000 then V.bikes[id] = nil end
    end
end

function V.unpin(force)
    if isGamePaused() and not force then return end
    pcall(unpinBikes)
    for _, s in pairs(R.states) do
        local p = s.pin
        if p then
            s.pin = nil
            if not s.vehicle:isRemovedFromWorld() then
                s.vehicle:setZ(p.z)
                s.vehicle:setCurrent(p.sq)
            end
            if p.player then
                p.player:setZ(p.pz)
                p.player:setCurrent(p.psq)
            end
        end
    end
end

-- The square the ENGINE gave this vehicle, whether or not it is borrowed for drawing right now.
-- UI code that asks "is the vehicle still on its square?" must ask this, not getSquare().
function V.engineSquare(v)
    local s = R.lookup(v)
    if s and s.pin then return s.pin.sq end
    return v:getSquare()
end

function V.pin()
    if V.disabled then return end
    local ok, err = pcall(pin)
    if not ok then
        V.disabled = true
        V.lastError = tostring(err)
        JVPBell47.log("RENDER ERROR, roof lighting switched off: " .. V.lastError)
        pcall(V.unpin)
    end
end

-- ---- name tags at the aircraft's height (multiplayer) ----
-- 10-14 (Jay, on a server: "name should stay with me while I'm flying - it was at the floor"; then "cessna currently
-- holds"): the Cessna 172's name tags (C172Presentation 1.10.4), ported. The engine draws an occupant's name from the
-- aircraft's LOGICAL level - the pin above lends it level 0 to be drawn on - so in the air it sat on the ground. Now
-- the engine's own tag is sent out of sight for the frame (OnTick, after the pin) and the name is drawn here after
-- the world (OnPostRender) at the aircraft's real height, as the engine would lay it out. The level is the body's
-- height less its parked height over the ground (the Runtime's learned rest), so a parked one keeps the engine's tag.
local Z_M = C.Z_METRES
V.TAG_HIDE_LEVELS = 1000      -- where the engine's own tag goes for the frame: far above the screen
V.tagged = {}                 -- the aircraft whose names this frame are drawn from here
local hideVec, tagVec = nil, nil
local tdos = setmetatable({}, { __mode = "k" })   -- player -> { tdo =, text = } (our name text)

local function firstOccupant(v)
    for seat = 0, v:getMaxPassengers() - 1 do
        local c = v:getCharacter(seat)
        if c then return c end
    end
    return nil
end

-- The level the name is projected from: the aircraft's height off its wheels, or nil when that is
-- not above the level the engine already uses (on the ground its own tag is right).
local function tagLevel(v)
    local s = R.lookup(v)
    if not s or not s.obs then return nil end
    local tagZ = (num(s.obs.height) - num(s.obs.rest or 0)) / Z_M
    if tagZ <= v:getZ() then return nil end
    return tagZ
end
V._tagLevel = tagLevel

-- OnTick: the engine's own tag for this frame, sent out of sight.
local function hideOne(v, zoom)
    local c = firstOccupant(v)
    if not c or not tagLevel(v) then return end
    if not hideVec then hideVec = Vector2.new() end
    local z = v:getZ()
    v:setZ(V.TAG_HIDE_LEVELS)
    local ok, err = pcall(function() return v:getNameCoordForPlayer(c, zoom, hideVec) end)
    v:setZ(z)
    if not ok then error(err) end
    V.tagged[#V.tagged + 1] = v
end
V._hideOne = hideOne

local function tags()
    for i = #V.tagged, 1, -1 do V.tagged[i] = nil end
    if not isClient() then return end
    local V3 = JVPBell47.View3D                     -- a 3D camera mod draws the world: a 2D name would land flat on it
    if V3 and V3.blocksExtraDraw() then return end
    local zoom = getCore():getZoom(0)
    for _, s in pairs(R.states) do
        if s.model.armed and not s.vehicle:isRemovedFromWorld() then hideOne(s.vehicle, zoom) end
    end
end

-- After the pin (registered after it), before the frame is drawn.
function V.tags()
    if V.tagsOff then return end
    local ok, err = pcall(tags)
    if not ok then
        V.tagsOff = true
        for i = #V.tagged, 1, -1 do V.tagged[i] = nil end
        JVPBell47.log("name tags at height switched off: " .. tostring(err))
    end
end

-- The name the engine would show over `who` (an IsoPlayer) for the viewer `me` (IsoGameCharacter.updateUserName and
-- renderlast, 42.21), or nil when it would show none.
local function nameText(who, me, index, canSeeAll)
    if not instanceof(who, "IsoPlayer") then return nil end
    local isSelf = who:isLocalPlayer()
    if not isSelf and who:isInvisible() and not canSeeAll then return nil end
    local opts = getServerOptions()
    if not (opts:getBoolean("DisplayUserName") or opts:getBoolean("ShowFirstAndLastName") or canSeeAll) then return nil end
    if isSelf and not getCore():isShowYourUsername() then return nil end
    if not isSelf and not canSeeAll then
        if opts:getBoolean("MouseOverToSeeDisplayName") then return nil end      -- the engine shows those on mouse-over only
        local sq = who:getCurrentSquare()
        if not (sq and sq:getCanSee(index)) then return nil end
    end
    local name = who:getDisplayName() or ""
    local f = Faction.getPlayerFaction(who)
    if f and (who:isShowTag() or isSelf or Faction.getPlayerFaction(me) == f) then
        local tag = f:getTag()
        local col = f:getTagColor() or who:getTagColor()
        if tag and tag ~= "" and col then
            name = string.format("[col=%d,%d,%d][%s][/] %s", math.floor(col:getR() * 255), math.floor(col:getG() * 255),
                math.floor(col:getB() * 255), tag, name)
        end
    end
    return name
end
V._nameText = nameText

-- Our text object for this player, holding `text` (rebuilt only when it changes).
local function textFor(c, text)
    local rec = tdos[c]
    if not rec then
        rec = { tdo = TextDrawObject.new(255, 255, 255, true, true, true, true, true, true), text = nil }
        tdos[c] = rec
    end
    if rec.text ~= text then
        rec.tdo:ReadString(UIFont.Small, text, -1)
        rec.text = text
    end
    return rec.tdo
end

-- OnPostRender: this aircraft's names, where the engine would put them at its height, this frame.
local function drawNames(v, me, index, canSeeAll, zoom, rise)
    local tagZ = tagLevel(v)
    if not tagZ then return end
    if not tagVec then tagVec = Vector2.new() end
    IsoGameCharacter.getNameCoords(v:getX(), v:getY(), tagZ, 0, rise, zoom, tagVec)
    local x, y, total = tagVec:getX(), tagVec:getY(), 0
    local rows = {}
    -- BaseVehicle.layoutPassengerNameCoords: seats in pairs, side by side; a row as tall as its
    -- taller name; then the whole block centred (centerPassengerNameCoords: + total / 2)
    local n = v:getMaxPassengers()
    for seat = 0, n - 1, 2 do
        local a = v:getCharacter(seat)
        local b = seat + 1 < n and v:getCharacter(seat + 1) or nil
        if a or b then
            local row, h = {}, 0
            for k, c in ipairs({ a or false, b or false }) do
                if c then
                    local text = nameText(c, me, index, canSeeAll)
                    local tdo = textFor(c, text or "")
                    h = math.max(h, tdo:getHeight())
                    if text then
                        -- the seat beside it (not "(k == 1) and b or a": a nil b would give a)
                        local other
                        if k == 1 then other = b else other = a end
                        local dx, align = 0, "center"
                        if other then
                            if k == 1 then dx, align = -4, "right" else dx, align = 4, "left" end
                        end
                        row[#row + 1] = { tdo = tdo, x = x + dx, y = y, align = align }
                    end
                end
            end
            rows[#rows + 1] = row
            y = y + h
            total = total + h
        end
    end
    local shift = total / 2
    for _, row in ipairs(rows) do
        for _, e in ipairs(row) do
            e.tdo:setHorizontalAlign(e.align)
            e.tdo:AddBatchedDraw(e.x, e.y + shift - e.tdo:getHeight(), true)
        end
    end
end
V._drawNames = drawNames

local function drawTags()
    if #V.tagged == 0 or not isClient() then return end
    local me = getSpecificPlayer(0)
    if not me then return end
    local index = me:getPlayerNum()
    local canSeeAll = me:canSeeAll()
    local zoom = getCore():getZoom(index)
    local rise = math.floor(160 / math.floor(2 / Core.getTileScale()))   -- the engine's 160 / (2 / tileScale), in ints
    for _, v in ipairs(V.tagged) do
        if not v:isRemovedFromWorld() then drawNames(v, me, index, canSeeAll, zoom, rise) end
    end
end

function V.drawTags()
    if V.tagsOff then return end
    local ok, err = pcall(drawTags)
    if not ok then
        V.tagsOff = true
        JVPBell47.log("name tags at height switched off: " .. tostring(err))
    end
end

-- ---- the extra draw, for when the engine skips it ----
local function draw(s, p, index)
    local v = s.vehicle
    if v:isRemovedFromWorld() then return end
    local mine = p:getVehicle() ~= nil and p:getVehicle() == v
    local home = v:getSquare()
    local lit = v:getCurrentSquare() or home
    if not lit then return end
    -- The aircraft, unless the engine drew it this frame (BaseVehicle.isOnScreen: its whole footprint).
    -- Someone else's view of it: the engine's own rule is "only if its square has been seen", and it
    -- reads that square without checking it exists.
    local drawIt = not v:isOnScreen() and (mine or (home ~= nil and home:isCouldSee(index)))
    if drawIt then
        v:setAlpha(index, 1)
        v:setTargetAlpha(index, 1)
        v:render(v:getX(), v:getY(), v:getZ(), lit:getLightInfo(index), true, false, nil)
    end
    -- (10-07: checked whether or not the aircraft itself was drawn - Jay, "mig and blackhawk still have
    -- character disappearing". A vehicle counts as on screen when any of its footprint is, a seated character
    -- only when his own square is; on the big airframes the engine drew the aircraft and skipped the pilot.)
    -- The crew (Jay 10-06, once the Cessna had it: "blackhawk cant see player good like cessna when
    -- zooming"). The engine skips a seated character whose own square is off screen exactly as it skips
    -- the aircraft - zoomed in at height, the ground under it is - and BaseVehicle.render draws no
    -- passengers, so this brought back the aircraft alone. IsoGameCharacter.render is public and checks
    -- the seat's showPassenger itself (a hidden seat stays hidden), so each occupant the engine did not
    -- draw this frame is drawn here, in the seat, as the engine would. Its own off switch, so a failure
    -- here never takes the aircraft's extra draw with it.
    if mine and not V.crewDrawOff then
        for seat = 0, v:getMaxPassengers() - 1 do
            local c = v:getCharacter(seat)
            if c and not c:isOnScreen() then
                local ok, err = pcall(function()
                    c:render(c:getX(), c:getY(), c:getZ(), lit:getLightInfo(index), true, false, nil)
                end)
                if not ok then
                    V.crewDrawOff = true
                    JVPBell47.log("crew extra draw switched off: " .. tostring(err))
                end
            end
        end
    end
    if drawIt then s.extraDraws = (s.extraDraws or 0) + 1 end
    -- The Tenere on the right bench, by the same rule as the airframe (its own off switch).
    local rec = V.bikes[v:getId()]
    local bike = rec and rec.bike
    if bike and not V.bikeDrawOff and getTimestampMs() - rec.at < 1000 and not bike:isRemovedFromWorld()
        and not bike:isOnScreen() and (mine or (home ~= nil and home:isCouldSee(index))) then
        local ok, err = pcall(function()
            bike:setAlpha(index, 1)
            bike:setTargetAlpha(index, 1)
            bike:render(bike:getX(), bike:getY(), bike:getZ(), lit:getLightInfo(index), true, false, nil)
        end)
        if not ok then
            V.bikeDrawOff = true
            JVPBell47.log("carried bike extra draw switched off: " .. tostring(err))
        end
    end
end

local function frame()
    if isServer() then return end
    -- A 3D camera mod draws the world (View3D): a 2D draw from here would land flat on top of it.
    local V3 = JVPBell47.View3D
    if V3 and V3.blocksExtraDraw() then return end
    local p = getSpecificPlayer(0)
    if not p then return end
    local index = p:getPlayerNum()
    for _, s in pairs(R.states) do
        if s.model.armed then draw(s, p, index) end
    end
end

-- One error and the extra drawing switches itself off for the session: the aircraft still
-- flies, it is just drawn only when the engine chooses to - better than an error every frame.
function V.frame()
    if V.drawOff then return end
    local ok, err = pcall(frame)
    if not ok then
        V.drawOff = true
        V.lastError = tostring(err)
        JVPBell47.log("RENDER ERROR, extra drawing switched off: " .. V.lastError)
    end
end

Events.OnMainMenuEnter.Add(function() V.disabled, V.drawOff, V.crewDrawOff, V.seekOff, V.lastError = false, false, false, false, nil; V.bikeDrawOff, V.bikes = false, {} end)
-- OnTick: after the world update, before the world is drawn.
Events.OnTick.Add(V.pin)
-- After the pin: the engine's own name tag sent out of sight for this frame (10-14).
Events.OnTick.Add(V.tags)
-- OnPostRender fires once per drawn frame, straight after the world is drawn.
Events.OnPostRender.Add(V.frame)
-- And the names drawn at the aircraft's height, once the world is drawn (10-14).
Events.OnPostRender.Add(V.drawTags)
Events.OnMainMenuEnter.Add(function() V.tagsOff = false end)

return V
