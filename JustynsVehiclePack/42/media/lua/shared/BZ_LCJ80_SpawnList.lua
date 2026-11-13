if VehicleZoneDistribution then

    VehicleZoneDistribution.parkingstall.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 3};
    VehicleZoneDistribution.good.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 15};
    VehicleZoneDistribution.medium.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 3};
    
    VehicleZoneDistribution.trailerpark.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 15};
    VehicleZoneDistribution.trailerpark.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 2};
    
    VehicleZoneDistribution.bad.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 1};
    VehicleZoneDistribution.bad.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 2};
    
    VehicleZoneDistribution.junkyard.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 1};
    VehicleZoneDistribution.junkyard.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 2};
    
    VehicleZoneDistribution.trafficjams.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 12};
    VehicleZoneDistribution.trafficjams.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 2};
    
    VehicleZoneDistribution.military = VehicleZoneDistribution.military or {}
    VehicleZoneDistribution.military.vehicles = VehicleZoneDistribution.military.vehicles or {}
    
    VehicleZoneDistribution.military.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 15};
    VehicleZoneDistribution.military.vehicles["Base.ToyotaJ80Burnt"] = {index = -1, spawnChance = 2};
    
    end


