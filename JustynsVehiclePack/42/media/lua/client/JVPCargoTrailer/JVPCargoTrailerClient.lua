require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/ISUI/ISVehiclePartMenu"
require "VehicleLib/PartAnimation"
require "JVPMilitaryTrailers"
require "TimedActions/JVPISCargoTarpAction"

-- Olive cargo trailer, client side:
--  * Roll Up Tarp / Roll Down Tarp in the vehicle menu (radial and right-click)
--  * the tarp model: Covered, or Rolled (bare bows, tarp bundled at the front) while modData.rolled
--  * the tailgate: while open, the TrunkDoor's "Open" model (dropped) and a doorway over the closed one
-- Model visibility is per client; the states themselves are synced part data.

local T = JVPMilitaryTrailers
local ICON_UP = "media/ui/vehicles/vehicle_windowOPEN.png"
local ICON_DOWN = "media/ui/vehicles/vehicle_windowCLOSED.png"

function T.onTarp(playerObj, vehicle, rollUp)
    if playerObj:getVehicle() then
        ISVehicleMenu.onExit(playerObj)
    end
    local tarp = T.tarpPart(vehicle)
    local action = ISPathFindAction:pathToVehicleArea(playerObj, vehicle, tarp and tarp:getArea() or "TruckBed")
    ISTimedActionQueue.add(action)
    ISTimedActionQueue.add(JVPISCargoTarpAction:new(playerObj, vehicle, rollUp))
end

local function addTarpOption(playerIndex, context, slice, vehicle)
    local playerObj = getSpecificPlayer(playerIndex)
    if not playerObj or not vehicle or playerObj:DistToProper(vehicle) >= 4 or not T.tarpPart(vehicle) then
        return
    end
    local rollUp = not T.isTarpRolled(vehicle)
    local text = getText(rollUp and "ContextMenu_JVPCargo_RollUp" or "ContextMenu_JVPCargo_RollDown")
    if slice then
        slice:addSlice(text, getTexture(rollUp and ICON_UP or ICON_DOWN), T.onTarp, playerObj, vehicle, rollUp)
    elseif context then
        context:addOption(text, playerObj, T.onTarp, vehicle, rollUp)
    end
end

local vanillaFillPartMenu = ISVehicleMenu.FillPartMenu
function ISVehicleMenu.FillPartMenu(playerIndex, context, slice, vehicle)
    vanillaFillPartMenu(playerIndex, context, slice, vehicle)
    local ok, err = pcall(addTarpOption, playerIndex, context, slice, vehicle)
    if not ok then
        print("[JVPCargoTrailer] tarp menu: " .. tostring(err))
    end
end

VehicleLib.registerPartAnimation({
    vehicles = { T.CARGO },
    part = T.TARP,
    stepMs = 200,
    idle = { "Covered" },
    tracks = { { frames = { "Rolled" } } },
    isActive = function(vehicle)
        return T.isTarpRolled(vehicle)
    end,
})

local function gateState(vehicle)
    local part = vehicle:getPartById("TrunkDoor")
    if not part then
        return false, false
    end
    local door = part:getDoor()
    return part:getInventoryItem() ~= nil, door ~= nil and door:isOpen() == true
end

VehicleLib.registerPartAnimation({
    vehicles = { T.CARGO },
    part = "TrunkDoor",
    stepMs = 150,
    idle = {},
    tracks = { { frames = { "Open" } } },
    isActive = function(vehicle)
        local installed, open = gateState(vehicle)
        return installed and open
    end,
})

VehicleLib.registerPartAnimation({
    vehicles = { T.CARGO },
    part = T.TARP,
    stepMs = 150,
    idle = {},
    tracks = { { frames = { "WayT" } } },
    isActive = function(vehicle)
        local installed, open = gateState(vehicle)
        return open or not installed
    end,
})
