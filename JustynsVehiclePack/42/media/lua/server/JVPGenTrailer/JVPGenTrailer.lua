-- Mobile generator trailer (Base.JVP_TrailerGenerator).
--
-- Ported from Autotsar Trailers (Trailers.lua, B42.20 layer) and the battery
-- charger from Tsar's Common Library, trimmed to the generator trailer and
-- renamed so it never touches the original mods' globals or parts.
--
-- How it works: connecting the trailer places a native IsoGenerator on the
-- trailer's square (backed by Base.JVP_GenTrailerPowerUnit). The trailer's own
-- GasTank, JVPGenEngine condition and running flag drive that generator, so the
-- vanilla power grid does the actual work of powering the area.
--
-- The motor is a modData flag on JVPGenEngine rather than a vanilla Engine
-- part: a part named "Engine" makes CarController.updateTrailer() steer the
-- towed trailer's wheels toward the tow vehicle.

JVPGenTrailer = JVPGenTrailer or {}
JVPGenTrailer.Create = {}
JVPGenTrailer.Init = {}
JVPGenTrailer.Update = {}
JVPGenTrailer.UninstallComplete = {}
JVPGenTrailer.Generators = {}

JVPGenTrailer.SCRIPT_NAME = "JVP_TrailerGenerator"
JVPGenTrailer.POWER_UNIT = "Base.JVP_GenTrailerPowerUnit"
JVPGenTrailer.EARTHING_ITEM = "Base.JVP_GenTrailerEarthing"

function JVPGenTrailer.log(message)
    print('[JVPGenTrailer] ' .. tostring(message))
end

--- Generator lookup ------------------------------------------------------------

function JVPGenTrailer.parseGeneratorID(genId)
    local strCoord = genId and string.match(genId, '%d*[-]%d*[-]%d*')
    if not strCoord then return nil end
    local i = string.find(strCoord, "-")
    local x = tonumber(string.sub(strCoord, 1, i-1))
    strCoord = string.sub(strCoord, i+1)
    i = string.find(strCoord, "-")
    local y = tonumber(string.sub(strCoord, 1, i-1))
    local z = tonumber(string.sub(strCoord, i+1))
    return x, y, z
end

function JVPGenTrailer.SearchGenerator(earthing)
    if not earthing then return nil end
    local x, y, z = JVPGenTrailer.parseGeneratorID(earthing:getModData().generatorID)
    if not x then return nil end
    local sqr = getSquare(x, y, z)
    if not sqr then return nil end
    for i=1,sqr:getObjects():size() do
        local generator = sqr:getObjects():get(i-1)
        if instanceof(generator, "IsoGenerator") then
            return generator
        end
    end
    return nil
end

function JVPGenTrailer.getGenerator(earthing)
    if not earthing then return nil end
    local genKey = earthing:getModData().generatorID
    if not genKey then return nil end
    local generator = JVPGenTrailer.Generators[genKey]
    -- The original cached the object forever, so reconnecting on the same
    -- square drove the removed generator instead of the new one.
    if generator and generator:getObjectIndex() == -1 then
        generator = nil
    end
    if not generator then
        generator = JVPGenTrailer.SearchGenerator(earthing)
        JVPGenTrailer.Generators[genKey] = generator
    end
    return generator
end

--- Running state ---------------------------------------------------------------

function JVPGenTrailer.isEngineRunning(trailer)
    local motor = trailer and trailer:getPartById("JVPGenEngine")
    return motor ~= nil and motor:getModData().jvpEngineRunning == true
end

function JVPGenTrailer.setEngineRunning(trailer, running)
    local motor = trailer and trailer:getPartById("JVPGenEngine")
    if not motor then return end
    motor:getModData().jvpEngineRunning = running and true or nil
    trailer:transmitPartModData(motor)
end

function JVPGenTrailer.isHitched(trailer)
    if not trailer then return false end
    return trailer:getVehicleTowedBy() ~= nil or trailer:getVehicleTowing() ~= nil
end

-- The native IsoGenerator stores litres capped at getMaxFuel() (10 on B42),
-- not a percentage. Mirror the trailer tank's fill level into that range.
-- While the tank has fuel the generator keeps at least 1 L, so its own
-- hourly burn can't switch it off before the trailer's tank runs dry; the
-- trailer's Update.Engine stops the motor when the tank is empty.
function JVPGenTrailer.syncGeneratorFuel(generator, gasTank)
    if not generator or not gasTank or gasTank:getContainerCapacity() <= 0 then return end
    local amount = gasTank:getContainerContentAmount()
    local maxFuel = generator:getMaxFuel()
    local fuel = 0
    if amount > 0 then
        fuel = math.max(math.min(maxFuel, 1.0), amount / gasTank:getContainerCapacity() * maxFuel)
    end
    generator:setFuel(fuel)
