-- Vehicle-part callbacks named by scripts/vehicles/jvpbell47_vehicle.txt. Used by no other vehicle.
--
-- In lua/shared, not lua/server: the game finds these by walking _G from the dotted name in
-- the script with no nil check, inside vehicle creation. A missing table there does not lose a
-- feature, it aborts the spawn - so the table has to exist in every context.

JVPBell47Parts = JVPBell47Parts or {}
JVPBell47Parts.Create = JVPBell47Parts.Create or {}
JVPBell47Parts.Init = JVPBell47Parts.Init or {}
JVPBell47Parts.Use = JVPBell47Parts.Use or {}
JVPBell47Parts.Update = JVPBell47Parts.Update or {}

local MIN_FUEL_FRACTION = 0.10
local MIN_ENGINE_CONDITION = 20

-- Vanilla's roll, then a floor: an empty tank removes the Start Engine option altogether.
function JVPBell47Parts.Create.GasTank(vehicle, part)
    Vehicles.Create.GasTank(vehicle, part)
    if vehicle:isBurnt() or not part:getInventoryItem() then return end
    local capacity = part:getContainerCapacity()
    if capacity <= 0 then return end
    local floor = capacity * MIN_FUEL_FRACTION
    if part:getContainerContentAmount() < floor then
        part:setContainerContentAmount(floor + capacity * 0.05 * ZombRand(100) / 100)
    end
end

-- Fuel (10-06; Jay: "make sure fuel and everything is good like we had to fix for cessna"). The Cessna's
-- multiplayer report: took off at ~90%, landed at ~70%, came back to it - "no fuel". The game bills a tank
-- for ALL the game time since its last update in one call (VehicleParts.updatePart: (world age - last
-- updated) x 60 game minutes, 42.21), and vanilla's GasTank burn has no limit on that call - so an aircraft
-- coming back into range with its engine running pays for the whole time away at once. The burn itself is
-- vanilla's, untouched; each call may only bill as much game time as the server's REAL clock has let pass
-- (FUEL_RATE_LIMIT x, at most FUEL_MAX_GAP game minutes of credit), at any day length or game speed. The
-- first update after a load only starts the clock. Server side, like every vehicle part update.
local FUEL_RATE_LIMIT = 3.0
local FUEL_MAX_GAP = 2.0                 -- game minutes; the game bills about one game minute per call
local fuelClock = {}                   -- vehicle id -> server ms of its last billed update
JVPBell47Parts._fuelClock = fuelClock

-- Game minutes per real second right now: the day length, times the game speed (fast-forward, sleep).
local function gameMinutesPerRealSecond()
    local gt = getGameTime()
    local mpd = gt and gt:getMinutesPerDay() or 0
    if type(mpd) ~= "number" or mpd ~= mpd or mpd <= 0 then mpd = 90 end
    local speed = gt and gt:getTrueMultiplier() or 1
    if type(speed) ~= "number" or speed ~= speed or speed < 1 then speed = 1 end
    return 1440 / (mpd * 60) * speed
end

function JVPBell47Parts.fuelMinutes(vehicle, elapsedMinutes)
    if type(elapsedMinutes) ~= "number" or elapsedMinutes ~= elapsedMinutes or elapsedMinutes <= 0 then return 0 end
    local id = vehicle:getId()
    local now = getTimestampMs()
    local last = fuelClock[id]
    fuelClock[id] = now
    if not last then return 0 end
    local credit = math.min(FUEL_MAX_GAP, math.max(0, now - last) / 1000 * gameMinutesPerRealSecond())
    local billable = math.min(elapsedMinutes, FUEL_RATE_LIMIT * credit)
    if billable < elapsedMinutes - 1.5 then
        JVPBell47.log(("fuel: aircraft %s was handed %.1f game minutes at once, billed %.1f"):format(
            tostring(id), elapsedMinutes, billable))
    end
    return billable
end

-- Unattended engine (0.1.7; Jay, 10-10: "add the sandbox to all of them" - the AH-1's and the Cessna's). The
-- Cessna's 1.10.1 net, after a multiplayer report of an engine that looked off to its pilot but ran on in the
-- server until the tank was dry: an engine running with nobody in the PILOT's seat for the sandbox's
-- EngineAutoOff seconds is switched off here, in the tank's update - on the server, where the engine lives (a
-- client's shutOff changes only its own copy; the server's goes to every client; a multiplayer client's parts
-- update only their radios, so this never runs there). In single player too: a parked JVPBell47 left running
-- stops instead of burning its tank. An aircraft out of everyone's range is a VirtualVehicle (no shutOff):
-- left alone until it is loaded again, when this runs on it.
-- The setting: default 60, 0 switches it off at the next check, -1 never. Read on every check, so a change in
-- the admin panel applies at once.
local UNATTENDED_SEC = 60
local unattendedSince = {}             -- vehicle id -> server ms its running engine was first seen with no pilot
JVPBell47Parts.UNATTENDED_SEC = UNATTENDED_SEC
JVPBell47Parts._unattendedSince = unattendedSince

