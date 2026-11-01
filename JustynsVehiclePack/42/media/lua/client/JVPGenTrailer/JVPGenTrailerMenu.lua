require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/TimedActions/ISAttachTrailerToVehicle"

-- Generator trailer controls (ported from Autotsar Trailers'
-- ISWorldObjectContextMenuForTrailerGenerator and TrailersAttachGuard).
--
-- Slices are added from inside ISVehicleMenu.doTowingMenu, which vanilla's
-- outside-vehicle radial calls before the menu is shown. The original wrapped
-- showRadialMenuOutside and added slices after the menu was already displayed.
--
-- Server Lua isn't loaded on MP clients, so the lookups below are local copies
-- of the JVPGenTrailer helpers.

JVPGenTrailerMenu = JVPGenTrailerMenu or {}

local SCRIPT_NAME = "JVP_TrailerGenerator"

local function isGenTrailer(vehicle)
    return vehicle ~= nil and vehicle:getScript() ~= nil and vehicle:getScript():getName() == SCRIPT_NAME
end

local function isEngineRunning(trailer)
    local motor = trailer and trailer:getPartById("JVPGenEngine")
    return motor ~= nil and motor:getModData().jvpEngineRunning == true
end

function JVPGenTrailerMenu.findGenerator(trailer)
    local earthing = trailer and trailer:getPartById("JVPGenEarthing")
    local genId = earthing and earthing:getModData().generatorID
    local strCoord = genId and string.match(genId, '%d*[-]%d*[-]%d*')
    if not strCoord then return nil end
    local i = string.find(strCoord, "-")
    local x = tonumber(string.sub(strCoord, 1, i-1))
    strCoord = string.sub(strCoord, i+1)
    i = string.find(strCoord, "-")
    local y = tonumber(string.sub(strCoord, 1, i-1))
    local z = tonumber(string.sub(strCoord, i+1))
    local sqr = getSquare(x, y, z)
    if not sqr then return nil end
    for j=1,sqr:getObjects():size() do
        local generator = sqr:getObjects():get(j-1)
        if instanceof(generator, "IsoGenerator") then
            return generator
        end
    end
    return nil
end

-- Connected, or motor running: the trailer anchors a generator to its square.
local function isDeployed(trailer)
    if not isGenTrailer(trailer) then return false end
    local earthing = trailer:getPartById("JVPGenEarthing")
    if earthing and earthing:getModData().generatorID ~= nil then return true end
    return isEngineRunning(trailer)
end

--- Actions ---------------------------------------------------------------------

function JVPGenTrailerMenu.onConnect(playerObj, trailer)
    if luautils.walkAdj(playerObj, trailer:getSquare()) then
        ISTimedActionQueue.add(JVPISConnectGenTrailer:new(playerObj, trailer))
    end
end

function JVPGenTrailerMenu.onDisconnect(playerObj, trailer)
    if luautils.walkAdj(playerObj, trailer:getSquare()) then
        ISTimedActionQueue.add(JVPISDisconnectGenTrailer:new(playerObj, trailer))
    end
end

function JVPGenTrailerMenu.onToggleSpotlights(playerObj, trailer)
    if luautils.walkAdj(playerObj, trailer:getSquare()) then
        ISTimedActionQueue.add(JVPISToggleGenTrailerSpotlights:new(playerObj, trailer))
    end
end

function JVPGenTrailerMenu.onActivate(playerObj, trailer, generator, enable)
    if luautils.walkAdj(playerObj, generator:getSquare()) then
        ISTimedActionQueue.add(JVPISActivateGenTrailer:new(playerObj, trailer, generator, enable))
    end
end

function JVPGenTrailerMenu.addSlices(playerObj, trailer, menu)
    local playerIndex = playerObj:getPlayerNum()
    local generator = JVPGenTrailerMenu.findGenerator(trailer)

    if trailer:hasHeadlights() then
        if trailer:getHeadlightsOn() then
            menu:addSlice(getText("ContextMenu_JVPGenSpotlightOff"), getTexture("media/ui/vehicles/vehicle_lightsOFF.png"), JVPGenTrailerMenu.onToggleSpotlights, playerObj, trailer)
        else
            menu:addSlice(getText("ContextMenu_JVPGenSpotlightOn"), getTexture("media/ui/vehicles/vehicle_lightsON.png"), JVPGenTrailerMenu.onToggleSpotlights, playerObj, trailer)
        end
    end

    if generator then
        menu:addSlice(getText("ContextMenu_GeneratorInfo"), getTexture("media/ui/vehicles/JVP_gen_info.png"), ISWorldObjectContextMenu.onInfoGenerator, nil, generator, playerIndex)
        if generator:isActivated() then
            menu:addSlice(getText("ContextMenu_Turn_Off"), getTexture("media/ui/vehicles/JVP_gen_off.png"), JVPGenTrailerMenu.onActivate, playerObj, trailer, generator, false)
        else
            menu:addSlice(getText("ContextMenu_JVPGenStart"), getTexture("media/ui/vehicles/JVP_gen_on.png"), JVPGenTrailerMenu.onActivate, playerObj, trailer, generator, true)
            menu:addSlice(getText("ContextMenu_GeneratorUnplug"), getTexture("media/ui/vehicles/JVP_gen_unplug.png"), JVPGenTrailerMenu.onDisconnect, playerObj, trailer)
        end
    elseif trailer:getVehicleTowedBy() == nil and trailer:getVehicleTowing() == nil then
        -- Hidden while hitched: connecting would anchor a generator to a square
        -- the trailer is about to be towed away from.
        menu:addSlice(getText("ContextMenu_GeneratorPlug"), getTexture("media/ui/vehicles/JVP_gen_plug.png"), JVPGenTrailerMenu.onConnect, playerObj, trailer)
    end
