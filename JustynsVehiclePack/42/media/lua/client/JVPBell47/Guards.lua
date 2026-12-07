-- Everything around the vehicle UI that makes it behave like an aircraft, for THIS aircraft
-- only (Base.JVPBell47Helicopter). Each wrapper keeps whatever function was there before it (vanilla
-- or another mod's wrapper, the Java VX-9's included) and calls it for every other vehicle.
-- All of it reads the flight model's own state (Runtime.isAirborne), never a height test: a
-- height test would lock the player inside an aircraft parked on a roof.
--
--   IN THE AIR
--     no getting out       vanilla only asks "is the vehicle stopped?", and a hover is stopped
--     engine key (N)       ignored - a stray N must not stop the engine at altitude. The radial
--                          menu's Shut Off still works on purpose: the rotor then autorotates
--                          and it comes down at under 1 m/s (Java VX-9 behaviour).
--     Bandits NPCs         cannot hurt a player sitting in it (their mod bypasses combat)
--   ON THE GROUND
--     W starts the engine, as N does (Java VX-9)
--     getting in puts the key in the ignition if you have none - a found aircraft must be
--     startable, and vanilla shows no Start Engine slice at all without a key
--     radial menu: "Fix Faulty Position" (levels it with the game's own flipUpright) and,
--     when it will not start, WHY ("Cannot start: No fuel")
--     the mechanics window works from anywhere around the 15 m airframe (vanilla closes it
--     6 tiles from the centre)
--
-- Installed on OnGameBoot / OnGameStart because the vehicle UI classes do not exist yet when
-- this file loads; a flag on each wrapped table keeps it to one wrap per session.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local R = JVPBell47.Runtime

local G = { engineKeyDown = false, engineKeyUpAt = -1, wHeld = true, wStartAt = -10000 }
JVPBell47.Guards = G

local MECHANICS_RANGE = 6 * 2.5     -- vanilla 6 tiles x the model scale

local function airborne(v)
    return v ~= nil and R.isAirborne(v)
end

local function refuse(player, text)
    HaloTextHelper.addBadText(player, text)
end

-- ---------------------------------------------------------------- engine key in flight
local function isEngineKey(key)
    local core = getCore()
    if KeybindId and KeybindId.START_VEHICLE_ENGINE then
        return core:isKey(KeybindId.START_VEHICLE_ENGINE, key)
    end
    return core:isKey("StartVehicleEngine", key)
end

-- The key-down flag plus a short window after release covers either order of vanilla's own
-- OnKeyPressed handler and ours.
function G.hotkeyJustUsed()
    if G.engineKeyDown then return true end
    return G.engineKeyUpAt >= 0 and getTimestampMs() - G.engineKeyUpAt < 300
end

local function onKeyStart(key)
    if isEngineKey(key) then G.engineKeyDown = true end
end
local function onKeyUp(key)
    if isEngineKey(key) then
        G.engineKeyDown = false
        G.engineKeyUpAt = getTimestampMs()
    end
end

-- ---------------------------------------------------------------- radial menu
function G.fixFaultyPosition(player, v)
    if not JVPBell47.isAircraft(v) then return end
    if airborne(v) then
        refuse(player, "Land first - it cannot be levelled in flight")
        return
    end
    if math.abs(v:getCurrentSpeedKmHour()) > 8 then
        refuse(player, "Wait until it has stopped moving")
        return
    end
    v:flipUpright()
    local s = R.lookup(v)
    if s then
        JVPBell47.Physics.reset(s)
        s.model.yawRate = 0
    end
    JVPBell47.log("Fix Faulty Position applied")
end

local FAULTS = { GasTank = "No fuel", Engine = "Engine destroyed" }

local function faultReasons(v)
    local reasons = {}
    for i = 1, v:getPartCount() do
        local part = v:getPartByIndex(i - 1)
        local fn = part and part:getLuaFunction("checkEngine")
        if fn and not VehicleUtils.callLua(fn, v, part) then
            local id = tostring(part:getId())
            reasons[#reasons + 1] = FAULTS[id] or ("Damaged: " .. id)
        end
    end
    return reasons
end
G._faultReasons = faultReasons      -- for tools/tests

local function addSlices(player, v, inside)
    if not JVPBell47.isAircraft(v) then return end
    local menu = getPlayerRadialMenu(player:getPlayerNum())
    if not menu then return end
    menu:addSlice("Fix Faulty Position", getTexture("media/ui/vehicles/vehicle_repair.png"),
        G.fixFaultyPosition, player, v)
    if inside and v:isDriver(player) and not v:isEngineWorking() then
        local reasons = faultReasons(v)
        local text = #reasons > 0 and ("Cannot start:\n" .. table.concat(reasons, "\n"))
            or "Cannot start:\nEngine unavailable"
        menu:addSlice(text, getTexture("media/ui/vehicles/vehicle_ignitionOFF.png"), nil, player)
    end
end

-- ---------------------------------------------------------------- key in the ignition
local function ensureKey(player)
    -- single player only: in multiplayer the server owns the keys (a client setting it would only
    -- change its own copy of the vehicle)
    if isClient() or isServer() then return end
    if not player or not instanceof(player, "IsoPlayer") or not player:isLocalPlayer() then return end
    local v = player:getVehicle()
    if not JVPBell47.isAircraft(v) then return end
    -- 10-18 spawn rules: a server that sets this aircraft's key on its Sandbox page decides where the key is
    local SR = SpawnRules_JVPBell47
    if SR and SR.keyRuled and SR.keyRuled(v) then return end
    if v:isKeysInIgnition() or v:isHotwired() then return end
    if player:getInventory():haveThisKeyId(v:getKeyId()) then return end
    v:setKeysInIgnition(true)
    JVPBell47.log("no key on you - the aircraft's key is in the ignition")
end
G.ensureKey = ensureKey

-- ---------------------------------------------------------------- W starts the engine
local function forwardDown()
    local core = getCore()
    local code = core:getKey("Forward")
    if type(code) ~= "number" or code <= 0 then code = Keyboard.KEY_W end
    return isKeyDown(code) or isKeyDown(Keyboard.KEY_W)
end

local function wStart()
    local p = getSpecificPlayer(0)
    local down = p ~= nil and not JVPBell47.typing() and forwardDown()
    local fresh = down and not G.wHeld
    G.wHeld = down
    if not fresh then return end
    local v = p:getVehicle()
    if not JVPBell47.isAircraft(v) or not v:isDriver(p) or airborne(v) then return end
    if v:isEngineRunning() or v:isEngineStarted() or not v:isEngineWorking() then return end
    local keyOk = (SandboxVars and SandboxVars.VehicleEasyUse) or v:isHotwired() or v:isKeysInIgnition()
        or p:getInventory():haveThisKeyId(v:getKeyId()) ~= nil
    if not keyOk then return end
    local now = getTimestampMs()
    if now - G.wStartAt < 2000 then return end
    G.wStartAt = now
    ISVehicleMenu.onStartEngine(p)
    JVPBell47.log("W on the ground - starting the engine")
end

function G.tick()
    if G.off then return end
    local ok, err = pcall(wStart)
    if not ok then
        G.off = true
        JVPBell47.log("W-start switched off: " .. tostring(err))
    end
end

-- ---------------------------------------------------------------- Bandits NPC damage
local function protectedPlayer(p)
    if not p or not instanceof(p, "IsoPlayer") then return false end
    return airborne(p:getVehicle())
end

local function wrapBandits()
    local P = PlayerDamageModel
    if type(P) == "table" and not P.__jvpbell47AirSafe then
        P.__jvpbell47AirSafe = true
        local bullet, bare, melee = P.BulletHit, P.BareHandHit, P.MeleeHit
        if bullet then P.BulletHit = function(shooter, item, player, ...)
            if protectedPlayer(player) then return end
            return bullet(shooter, item, player, ...)
        end end
        if bare then P.BareHandHit = function(shooter, player, ...)
            if protectedPlayer(player) then return end
            return bare(shooter, player, ...)
        end end
        if melee then P.MeleeHit = function(shooter, player, item, ...)
            if protectedPlayer(player) then return end
            return melee(shooter, player, item, ...)
        end end
        JVPBell47.log("Bandits NPCs cannot hurt a player in an airborne JVPBell47")
    end
    local cmds = type(BanditServer) == "table" and BanditServer.Commands
    if type(cmds) == "table" and cmds.PlayerDamage and not cmds.__jvpbell47AirSafe then
        cmds.__jvpbell47AirSafe = true
        local apply = cmds.PlayerDamage
        cmds.PlayerDamage = function(player, args, ...)
            if protectedPlayer(player) then return end
            return apply(player, args, ...)
        end
    end
end


-- 10-14 (Jay, on a server: "got lua errors" - ISVehicleMenu.lua:1579 "attempted index: getDoor of non-table: null").
-- With this seat's way out blocked (parked tilted against something), vanilla's onExit moves the player to the best
-- other seat and reads THAT seat's door with no nil check - and the back seats have no door. Then the switch and
-- the exit are done here, the door reads guarded (ISVehicleMenu.onExitAux checks its own); every other case is
-- vanilla's. (The same vanilla hole on the way IN is closed by the boarding code.)
local function doorlessExit(playerObj, seatFrom)
    local v = playerObj and playerObj:getVehicle()
    if not (v and R.lookup(v) ~= nil) or playerObj:isBlockMovement() then return false end
    local seat = seatFrom or v:getSeat(playerObj)
    v:updateHasExtendOffsetForExit(playerObj)
    if not v:isExitBlocked(playerObj, seat) then return false end
    local seatTo = ISVehicleMenu.getBestSwitchSeatExit(playerObj, v, seat)
    if not seatTo or v:getPassengerDoor(seatTo) then return false end     -- a seat with a door: vanilla's path is safe
    if v:isDriver(playerObj) and math.abs(v:getCurrentSpeedKmHour()) > 0.8 then
        ISTimedActionQueue.add(ISStopVehicle:new(playerObj))
    end
    ISTimedActionQueue.add(ISSwitchVehicleSeat:new(playerObj, seatTo))
    ISVehicleMenu.onExitAux(playerObj, seatTo)
    return true
end

-- ---------------------------------------------------------------- installing
local function install()
    if not (ISExitVehicle and ISVehicleMenu) or ISExitVehicle.__jvpbell47Guards then return end
    ISExitVehicle.__jvpbell47Guards = true

    local baseValid = ISExitVehicle.isValid
    function ISExitVehicle:isValid()
        if airborne(self.character and self.character:getVehicle()) then return false end
        return baseValid(self)
    end

    local baseExit = ISVehicleMenu.onExit
    ISVehicleMenu.onExit = function(playerObj, seatFrom, ...)
        if airborne(playerObj and playerObj:getVehicle()) then
            refuse(playerObj, "Land before you get out")
            return
        end
        if doorlessExit(playerObj, seatFrom) then return end
        return baseExit(playerObj, seatFrom, ...)
    end

    local baseShutOff = ISVehicleMenu.onShutOff
    ISVehicleMenu.onShutOff = function(playerObj, ...)
        if airborne(playerObj and playerObj:getVehicle()) and G.hotkeyJustUsed() then
            G.engineKeyUpAt = -1                -- one press, one refusal
            refuse(playerObj, "Engine key ignored in flight - land, or use the radial menu")
            return
        end
        return baseShutOff(playerObj, ...)
    end

    local baseInside = ISVehicleMenu.showRadialMenu
    if baseInside then
        ISVehicleMenu.showRadialMenu = function(playerObj, ...)
            pcall(ensureKey, playerObj)
            local r = baseInside(playerObj, ...)
            local v = playerObj and playerObj:getVehicle()
            if v then pcall(addSlices, playerObj, v, true) end
            return r
        end
    end
    local baseOutside = ISVehicleMenu.showRadialMenuOutside
    if baseOutside then
        ISVehicleMenu.showRadialMenuOutside = function(playerObj, ...)
            local r = baseOutside(playerObj, ...)
            local v = playerObj and playerObj:getNearVehicle()
            if v then pcall(addSlices, playerObj, v, false) end
            return r
        end
    end

    if ISVehicleMechanics and ISVehicleMechanics.update and not ISVehicleMechanics.__jvpbell47Range then
        ISVehicleMechanics.__jvpbell47Range = true
        local baseUpdate = ISVehicleMechanics.update
        ISVehicleMechanics.update = function(self, ...)
            local v = self.vehicle
            if not (v and JVPBell47.isAircraft(v)) then return baseUpdate(self, ...) end
            local sq = JVPBell47.Presentation and JVPBell47.Presentation.engineSquare(v) or v:getSquare()
            if self.chr:DistTo(v:getX(), v:getY()) > MECHANICS_RANGE then
                self:close()
            elseif not sq or sq:getMovingObjects():indexOf(v) < 0 then
                self:close()
            else
                self:recalculGeneralCondition()
            end
        end
    end
    JVPBell47.log("aircraft guards installed (exit, engine key, radial menu, mechanics range)")
end

Events.OnGameBoot.Add(install)
Events.OnGameStart.Add(install)
-- The Bandits server file loads after OnGameBoot, so this is tried at game start too.
Events.OnGameBoot.Add(function() pcall(wrapBandits) end)
Events.OnGameStart.Add(function() pcall(wrapBandits) end)
Events.OnEnterVehicle.Add(function(player) pcall(ensureKey, player) end)
Events.OnKeyStartPressed.Add(onKeyStart)
Events.OnKeyPressed.Add(onKeyUp)
Events.OnTick.Add(G.tick)
Events.OnMainMenuEnter.Add(function() G.off, G.wHeld = false, true end)

return G
