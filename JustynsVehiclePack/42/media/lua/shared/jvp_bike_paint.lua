require "jvp_bike_bikes"
require "jvp_bike_carrier_physics"
--[[
    Tenere paint. ONE motorcycle, five colours: each is a skin of the same vehicle (the `skin` blocks
    in jvp_tenere_vehicle.txt, repeated in the same order in the two carried states so the colour
    survives being loaded onto a rack or under the aircraft).

    WHICH COLOUR A NEW BIKE GETS. The engine picks a random skin only for a vehicle created with no
    skin given (BaseVehicle.createPhysics, skinIndex -1). Spawn menus go through addVehicleDebug,
    which hands it skin 0 - so every Tenere spawned from a cheat or debug menu came out Tech
    Titanium. A new bike is therefore marked when its engine part is created (CreateEngine below, the
    script's `create` callback - it runs once in a vehicle's life, never for one loaded from a save)
    and given a random colour a moment later, after whatever spawned it has finished with it. Bikes
    already in a save are never marked and keep their paint.

    REPAINTING. Admins only on a server (see mayPaint); in single player always. The vehicle's radial
    menu has "Tenere paint", which steps to the next colour, and the right-click menu lists all five.

    The body panels, tank, fenders and luggage are separate part models with no texture of their
    own: the engine gives each the vehicle's skin texture when it BUILDS the vehicle's models
    (ModelManager.addVehicle), not when the skin changes. So after a repaint the models are rebuilt
    once - by hiding one part model and showing the proper set again, which is what makes the engine
    rebuild - on every client that can see the bike.

    The bike drawn UNDER THE AIRCRAFT is not this vehicle: it is baked into the Cessna's own meshes
    and paint atlas, and stays Tech Titanium whatever colour was loaded. The real colour is back
    the moment it is unloaded.
]]
JVPBike = JVPBike or {}
local Paint = {}
JVPBike.Paint = Paint

Paint.NET = "JVPBikePaint"
Paint.PENDING = "jvpPaintPending"
-- index = skin index + 1
Paint.names = { "Tech Titanium", "Tenere Blue", "Forest Green", "Red", "Dark Grey" }

local function isBike(v)
    return v ~= nil and JVPBike.Bikes.profiles[v:getScript():getFullName()] ~= nil
end
Paint.IsBike = isBike

local function log(msg) print("[JVPBike] paint: " .. msg) end

-- Rebuild the bike's models so every panel takes the current skin (not on a dedicated server).
function Paint.Refresh(v)
    if isServer() or not isBike(v) then return end
    v:updateSkin()
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if part:getLuaFunction("init") == "JVPBike.Parts.InitCargo" then
            part:setModelVisible("Default", false)
            break
        end
    end
    JVPBike.CarrierPhysics.RefreshCargo(v)
end

-- Paint a bike. Runs where the vehicle is owned: single player, or the server.
function Paint.Set(v, skin)
    if not isBike(v) or type(skin) ~= "number" then return false end
    skin = math.floor(skin)
    if skin < 0 or skin >= v:getSkinCount() or skin >= #Paint.names then return false end
    if v:getSkinIndex() == skin then return true end
    v:setSkinIndex(skin)
    if isServer() then v:transmitSkinIndex() else Paint.Refresh(v) end
    log(("%s -> %s"):format(tostring(v:getId()), Paint.names[skin + 1]))
    return true
end

-- The engine part's `create` callback (jvp_tenere_vehicle.txt): the vanilla one, then mark the bike
-- as newly made so it gets a random colour (see the top).
function Paint.CreateEngine(vehicle, part)
    if Vehicles and Vehicles.Create and Vehicles.Create.Engine then Vehicles.Create.Engine(vehicle, part) end
    if vehicle then vehicle:getModData()[Paint.PENDING] = true end
end

-- WHO MAY REPAINT. On a server: admins only. This runs on the client to decide whether the menu
-- entry is shown AND on the server before a repaint is carried out, so a player without admin
-- power can neither see the entry nor get one through by sending the command himself. (Debug mode
-- is deliberately not a way in: on the server that flag is the server's, not the player's.)
-- Single player has no roles; there the game is your own.
local function mayPaint(player)
    if not isClient() and not isServer() then return true end
    if not player then return false end
    -- the game's own admin test (ISAdminPanelUI): the player's role has admin power
    local role = player:getRole()
    return role ~= nil and role:hasAdminPower() == true
end
Paint.MayPaint = mayPaint

function Paint.Request(player, v, skin)
    if not mayPaint(player) then return end
    if isClient() then
        sendClientCommand(player, Paint.NET, "set", { vehicle = v:getId(), skin = skin })
    else
        Paint.Set(v, skin)
    end
end

