-- World spawns for the Dash Rancher Overland. Only used when the sandbox option JVP.WorldVehicleSpawns
-- is on (off by default): see JVPWorldSpawns.lua. Rural/outdoors zones, like the vanilla Rancher.
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.JVPRancher", {
    trailerpark = 4,
    farm        = 4,
    medium      = 2,
    good        = 2,
    junkyard    = 2,
    trafficjamw = 1,
    trafficjame = 1,
    trafficjamn = 1,
    trafficjams = 1,
})
