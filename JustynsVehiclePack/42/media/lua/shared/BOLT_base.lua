BOLT = BOLT or {};

BOLT.loadedParts = BOLT.loadedParts or {};
BOLT.partDefaultsDebug = false;
BOLT.writeDebugLog = false;
BOLT.modDataDebug = false;

function BOLT:assignParts(vehicle, part, partData)
    local partID = part:getId()
    local modData = BOLT:getModData(vehicle)
    local default = partData["default"]

    if not modData["defaultPartSet_" .. partID] and BOLT:isMissing(part) then
        if part:getTable("install") then
            local item = nil
            if default then
                local partList = part:getItemType()
                local n = partList:size()
                if default == "first" then
                    item = partList:get(0)
                elseif default == "rand" then
                    item = partList:get(ZombRandBetween(0, n))
                elseif default == "weighted_rand" then
                    local seed = ZombRandBetween(1, 100)
                    if BOLT.writeDebugLog then
                        writeTable = BOLT.utils.readFile("BZ_LCJ80", "debug_log.txt")
                        writeTable[#writeTable+1] = "Seed: " .. seed .. " SpawnChance: " .. tostring(partData["spawnChance"])
                        BOLT.utils.writeFile(writeTable, "BZ_LCJ80", "debug_log.txt")
                    end
                    if seed < tonumber(partData["spawnChance"]) then
                        item = partList:get(0)
                    end
                else
                    item = default
                end
                ---dependant parts
                if item then
                    BOLT:automatedInstall(part, item)
                end
            end
            if not BOLT.partDefaultsDebug then
                BOLT:saveModData(vehicle, {["defaultPartSet_" .. partID] = "true"})
            end
        end
    end
end

function BOLT:isMissing(part)
	return part:getItemType() and not part:getItemType():isEmpty() and not part:getInventoryItem();
end

function BOLT:automatedInstall(part, itemId)
	BOLT:sendClientCommand("BOLT_lib", "automatedInstall", {
		part = part:getId(),
		item = itemId
	}, part:getVehicle());
end

function BOLT:setContainerAmount(part, amount)
	BOLT:sendClientCommand("vehicle", "setContainerContentAmount", {
		vehicle = part:getVehicle():getId(),
		part = part:getId(),
		amount = amount
	});
end

BOLT.muleParts = BOLT.muleParts or {
	"TruckBed",
	"Engine",
};

function BOLT:checkPart(vehicle)
	if vehicle then
		for i, partId in ipairs(BOLT.muleParts) do
			local part = vehicle:getPartById(partId)
			if part then
				return part
			end
		end
        if BOLT.modDataDebug then
            print("Part not found")
        end
	elseif BOLT.modDataDebug then
		print("Vehicle not found")
	end
	return nil
end

function BOLT:getModData(vehicle)
	local part = BOLT:checkPart(vehicle)
	if part then
        local modData = part:getModData()
		return modData
	else
        if BOLT.modDataDebug then
            print("BOLT:getModData() -> P NOT found")
        end
		return {}
	end
end

function BOLT:saveModData(vehicle, data)
	BOLT:sendClientCommand("BOLT_lib", "setVehicleData", data, vehicle);
end

function BOLT:sendClientCommand(moduleName, methodName, args, vehicle)
	if vehicle then
		args["_vehicleId"] = vehicle:getId();
	end
	sendClientCommand(getPlayer(), moduleName, methodName, args);
end