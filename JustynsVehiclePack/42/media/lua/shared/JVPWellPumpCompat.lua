-- Lets the water-pipes mod's placeable pump draw from wells built with the my-own-well mod.
--
-- Why it broke: the pipes mod's pump only treats an object as a well when its entity script is
-- named "Well" (WaterPipes.Pump.isWell). The well mod builds two other entities, RusticWell and
-- PumpWell, and re-skins vanilla wells with its own sprites, so a pump beside one of its wells drew
-- nothing. The first fix was a one-line edit to the pipes mod's own Pump.lua on the server; the
-- pipes mod's 2026-12-01 update replaced that file, and clients never had the edit at all.
--
-- What this does (runtime wrappers only; neither mod's files are touched, and nothing changes
-- unless the pipes mod is loaded; without the well mod nothing matches the checks below):
--   * WaterPipes.Pump.isWell also answers true for a well-mod well: entity RusticWell / PumpWell,
--     or any object with a fluid container showing one of the well mod's sprites
--     (rusticwell_01_0..4). The sprite check matters on a dedicated server: the engine's chunk-load
--     path does not always resolve a modded entity script (the pipes mod notes the same for its own
--     pump), so after a restart a built well could lose its entity name and the pump would go dry.
--     It also covers vanilla wells the well mod has re-skinned.
--   * WaterPipes.Pump.findSource: the pipes mod always reports a well as clean "Water". Well-mod
--     wells can be contaminated by corpses nearby, so for those the pump now reports what the well
--     actually holds. A tainted well feeds TaintedWater, which goes through a purifier if one is
--     plumbed in, the same as lake water; cleaning the well (the well mod's charcoal repair) makes
--     it feed clean water again.
-- Capacity: the wells hold 10 000 L and 20 000 L, above the pipes mod's 9 999 L storage cap, so
-- they never join a network as storage. The pump draws them at its normal intake rate, as it does
-- a vanilla well (pump on the well's tile or beside it, powered and switched on).
--
-- Multiplayer: the pump runs on the server (the pipes mod's minute tick calls Pump.step there),
-- and the pump window asks Pump.getStatus on the client, so this file is shared and patches both.
-- Load order between mods is not fixed, and the pipes mod's Pump.lua redefines isWell / findSource
-- whenever it loads, so the wrap is applied at load and again at boot / world start, each time
-- only if the live function is not already this file's wrapper. Every call into the other mods is
-- pcall-guarded so a change on their side degrades to "no extra wells" rather than an error.

JVPWellPumpCompat = JVPWellPumpCompat or {}
local M = JVPWellPumpCompat

-- Entity names the well mod builds (bare, and module-qualified as a fallback).
M.WELL_ENTITIES = {
    RusticWell = true, PumpWell = true,
    ["Base.RusticWell"] = true, ["Base.PumpWell"] = true,
}

-- The well mod's well sprites: rustic well, and the pump well's four facings.
M.WELL_SPRITES = {
    rusticwell_01_0 = true, rusticwell_01_1 = true, rusticwell_01_2 = true,
    rusticwell_01_3 = true, rusticwell_01_4 = true,
}

local function fluidContainerOf(obj)
    if not obj or not obj.getFluidContainer then return nil end
    local ok, container = pcall(obj.getFluidContainer, obj)
    return ok and container or nil
end

local function spriteNameOf(obj)
    if not obj or not obj.getSprite then return nil end
    local ok, sprite = pcall(obj.getSprite, obj)
    if not ok or not sprite or not sprite.getName then return nil end
    local okName, name = pcall(sprite.getName, sprite)
    return okName and name or nil
end

-- The pipes mod exports its own entity-name reader; fall back to the same B42 accessor.
local function entityNameOf(pump, obj)
    if pump.entityNameOf then
        local ok, name = pcall(pump.entityNameOf, obj)
        if ok then return name end
        return nil
    end
    if not obj or not obj.getEntityScript then return nil end
    local ok, script = pcall(obj.getEntityScript, obj)
    if not ok or not script or not script.getName then return nil end
    local okName, name = pcall(script.getName, script)
    return okName and name or nil
end

-- Is this a well built (or re-skinned) by the well mod, with water storage the pump can drain?
function M.isOwnWell(pump, obj)
    if not obj or not fluidContainerOf(obj) then return false end
    local name = entityNameOf(pump, obj)
    if name and M.WELL_ENTITIES[name] then return true end
    local sprite = spriteNameOf(obj)
    return sprite ~= nil and M.WELL_SPRITES[sprite] == true
end

-- "TaintedWater" or "Water" from what the well holds; nil when empty or unreadable.
function M.wellFluidType(obj)
    local container = fluidContainerOf(obj)
    if not container or not container.getPrimaryFluid then return nil end
    local ok, fluid = pcall(container.getPrimaryFluid, container)
    if not ok or not fluid or not fluid.getFluidTypeString then return nil end
    local okType, typeName = pcall(fluid.getFluidTypeString, fluid)
    if not okType or not typeName then return nil end
    if typeName == "TaintedWater" then return "TaintedWater" end
    return "Water"
end

local announced = false

-- Wrap the pipes mod's pump functions. Safe to call any number of times.
function M.install()
    local pipes = WaterPipes
    local pump = type(pipes) == "table" and pipes.Pump or nil
    if type(pump) ~= "table" or type(pump.isWell) ~= "function"
        or type(pump.findSource) ~= "function" then
        return false
    end

    if pump.isWell ~= M.isWellWrapper then
        local originalIsWell = pump.isWell
        M.isWellWrapper = function(obj)
            if originalIsWell(obj) then return true end
            return M.isOwnWell(pump, obj)
        end
        pump.isWell = M.isWellWrapper
    end

    if pump.findSource ~= M.findSourceWrapper then
        local originalFindSource = pump.findSource
        M.findSourceWrapper = function(pumpObject)
            local source = originalFindSource(pumpObject)
            if source and source.kind == "well" and M.isOwnWell(pump, source.object) then
                local fluidType = M.wellFluidType(source.object)
                if fluidType then source.fluidType = fluidType end
            end
            return source
        end
        pump.findSource = M.findSourceWrapper
    end

    if not announced then
        announced = true
        print("[JVP] water pump well support active (" .. (isServer() and "server" or isClient() and "client" or "local") .. ")")
    end
    return true
end

M.install()
if Events then
    for _, eventName in ipairs({ "OnGameBoot", "OnInitGlobalModData", "OnServerStarted", "OnGameStart" }) do
        local event = Events[eventName]
        if event and event.Add then event.Add(M.install) end
    end
end
