-- World spawns for the Defender 90. Only used when the sandbox option JVP.WorldVehicleSpawns is on
-- (off by default): see JVPWorldSpawns.lua. Same zones and weights as KI5's Defender 90.
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.JVPDefender90", {
    parkingstall = 1,
    medium       = 3,
})