function JVPBell47Parts.unattendedSec()
    local sv = SandboxVars and SandboxVars.JVPBell47
    local d = sv and tonumber(sv.EngineAutoOff)
    if d == nil or d ~= d then return UNATTENDED_SEC end
    return d
end

function JVPBell47Parts.shutOffUnattended(vehicle)
    if not instanceof(vehicle, "BaseVehicle") then return false end
    local id = vehicle:getId()
    local limit = JVPBell47Parts.unattendedSec()
    if limit < 0 or not vehicle:isEngineRunning() or vehicle:getDriver() ~= nil then
        unattendedSince[id] = nil
        return false
    end
    local now = getTimestampMs()
    local since = unattendedSince[id] or now
    unattendedSince[id] = since
    if now - since < limit * 1000 then return false end
    unattendedSince[id] = nil
    vehicle:shutOff()
    JVPBell47.log(("engine: aircraft %s ran %.0f s with nobody in the pilot's seat - switched off"):format(
        tostring(id), (now - since) / 1000))
    return true
end

function JVPBell47Parts.Update.GasTank(vehicle, part, elapsedMinutes)
    if JVPBell47Parts.shutOffUnattended(vehicle) then return end
    local minutes = JVPBell47Parts.fuelMinutes(vehicle, elapsedMinutes)
    if minutes > 0 then Vehicles.Update.GasTank(vehicle, part, minutes) end
    -- multiplayer (0.1.8): a pilot who dropped out mid-air stops reporting - the server's ground footprint
    -- comes back here too, not only once a game minute (server/JVPBell47/Server.lua; part updates run there)
    if isServer() and JVPBell47Server and JVPBell47Server.check then pcall(JVPBell47Server.check) end
end

function JVPBell47Parts.Create.Engine(vehicle, part)
    Vehicles.Create.Engine(vehicle, part)
    if vehicle:isBurnt() then return end
    if part:getCondition() < MIN_ENGINE_CONDITION then
        part:setCondition(MIN_ENGINE_CONDITION + ZombRand(15))
    end
end

-- Part models are not drawn until something shows them, and these parts never hold an item
-- (which is the only thing vanilla shows models for).
function JVPBell47Parts.Init.Show(vehicle, part)
    part:setAllModelsVisible(true)
    if part:getId() == "JVPBell47_Rotor" and instanceof(vehicle, "BaseVehicle") then
        JVPBell47Parts.noteShownRotor(vehicle, part)
    end
end

