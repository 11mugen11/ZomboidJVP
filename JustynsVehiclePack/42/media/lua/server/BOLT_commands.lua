BOLT = BOLT or {};
BOLT.Commands = BOLT.Commands or {};
BOLT.Create = {};
BOLT.InstallTest = {};
BOLT.UninstallTest = {};

function BOLT.Commands.setVehicleData(playerObj, args)
	local vehicle = getVehicleById(args["_vehicleId"])

	if vehicle then
		local part = BOLT:checkPart(vehicle)
		if part then
			local modData = part:getModData()

			for k, v in pairs(args) do
				if k ~= "_vehicleId" and k ~= "contentAmount" then
					modData[k] = v
				end
			end
			vehicle:transmitPartModData(part)
		end
	end
end

function BOLT.Commands.automatedInstall(playerObj, args)
	local vehicle = getVehicleById(args["_vehicleId"]);
	local item = args["item"];
	local part = args["part"];

	if vehicle and part and item then
		item = instanceItem(item);
		part = vehicle:getPartById(part);

		if item then
			part:setInventoryItem(item);
			vehicle:transmitPartItem(part);
			local installTable = part:getTable("install");

			if installTable and installTable.complete then
				VehicleUtils.callLua(installTable.complete, vehicle, part);
			end
		end
	end

end

function BOLT.Create.Blank(vehicle, part)
	part:setInventoryItem(nil)
end

Events.OnClientCommand.Add(function(moduleName, command, playerObj, args)
	if moduleName == "BOLT_lib" and BOLT.Commands[command] then
		BOLT.Commands[command](playerObj, args);
	end
end);