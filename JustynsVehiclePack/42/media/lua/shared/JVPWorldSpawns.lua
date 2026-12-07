require "VehicleZoneDefinition"

--[[
    JVPWorldSpawns - whether this pack's vehicles turn up in the world on their own (2026-11-26).

    DEFAULT: NEVER. None of the pack's vehicles spawn in vehicle zones, traffic jams or vehicle stories
    unless the sandbox option "Justyn's Adventure Pack > Spawn pack vehicles in the world"
    (SandboxVars.JVP.WorldVehicleSpawns) is ticked. Vehicles already in a save, and vehicles admins or the
    debug spawners add, are untouched - the point is that each one stays unique.

    HOW. The engine picks world vehicles (zone stalls, traffic jams, vehicle stories) from the Lua table
    VehicleZoneDistribution[zone].vehicles. Every per-vehicle spawn file in the pack now only REGISTERS its
    zone weights here (W.register); nothing writes the table directly any more. W.apply():
      - option off: removes every id in W.IDS from every zone, whoever put it there (an older version of
        this pack, another mod's compatibility list, ...);
      - option on : for each registered vehicle, clears it from every zone, then writes its own weights.
    The Tenere keeps its own options (JVPBike.EnableSpawns / SpawnFrequency, jvp_bike_spawn.lua), which
    now only apply when this master option is on.

    WHEN. Same hooks as the Tenere's spawn file, which has been checked in game: file load, OnGameBoot,
    OnPreDistributionMerge and OnInitGlobalModData (world SandboxVars are loaded by then), plus
    OnGameStart / OnServerStarted. apply() assigns, never accumulates, so running it again is harmless.
    Runs in shared/, so whichever side generates the world (SP host, coop host, dedicated server) has it.

    Chunks already generated keep what they spawned; only newly explored areas use the table.
]]

JVPWorldSpawns = JVPWorldSpawns or {}
local W = JVPWorldSpawns

-- Every vehicle script in the pack (all variants), so "off" strips them all.
W.IDS = {
    "Base.lrdisco1camel",
    "Base.lrdisco1", "Base.lrdisco1bbar",                 -- removed variants: keep stale entries out
    "Base.JVPNavaraTray",
    "Base.JVPRancher",
    "Base.JVPAmbulance",
    "Base.JVPHunterMRAP",
    "Base.ToyotaJ80", "Base.ToyotaJ80Burnt", "Base.BZ_LCJ80Burnt",
    "Base.BZ_LCJ80SmashedFront", "Base.BZ_LCJ80SmashedLeft", "Base.BZ_LCJ80SmashedRear", "Base.BZ_LCJ80SmashedRight",
    "Base.Cessna172", "Base.Cessna172Blue", "Base.Cessna172Desert", "Base.Cessna172Green", "Base.Cessna172Yellow",
    "Base.JVP_Tenere", "Base.JVP_TenereAircraft", "Base.JVP_TenereCarrier",
    "Base.JVP_TrailerGenerator",
    "Base.JVPFuelTrailerOD", "Base.JVPWaterTrailerOD", "Base.JVPCargoTrailerOD",
    "Base.69fordMustangEV6",
    "Base.JVPDefender90",
}

-- id -> { zone = weight }. Filled by the per-vehicle spawn files through W.register.
W.weights = W.weights or {}

-- Ids whose spawns another file manages while the master option is on (the Tenere).
W.selfManaged = { ["Base.JVP_Tenere"] = true }

function W.enabled()
    local o = SandboxVars and SandboxVars.JVP
    return o ~= nil and o.WorldVehicleSpawns == true
end

-- Later registrations of the same zone replace earlier ones (assign, never add up).
function W.register(id, zones)
    local t = W.weights[id] or {}
    for zone, chance in pairs(zones) do t[zone] = chance end
    W.weights[id] = t
    W.apply()
end

local function clear(id)
    for _, dist in pairs(VehicleZoneDistribution) do
        if type(dist) == "table" and type(dist.vehicles) == "table" then dist.vehicles[id] = nil end
    end
end

function W.apply()
    if type(VehicleZoneDistribution) ~= "table" then return 0 end
    local written = 0
    if not W.enabled() then
        for _, id in ipairs(W.IDS) do clear(id) end
        return 0
    end
    for id, zones in pairs(W.weights) do
        if not W.selfManaged[id] then
            clear(id)
            for zone, chance in pairs(zones) do
                local dist = VehicleZoneDistribution[zone]
                if type(dist) == "table" and type(dist.vehicles) == "table" then
                    dist.vehicles[id] = { index = -1, spawnChance = chance }
                    written = written + 1
                end
            end
        end
    end
    return written
end

-- Count of pack entries currently in the table (for the log line).
function W.count()
    if type(VehicleZoneDistribution) ~= "table" then return 0 end
    local n = 0
    for _, dist in pairs(VehicleZoneDistribution) do
        if type(dist) == "table" and type(dist.vehicles) == "table" then
            for _, id in ipairs(W.IDS) do if dist.vehicles[id] then n = n + 1 end end
        end
    end
    return n
end

W.apply()
if not W.registered then
    W.registered = true
    Events.OnGameBoot.Add(W.apply)
    Events.OnPreDistributionMerge.Add(W.apply)
    Events.OnInitGlobalModData.Add(function()
        W.apply()
        if JVPBikeSpawn and JVPBikeSpawn.apply then JVPBikeSpawn.apply() end
        -- The engine copies VehicleZoneDistribution into its own lists the first time a chunk spawns
        -- vehicles (VehicleType.init, lazily) and keeps them for the session. IsoWorld.init loads the
        -- world's SandboxVars after OnPreDistributionMerge, so anything cached before now may have used
        -- the previous world's setting: VehicleType.Reset() makes it rebuild from the table above.
        if VehicleType and VehicleType.Reset then pcall(VehicleType.Reset) end
        print("[JVP] world vehicle spawns " .. (W.enabled() and "ON" or "OFF") .. ", pack zone entries " .. tostring(W.count()))
    end)
    Events.OnGameStart.Add(W.apply)
    if Events.OnServerStarted then Events.OnServerStarted.Add(W.apply) end
end
return W
