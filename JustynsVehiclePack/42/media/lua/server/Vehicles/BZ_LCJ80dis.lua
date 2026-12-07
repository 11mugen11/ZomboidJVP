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




-- World spawns (2026-11-26): only used when the sandbox option JVP.WorldVehicleSpawns is on (off by
-- default). Registered with JVPWorldSpawns instead of written into VehicleZoneDistribution; these
-- weights override the same zones from shared/BZ_LCJ80_SpawnList.lua (this file loads later).
require "JVPWorldSpawns"
JVPWorldSpawns.register("Base.ToyotaJ80", { good = 24 })

if getActivatedMods():contains("fhqExpVehSpawn") then
    JVPWorldSpawns.register("Base.ToyotaJ80", {
        newdealer = 55, amateurmechanic = 15, useddealer = 27, utility = 25, commercial = 30,
    })
end
