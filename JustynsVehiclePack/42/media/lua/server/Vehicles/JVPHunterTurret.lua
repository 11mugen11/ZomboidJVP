-- Hunter MRAP (Base.JVPHunterMRAP): part functions for its M2 roof turret.
-- Aiming, firing, ammo use, reloading and multiplayer sync all come from the Military Tool Kit
-- (required mod), which works on any vehicle with its Turrent / Browning_M2 parts and a gunner in
-- seat 1. These functions only change what the vehicle spawns with:
--   * the M2 is always fitted (the tool kit's own create fits it 30% of the time) and comes with a
--     starter belt of 12.7x99mm rounds in the gun's ammo container;
--   * the desert turret armour and gun shield are fixed dressing parts with no item, always shown.
-- Part lua functions run where the vehicle is created (server / single player) and, for init,
-- on every client that loads it.
require "Vehicles/Vehicles"

JVPHunter = JVPHunter or {}
JVPHunter.Turret = JVPHunter.Turret or {}
local T = JVPHunter.Turret

T.AMMO = "Base.127x99mm"        -- the round the tool kit's Browning_M2 fires (item weight 0.1)
T.STARTER_ROUNDS = 50           -- gun container holds 10 weight = 100 rounds

-- Browning_M2 create: fit the gun item (Base.Browning_M2 resolves to the tool kit's Browning_M22 on
-- this mechanicType 2 vehicle), show it at rest and load the starter belt.
function Vehicles.Create.JVPHunterM2(vehicle, part)
    if not part then return end
    if not part:getInventoryItem() then VehicleUtils.createPartInventoryItem(part) end
    part:setModelVisible("Muzzle", false)
    if not part:getInventoryItem() then return end
    part:setModelVisible("Default", true)
    vehicle:playPartAnim(part, "Static")
    local box = part:getItemContainer()
    if box and box:isEmpty() and getScriptManager():FindItem(T.AMMO) then
        box:AddItems(T.AMMO, T.STARTER_ROUNDS)
    end
end

-- Turret armour / gun shield: no item to install, so the model is simply always shown.
function Vehicles.Create.JVPHunterTurretDress(vehicle, part)
    if part then part:setModelVisible("Default", true) end
end

function Vehicles.Init.JVPHunterTurretDress(vehicle, part)
    if part then part:setModelVisible("Default", true) end
end
