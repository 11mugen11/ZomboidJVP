require "jvp_bike_bikes"
-- Scoped native physics rebuild for carrier loading/unloading.
-- B42 scriptReloaded clears part items, so suppress creation/initialization
-- for this exact bike while retaining and restoring its real item/container refs.
JVPBike = JVPBike or {}
local P={NORMAL="Base.JVP_Tenere",MOUNTED="Base.JVP_TenereCarrier",busy=setmetatable({}, {__mode="k"})}
JVPBike.CarrierPhysics=P
local applied=setmetatable({}, {__mode="k"})
function P.RefreshCargo(bike)
    local aircraft=bike:getScript():getFullName()=="Base.JVP_TenereAircraft"
    -- Fixed body panels use the same InitCargo callback as the luggage. Native
    -- model packets can hide them after rebuild initialization has completed.
    for i=0,bike:getPartCount()-1 do
        local part=bike:getPartByIndex(i)
        if part:getLuaFunction("init")=="JVPBike.Parts.InitCargo" then
            local id=part:getId()
            local luggage=id=="BikeCargoRack" or id=="BikeTouringCases"
            part:setModelVisible("Default",not (aircraft and luggage))
        end
    end
end

local function protectCallback(path,bike,changes,parents)
    if not path or path=="" or changes[path] then return end
    local names={}
    for key in string.gmatch(path,"[^.]+") do names[#names+1]=key end
    local parent=_G
    for i=1,#names-1 do
        local key=names[i]
        if parent[key]==nil then
            parents[#parents+1]={parent=parent,key=key}
            parent[key]={}
        end
        parent=parent[key]
    end
    local key=names[#names]
    local original=parent[key]
    changes[path]={parent=parent,key=key,original=original}
    parent[key]=function(v,part,...)
        if v==bike then return end
        if original then return original(v,part,...) end
    end
end
local function restoreCallbacks(changes,parents)
    for _,change in pairs(changes) do change.parent[change.key]=change.original end
    for i=#parents,1,-1 do parents[i].parent[parents[i].key]=nil end
end
local function restoreParts(bike,saved)
    for _,state in ipairs(saved.parts) do
        local part=bike:getPartById(state.id)
        if not part then error("Carrier rebuild lost part "..state.id) end
        -- Even assigning nil to an already-empty fixed body part can hide its
        -- models. Avoid repeating item setters after initialization callbacks.
        if part:getInventoryItem()~=state.item then part:setInventoryItem(state.item) end
        if state.container then part:setItemContainer(state.container) end
        part:setCondition(state.condition)
        part:setContainerCapacity(state.capacity)
        part:setContainerContentAmount(state.amount)
    end
    bike:setMechanicalID(saved.mechanicalID)
    bike:setInitialMass(saved.mass); bike:updateTotalMass()
    -- Native B42 VehicleEngine.setFeatures stores floor(input * 0.37037036).
    -- getEngineLoudness is that stored output, so undo the scaling first.
    bike:setEngineFeature(saved.quality,math.ceil(saved.loudness/0.37037035822868347),saved.power)
    -- the paint (jvp_bike_paint.lua): the carried states list the same skins in the same order
    if saved.skin and saved.skin>=0 and saved.skin<bike:getSkinCount() then bike:setSkinIndex(saved.skin); bike:updateSkin() end
end
local function initParts(bike,saved)
    for _,state in ipairs(saved.parts) do
        if state.init and state.init~="" then
            local f=_G
            for key in string.gmatch(state.init,"[^.]+") do f=f and f[key] end
            if f then f(bike,bike:getPartById(state.id)) end
        end
    end
end
function P.AircraftContacts(bike,disabled)
    bike:setCollidable(not disabled)
    if not isServer() then
        for i=0,bike:getPartCount()-1 do
            local part=bike:getPartByIndex(i)
            local index=part:getWheelIndex()
            if index>=0 then bike:setTireRemoved(index,disabled or part:getInventoryItem()==nil) end
        end
    end
    if disabled then bike:setPhysicsActive(false) end
end
function P.Apply(bike,mounted,aircraft,forceRebuild)
    local original=bike:getScript():getFullName()
    local profile=JVPBike.Bikes.profiles[original]
    if not profile then error("Wrong carrier physics vehicle") end
    local target=mounted and (aircraft and profile.aircraft or profile.mounted) or profile.normal
    if not target then error("Unsupported aircraft cargo") end
    local wasAircraft=original==profile.aircraft or applied[bike]==profile.aircraft
    if not forceRebuild and original==target and (not applied[bike] or applied[bike]==target) then
        if not isServer() then P.RefreshCargo(bike) end
        if aircraft or wasAircraft then P.AircraftContacts(bike,mounted and aircraft==true) end
        applied[bike]=target; return
    end
    -- Dedicated servers have no local Bullet vehicle body to rebuild. Keep
    -- the authoritative script/serialized identity consistent without calling
    -- the client physics reload path on a server thread.
    if isServer() then local skin=bike:getSkinIndex(); bike:setScript(target); if skin>=0 and skin<bike:getSkinCount() then bike:setSkinIndex(skin) end; if aircraft or wasAircraft then P.AircraftContacts(bike,mounted and aircraft==true) end
        applied[bike]=target; return end
    local saved={parts={},skin=bike:getSkinIndex(),mechanicalID=bike:getMechanicalID(),mass=bike:getInitialMass(),quality=bike:getEngineQuality(),
        loudness=bike:getEngineLoudness(),power=bike:getEnginePower()}
    local changes,parents={},{}
    for i=0,bike:getPartCount()-1 do
        local part=bike:getPartByIndex(i)
        local state={id=part:getId(),item=part:getInventoryItem(),container=part:getItemContainer(),
            condition=part:getCondition(),capacity=part:getContainerCapacity(),
            amount=part:getContainerContentAmount(),init=part:getLuaFunction("init")}
        saved.parts[#saved.parts+1]=state
        protectCallback(part:getLuaFunction("create"),bike,changes,parents)
        protectCallback(state.init,bike,changes,parents)
    end
    P.busy[bike]=true
    local ok,err=pcall(function()
        bike:setScript(target)
        bike:scriptReloaded()
    end)
    if not ok then
        -- Roll back the script/body while callbacks remain protected, then
        -- always restore the original physical items and callback definitions.
        pcall(function() bike:setScript(original); bike:scriptReloaded() end)
    end
    local restored,restoreErr=pcall(restoreParts,bike,saved)
    restoreCallbacks(changes,parents)
    P.busy[bike]=nil
    if not restored then error(restoreErr) end
    if not ok then error(err) end
    if JVPBike.Tires and JVPBike.Tires.Invalidate then JVPBike.Tires.Invalidate(bike) end
    initParts(bike,saved)
    -- Initialization may refresh stats/visibility. Preserve contents/condition
    -- and engine tuning once more after those callbacks have run.
    restoreParts(bike,saved)
    P.RefreshCargo(bike)
    if mounted then
        -- A rebuilt controller can start disabled while its Bullet body is
        -- still dynamic. Force the transition that establishes a static mount.
        bike:setPhysicsActive(true); bike:setPhysicsActive(false)
    end
    if aircraft or wasAircraft then P.AircraftContacts(bike,mounted and aircraft==true) end
    applied[bike]=target
end
return P
