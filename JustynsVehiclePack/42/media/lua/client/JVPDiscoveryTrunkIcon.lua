-- Camel Discovery (Base.lrdisco1camel) trunk icon. See 42/ROVER_CAMEL_KIT.txt section 5.
--
-- The inventory window's TruckBed button uses the Defender's trunk icon. The part keeps its id (TruckBed) so
-- existing trunks keep their loot; only the button picture changes.
-- (The side-hinged opening rear door that used to live in this file, as JVPDiscoveryRearDoor.lua, was removed
-- on 2026-12-07 at the user's request: the Camel keeps its stock body and TrunkDoor.)

JVPDiscoveryTrunkIcon = JVPDiscoveryTrunkIcon or {}
local R = JVPDiscoveryTrunkIcon

R.SCRIPT = "Base.lrdisco1camel"
R.TRUNK_ICON = getTexture("media/textures/Container_JVPDEF89_110trunk.png")

local function isDisco(v)
    local s = v and v:getScript()
    return s ~= nil and s:getFullName() == R.SCRIPT
end

require "ISUI/ISInventoryPage"
local addContainerButton = ISInventoryPage.addContainerButton
function ISInventoryPage:addContainerButton(container, texture, name, tooltip)
    if texture == nil and R.TRUNK_ICON and container and container:getType() == "TruckBed" then
        local part = container:getVehiclePart()
        if part and isDisco(part:getVehicle()) then texture = R.TRUNK_ICON end
    end
    return addContainerButton(self, container, texture, name, tooltip)
end
