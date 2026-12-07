-- World spawns for the Land Cruiser 80 (and its burnt wreck). Only used when the sandbox option
-- JVP.WorldVehicleSpawns is on (off by default): see JVPWorldSpawns.lua. server/Vehicles/BZ_LCJ80dis.lua
-- registers a few weights again after this file (its values win, as they always did by load order).
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.ToyotaJ80", {
    parkingstall = 3, good = 15, trailerpark = 15, bad = 1, junkyard = 1, trafficjams = 12, military = 15,
})
JVPWorldSpawns.register("Base.ToyotaJ80Burnt", {
    medium = 3, trailerpark = 2, bad = 2, junkyard = 2, trafficjams = 2, military = 2,
})
