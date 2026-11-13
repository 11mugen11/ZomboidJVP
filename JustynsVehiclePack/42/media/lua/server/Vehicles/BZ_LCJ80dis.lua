local distributionTable = VehicleDistributions[1]

distributionTable["ToyotaJ80"] = distributionTable["CarNormal"]



distributionTable["ToyotaJ80"] = distributionTable["CarLightsPolice"]
distributionTable["ToyotaJ80"] = distributionTable["ModernCar"]
distributionTable["ToyotaJ80"] = distributionTable["ModernCar02"]
distributionTable["ToyotaJ80"] = distributionTable["PickUpTruck"]
distributionTable["ToyotaJ80"] = distributionTable["CarLuxury"]
distributionTable["ToyotaJ80"] = distributionTable["PickUpTruckLights"]
distributionTable["ToyotaJ80"] = distributionTable["SUV"]
distributionTable["ToyotaJ80"] = distributionTable["OffRoad"]
distributionTable["ToyotaJ80"] = distributionTable["OffRoad"]

distributionTable["ToyotaJ80Burnt"] = distributionTable["CarNormal"]




if VehicleZoneDistribution then
    
    VehicleZoneDistribution.parkingstall.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 3};
    VehicleZoneDistribution.good.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 24};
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


if getActivatedMods():contains("fhqExpVehSpawn") and VehicleZoneDistribution then


	VehicleZoneDistribution.newdealer.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 55};
	VehicleZoneDistribution.amateurmechanic.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 15};
	VehicleZoneDistribution.useddealer.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 27};
	VehicleZoneDistribution.utility.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 25};
	VehicleZoneDistribution.commercial.vehicles["Base.ToyotaJ80"] = {index = -1, spawnChance = 30};
end