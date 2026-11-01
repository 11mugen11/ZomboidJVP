require "VehicleZoneDefinition"
-- Same zones/weights Autotsar Trailers intended for its generator trailer.
if VehicleZoneDistribution then
    local spawns = { parkingstall = 2, trailerpark = 2, medium = 1 }
    for zone, spawnChance in pairs(spawns) do
        local distribution = VehicleZoneDistribution[zone]
        if distribution and distribution.vehicles then
            distribution.vehicles["Base.JVP_TrailerGenerator"] = { index = -1, spawnChance = spawnChance }
        end
    end
end