-- The rotor parts this hook has shown on each aircraft (client/JVPBell47/Rotor.lua reads it). 2026-10-06,
-- Jay: "all helis now have a stationary rotor with a spinning one after I came back to the area from a
-- short drive". 42.21: an aircraft out of range is kept as a VirtualVehicle holding its PARTS. Coming
-- back, BaseVehicle.addToWorld loads a fresh aircraft, whose createPhysics -> initParts runs this hook on
-- the fresh parts (the still, shared rotor joins the draw list, keyed by that part object); THEN
-- VirtualVehicleManager.removeFromMeta -> adoptParts swaps the old parts in. The fresh rotor part is
-- gone but its still rotor stays in the draw list, and the spinning copy goes on the adopted part.
-- Kept by vehicle id with the vehicle object beside it: ids are reused.
JVPBell47Parts.ShownRotors = JVPBell47Parts.ShownRotors or {}
function JVPBell47Parts.noteShownRotor(vehicle, part)
    local id = vehicle:getId()
    local rec = JVPBell47Parts.ShownRotors[id]
    if not rec or rec.vehicle ~= vehicle then
        rec = { vehicle = vehicle, parts = {} }
        JVPBell47Parts.ShownRotors[id] = rec
    end
    for _, p in ipairs(rec.parts) do
        if p == part then return end
    end
    rec.parts[#rec.parts + 1] = part
end

-- Getting in (0.1.2, Jay: "both should have large get in box"). E in any of the ten boarding
-- areas beside the cabin (five a side, the cockpit doors carry the front pair) boards the PILOT's
-- seat while it is free - the only seat that flies, and the one a player walking up to the
-- aircraft wants - then the free seats on the player's own side, front to back (on the right the
-- co-pilot, door gunner, troop seat; on the left the door gunner, troop seat), then the far side's,
-- so nobody walks round the nose while a seat on his own side is free. Vanilla does the rest as its
-- own door "use" would (ISVehicleMenu.onEnter): walk to that seat's outside spot, round the nose
-- if it is on the other side, open the cockpit door if it has one, climb in, close it. With every
-- seat taken or removed it says so, as on a car.
--
-- Why not vanilla's door "use": in 42.21 E only goes through a part whose boarding area the
-- player stands in (BaseVehicle.getUseablePart; getBestSeat always answers -1), within 6 tiles of
-- the centre by MANHATTAN distance - 4.24 m at every heading - and a door only enters its own
-- seat. The cockpit sits 5.6 m ahead, so a door at the cockpit can never be in reach at every
-- heading, and the cabin seats have no door at all. (tools/tests/entry_check.py replays the
-- engine's side of it.)
--
-- Called by the game through VehicleUtils.callLua with no error guard, and on a client only (E
-- is a local player's key), so every engine call is a plain getter on the objects it was given.
local PILOT_SEAT = 0
-- After the pilot's seat: the player's own side front to back, then the far side's (seats: 0 / 1
-- cockpit left / right, 2 / 3 door gunners left / right, 4 / 5 troop seats left / right).
local ORDER_LEFT = { 0, 2, 1 }      -- the Bell 47's bench: the pilot (left), then the middle seat (boards on the left), then the passenger
local ORDER_RIGHT = { 0, 1, 2 }

local function seatFree(vehicle, seat)
    return seat < vehicle:getMaxPassengers() and vehicle:getCharacter(seat) == nil
        and vehicle:isSeatInstalled(seat)
end

-- Which side of the aircraft a boarding part is on: every right-hand one's id ends in "Right"
-- (DoorFrontRight, JVPBell47BoardMidRight ...; entry_check.py holds the script to that).
function JVPBell47Parts.isRightSide(part)
    local id = part ~= nil and part:getId() or nil
    return type(id) == "string" and string.sub(id, -5) == "Right"
end

function JVPBell47Parts.boardingSeat(vehicle, part)
    local order = JVPBell47Parts.isRightSide(part) and ORDER_RIGHT or ORDER_LEFT
    for i = 1, #order do
        if seatFree(vehicle, order[i]) then return order[i] end
    end
    return PILOT_SEAT       -- all taken or removed: vanilla's onEnter tells the player why
end

-- 0.1.6 (Jay, 2026-10-06: spawned one on the Knox Air Guard perimeter gate, pressed E, "lua crashed
-- out"). With the seat's outside spot blocked, vanilla's processEnter boards the nearest unblocked
-- seat that can move across to it, then reads THAT seat's door with no nil check
-- (getPassengerDoor(seat2):getDoor(), ISVehicleMenu.lua 1444 in 42.21; processShiftEnter does the
-- same) - and the gunner and troop seats have no door. So a free seat is boarded here the way
-- processEnter does it, door reads guarded; the rest (someone in the seat, an item on it, the
-- seat removed) is still vanilla's onEnter, which only says why.
local function closeIfOpen(player, vehicle, seat)
    local part = vehicle:getPassengerDoor(seat)
    local door = part and part:getDoor()
    if door and door:isOpen() then
        ISTimedActionQueue.add(ISCloseVehicleDoor:new(player, vehicle, part))
    end
end

function JVPBell47Parts.enter(player, vehicle, seat)
    if vehicle:isSeatOccupied(seat) or not vehicle:isSeatInstalled(seat) then
        ISVehicleMenu.onEnter(player, vehicle, seat)
        return
    end
    if player:isBlockMovement() then return end
    if not vehicle:isEnterBlocked(player, seat) then
        ISVehicleMenu.onEnterAux(player, vehicle, seat)
        return
    end
    local from = ISVehicleMenu.getBestSwitchSeatEnter(player, vehicle, seat)
    if from == nil then return end           -- every way in is blocked: vanilla says nothing either
    ISVehicleMenu.onEnterAux(player, vehicle, from)
    ISTimedActionQueue.add(ISSwitchVehicleSeat:new(player, seat))
    closeIfOpen(player, vehicle, from)
end

function JVPBell47Parts.Use.Board(vehicle, part, player)
    if vehicle == nil or player == nil or player:getVehicle() ~= nil then return end
    -- ISVehicleMenu is the client's vehicle UI; this file also loads where there is none
    if ISVehicleMenu == nil or ISVehicleMenu.onEnter == nil then return end
    JVPBell47Parts.enter(player, vehicle, JVPBell47Parts.boardingSeat(vehicle, part))
end

return JVPBell47Parts
