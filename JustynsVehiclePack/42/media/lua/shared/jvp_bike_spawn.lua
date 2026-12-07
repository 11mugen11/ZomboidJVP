require "VehicleZoneDefinition"
require "JVPWorldSpawns"

-- Add this vehicle to existing suitable pools; never create parking zones or
-- change vanilla zone-wide spawnRate/quality settings. Values are weights.
JVPBikeSpawn = JVPBikeSpawn or {}
local S = JVPBikeSpawn
S.weights = {
    parkingstall=4, bad=4, struggling=4, medium=3, good=2,
    trailerpark=5, farm=5, junkyard=2,
    trafficjamn=1, trafficjame=1, trafficjamw=1, trafficjams=1,
}
local multipliers = {0.35, 1.0, 3.0}

function S.apply()
    if type(VehicleZoneDistribution) ~= "table" then return 0 end
    local options = SandboxVars and SandboxVars.JVPBike or {}
    -- 2026-11-26: only when the pack-wide JVP.WorldVehicleSpawns is on (off by default, JVPWorldSpawns.lua);
    -- this file's own switch and rarity then fine-tune the Tenere.
    local enabled = JVPWorldSpawns.enabled() and options.EnableSpawns ~= false
    local multiplier = multipliers[tonumber(options.SpawnFrequency)] or 1.0
    local count = 0
    for zone, weight in pairs(S.weights) do
        local pool = VehicleZoneDistribution[zone]
        if type(pool) == "table" and type(pool.vehicles) == "table" then
            pool.vehicles["Base.JVP_Tenere"] = enabled and {index=-1, spawnChance=weight*multiplier} or nil
            count = count+1
        end
    end
    return count
end

-- File load handles early native consumers. Later hooks reapply after vanilla
-- tables and world-specific SandboxVars have loaded. Assign, do not accumulate.
S.apply()
if not S.registered then
    S.registered = true
    Events.OnGameBoot.Add(S.apply)
    Events.OnPreDistributionMerge.Add(S.apply)
    Events.OnInitGlobalModData.Add(function()
        local count = S.apply()
        local options = SandboxVars and SandboxVars.JVPBike or {}
        print("[JVP] spawn pools=" .. tostring(count)
            .. " enabled=" .. tostring(JVPWorldSpawns.enabled() and options.EnableSpawns ~= false)
            .. " frequency=" .. tostring(options.SpawnFrequency or 2))
    end)
end
return S