end

-- Vehicle part scripts only run while BaseVehicle.needPartsUpdate is set.
-- Vanilla sets it from engine state changes and drivers, neither of which
-- this trailer has, so without this the trailer updated once when started
-- and then never again: the native generator ran on its own internal fuel,
-- switched itself off when that ran out, and the trailer's running flag
-- (and motor sound) stayed on.
function JVPGenTrailer.keepUpdating(trailer)
    if trailer and JVPGenTrailer.isEngineRunning(trailer) then
        trailer:setNeedPartsUpdate(true)
    end
end

-- Server/SP: re-arm running trailers every game minute, which also covers
-- trailers that were running when the save was loaded or their chunk streamed in.
local function keepRunningTrailersUpdating()
    if isClient() then return end
    local cell = getCell()
    local vehicles = cell and cell:getVehicles()
    if not vehicles then return end
    -- B42 returns a live Set; snapshot it before walking (as C172Parking does).
    local snapshot = ArrayList.new()
    snapshot:addAll(vehicles)
    for i=0,snapshot:size()-1 do
        local v = snapshot:get(i)
        if v and v:getPartById("JVPGenEngine") then
            JVPGenTrailer.keepUpdating(v)
        end
    end
end
Events.EveryOneMinute.Add(keepRunningTrailersUpdating)

--- Engine ------------------------------------------------------------------------

-- Mirrors Vehicles.Create.Engine's condition roll without the VehicleEngine plumbing.
function JVPGenTrailer.Create.Engine(trailer, part)
    part:setRandomCondition(nil)
end

-- Mirrors Vehicles.Update.Engine's temperature model, keyed on the modData flag.
function JVPGenTrailer.updateEngineTemperature(vehicle, part, elapsedMinutes)
    if not Vehicles.elaspedMinutesForEngine[vehicle:getId()] then
        Vehicles.elaspedMinutesForEngine[vehicle:getId()] = 0
    end
    local partData = part:getModData()
    if not tonumber(partData.temperature) then
        partData.temperature = 0
    end
    local previousTemp = partData.temperature
    if JVPGenTrailer.isEngineRunning(vehicle) then
        partData.temperature = math.min(partData.temperature + ZombRand(0, 3) * elapsedMinutes, 100)
    elseif partData.temperature > 0 then
        partData.temperature = math.max(partData.temperature - 2 * elapsedMinutes, 0)
    end
    Vehicles.elaspedMinutesForEngine[vehicle:getId()] =
        Vehicles.elaspedMinutesForEngine[vehicle:getId()] + elapsedMinutes
    if isServer() and VehicleUtils.compareFloats(previousTemp, partData.temperature, 2)
        and Vehicles.elaspedMinutesForEngine[vehicle:getId()] > 2 then
        Vehicles.elaspedMinutesForEngine[vehicle:getId()] = 0
        vehicle:transmitPartModData(part)
    end
end

-- Same wear roll the vanilla engine gets through Vehicles.LowerCondition.
function JVPGenTrailer.wearEngine(vehicle, part)
    if not JVPGenTrailer.isEngineRunning(vehicle) then return end
    if part:getCondition() < 70 and ZombRand(part:getCondition() * 2) == 0 then
        part:setCondition(part:getCondition() - 1)
    end
end

function JVPGenTrailer.Update.Engine(vehicle, part, elapsedMinutes)
    JVPGenTrailer.updateEngineTemperature(vehicle, part, elapsedMinutes)
    JVPGenTrailer.wearEngine(vehicle, part)
    -- No VehicleEngine is left to stall on an empty tank, so stop explicitly.
    if JVPGenTrailer.isEngineRunning(vehicle) then
        local gasTank = vehicle:getPartById("GasTank")
        local amount = gasTank and gasTank:getContainerContentAmount() or 0
        if amount <= 0 or part:getCondition() < 1 then
            JVPGenTrailer.setEngineRunning(vehicle, false)
        end
    end
    local generator = JVPGenTrailer.getGenerator(vehicle:getPartById("JVPGenEarthing"))
    if JVPGenTrailer.isEngineRunning(vehicle) then
        JVPGenTrailer.keepUpdating(vehicle)
        if generator then
            -- Re-arms the generator if its own update switched it off while
            -- the trailer still has fuel (it no-ops while already on).
            JVPGenTrailer.syncGeneratorFuel(generator, vehicle:getPartById("GasTank"))
            generator:setActivated(true)
            generator:getModData().generatorTimer = 5
        end
    else
        if generator then
            generator:setActivated(false)
            if generator:getModData().generatorTimer and generator:getModData().generatorTimer > 0 then
                generator:getModData().generatorTimer = generator:getModData().generatorTimer - 1
            end
        end
        -- Idle like a parked car once the motor is off and has cooled down.
        local timer = generator and generator:getModData().generatorTimer or 0
        if (tonumber(part:getModData().temperature) or 0) <= 0 and timer <= 0 then
            vehicle:setNeedPartsUpdate(false)
        end
    end
