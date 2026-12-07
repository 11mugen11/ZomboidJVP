require "JVPMilitaryTrailers"

-- Keeps the olive military trailers at a fixed physics mass while they are towed, so they never
-- weigh down the vehicle towing them (the Hunter MRAP in particular), however full they are.
-- How the engine does it (42.21): BaseVehicle.updateTotalMass sets mass = script mass + the weight
-- of every item container (the cargo bed) + part items, and BaseVehicle.update hands
-- getFudgedMass() to the physics each frame; for a vehicle whose script name contains "Trailer"
-- that is getMass() itself, so a loaded bed would drag the tow vehicle. Fuel and water are part
-- amounts and never counted, but the cargo is. The tow vehicle's engine is only boosted for burnt
-- tows (CarController), so physics mass is the trailer's whole effect on it.
-- The towing car's driver simulates the hitched pair, so each local driver pins the trailer it
-- tows. (getCell():getVehicles() is a Java Set in 42 with no get(i), so no cell scan here.)

local T = JVPMilitaryTrailers

-- One console line every ~5 s while towing (tuning aid; read it from Zomboid\console.txt):
-- masses before the pin, both vehicles' heights, speed and the trailer's tyre/suspension state.
local REPORT_MS = 5000
local lastReport = 0

local function partState(v, id)
    local part = v:getPartById(id)
    if not part then return id .. "=none" end
    local s = string.format("%s=%d", id, part:getCondition())
    if part:getInventoryItem() == nil then s = s .. "(missing)" end
    if part:isContainer() and part:getContainerContentType() == "Air" then
        s = s .. string.format("/%dpsi", math.floor(part:getContainerContentAmount()))
    end
    return s
end

local function report(car, trailer, before)
    local now = getTimestampMs()
    if now - lastReport < REPORT_MS then return end
    lastReport = now
    print(string.format("[JVPMilitaryTrailers] towing %s by %s: trailer mass %.0f (before pin %.0f), car mass %.0f, "
        .. "speed %.1f km/h, z car %.3f trailer %.3f, %s %s %s %s",
        tostring(trailer:getScriptName()), tostring(car:getScriptName()), trailer:getMass(), before, car:getMass(),
        car:getCurrentSpeedKmHour(), car:getZ(), trailer:getZ(),
        partState(trailer, "TireFrontLeft"), partState(trailer, "TireFrontRight"),
        partState(trailer, "SuspensionFrontLeft"), partState(trailer, "SuspensionFrontRight")))
end

local function pin()
    for n = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(n)
        local car = p and p:getVehicle()
        local trailer = car and car:getVehicleTowing()
        if trailer and T.isTrailer(trailer) then
            local before = trailer:getMass()
            trailer:setMass(T.MASS)
            report(car, trailer, before)
        end
    end
end

-- Parking brake. A vehicle nobody drives is held by CarController.park(), which brakes with
-- BaseVehicle.getBrakingForce(); updatePartStats rebuilds that from installed brake parts only
-- (the script's brakingForce is never used), and trailers have none, so a detached trailer had
-- zero brake and crept forward off its nose-heavy stand. Give every loaded JVP trailer a fixed
-- brake (vanilla brakes are 17-25 each, ~100 per car). Towing is unaffected:
-- CarController.updateTrailer sends brakingForce 0 for a towed "Trailer" itself; when the tow
-- vehicle parks, park() is passed on to the trailer, which then holds too.
-- getCell():getVehicles() is a Java Set: walked with its iterator (as C172Phys does).
T.PARK_BRAKE = 60

local function brakes()
    local cell = getCell()
    local set = cell and cell:getVehicles()
    if not set then return end
    local it = set:iterator()
    while it:hasNext() do
        local v = it:next()
        if v and T.isTrailer(v) and v:getBrakingForce() < T.PARK_BRAKE then
            v:setBrakingForce(T.PARK_BRAKE)
        end
    end
end

local warned = false
local warnedBrake = false
Events.OnTick.Add(function()
    local okB, errB = pcall(brakes)
    if not okB and not warnedBrake then
        warnedBrake = true
        print("[JVPMilitaryTrailers] parking brake: " .. tostring(errB))
    end
    local ok, err = pcall(pin)
    if not ok and not warned then
        warned = true
        print("[JVPMilitaryTrailers] mass pin: " .. tostring(err))
    end
end)