end

--- Radial menu + hitch guard -----------------------------------------------------

-- The attachment pairs vanilla doTowingMenu tries, in its order.
local COMBOS = {
    { "trailer",      "trailer" },
    { "trailer",      "trailerfront" },
    { "trailerfront", "trailer" },
    { "trailerfront", "trailerfront" },
}

local function getTowableTrailerNear(vehicle)
    local square = vehicle and vehicle:getSquare()
    if not square then return nil end
    for _, combo in ipairs(COMBOS) do
        local other = ISVehicleTrailerUtils.getTowableVehicleNear(square, vehicle, combo[1], combo[2])
        if other then return other end
    end
    return nil
end

local originalDoTowingMenu = ISVehicleMenu.doTowingMenu

function ISVehicleMenu.doTowingMenu(playerObj, vehicle, menu)
    if isGenTrailer(vehicle) and not playerObj:getVehicle() then
        JVPGenTrailerMenu.addSlices(playerObj, vehicle, menu)
    end
    -- Withhold only the attach slices while a generator trailer is deployed;
    -- detach slices stay so a trailer can never get stuck hitched.
    if vehicle and not vehicle:getVehicleTowing() and not vehicle:getVehicleTowedBy() then
        if isDeployed(vehicle) then return end
        local trailer = getTowableTrailerNear(vehicle)
        if trailer and isDeployed(trailer) then return end
    end
    originalDoTowingMenu(playerObj, vehicle, menu)
end

-- isValid() is re-evaluated for the whole walk-to-hitch + attach, so a trailer
-- connected while the player walks over aborts the attach.
local originalAttachIsValid = ISAttachTrailerToVehicle.isValid

function ISAttachTrailerToVehicle:isValid()
    if isDeployed(self.vehicleA) or isDeployed(self.vehicleB) then
        return false
    end
    return originalAttachIsValid(self)
end

-- Also refuse a direct call that skips the radial menu (keybinds, other mods).
local originalOnAttachTrailer = ISVehicleMenu.onAttachTrailer

function ISVehicleMenu.onAttachTrailer(playerObj, vehicle, attachmentA, attachmentB)
    local square = vehicle and vehicle:getCurrentSquare()
    local trailer = square and ISVehicleTrailerUtils.getTowableVehicleNear(square, vehicle, attachmentA, attachmentB)
    if isDeployed(vehicle) or isDeployed(trailer) then return end
    originalOnAttachTrailer(playerObj, vehicle, attachmentA, attachmentB)
end

--- Hidden generator world menu -----------------------------------------------------

-- The trailer's world generator must only be driven through the trailer, so
-- strip the native generator options (take, fuel, plug, on/off) from it.
local GENERATOR_OPTIONS = {
    "ContextMenu_Generator", "ContextMenu_GeneratorInfo", "ContextMenu_Turn_On",
    "ContextMenu_Turn_Off", "ContextMenu_GeneratorPlug", "ContextMenu_GeneratorUnplug",
    "ContextMenu_GeneratorPlugTT", "ContextMenu_GeneratorFixTT", "ContextMenu_GeneratorFix",
    "ContextMenu_GeneratorAddFuel", "ContextMenu_GeneratorTake",
}

local function isTrailerGenerator(object)
    return instanceof(object, "IsoGenerator") and object:getModData().jvpTrailerId ~= nil
end

local function clickedTrailerGenerator(worldobjects)
    for _, object in ipairs(worldobjects) do
        if isTrailerGenerator(object) then return true end
        local square = object:getSquare()
        if square then
            local objects = square:getObjects()
            for i=1,objects:size() do
                if isTrailerGenerator(objects:get(i-1)) then return true end
            end
        end
    end
    return false
end

function JVPGenTrailerMenu.onFillWorldObjectContextMenu(player, context, worldobjects, test)
    if test or not worldobjects then return end
    if not clickedTrailerGenerator(worldobjects) then return end
    for _, name in ipairs(GENERATOR_OPTIONS) do
        context:removeOptionByName(getText(name))
    end
end

Events.OnFillWorldObjectContextMenu.Add(JVPGenTrailerMenu.onFillWorldObjectContextMenu)