end

--- Fuel ----------------------------------------------------------------------------

-- Vehicles.Update.GasTank only burns fuel while isEngineRunning(), which is
-- always false here, so the burn is reimplemented on the running flag.
function JVPGenTrailer.burnFuel(trailer, part, elapsedMinutes)
    if not part:getInventoryItem() then return end
    local amount = part:getContainerContentAmount()
    if elapsedMinutes > 0 and amount > 0 and JVPGenTrailer.isEngineRunning(trailer) then
        local amountOld = amount
        local qualityMultiplier = ((100 - trailer:getScript():getEngineQuality()) / 200) + 1
        local gasMultiplier = (90000 / qualityMultiplier) * 3
        local newAmount = (800 / gasMultiplier) * SandboxVars.CarGasConsumption
        newAmount = newAmount * (1000/2500.0)
        amount = amount - elapsedMinutes * newAmount
        if part:getCondition() < 70 then
            if ZombRand(part:getCondition() * 2) == 0 then
                amount = amount - 0.01
            end
        end
        part:setContainerContentAmount(amount, false, true)
        amount = part:getContainerContentAmount()
        local precision = (amount < 0.5) and 2 or 1
        if VehicleUtils.compareFloats(amountOld, amount, precision) then
            trailer:transmitPartModData(part)
        end
    end
end

function JVPGenTrailer.Update.GasTank(trailer, part, elapsedMinutes)
    JVPGenTrailer.burnFuel(trailer, part, elapsedMinutes)
    local generator = JVPGenTrailer.getGenerator(trailer:getPartById("JVPGenEarthing"))
    if generator then
        if elapsedMinutes > 0 and JVPGenTrailer.isEngineRunning(trailer) then
            JVPGenTrailer.syncGeneratorFuel(generator, part)
        end
        local enginePart = trailer:getPartById("JVPGenEngine")
        local enginePartCondition = enginePart and enginePart:getCondition() or 0
        generator:setCondition(enginePartCondition)
        if enginePartCondition < 1 then
            generator:setActivated(false)
        end
    end
end

function JVPGenTrailer.UninstallComplete.GasTank(trailer, part, item)
    local generator = JVPGenTrailer.getGenerator(trailer:getPartById("JVPGenEarthing"))
    if generator then
        generator:setFuel(0.0)
        generator:setActivated(false)
    end
end

--- Battery ---------------------------------------------------------------------------

-- Vehicles.Update.Battery only charges while isEngineRunning(); this charges at
-- the same vanilla rate while the generator motor runs.
function JVPGenTrailer.Update.Battery(vehicle, part, elapsedMinutes)
    local item = part:getInventoryItem()
    if item then
        local chargeOld = item:getCurrentUsesFloat()
        local charge = chargeOld
        if elapsedMinutes > 0 and JVPGenTrailer.isEngineRunning(vehicle) then
            charge = math.min(charge + elapsedMinutes * 0.001, 1.0)
        end
        if charge ~= chargeOld then
            item:setUsedDelta(charge)
            if VehicleUtils.compareFloats(chargeOld, charge, 2) then
                vehicle:transmitPartUsedDelta(part)
            end
        end
    end
end

-- Battery charger slots spawn empty.
function JVPGenTrailer.Create.BatteryCharger(trailer, part)
    part:setInventoryItem(nil)
    trailer:transmitPartItem(part)
end

-- The original keyed this on isEngineRunning(), which can never be true on
-- this trailer, so its charger never charged anything.
function JVPGenTrailer.Update.BatteryCharger(trailer, part, elapsedMinutes)
    local item = part:getInventoryItem()
    if not item then return end
    local chargeOld = item:getCurrentUsesFloat()
    local charge = chargeOld
    if elapsedMinutes > 0 and JVPGenTrailer.isEngineRunning(trailer) then
        charge = math.min(charge + elapsedMinutes * 0.001, 1.0)
    end
    if charge ~= chargeOld then
        item:setCurrentUsesFloat(charge)
        if VehicleUtils.compareFloats(chargeOld, charge, 2) then
            trailer:transmitPartUsedDelta(part)
        end
    end
end

--- Earthing ---------------------------------------------------------------------------

function JVPGenTrailer.Create.Earthing(trailer, part)
    part:setInventoryItem(nil)
    trailer:transmitPartItem(part)
end

-- Clear a stale connection if its generator no longer exists.
function JVPGenTrailer.Init.Earthing(trailer, part)
    if part:getInventoryItem() and JVPGenTrailer.SearchGenerator(part) == nil then
        part:setInventoryItem(nil)
        trailer:transmitPartItem(part)
    end
end
