-- JVP Defender 90 (Base.JVPDefender90): trunk capacity and cargo-proof physics mass.
-- See 42/DEFENDER_90.txt.

JVPDefender = JVPDefender or {}
local D = JVPDefender

D.SCRIPT = "Base.JVPDefender90"
D.TRUNK_CAPACITY = 400

function D.isDefender(vehicle)
    local script = vehicle and vehicle:getScript()
    return script ~= nil and script:getFullName() == D.SCRIPT
end

-- Main trunk 400. The part item is the DAMN library's damnCraft.Trunk, and an installed item's
-- MaxCapacity caps the part container, so raise both on create and on every load (also fixes
-- Defenders spawned before this change), like the Camel Discovery's and Rancher's trunks.
function D.TrunkInit(vehicle, part)
    if not D.isDefender(vehicle) or not part then return end
    local item = part:getInventoryItem()
    if item and item.setMaxCapacity then item:setMaxCapacity(D.TRUNK_CAPACITY) end
    part:setContainerCapacity(D.TRUNK_CAPACITY)
end

function D.TrunkCreate(vehicle, part)
    Vehicles.Create.Default(vehicle, part)
    D.TrunkInit(vehicle, part)
end

-- Front bull bar (2026-12-06; user: "the defender is missing its bull bar from the original mod").
-- The DAMN library shows the part's model only from its init/install functions, and only while an item is
-- fitted (DAMN.Parts:mainPartFn), and its default is applied once per part (defaultPartSet_DAMNBumperFront),
-- so a Defender whose bumper slot came up empty, or whose model visibility fell out of step with the fitted
-- item, never got the bull bar back. Two fixes:
--  * FrontInit (the part's lua init, JVPDefender90.txt) runs DAMN's own init, then once per vehicle (mod data
--    JVPBullbarRepair) fits the bull bar if the slot is empty or holds the plain bumper. Server / SP only; a
--    bull bar taken off later stays off.
--  * syncFront shows exactly the model of the fitted item (none when the slot is empty); FrontInit and the
--    client tick below both call it, so the model always follows the item.
D.FRONT_PART = "DAMNBumperFront"
D.BULLBAR = "Base.JVPDefenderBullbarFrontA"
D.FRONT_MODELS = {
    ["Base.JVPDefenderBumperFront0"] = "FrontBumper0",
    ["Base.JVPDefenderBullbarFrontA"] = "FrontBullbarA",
}

function D.syncFront(vehicle)
    local part = vehicle and vehicle:getPartById(D.FRONT_PART)
    if not part then return end
    local item = part:getInventoryItem()
    local fitted = item and item:getFullType()
    for itemType, model in pairs(D.FRONT_MODELS) do
        part:setModelVisible(model, fitted == itemType)
    end
end

function D.FrontInit(vehicle, part)
    if JVPDEF89 and JVPDEF89.Init and JVPDEF89.Init.BumperFront then
        JVPDEF89.Init.BumperFront(vehicle, part)
    end
    if not D.isDefender(vehicle) or not part then return end
    if not isClient() then
        local md = vehicle:getModData()
        if not md.JVPBullbarRepair then
            md.JVPBullbarRepair = true
            local item = part:getInventoryItem()
            if not item or item:getFullType() ~= D.BULLBAR then
                local bar = instanceItem(D.BULLBAR)
                if bar then
                    part:setInventoryItem(bar)
                    part:setCondition(100)
                    vehicle:transmitPartItem(part)
                    vehicle:transmitPartCondition(part)
                end
            end
        end
    end
    D.syncFront(vehicle)
end

-- Cargo never changes how the Defender drives. BaseVehicle.updateTotalMass (42.21) sets
-- mass = script mass + the weight of every part container's contents + installed part items and
-- sends it to the physics; BaseVehicle.update then hands getFudgedMass() (= getMass() for a car that
-- is not being towed) to the physics every frame. Pinning the mass back to the script mass each tick
-- therefore keeps the physics at the empty weight whatever is in the trunk, the roof rack, the rear
-- storage boxes or the seats. The driver's client simulates the car, so each local driver or
-- passenger pins the Defender they are in. (getCell():getVehicles() is a Java Set in 42: no cell scan.)
local function pin()
    for n = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(n)
        local v = p and p:getVehicle()
        if v and D.isDefender(v) then
            local base = v:getInitialMass()
            if v:getMass() ~= base then v:setMass(base) end
        end
        -- bull bar model follows the fitted item for the Defender this player is in or standing by
        -- (setModelVisible returns at once when nothing changes, so this is cheap every tick)
        if p and not isServer() then
            local near = v or p:getNearVehicle()
            if near and D.isDefender(near) then D.syncFront(near) end
        end
    end
end

local warned = false
Events.OnTick.Add(function()
    local ok, err = pcall(pin)
    if not ok and not warned then
        warned = true
        print("[JVPDefender] mass pin: " .. tostring(err))
    end
end)
