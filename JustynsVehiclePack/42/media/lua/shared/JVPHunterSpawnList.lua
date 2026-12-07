-- World spawns for the Hunter MRAP (Base.JVPHunterMRAP). Rare, like the vanilla camo vehicles;
-- vanilla has no military vehicle zone, so it turns up in traffic jams, rough areas and police lots.
-- Only used when the sandbox option JVP.WorldVehicleSpawns is on (off by default): see JVPWorldSpawns.lua.
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.JVPHunterMRAP", {
    trailerpark = 1,
    bad         = 1,
    junkyard    = 1,
    police      = 1,
    evacuee     = 1,
    trafficjamw = 1,
    trafficjame = 1,
    trafficjamn = 1,
    trafficjams = 1,
})
