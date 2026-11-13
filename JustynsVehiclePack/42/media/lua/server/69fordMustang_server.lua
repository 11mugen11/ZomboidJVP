require "DAMN_Parts";
require "DAMN_Spawns";

--***********************************************************
--**                   KI5 / bikinihorst                   **
--***********************************************************

DAMN.Parts:processConfigV2("MST69", {
	["FrontBumper"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.69fordMustangFrontBumper0"] = "FrontBumper0",
			["Base.69fordMustangFrontBumperA"] = "FrontBumperA",
			["Base.69fordMustangFrontBullbar"] = "FrontBullbarA",
		},
		default = "first",
	},
    ["FrontBumperAP"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.69fordMustangFrontBumper0"] = "FrontBumper0",
			["Base.69fordMustangFrontBumperA"] = "FrontBumperA",
			["Base.69fordMustangFrontBullbar"] = "FrontBullbarA",
		},
		default = "Base.69fordMustangFrontBullbar",
	},
	["RearBumper"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.69fordMustangRearBumper0"] = "RearBumper0",
            ["Base.69fordMustangRearBumperA"] = "RearBumperA",
			["Base.69fordMustangRearBullbar"] = "RearBullbarA",
		},
		default = "first",
	},
    ["RearBumperAP"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.69fordMustangRearBumper0"] = "RearBumper0",
            ["Base.69fordMustangRearBumperA"] = "RearBumperA",
			["Base.69fordMustangRearBullbar"] = "RearBullbarA",
		},
		default = "Base.69fordMustangRearBumperA",
	},
	["WindshieldArmor"] = {
		partId = "DAMNWindshieldArmor",
		itemToModel = {
			["Base.69fordMustangWindshieldArmor"] = "winda",
		},
	},
	["WindshieldRearArmor"] = {
		partId = "DAMNWindshieldRearArmor",
		itemToModel = {
			["Base.69fordMustangWindshieldRearArmor"] = "windra",
            ["Base.69fordMustangWindshieldRearLouver"] = "windrb",
		},
        allowedForRandom = {
            "Base.69fordMustangWindshieldRearLouver"
        },
		default = "trve_random",
		noPartChance = 50,
	},
	["WindowLeftArmor"] = {
		partId = "DAMNFrontLeftArmor",
		itemToModel = {
			["Base.69fordMustangWindowArmor"] = "leftwindowa",
		},
	},
	["WindowRightArmor"] = {
		partId = "DAMNFrontRightArmor",
		itemToModel = {
			["Base.69fordMustangWindowArmor"] = "rightwindowa",
		},
	},
	["SpareTire"] = {
		partId = "DAMNSpareTire",
		itemToModel = {
			["Base.69fordMustangTire3"] = "Spare1",
			["Base.moparMagnum500TAtire3"] = "Spare2",
            ["damnCraft.SmallTire1"] = "Spare3",
		},
        default = "trve_random",
		noPartChance = 25,
	},
    ["Cover"] = {
		partId = "MST69GrilleCover",
		itemToModel = {
			["Base.69fordMustangGrilleCover3"] = "Cover0",
		},
        default = "trve_random",
		noPartChance = 50,
	},
    ["Spoiler"] = {
		partId = "DAMNSpoiler",
		itemToModel = {
			["Base.69fordMustangSpoiler3"] = "Spoiler0",
		},
        default = "trve_random",
		noPartChance = 40,
	},
    ["FrontLip"] = {
		partId = "MST69FrontLip",
		itemToModel = {
			["Base.69fordMustangFrontLip3"] = "Lip0",
		},
        default = "trve_random",
		noPartChance = 33,
	},
	["TireFrontLeft"] = {
		partId = "TireFrontLeft",
		itemToModel = {
			["Base.69fordMustangTire3"] = "Tire1",
			["Base.moparMagnum500TAtire3"] = "Tire2",
            ["damnCraft.SmallTire1"] = "Tire3",
		},
	},
	["TireFrontRight"] = {
		partId = "TireFrontRight",
		itemToModel = {
			["Base.69fordMustangTire3"] = "Tire1",
			["Base.moparMagnum500TAtire3"] = "Tire2",
            ["damnCraft.SmallTire1"] = "Tire3",
		},
	},
	["TireRearLeft"] = {
		partId = "TireRearLeft",
		itemToModel = {
			["Base.69fordMustangTire3"] = "Tire1",
			["Base.moparMagnum500TAtire3"] = "Tire2",
            ["damnCraft.SmallTire1"] = "Tire3",
		},
	},
	["TireRearRight"] = {
		partId = "TireRearRight",
		itemToModel = {
			["Base.69fordMustangTire3"] = "Tire1",
			["Base.moparMagnum500TAtire3"] = "Tire2",
            ["damnCraft.SmallTire1"] = "Tire3",
		},
	},
    ["FenderFrontLeft"] = {
		partId = "DAMNFenderFrontLeft",
		itemToModel = {
			["Base.69fordMustangFrontFenderFrame"] = "fenderFL",
		},
		default = "first",
	},
	["FenderFrontRight"] = {
		partId = "DAMNFenderFrontRight",
		itemToModel = {
			["Base.69fordMustangFrontFenderFrame"] = "fenderFR",
		},
		default = "first",
	},
	["FenderRearLeft"] = {
		partId = "DAMNFenderRearLeft",
		itemToModel = {
			["Base.69fordMustangRearFenderFrame"] = "fenderRL",
		},
		default = "first",
	},
	["FenderRearRight"] = {
		partId = "DAMNFenderRearRight",
		itemToModel = {
			["Base.69fordMustangRearFenderFrame"] = "fenderRR",
		},
		default = "first",
	},
    ["Muffler"] = {
		partId = "Muffler",
		itemToModel = {
			["Base.69fordMustangMufflerSmall"] = {"Muffler1", "Muffler1S"},
            ["Base.69fordMustangMufflerLarge"] = {"Muffler2", "Muffler2S"},
            ["Base.69fordMustangMufflerHuge"] = {"Muffler3", "Muffler3S"},
		},
		default = "trve_random",
		noPartChance = 5,
	},
    ["CanOne"] = {
		partId = "DAMNGasCanOne",
		itemToModel = {
			["USMIL.GasCan0"] = "can1P",
            ["USMIL.WaterCan0"] = "can1W",
            ["Base.PetrolCan"] = "can1T",
		},
        default = "trve_random",
		noPartChance = 25,
	},
    ["CanTwo"] = {
		partId = "DAMNGasCanTwo",
		itemToModel = {
			["USMIL.GasCan0"] = "can2P",
            ["USMIL.WaterCan0"] = "can2W",
            ["Base.PetrolCan"] = "can2T",
		},
        default = "trve_random",
		noPartChance = 25,
	},
});

