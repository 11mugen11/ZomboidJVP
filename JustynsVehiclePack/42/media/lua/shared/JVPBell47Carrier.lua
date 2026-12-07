-- Bell 47G: carries the Tenere on top of its RIGHT cargo bench (2026-12-03, user: "attach a tenere on top the right
-- bench - same as you can with the Cessna"; the Bell only, not the EC135). Through the pack's bike carrier registry,
-- like the Camel Discovery, the Hunter and the Navara; V menu "Load Tenere onto right bench" / "Unload Tenere".
-- Its parts, fuel, luggage and paint stay on the same bike, which is unloaded beside the aircraft.
--
-- STATIC ON THE BENCH (2026-12-04, user: "the tenere moves way too much when on the rack and flying - i need it 100%
-- static like it is when mounted on the cessna"). hidden = true: as on the Cessna, the real bike rides in the
-- invisible aircraft profile (Base.JVP_TenereAircraft) and what you see is part of the Bell's own model - the
-- Tenere's own meshes as fixed Bell parts on the bench, one set per paint (scripts/vehicles/jvp_bell47_bike.txt,
-- shown by client/JVPBell47/BikeDisplay.lua). Before, the real bike was re-placed on the bench every tick and frame
-- and drifted against the airframe in flight. The hidden bike still follows at the offset below (its square and
-- streaming stay with the aircraft); its position no longer shows.
--
-- Placement of the hidden bike, from the Bell's mesh (tools/bell47kit bench.exe; mesh model units x 2.5 = m, script
-- +x = the LEFT): right bench top y 0.034 (0.085 m above the body origin), slats x 0.30..0.45 (centre 0.375 ->
-- script x -0.94 m), z -0.45..0.435 (centre -0.008 -> -0.02 m). The survival gear is on the left bench.
-- It unloads 2.9 m out to the right, facing forward, onto a clear 3-by-3 area (outside the bench and skid).
-- massFactor 0: the bike adds no mass, so the flight model is untouched (the mounted bike has no collision body).
-- Only on the ground: def.grounded refuses loading and unloading unless the Bell sits on its skids.
require "jvp_bike_carrier"

local REST = 0.525          -- JVPBell47.CFG.REST_HEIGHT: body origin above the skids when parked (m)
local LEVEL = 2.44949       -- physics height units per level

JVPBike.Carrier.RegisterCar("Base.JVPBell47Helicopter", {
    massFactor = 0,
    hidden = true,
    offset = { x = -0.94, y = 0.177, z = -0.02 },
    yaw = 0,
    dropYaw = 0,
    drop = { x = -2.9, y = 0, z = -0.02 },
    part = "JVPBell47Storage",
    load = "Load Tenere onto right bench",
    unload = "Unload Tenere from right bench",
    clearText = "Leave a clear 3-by-3 area beside the right bench",
    groundedText = "Land the helicopter first",
    -- on its skids: the body origin no higher than 0.30 m over its rest height above the player's floor
    grounded = function(car, player)
        local t = car:getWorldTransform(BaseVehicle.allocTransform())
        local h = t:getOrigin():y() - math.floor(player:getZ()) * LEVEL
        BaseVehicle.releaseTransform(t)
        return h >= -0.2 and h <= REST + 0.30
    end,
})
