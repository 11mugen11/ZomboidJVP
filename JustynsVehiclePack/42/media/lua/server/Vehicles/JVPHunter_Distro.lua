-- Hunter MRAP: container loot uses the vanilla ranger vehicle table.
require "Vehicles/VehicleDistributions"
local distributionTable = VehicleDistributions[1]
distributionTable["JVPHunterMRAP"] = { Normal = VehicleDistributions.Ranger }
