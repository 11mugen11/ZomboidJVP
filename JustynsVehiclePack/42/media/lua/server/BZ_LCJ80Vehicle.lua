BZ_LCJ80 = {
    parts = {
        FrontBumper = {
            BZ_LCJ80FrontBumper = {
                FrontBumper0 = "BZ_LCJ80FrontBumper0",
                FrontBumper1 = "BZ_LCJ80FrontBumper1",
            },
            default = "first",
            noPartChance = 0,
        },
        RearBumper = {
            BZ_LCJ80Bumper = {
                RearBumper0 = "BZ_LCJ80RearBumper0",
            },
            default = "first",
            noPartChance = 0,
        },
        Hood = {
            EngineDoor = {
                Hood0 = "BZ_LCJ80Hood2",
            },
            noPartChance = 0,
        },
        RearLadder = {
            BZ_LCJ80RearLadder = {
                RearLadder0 = "BZ_LCJ80RearLadder2",
            },
            default = "weighted_rand",
            spawnChance = 5,
            noPartChance = 10,
        },
        Roofrack = {
            BZ_LCJ80Roofrack = {
                Roofrack0 = "BZ_LCJ80Roofrack2",
            },
            default = "weighted_rand",
            spawnChance = 50,
            noPartChance = 10,
        },
        Sidebox = {
            BZ_LCJ80Sidebox = {
                Sidebox0 = "BZ_LCJ80Sidebox2",
            },
            default = "weighted_rand",
            spawnChance = 5,
            noPartChance = 10,
        },
        Centerconsole = {
            BZ_LCJ80Centerconsole = {
                Centerconsole0 = "BZ_LCJ80Centerconsole2",
            },
            default = "first",
            noPartChance = 0,
        },
        Sidesteps = {
            BZ_LCJ80Sidesteps = {
                Sidesteps0 = "BZ_LCJ80SidestepsTypeStandard",
                Sidesteps1 = "BZ_LCJ80SidestepsTypeLight",
            },
            default = "first",
            noPartChance = 5,
        },
        Snorkel = {
            BZ_LCJ80Snorkel = {
                Snorkel0 = "BZ_LCJ80Snorkel2",
            },
            default = "weighted_rand",
            spawnChance = 2,
            noPartChance = 9,
        },
		SpareTireMounted = {
			BZ_LCJ80SpareTireMounted = {
				SpareTireMounted0 = "BZ_LCJ80Tire2",
			},
            default = "weighted_rand",
            spawnChance = 50,
			noPartChance = 9,
		},
    }, 
    Create = {
        FrontBumper = {},
        RearBumper = {},
        RearLadder = {},
        Roofrack = {},
        Sidebox = {},
        Centerconsole = {},
        Sidesteps = {},
        Snorkel = {},
        SpareTireMounted = {},
    },
    Init = {
        FrontBumper = {},
        RearBumper = {},
        RearLadder = {},
        Roofrack = {},
        Sidebox = {},
        Sidesteps = {},
        Snorkel = {},
        SpareTireMounted = {},
    },
    Use = {
        TrunkDoor = {},
        LowerTrunkDoor = {},
    },
    InstallComplete = {
        FrontBumper = {},
        RearBumper = {},
        RearLadder = {},
        Roofrack = {},
        Sidebox = {},
        Sidesteps = {},
        Snorkel = {},
    },
    UninstallComplete = {
        FrontBumper = {},
        RearBumper = {},
        RearLadder = {},
        Roofrack = {},
        Sidebox = {},
        Sidesteps = {},
        Snorkel = {},
    },
    ContainerAccess = {
        Roofrack = {},
        Sidebox = {},
        TruckBed = {},
    },
};

BOLT.debugLog = BOLT.debugLog or {};
-- BOLT:createVehicleConfig(BZ_LCJ80);

-- FRONT BUMPER
function BZ_LCJ80.FrontBumper(vehicle, part)
    partId = "BZ_LCJ80FrontBumper"
    part = vehicle:getPartById("BZ_LCJ80FrontBumper")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.FrontBumper.BZ_LCJ80FrontBumper
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.FrontBumper(vehicle, part)
    part:setInventoryItem(nil)
    BZ_LCJ80.FrontBumper(vehicle, part, nil)
    vehicle:doDamageOverlay()
end

function BZ_LCJ80.Init.FrontBumper(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.FrontBumper)
    local vName = vehicle:getScript():getName()
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.FrontBumper
    then
        BOLT.loadedParts[vName].parts.FrontBumper = true
    end
    BZ_LCJ80.FrontBumper(vehicle, part)
    vehicle:doDamageOverlay()
end

