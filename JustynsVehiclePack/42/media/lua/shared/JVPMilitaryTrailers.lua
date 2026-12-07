require "VehicleLib/Core"
require "VehicleLib/FuelCarrier"
require "VehicleLib/WaterCarrier"

-- Olive drab military trailers (jvp_military_trailers.txt): fuel 10000 L, water 2000 L, cargo with
-- tarp 850. The BW Vehicle Library (required mod) supplies the fuel/water carrier menus, the tank
-- gauge, part animations and tyres; the cargo trailer's tarp logic is copied here under JVP names.

JVPMilitaryTrailers = JVPMilitaryTrailers or {}
local T = JVPMilitaryTrailers

T.FUEL = "Base.JVPFuelTrailerOD"
T.WATER = "Base.JVPWaterTrailerOD"
T.CARGO = "Base.JVPCargoTrailerOD"
T.ALL = { T.FUEL, T.WATER, T.CARGO }

-- Physics mass every one of these trailers is held at, loaded or empty (JVPMilitaryTrailerMass.lua).
T.MASS = 100

local isOurs = {}
for _, n in ipairs(T.ALL) do isOurs[n] = true end

function T.isTrailer(vehicle)
    local name = vehicle and VehicleLib.fullScriptName(vehicle)
    return name ~= nil and isOurs[name] == true
end

-- Fuel: 10000 L. Pumping at 2 ticks a litre (the library default is 10) so a car refuels quickly
-- and a full fill at a station pump is about 20000 ticks; the transfer can be stopped any time and
-- keeps what was moved.
VehicleLib.registerFuelCarrier({
    vehicles = { T.FUEL },
    part = "JVPFuelTrailerTank",
    hoseRange = 10,
    ticksPerLitre = 2,
})

-- Water: 2000 L, at the rear taps.
VehicleLib.registerWaterCarrier({
    vehicles = { T.WATER },
    part = "JVPWaterTrailerTank",
    sourceSearch = 3,
})

-- Cargo bed capacity 500. The bed's part item is vanilla's TrailerTrunk1 (MaxCapacity 100), and an
-- installed item's MaxCapacity caps the part container, so raise both on create and on every load
-- (also fixes trailers spawned before this change), like the Camel Discovery's trunk.
T.CARGO_CAPACITY = 500

function T.CargoBedInit(vehicle, part)
    if not vehicle or not part or part:getId() ~= "TrailerTrunk" or not T.isCargoTrailer(vehicle) then return end
    local item = part:getInventoryItem()
    if item then item:setMaxCapacity(T.CARGO_CAPACITY) end
    part:setContainerCapacity(T.CARGO_CAPACITY)
end

function T.CargoBedCreate(vehicle, part)
    Vehicles.Create.Default(vehicle, part)
    T.CargoBedInit(vehicle, part)
end

-- Cargo trailer tarp: the JVPCargoTrailerTarp part (no item, hidden from Mechanics); its
-- modData.rolled says whether the tarp is rolled up. JVPISCargoTarpAction sets it on the server,
-- client/JVPCargoTrailer shows the matching model, and while it is rolled up the bed can be reached
-- from anywhere round the trailer (otherwise only with the tailgate down).
T.TARP = "JVPCargoTrailerTarp"

function T.isCargoTrailer(vehicle)
    local name = vehicle and VehicleLib.fullScriptName(vehicle)
    return name == T.CARGO
end

function T.tarpPart(vehicle)
    if not T.isCargoTrailer(vehicle) then return nil end
    return vehicle:getPartById(T.TARP)
end

function T.isTarpRolled(vehicle)
    local part = T.tarpPart(vehicle)
    return part ~= nil and part:getModData().rolled == true
end
