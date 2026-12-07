-- Saved on a roof, loaded on that roof - and still in the seat (Heli Pack 0.5.2).
-- Big Boss on the JVPBell47's Workshop page 11-11 (every helicopter had the same code): "when you exit the game while in the helicopter on a roof, the next
-- load in will spawn you on the first floor of the building."
--
-- WHY (read from the 42.21 jar, 11-15):
--   * THE PLAYER. IsoPlayer.load puts a player who was saved sitting in a vehicle on level 0
--     (setZ(0)), and IsoCell.putInVehicle - run by IngameState.enter just before OnGameStart, and on
--     a server's client again when the vehicle's full update arrives - only seats him in a vehicle on
--     THAT level (fastfloor(vehicle z) == fastfloor(his z)). An JVPBell47 parked on a roof is on the roof's
--     level, so he was never put back in: he was left standing on the ground floor under it.
--   * THE AIRCRAFT. BaseVehicle.load clamps the saved physics height into the storey of the saved
--     level (getZ). Presentation.lua lends a running aircraft level 0 for each frame (so its crew is
--     drawn right) and keeps it lent while the game is paused - and quitting from the pause menu
--     saves with it. So a running JVPBell47 on a roof came back inside the storey UNDER the roof.
-- THE FIX:
--   * OnSave (GameWindow.save fires it before the world and its vehicles are written): every lent level
--     and square is handed back first, paused or not; and an aircraft above a roof (the Runtime's
--     groundLevel - in the air the engine says 0) is saved on that roof's level, so it comes back
--     above the roof, not inside the building.
--   * The players are written BEFORE OnSave (PlayerDB.saveLocalPlayersForce, then GameWindow.save), so
--     the seat is kept in his mod data the whole time he sits in an JVPBell47 (written only when it changes).
--     After a load, a player with that note who is not in a vehicle is put back in that seat of the JVPBell47
--     he is standing under - only one off his level (on his own level the game already did it) - the
--     way the game's own putInVehicle and ISEnterVehicle do it (enter, seat position, OnEnterVehicle).
--     On a server the aircraft can arrive after the game starts, so it keeps looking for WAIT_MS; it
--     gives up as soon as he walks off or gets into something himself.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local R = JVPBell47.Runtime
local num = JVPBell47.num
local floor = math.floor

local Resume = {
    KEY = "JVPBell47_seat",   -- the player's mod data: { seat =, running = } while he sits in an JVPBell47
    WAIT_MS = 60000,      -- after a load, how long to look for the aircraft he was saved in
    NEAR = 6.0,           -- tiles: how far from him (on the map) that aircraft may be
    WALKED = 1.5,         -- tiles: he has moved off by himself - leave him be
    noted = {},           -- player index -> the seat (x2, +1 engine running) last written (false = none)
    pending = {},         -- player index -> { seat =, running =, x =, y =, untilMs = }
}
JVPBell47.Resume = Resume

-- The level the ENGINE gave the aircraft (the drawing pass may have lent it level 0 for this frame).
local function engineLevel(v)
    local s = R.lookup(v)
    if s and s.pin then return floor(num(s.pin.z)) end
    return floor(num(v:getZ()))
end
Resume._engineLevel = engineLevel

-- ---- the aircraft's level, as it is saved ----
function Resume.onSave()
    local V = JVPBell47.Presentation
    if V and V.unpin then V.unpin(true) end          -- forced: quitting from the pause menu is paused
    local cell = getCell()
    if not cell then return end
    for _, s in pairs(R.states) do
        local v = s.vehicle
        if v and not v:isRemovedFromWorld() then
            local roof, engine = floor(num(s.groundLevel)), floor(num(v:getZ()))
            if roof > engine and cell:getGridSquare(floor(num(v:getX())), floor(num(v:getY())), roof) then
                v:setZ(roof)
                JVPBell47.log("saved on the roof's level " .. roof .. " (in the air the engine says " .. engine .. ")")
            end
        end
    end
end

-- ---- the seat, kept in his mod data while he sits in one ----
local function seatOf(p)
    local v = p:getVehicle()
    if not v or not JVPBell47.isAircraft(v) then return false, nil end
    local seat = v:getSeat(p)
    if seat == nil or seat < 0 then return false, nil end
    return seat, v
end

local function note(p, index)
    local seat, v = seatOf(p)
    local running = seat and v:isEngineRunning() == true
    local keyId = seat and v.getKeyId and num(v:getKeyId()) or nil   -- which aircraft (saved with it, sent to clients)
    local key = seat and ((keyId or 0) * 64 + seat * 2 + (running and 1 or 0)) or false
    if Resume.noted[index] == key then return end
    Resume.noted[index] = key
    local md = p:getModData()
    if seat then
        md[Resume.KEY] = { seat = seat, running = running, keyId = keyId }
    else
        md[Resume.KEY] = nil
    end
end

