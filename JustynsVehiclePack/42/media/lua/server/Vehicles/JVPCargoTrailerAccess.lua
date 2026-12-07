require "Vehicles/Vehicles"
require "JVPMilitaryTrailers"

-- Olive cargo trailer bed (850): reachable from anywhere round the trailer while the tarp is rolled
-- up; with the tarp down, only with the tailgate down (or removed), like a vanilla truck bed.
function Vehicles.ContainerAccess.JVPCargoTrailer(vehicle, part, chr)
    if chr:getVehicle() then
        return false
    end
    if not vehicle:isInArea(part:getArea(), chr) then
        return false
    end
    if JVPMilitaryTrailers.isTarpRolled(vehicle) then
        return true
    end
    local gate = vehicle:getPartById("TrunkDoor")
    if gate and gate:getDoor() then
        if not gate:getInventoryItem() then
            return true
        end
        return gate:getDoor():isOpen()
    end
    return true
end
