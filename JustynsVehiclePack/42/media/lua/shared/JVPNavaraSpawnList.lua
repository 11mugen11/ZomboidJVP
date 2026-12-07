-- World spawns for the Navara D40 steel-tray ute. Only used when the sandbox option
-- JVP.WorldVehicleSpawns is on (off by default): see JVPWorldSpawns.lua.
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.JVPNavaraTray", {
    parkingstall = 4,
    trailerpark  = 6,
    medium       = 4,
    good         = 2,
    bad          = 4,
    junkyard     = 3,
    farm         = 6,
    trades       = 6,
    trafficjamw  = 2,
    trafficjame  = 2,
    trafficjamn  = 2,
    trafficjams  = 2,
})