-- ---- after a load: back in the seat ----
-- The JVPBell47 he was saved in: one of ours within NEAR of him on the map, NOT on his level (on his own level
-- the game put him back itself), with that seat there and free. The nearest, if two are parked up there.
local function savedAircraft(p, seat, keyId)
    local cell = getCell()
    if not cell then return nil end
    local px, py, pz = num(p:getX()), num(p:getY()), floor(num(p:getZ()))
    local best, bestD = nil, nil
    local it = cell:getVehicles():iterator()
    while it:hasNext() do
        local v = it:next()
        if JVPBell47.isAircraft(v) and not v:isRemovedFromWorld() and engineLevel(v) ~= pz
            and seat < v:getMaxPassengers() and not v:isSeatOccupied(seat)
            and (keyId == nil or not v.getKeyId or num(v:getKeyId()) == keyId) then
            local dx, dy = num(v:getX()) - px, num(v:getY()) - py
            local d = dx * dx + dy * dy
            if d <= Resume.NEAR * Resume.NEAR and (bestD == nil or d < bestD) then best, bestD = v, d end
        end
    end
    return best
end
Resume._savedAircraft = savedAircraft

-- IsoCell.putInVehicle's steps (enter the seat, OnEnterVehicle, the engine resumed for the driver) with
-- ISEnterVehicle:perform's seat position, so the game (and a server) see an ordinary boarding.
local function reseat(p, v, seat, running)
    if not v:enter(seat, p) then return false end
    v:setCharacterPosition(p, seat, "inside")
    v:transmitCharacterPosition(seat, "inside")
    v:playPassengerAnim(seat, "idle")
    triggerEvent("OnEnterVehicle", p)
    if running and v:getDriver() == p then v:resumeRunningAfterLoad() end
    JVPBell47.log(string.format("back in seat %d of the JVPBell47 on level %d after the load (the game leaves a player "
        .. "saved in a vehicle off the ground level on level 0)", seat, engineLevel(v)))
    return true
end
Resume._reseat = reseat

local function settle(p, index, job, now)
    if p:getVehicle() ~= nil then return true end              -- seated (the game did it, or he got in)
    if now > job.untilMs then return true end
    local dx, dy = num(p:getX()) - job.x, num(p:getY()) - job.y
    if dx * dx + dy * dy > Resume.WALKED * Resume.WALKED then return true end
    local v = savedAircraft(p, job.seat, job.keyId)
    return v ~= nil and reseat(p, v, job.seat, job.running)
end

local function armAfterLoad()
    Resume.noted, Resume.pending = {}, {}
    if isServer() then return end
    local now = getTimestampMs()
    for index = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(index)
        if p and p.getModData then
            local saved = p:getModData()[Resume.KEY]
            if type(saved) == "table" and type(saved.seat) == "number" and p:getVehicle() == nil then
                Resume.pending[index] = { seat = saved.seat, running = saved.running == true,
                    keyId = type(saved.keyId) == "number" and saved.keyId or nil,
                    x = num(p:getX()), y = num(p:getY()), untilMs = now + Resume.WAIT_MS }
            end
        end
    end
end

local function tick()
    if isServer() then return end
    if Resume.armNext then                 -- the first tick after OnGameStart (the load is complete)
        Resume.armNext = false
        armAfterLoad()
    end
    local now = getTimestampMs()
    for index = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(index)
        -- (dot access: a character with no mod data is never a player; test stand-ins can be that)
        if p and p.getModData and not p:isDead() then
            local job = Resume.pending[index]
            if job then
                if settle(p, index, job, now) then
                    Resume.pending[index] = nil
                    Resume.noted[index] = nil                   -- the note is rewritten from what he is in now
                end
            else
                note(p, index)
            end
        end
    end
end


local function guarded(name, fn)
    return function(...)
        if Resume.off then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            Resume.off = true
            pcall(function()                   -- off: no note may outlive it (it would be stale next session)
                for i = 0, getNumActivePlayers() - 1 do
                    local q = getSpecificPlayer(i)
                    if q and q.getModData then q:getModData()[Resume.KEY] = nil end
                end
            end)
            JVPBell47.log("SAVE/LOAD SEAT KEEPER ERROR (" .. name .. "), off for this session: " .. tostring(err))
        end
    end
end

Resume.tick = guarded("tick", tick)
Resume.save = guarded("save", Resume.onSave)

-- OnTickEvenPaused: before the world updates, so the world update that follows already has him seated.
-- OnGameStart only arms it: the first tick looks (IngameState.enter has run putInVehicle by then).
Events.OnTickEvenPaused.Add(Resume.tick)
Events.OnSave.Add(Resume.save)
Events.OnGameStart.Add(function() Resume.armNext = true end)
Events.OnMainMenuEnter.Add(function() Resume.noted, Resume.pending, Resume.off, Resume.armNext = {}, {}, false, false end)

return Resume