function BZ_LCJ80.InstallComplete.FrontBumper(vehicle, part)
    BZ_LCJ80.FrontBumper(vehicle, part)
    vehicle:doDamageOverlay()
end

function BZ_LCJ80.UninstallComplete.FrontBumper(vehicle, part)
    BZ_LCJ80.FrontBumper(vehicle, part)
    vehicle:doDamageOverlay()
end

-- REAR BUMPER
function BZ_LCJ80.RearBumper(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80RearBumper")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.RearBumper.BZ_LCJ80RearBumper
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.RearBumper(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.RearBumper(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.RearBumper(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.RearBumper)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.RearBumper
    then
        BOLT.loadedParts[vName].parts.RearBumper = true;
    end
    BZ_LCJ80.RearBumper(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.InstallComplete.RearBumper(vehicle, part)
    BZ_LCJ80.RearBumper(vehicle, part)
    vehicle:doDamageOverlay()
end
function BZ_LCJ80.UninstallComplete.RearBumper(vehicle, part)
    BZ_LCJ80.RearBumper(vehicle, part)
    vehicle:doDamageOverlay()
end

-- TRUNK-MOUNTED LADDER
function BZ_LCJ80.RearLadder(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80RearLadder")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.RearLadder.BZ_LCJ80RearLadder
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.RearLadder(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.RearLadder(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.RearLadder(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.RearLadder)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.RearLadder
    then
        BOLT.loadedParts[vName].parts.RearLadder = true;
    end
    BZ_LCJ80.RearLadder(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.UninstallComplete.RearLadder(vehicle, part)
    BZ_LCJ80.RearLadder(vehicle, part)
    vehicle:doDamageOverlay()
end

-- ROOFRACK
function BZ_LCJ80.Roofrack(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80Roofrack")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.Roofrack.BZ_LCJ80Roofrack
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.Roofrack(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.Roofrack(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.Roofrack(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.Roofrack)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.Roofrack
    then
        BOLT.loadedParts[vName].parts.Roofrack = true;
    end
    BZ_LCJ80.Roofrack(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.ContainerAccess.Roofrack(vehicle, part, chr)
	if chr:getVehicle() then return false end
	if not vehicle:isInArea(part:getArea(), chr) then return false end
	return true
end

function BZ_LCJ80.UninstallComplete.Roofrack(vehicle, part)
    BZ_LCJ80.Roofrack(vehicle, part)
    vehicle:doDamageOverlay()
end

-- SIDE-MOUNTED GEAR CARRIER
function BZ_LCJ80.Sidebox(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80Sidebox")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.Sidebox.BZ_LCJ80Sidebox
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.Sidebox(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.Sidebox(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.Sidebox(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.Sidebox)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.Roofrack
    then
        BOLT.loadedParts[vName].parts.Roofrack = true;
    end
    BZ_LCJ80.Sidebox(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.ContainerAccess.Sidebox(vehicle, part, chr)
	if chr:getVehicle() then return false end
	if not vehicle:isInArea(part:getArea(), chr) then return false end
	return true
end

function BZ_LCJ80.InstallComplete.Sidebox(vehicle, part)
    BZ_LCJ80.Sidebox(vehicle, part)
    vehicle:doDamageOverlay()
end
function BZ_LCJ80.UninstallComplete.Sidebox(vehicle, part)
    BZ_LCJ80.Sidebox(vehicle, part)
    vehicle:doDamageOverlay()
end

-- SIDE-MOUNTED GEAR CARRIER
function BZ_LCJ80.Centerconsole(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80Centerconsole")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.Centerconsole.BZ_LCJ80Centerconsole
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.Centerconsole(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.Centerconsole(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.ContainerAccess.Centerconsole(vehicle, part, chr)
	if chr:getVehicle() == vehicle then
		local seat = vehicle:getSeat(chr)
		return seat == 3 or seat == 2 or seat == 1 or seat == 0;
	end
end

-- SIDESTEPS
function BZ_LCJ80.Sidesteps(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80Sidesteps")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.Sidesteps.BZ_LCJ80Sidesteps
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.Sidesteps(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.Sidesteps(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.Sidesteps(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.Sidesteps)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.Sidesteps
    then
        BOLT.loadedParts[vName].parts.Sidesteps = true;
    end
    BZ_LCJ80.Sidesteps(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.InstallComplete.Sidesteps(vehicle, part)
    BZ_LCJ80.Sidesteps(vehicle, part)
    vehicle:doDamageOverlay()
end
function BZ_LCJ80.UninstallComplete.Sidesteps(vehicle, part)
    BZ_LCJ80.Sidesteps(vehicle, part)
    vehicle:doDamageOverlay()
end

-- SNORKEL
function BZ_LCJ80.Snorkel(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80Snorkel")
    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.Snorkel.BZ_LCJ80Snorkel
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.Snorkel(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.Snorkel(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.Snorkel(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.Snorkel)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.Snorkel
    then
        BOLT.loadedParts[vName].parts.Snorkel = true;
    end
    BZ_LCJ80.Snorkel(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.InstallComplete.Snorkel(vehicle, part)
    BZ_LCJ80.Snorkel(vehicle, part)
    vehicle:doDamageOverlay()
end

function BZ_LCJ80.UninstallComplete.Snorkel(vehicle, part)
    BZ_LCJ80.Snorkel(vehicle, part)
    vehicle:doDamageOverlay()
end

function BZ_LCJ80.SpareTireMounted(vehicle, part)
    part = vehicle:getPartById("BZ_LCJ80SpareTireMounted")

    local item = part:getInventoryItem()
    partVariants = BZ_LCJ80.parts.SpareTireMounted.BZ_LCJ80SpareTireMounted
    if item
    then
        for varModelName, varItem in pairs(partVariants)
        do
            part:setModelVisible(varModelName, item:getType() == varItem)
        end
    end
end

function BZ_LCJ80.Create.SpareTireMounted(vehicle, part)
    part:setInventoryItem(nil);
    BZ_LCJ80.SpareTireMounted(vehicle, part, nil);
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.Init.SpareTireMounted(vehicle, part)
    BOLT:assignParts(vehicle, part, BZ_LCJ80.parts.SpareTireMounted)
    local vName = vehicle:getScript():getName();
    if not BOLT.loadedParts[vName]
    then
        BOLT.loadedParts[vName] = {
            BZ_LCJ80 = BZ_LCJ80,
            parts = {}
        }
    end
    if not BOLT.loadedParts[vName].parts.SpareTireMounted
    then
        BOLT.loadedParts[vName].parts.SpareTireMounted = true;
    end
    BZ_LCJ80.SpareTireMounted(vehicle, part)
    vehicle:doDamageOverlay();
end

function BZ_LCJ80.ContainerAccess.TruckBed(vehicle, part, chr)
	if chr:getVehicle() == vehicle then
		local seat = vehicle:getSeat(chr)
		return seat == 3 or seat == 2 or seat == 1 or seat == 0;
	elseif chr:getVehicle() then
		return false
	else
		if not vehicle:isInArea(part:getArea(), chr) then return false end
		local doorPart = vehicle:getPartById("TrunkDoor")
		if doorPart and doorPart:getDoor() and not doorPart:getDoor():isOpen() then
			return false
		end
		return true
	end
end

function BZ_LCJ80.Use.TrunkDoor(vehicle, part, chr)
-- Automatically close lower lid if it's open
    local upperLid = vehicle:getPartById("TrunkDoor")
    local lowerLid = vehicle:getPartById("BZ_LCJ80Lowerlid")
    local tireMount = vehicle:getPartById("BZ_LCJ80SpareTireMounted")
	if not part:getInventoryItem() then return end
-- if upper lid is open
	if part:getDoor():isOpen() then
        if lowerLid:getDoor():isOpen() then
            ISTimedActionQueue.add(ISCloseVehicleDoor:new(chr, vehicle, lowerLid))
        end
        ISTimedActionQueue.add(ISCloseVehicleDoor:new(chr, vehicle, part))
        if tireMount:getDoor():isOpen() then
            ISTimedActionQueue.add(ISCloseVehicleDoor:new(chr, vehicle, tireMount))
        end
	else
		if part:getDoor():isLocked() then
			ISTimedActionQueue.add(ISUnlockVehicleDoor:new(chr, part))
		end
        if tireMount then
-- if tire mount is installed, open tire mount before opening upper trunk lid
            ISTimedActionQueue.add(ISOpenVehicleDoor:new(chr, vehicle, tireMount))
		ISTimedActionQueue.add(ISOpenVehicleDoor:new(chr, vehicle, part))
        end
	end
    return true
end

function BZ_LCJ80.Use.LowerTrunkDoor(vehicle, part, chr)
-- Automatically close lower lid if it's open
    local upperLid = vehicle:getPartById("TrunkDoor")
    local lowerLid = vehicle:getPartById("BZ_LCJ80Lowerlid")
    if not part:getInventoryItem() then return end
-- if upper lid is open
    if upperLid:getDoor():isOpen() then
        if part:getDoor():isOpen() then
            ISTimedActionQueue.add(ISCloseVehicleDoor:new(chr, vehicle, part))
        elseif not part:getDoor():isOpen() then
            ISTimedActionQueue.add(ISOpenVehicleDoor:new(chr, vehicle, part))
        end
    else
        return false
    end
    return true
end
