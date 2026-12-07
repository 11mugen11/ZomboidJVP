-- Hunter MRAP: who can open the trunk (TruckBed, 500) and the tool storage (JVPToolStorage, 100).
-- Vanilla trunks only open from behind the vehicle with the rear door open, which the Tenere on the
-- rear carrier blocks. These open from:
--   * the rear (TruckBed area) with the rear door open or missing, as vanilla;
--   * either side, standing by the rear half of the vehicle (areas JVPHunterCargoLeft/Right), as long
--     as that side's rear door is unlocked (or missing), so a locked MRAP keeps its cargo locked.
-- Not from inside the vehicle. Container tests run on the client (inventory window) and the server.
require "Vehicles/Vehicles"

local function sideOpen(vehicle, doorId)
    local door = vehicle:getPartById(doorId)
    if not door or not door:getDoor() or not door:getInventoryItem() then return true end
    return not door:getDoor():isLocked()
end

function Vehicles.ContainerAccess.JVPHunterCargo(vehicle, part, chr)
    if not vehicle or not chr or chr:getVehicle() then return false end
    if vehicle:isInArea("TruckBed", chr) then
        local trunk = vehicle:getPartById("TrunkDoor")
        if not trunk or not trunk:getDoor() or not trunk:getInventoryItem() then return true end
        if trunk:getDoor():isOpen() then return true end
    end
    if vehicle:isInArea("JVPHunterCargoLeft", chr) then return sideOpen(vehicle, "DoorRearLeft") end
    if vehicle:isInArea("JVPHunterCargoRight", chr) then return sideOpen(vehicle, "DoorRearRight") end
    return false
end
