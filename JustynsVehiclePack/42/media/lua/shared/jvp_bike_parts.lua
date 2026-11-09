-- Tenere storage and fixed-body maintenance. Scoped to this vehicle only.
JVPBike = JVPBike or {}
JVPBike.Parts = JVPBike.Parts or {}
JVPBike.ContainerAccess = JVPBike.ContainerAccess or {}
local caps = { BikeCaseFrontLeft=50, BikeCaseFrontRight=50, BikeCaseRearLeft=100, BikeCaseRearRight=100, BikeCaseTop=250 }

function JVPBike.Parts.InitCargo(vehicle, part)
    part:setModelVisible("Default", true)
end

function JVPBike.Parts.CreateCase(vehicle, part)
    local cap = caps[part:getId()]
    if cap then
        part:setContainerCapacity(cap)
        part:setCondition(100)
    end
end

function JVPBike.Parts.InitCase(vehicle, part)
    local cap = caps[part:getId()]
    if cap then part:setContainerCapacity(cap) end
end

function JVPBike.ContainerAccess.Case(vehicle, part, character)
    if not vehicle or not character then return false end
    if character:getVehicle() == vehicle then return true end
    local dx,dy=character:getX()-vehicle:getX(),character:getY()-vehicle:getY()
    return dx*dx+dy*dy <= 9
end

function JVPBike.Parts.CreateBodyPart(vehicle, part)
    if not part:getInventoryItem() then VehicleUtils.createPartInventoryItem(part) end
end

function JVPBike.Parts.InitBodyPart(vehicle, part)
    -- Exhaust geometry is integral to the body; engine mechanics still use its item.
end


function JVPBike.ContainerAccess.Never() return false end
function JVPBike.Parts.Door(vehicle, part)
    part:setInventoryItem(nil)
    if part:getDoor() then
        part:getDoor():setLocked(false)
        part:getDoor():setOpen(true)
    end
end

-- A new seat is initialized once on existing saves. Removing it later is
-- respected: the persisted flag prevents a free replacement on every load.
function JVPBike.Parts.CreatePassengerSeat(vehicle, part)
    VehicleUtils.createPartInventoryItem(part)
    part:getModData().bikePassengerSeatInitialized = true
    part:setModelVisible("Default", part:getInventoryItem() ~= nil)
end
function JVPBike.Parts.InitPassengerSeat(vehicle, part)
    if isClient() then
        part:setModelVisible("Default", part:getInventoryItem() ~= nil)
        return
    end
    if not part:getModData().bikePassengerSeatInitialized then
        if not part:getInventoryItem() then VehicleUtils.createPartInventoryItem(part) end
        part:getModData().bikePassengerSeatInitialized = true
    end
    part:setModelVisible("Default", part:getInventoryItem() ~= nil)
end
return JVPBike
