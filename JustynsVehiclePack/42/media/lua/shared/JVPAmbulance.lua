-- JVP Ambulance (Base.JVPAmbulance), 2026-12-05: roof-rack storage, trunk 300 and part model visibility.
-- Same logic as the Dash Rancher Overland (JVPRancher.lua), with the ambulance's part names.
--
-- Roof rack (part JVPAmbulanceRoofRack, item Base.JVPAmbulanceRoofRack), modelled on the KI5 M998 Humvee's:
--   - its own container (100), looted standing beside or behind the car, never from a seat, and only while
--     the rack is fitted (JVPAmbulance.ContainerAccess.RoofRack, same rules as damnlib's Roofrack test);
--   - removable/refittable with a wrench in the mechanics screen (must be emptied first);
--   - model "Rack" shows while it is fitted, model "Tarp" (tarp-covered load) while its container holds
--     anything.
-- Bull bar (part JVPAmbulanceBullBar): decoration, always shown (the armour is JVPRoverArmour.lua).
--
-- Part models are drawn per client, and part lua init does not cover later changes (items put on the rack
-- by anyone, the rack removed in multiplayer), so a light poll on every client (and single player) keeps the
-- visibility current. Shared so the container test exists wherever the loot window asks for it.

JVPAmbulance = JVPAmbulance or {}
local R = JVPAmbulance

R.SCRIPT = "Base.JVPAmbulance"
R.RACK = "JVPAmbulanceRoofRack"
R.BULLBAR = "JVPAmbulanceBullBar"
R.CAPACITY = 100
R.POLL_MS = 500

R.Create = R.Create or {}
R.Init = R.Init or {}
R.InstallComplete = R.InstallComplete or {}
R.UninstallComplete = R.UninstallComplete or {}
R.ContainerAccess = R.ContainerAccess or {}

local shown = {}   -- [vehicle id] = last visibility state written (1 = rack, 2 = tarp)

function R.ShowModel(vehicle, part)
    if part then part:setModelVisible("Default", true) end
end

-- force: write the visibility even if the cached state says nothing changed (init, install, first sight)
function R.refresh(vehicle, part, force)
    if not vehicle then return end
    part = part or vehicle:getPartById(R.RACK)
    if not part then return end
    local fitted = part:getInventoryItem() ~= nil
    local loaded = false
    if fitted then
        local c = part:getItemContainer()
        loaded = c ~= nil and not c:isEmpty()
    end
    local state = (fitted and 1 or 0) + (loaded and 2 or 0)
    local id = vehicle:getId()
    if not force and shown[id] == state then return end
    shown[id] = state
    part:setModelVisible("Rack", fitted)
    part:setModelVisible("Tarp", loaded)
end

function R.ContainerAccess.RoofRack(vehicle, part, chr)
    if not vehicle or not part or not chr then return false end
    if chr:getVehicle() then return false end
    if not part:getInventoryItem() then return false end
    return vehicle:isInArea(part:getArea(), chr)
end

function R.Init.RoofRack(vehicle, part)
    if not part then return end
    local item = part:getInventoryItem()
    if item then
        if item.setMaxCapacity then item:setMaxCapacity(R.CAPACITY) end
        part:setContainerCapacity(R.CAPACITY)
    end
    R.refresh(vehicle, part, true)
end

function R.Create.RoofRack(vehicle, part)
    -- always spawns fitted and empty (the Humvee's only turns up 5% of the time; this variant is about it)
    Vehicles.Create.Default(vehicle, part)
    R.Init.RoofRack(vehicle, part)
end

-- Trunk: 300 (vanilla ambulance 130). The engine takes the capacity from the installed trunk item, so set
-- both, on spawn and on every load (ambulances already in a save keep their loot).
R.TRUNK_CAPACITY = 300

function R.Init.TruckBed(vehicle, part)
    if not part then return end
    local item = part:getInventoryItem()
    if item and item.setMaxCapacity then item:setMaxCapacity(R.TRUNK_CAPACITY) end
    part:setContainerCapacity(R.TRUNK_CAPACITY)
end

function R.Create.TruckBed(vehicle, part)
    Vehicles.Create.Default(vehicle, part)
    R.Init.TruckBed(vehicle, part)
end

function R.InstallComplete.RoofRack(vehicle, part)
    R.Init.RoofRack(vehicle, part)
    vehicle:doDamageOverlay()
end

function R.UninstallComplete.RoofRack(vehicle, part, item)
    R.refresh(vehicle, part, true)
    vehicle:doDamageOverlay()
end

-- ---------------------------------------------------------------------------------------------------------
-- visibility poll (clients and single player; a dedicated server draws nothing)

local lastPoll = 0

function R.poll()
    local now = getTimestampMs()
    if now - lastPoll < R.POLL_MS then return end
    lastPoll = now
    local cell = getCell()
    local set = cell and cell:getVehicles()
    if not set then return end
    local seen = {}
    local it = set:iterator()          -- a Java Set in 42: no get(i)
    while it:hasNext() do
        local v = it:next()
        local script = v and v:getScript()
        if script and script:getFullName() == R.SCRIPT then
            local id = v:getId()
            local first = shown[id] == nil
            if first then
                local bar = v:getPartById(R.BULLBAR)
                if bar then bar:setModelVisible("Default", true) end
            end
            R.refresh(v, nil, first)
            seen[id] = shown[id]
        end
    end
    shown = seen
end

if not isServer() and not R.pollAdded then
    R.pollAdded = true
    local warned = false
    Events.OnTick.Add(function()
        local ok, err = pcall(R.poll)
        if not ok and not warned then
            warned = true
            print("[JVPAmbulance] " .. tostring(err))
        end
    end)
end
