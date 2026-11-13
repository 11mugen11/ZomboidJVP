BOLT = BOLT or {};
BOLT.Custom = BOLT.Custom or {};
BOLT.Custom.Commands = BOLT.Custom.Commands or {};

function BOLT.Custom.Commands.setPartModData(playerObj, args)
	local vehicle = getVehicleById(args.vehicle)
	if vehicle and args.data then
		local part = vehicle:getPartById(args.part)
		if part then
			local modData = part:getModData()
			for key, value in pairs(args.data) do
				modData[key] = value;
			end
			vehicle:transmitPartModData(part)
		end
	end
end

Events.OnClientCommand.Add(function(moduleName, command, playerObj, args)
	if moduleName == "BOLT_custom" and BOLT.Custom.Commands[command]
	then
		BOLT.Custom.Commands[command](playerObj, args);
	end
end);