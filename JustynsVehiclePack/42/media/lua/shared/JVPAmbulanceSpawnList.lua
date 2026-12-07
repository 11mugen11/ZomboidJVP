-- World spawns for the JVP Ambulance. Only used when the sandbox option JVP.WorldVehicleSpawns is on (off by
-- default): see JVPWorldSpawns.lua. The vanilla ambulance's own zone (outside hospitals and clinics), rarely.
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.JVPAmbulance", {
    ambulance   = 10,
})
