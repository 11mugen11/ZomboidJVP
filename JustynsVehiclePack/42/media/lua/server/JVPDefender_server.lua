require "DAMN_Parts";

--***********************************************************
--**                   KI5 / bikinihorst                   **
--***********************************************************

-- JVP: copy of the '89 Defender part config for the JVP Defender 90 (Base.JVPDefender90), the only
-- Defender in this pack. Every "apocalypse" attachment is fitted when the vehicle is first created
-- (fixed defaults instead of KI5's random rolls): bull bar, rear bumper, side steps, mud flaps, snorkel,
-- roof rack, spare wheel, windscreen/door/rear-door armour and both rear side storage boxes.
-- They can still be removed and refitted in the mechanics screen. Defaults are applied once per
-- part (DAMN mod data "defaultPartSet_<part>"), so a part the player takes off stays off.
DAMN.Parts:processConfigV2("JVPDEF89", {
	["BumperFront"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.JVPDefenderBumperFront0"] = "FrontBumper0",
			["Base.JVPDefenderBullbarFrontA"] = "FrontBullbarA",
		},
		default = "Base.JVPDefenderBullbarFrontA",
	},
	["BumperRear110"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.JVPDefenderBumperRear0"] = "RearBumper110",
            ["Base.JVPDefenderWolfBumperettes0"] = "RearBumperWolf",
		},
		allowedForRandom = {
            "Base.JVPDefenderBumperRear0"
        },
		default = "Base.JVPDefenderBumperRear0",
	},
    ["BumperRearW"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.JVPDefenderBumperRear0"] = "RearBumper110",
            ["Base.JVPDefenderWolfBumperettes0"] = "RearBumperWolf",
		},
		allowedForRandom = {
            "Base.JVPDefenderWolfBumperettes0"
        },
		default = "trve_random",
		noPartChance = 5,
	},
    ["BumperRear130"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.JVPDefender130Bumperettes0"] = "RearBumper130",
		},
		default = "trve_random",
		noPartChance = 50,
	},
	["SidestepsShort"] = {
		partId = "DAMNSideSteps",
		itemToModel = {
			["Base.JVPDefenderSidestepsShort2"] = "JVPDEF89step0",
		},
		default = "Base.JVPDefenderSidestepsShort2",
	},
	["SidestepsLong"] = {
		partId = "DAMNSideSteps",
		itemToModel = {
			["Base.JVPDefenderSidestepsLong2"] = "JVPDEF89step1",
		},
		default = "trve_random",
		noPartChance = 45,
	},
	["Mudflaps"] = {
		partId = "DAMNMudflaps",
		itemToModel = {
			["Base.JVPDefenderMudflaps2"] = "JVPDEF89MudflapsFront",
		},
		default = "Base.JVPDefenderMudflaps2",
	},
	["TruckBedAddons130"] = {
        partId = "JVPDEF89TruckBedAddon",
        itemToModel = {
            ["Base.JVPDefenderRollbarWithToolbox2"] = "JVPDEF89Rollbar",
            ["Base.JVPDefenderTarpCover2"] = {
                "JVPDEF89TarpCoverLid", "JVPDEF89TarpCover"
            },
            ["Base.JVPDefenderHardCover2"] = {
                "JVPDEF89HardCoverLid", "JVPDEF89HardCover"
            },
        },
        default = "random",
    },
    ["Snorkel"] = {
		partId = "DAMNSnorkel",
		itemToModel = {
			["Base.JVPDefenderSnorkel2"] = "JVPDEF89Snorkel",
            ["Base.JVPDefenderWolfSnorkel2"] = "JVPDEF89Snorkel2",
		},
		default = "Base.JVPDefenderSnorkel2",
	},
    ["SnorkelW"] = {
		partId = "DAMNSnorkel",
		itemToModel = {
			["Base.JVPDefenderSnorkel2"] = "JVPDEF89Snorkel",
            ["Base.JVPDefenderWolfSnorkel2"] = "JVPDEF89Snorkel2",
		},
		default = "Base.JVPDefenderWolfSnorkel2",
	},
    ["Roof"] = {
		partId = "JVPDEF89Roof",
		itemToModel = {
			["Base.JVPDefenderWolfHardCover2"] = "JVPDEF89RoofH",
            ["Base.JVPDefenderWolfTarpCover2"] = "JVPDEF89RoofS",
		},
		default = "trve_random",
		noPartChance = 1,
	},
	["SpareTire"] = {
		partId = "DAMNSpareTire",
		itemToModel = {
			["Base.89defenderTire2"] = "JVPDEF89SpareTire0",
            ["Base.89defenderDakarTire2"] = "JVPDEF89SpareTire1",
            ["Base.89defenderMilitaryTire2"] = "JVPDEF89SpareTire2",
            ["damnCraft.SmallTire2"] = "JVPDEF89SpareTire3",
		},
		default = "Base.89defenderDakarTire2",
	},
    ["SpareTire2"] = {
		partId = "DAMNSpareTire2",
		itemToModel = {
			["Base.89defenderTire2"] = "JVPDEF89SpareTire0",
            ["Base.89defenderDakarTire2"] = "JVPDEF89SpareTire1",
            ["Base.89defenderMilitaryTire2"] = "JVPDEF89SpareTire2",
            ["damnCraft.SmallTire2"] = "JVPDEF89SpareTire3",
		},
		default = "Base.89defenderMilitaryTire2",
	},
	["SpareTireT"] = {
		partId = "DAMNSpareTire",
		itemToModel = {
			["Base.89defenderTire2"] = "JVPDEF89SpareTireT1",
            ["Base.89defenderDakarTire2"] = "JVPDEF89SpareTireT2",
            ["Base.89defenderMilitaryTire2"] = "JVPDEF89SpareTire3",
            ["damnCraft.SmallTire2"] = "JVPDEF89SpareTireT4",
		},
		default = "trve_random",
		noPartChance = 25,
	},
	["RoofrackM"] = {
		partId = "JVPDEF89Roofrack",
		itemToModel = {
			["Base.JVPDefenderRoofrackM2"] = "JVPDEF89RoofrackM",
		},
		default = "Base.JVPDefenderRoofrackM2",
	},
	["WindshieldArmor"] = {
		partId = "DAMNWindshieldArmor",
		itemToModel = {
			["Base.JVPDefenderWindshieldArmor"] = "JVPDEF89winda0",
		},
		default = "Base.JVPDefenderWindshieldArmor",
	},
	["WindshieldRearArmor"] = {
		partId = "DAMNWindshieldRearArmor",
		itemToModel = {
			["Base.JVPDefenderWindshieldRearArmor"] = "JVPDEF89windra",
		},
		default = "Base.JVPDefenderWindshieldRearArmor",
	},
	["FrontLeftArmor"] = {
		partId = "DAMNFrontLeftArmor",
		itemToModel = {
			["Base.JVPDefenderFrontWindowArmor"] = "JVPDEF89leftdoora",
		},
		default = "Base.JVPDefenderFrontWindowArmor",
	},
	["FrontRightArmor"] = {
		partId = "DAMNFrontRightArmor",
		itemToModel = {
			["Base.JVPDefenderFrontWindowArmor"] = "JVPDEF89rightdoora",
		},
		default = "Base.JVPDefenderFrontWindowArmor",
	},
	["RearLeftArmor"] = {
		partId = "DAMNRearLeftArmor",
		itemToModel = {
			["Base.JVPDefenderRearWindowArmor"] = "JVPDEF89leftdoorra",
		},
	},
	["RearRightArmor"] = {
		partId = "DAMNRearRightArmor",
		itemToModel = {
			["Base.JVPDefenderRearWindowArmor"] = "JVPDEF89rightdoorra",
		},
	},
	["BackLeftArmor"] = {
		partId = "DAMNBackLeftArmor",
		itemToModel = {
			["Base.JVPDefenderBackWindowArmor"] = "JVPDEF89leftwindowba",
		},
		default = "Base.JVPDefenderBackWindowArmor",
	},
	["BackRightArmor"] = {
		partId = "DAMNBackRightArmor",
		itemToModel = {
			["Base.JVPDefenderBackWindowArmor"] = "JVPDEF89rightwindowba",
		},
		default = "Base.JVPDefenderBackWindowArmor",
	},
    ["TireFrontLeft"] = {
		partId = "TireFrontLeft",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
	},
	["TireFrontRight"] = {
		partId = "TireFrontRight",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
	},
	["TireRearLeft"] = {
		partId = "TireRearLeft",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
	},
	["TireRearRight"] = {
		partId = "TireRearRight",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
	},
    ["TireFrontLeftW"] = {
		partId = "TireFrontLeft",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
        default = "Base.89defenderMilitaryTire2",
	},
	["TireFrontRightW"] = {
		partId = "TireFrontRight",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
        default = "Base.89defenderMilitaryTire2",
	},
	["TireRearLeftW"] = {
		partId = "TireRearLeft",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
        default = "Base.89defenderMilitaryTire2",
	},
	["TireRearRightW"] = {
		partId = "TireRearRight",
		itemToModel = {
            ["Base.89defenderTire2"] = "Tire0",
            ["Base.89defenderDakarTire2"] = "Tire1",
            ["Base.89defenderMilitaryTire2"] = "Tire2",
            ["damnCraft.SmallTire2"] = "Tire3",
		},
        default = "Base.89defenderMilitaryTire2",
	},
});

function JVPDEF89.WindshieldVents(player)
    local vehicle = player.getVehicle and player:getVehicle() or nil
    if not vehicle then return end

    if string.find(vehicle:getScriptName(), "JVPDefender") then
        local part = vehicle:getPartById("JVPDEF89Vents")
        local opened = part:getDoor():isOpen()
        local heater = vehicle:getPartById("Heater")
        local modData = heater:getModData()
        local active = modData.active  
        local temperature = tonumber(modData.temperature) or 0

        local coolingON = active and temperature < 0 

        if coolingON and not opened then
            vehicle:playPartAnim(part, "Open")
            vehicle:playPartSound(part, player, "Open")
            part:getDoor():setOpen(true)
            vehicle:transmitPartDoor(part)
        elseif not coolingON and opened then
            vehicle:playPartAnim(part, "Close")
            vehicle:playPartSound(part, player, "Close")
            part:getDoor():setOpen(false) 
            vehicle:transmitPartDoor(part)
        end
    end
end

Events.OnPlayerUpdate.Add(JVPDEF89.WindshieldVents)
