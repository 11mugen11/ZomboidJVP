-- Hunter MRAP: carries the Tenere crosswise behind its rear door, the same way as the Camel
-- Discovery (yaw 90, raised, no rack model), through the pack's bike carrier registry.
-- Measured from the Hunter mesh: the spare wheel on the rear door ends 2.69 m behind the car
-- origin and the rear bumper top is ~0.51 m above it. The bike body sits flush against the spare:
-- the Tenere's tank shrouds reach 0.27 m either side of its centre line (meshes x0.1, model scale
-- 0.8), so the bike centre is 0.27 m behind the spare (side cases, handlebars and mirrors overlap
-- the spare, by request). Tyres level with the bumper top (bike origin 0.092 m above its tyre
-- bottoms). It unloads 2.2 m behind the spare, like the Discovery, onto a clear 3-by-3 area.
-- Pairing is kept on the TruckBed part.
-- massFactor 0: the bike's 360 kg is NOT added to the MRAP while carried (the Discovery adds it),
-- so the suspension and handling stay exactly as unloaded. The mounted bike has no collision body
-- of its own (only a 1 cm placeholder 3 m up), so mass was the only effect it had on the car.
require "jvp_bike_carrier"

JVPBike.Carrier.RegisterCar("Base.JVPHunterMRAP", {
    massFactor = 0,
    offset = { x = 0, y = 0.60, z = -2.96 },
    yaw = 90,
    dropYaw = 90,
    drop = { x = 0, y = 0, z = -4.9 },
    part = "TruckBed",
    load = "Load motorcycle onto rear carrier",
    unload = "Unload motorcycle from rear carrier",
})