-- JVP: the Exposed V6 never spawns on its own (the original fixed preset spawn was removed).
-- It is only added by admin spawning.

function MST69.ContainerAccess.Holster(vehicle, part, chr)
	if chr:getVehicle() == vehicle then
		local seat = vehicle:getSeat(chr)
		return seat == 0;
	elseif chr:getVehicle() then
		return false
	else
		if not vehicle:isInArea(part:getArea(), chr) then return false end
		local doorPart = vehicle:getPartById("DoorFrontRight")
		if doorPart and doorPart:getDoor() and not doorPart:getDoor():isOpen() then
			return false
		end
		return true
	end
end

function MST69.ContainerAccess.TrunkInner(vehicle, part, chr)
    if chr:getVehicle() == vehicle then
        local seat = vehicle:getSeat(chr)
        return seat >= 0;
    elseif chr:getVehicle() then
        return false
    else
        if not vehicle:isInArea(part:getArea(), chr) then return false end
        local doorPart = vehicle:getPartById("TrunkDoor")
        if doorPart and doorPart:getInventoryItem() then
            if doorPart:getDoor() and not doorPart:getDoor():isOpen() then
                return false
            end
        end
        local rearDoor = vehicle:getPartById("DoorFrontLeft")
        if rearDoor and rearDoor:getInventoryItem() then
            if rearDoor:getDoor() and not rearDoor:getDoor():isOpen() then
                return false
            end
        end
        return true
    end
end