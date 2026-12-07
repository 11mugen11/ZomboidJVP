-- Where the olive drab military trailers turn up: among trailers at farms and junkyards, now and
-- then at ranger stations and trailer parks (same zones as the originals' olive paint).
-- Only used when the sandbox option JVP.WorldVehicleSpawns is on (off by default): see JVPWorldSpawns.lua.
require "JVPWorldSpawns"
local TRAILERS = { "Base.JVPFuelTrailerOD", "Base.JVPWaterTrailerOD", "Base.JVPCargoTrailerOD" }
local ZONES = { farm = 0.36, junkyard = 0.45, ranger = 0.18, trailerpark = 0.15 }
for _, name in ipairs(TRAILERS) do JVPWorldSpawns.register(name, ZONES) end