-- The colour after this bike's current one.
function Paint.Next(v)
    local count = math.min(v:getSkinCount(), #Paint.names)
    if count < 2 then return nil end
    return (math.max(0, v:getSkinIndex()) + 1) % count
end

-- ---------------------------------------------------------------- the watcher
-- Twice a second, over the loaded Teneres:
--   * where the vehicle is owned (single player / the server): give a newly made one its colour;
--   * where it is drawn (single player / a client): rebuild the models of one whose skin changed
--     after they were built (a repaint here, by the server, or by another player).
local seen = setmetatable({}, { __mode = "k" })
local nextScan = 0
local function watch()
    local now = getTimestampMs()
    if now < nextScan then return end
    nextScan = now + 500
    local cell = getCell()
    local list = cell and cell:getVehicles()
    if not list then return end
    local fresh, changed = nil, nil
    local it = list:iterator()
    while it:hasNext() do
        local v = it:next()
        if isBike(v) then
            if not isClient() and v:getModData()[Paint.PENDING] then
                fresh = fresh or {}
                fresh[#fresh + 1] = v
            end
            if not isServer() then
                local skin = v:getSkinIndex()
                if seen[v] == nil then
                    seen[v] = skin
                elseif seen[v] ~= skin then
                    seen[v] = skin
                    changed = changed or {}
                    changed[#changed + 1] = v
                end
            end
        end
    end
    -- acted on after the walk: nothing may rebuild a vehicle while the cell's list is being read
    if fresh then
        for _, v in ipairs(fresh) do
            v:getModData()[Paint.PENDING] = nil
            local count = math.min(v:getSkinCount(), #Paint.names)
            if count > 1 then
                local ok, err = pcall(Paint.Set, v, ZombRand(count))
                if not ok then log("new bike failed: " .. tostring(err)) end
                seen[v] = v:getSkinIndex()
            end
        end
    end
    if changed then
        for _, v in ipairs(changed) do
            local ok, err = pcall(Paint.Refresh, v)
            if not ok then log("refresh failed: " .. tostring(err)) end
        end
    end
end
Events.OnTick.Add(watch)

if isServer() then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= Paint.NET or command ~= "set" or type(args) ~= "table" then return end
        if not mayPaint(player) then return end
        local v = getVehicleById(args.vehicle)
        if v then Paint.Set(v, args.skin) end
    end)
    return Paint
end

-- ---------------------------------------------------------------- menus (client)
local function playerOf(player)
    if type(player) == "number" then return getSpecificPlayer(player) end
    return player
end

-- Right-click menu: all five colours.
local function addContext(player, context, vehicle)
    if not (context and isBike(vehicle)) then return end
    local playerObj = playerOf(player)
    if not mayPaint(playerObj) then return end
    local option = context:addOption("Tenere paint", nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(option, sub)
    local current = vehicle:getSkinIndex()
    for i, label in ipairs(Paint.names) do
        if i - 1 < vehicle:getSkinCount() then
            local o = sub:addOption(label, playerObj, Paint.Request, vehicle, i - 1)
            if i - 1 == current then o.notAvailable = true end
        end
    end
end

-- Radial menu (also what a 3D camera mod's interaction menu is built from): step to the next colour.
local function addSlice(player, vehicle, menu)
    if not (menu and isBike(vehicle)) then return end
    local playerObj = playerOf(player)
    if not mayPaint(playerObj) then return end
    local nextSkin = Paint.Next(vehicle)
    if nextSkin == nil then return end
    menu:addSlice("Tenere paint: " .. Paint.names[nextSkin + 1], getTexture("media/ui/ZoomIn.png"),
                  Paint.Request, playerObj, vehicle, nextSkin)
end

local function install()
    if not ISVehicleMenu or ISVehicleMenu.__jvpBikePaint then return end
    ISVehicleMenu.__jvpBikePaint = true
    local baseFill = ISVehicleMenu.FillMenuOutsideVehicle
    ISVehicleMenu.FillMenuOutsideVehicle = function(player, context, vehicle, test)
        local result = baseFill(player, context, vehicle, test)
        if not test then
            local ok, err = pcall(addContext, player, context, vehicle)
            if not ok then log("context menu failed: " .. tostring(err)) end
        end
        return result
    end
    -- doTowingMenu is the one call the outside radial menu makes with the menu in hand (the bike
    -- carrier's own slices go in the same way, in jvp_bike_carrier_menu.lua)
    local baseTow = ISVehicleMenu.doTowingMenu
    ISVehicleMenu.doTowingMenu = function(player, vehicle, menu)
        local ok, err = pcall(addSlice, player, vehicle, menu)
        if not ok then log("radial menu failed: " .. tostring(err)) end
        return baseTow(player, vehicle, menu)
    end
    log("menus installed")
end
Events.OnGameStart.Add(install)

return Paint
