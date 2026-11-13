require "DAMN_Armor_Shared";

--***********************************************************
--**                   KI5 / bikinihorst                   **
--***********************************************************
--v2.0.0

MST69 = MST69 or {};

function MST69.activeArmor(player, vehicle)

    	--

			for partId, armorPartId in pairs({
				["Windshield"] = "DAMNWindshieldArmor",
				["WindshieldRear"] = "DAMNWindshieldRearArmor",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
						local cond = protection:getCondition() - ZombRand(4);
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

		--

			local protection = vehicle:getPartById("DAMNBumperFront")
			local inventoryItem = protection:getInventoryItem();
			local part = vehicle:getPartById("EngineDoor")
				if part and protection and part:getInventoryItem() and inventoryItem and part:getModData()
				then 
                    if inventoryItem:getFullType() == "Base.69fordMustangFrontBullbar" then
						local partCond = tonumber(part:getModData().saveCond)
						if protection:getCondition() > 0 and partCond
						then
							if part:getCondition() < partCond
							then
								DAMN.Armor:setPartCondition(part, partCond);
								local cond = protection:getCondition() - (ZombRandBetween(0,100) <= 25 and ZombRandBetween(0,3) or 0);
								DAMN.Armor:setPartCondition(protection, cond);
							end
						end
					elseif inventoryItem:getFullType() ~= "Base.69fordMustangFrontBumper0" then
						local partCond = tonumber(part:getModData().saveCond)
						if protection:getCondition() > 0 and partCond
						then
							if part:getCondition() < partCond
							then
								DAMN.Armor:setPartCondition(part, partCond);
								local cond = protection:getCondition() - (ZombRandBetween(0,100) <= 45 and ZombRandBetween(0,4) or 0);
								DAMN.Armor:setPartCondition(protection, cond);
							end
						end
					elseif inventoryItem:getFullType() == "Base.69fordMustangFrontBumper0" then
						local partCond = tonumber(part:getModData().saveCond)
						if protection:getCondition() > 0 and partCond
						then
							if part:getCondition() < partCond
							then
								DAMN.Armor:setPartCondition(part, partCond);
								local cond = protection:getCondition() - ZombRandBetween(1,10);
								DAMN.Armor:setPartCondition(protection, cond);
							end
						end
					end
					else
						local protection = vehicle:getPartById("DAMNBumperFront")
						local inventoryItem = protection:getInventoryItem();
						local part = vehicle:getPartById("Engine")
							if protection and inventoryItem and part and part:getModData()
							then
								if inventoryItem:getFullType() ~= "Base.69fordMustangFrontBumper0" then
									local partCond = tonumber(part:getModData().saveCond)
									if protection:getCondition() > 0 and partCond
									then
										if part:getCondition() < partCond
										then
											KI5:sendVehicleCommandWrapper(player, part, "setPartCondition", {
												condition = partCond
											})
											local cond = protection:getCondition() - ZombRandBetween(1,3);
											KI5:sendVehicleCommandWrapper(player, protection, "setPartCondition", {
												condition = cond
											})
										end
									end
								end
							end
				end

				--

                local protection = vehicle:getPartById("DAMNBumperRear")
                    local inventoryItem = protection:getInventoryItem();
                    local part = vehicle:getPartById("TrunkDoor")
                        if part and protection and part:getInventoryItem() and inventoryItem and part:getModData()
                        then 
                            if inventoryItem:getFullType() ~= "Base.69fordMustangRearBumper0" then
                                local partCond = tonumber(part:getModData().saveCond)
                                if protection:getCondition() > 0 and partCond
                                then
                                    if part:getCondition() < partCond
                                    then
                                        DAMN.Armor:setPartCondition(part, partCond);
                                        local cond = protection:getCondition() - (ZombRandBetween(0,100) <= 50 and ZombRandBetween(0,3) or 0);
                                        DAMN.Armor:setPartCondition(protection, cond);
                                    end
                                end
                        end
                    end

		--

			for partId, armorPartId in pairs({
				["WindowFrontLeft"] = "DAMNFrontLeftArmor",
				["WindowFrontRight"] = "DAMNFrontRightArmor",
                ["WindowRearLeft"] = "DAMNFrontLeftArmor",
				["WindowRearRight"] = "DAMNFrontRightArmor",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
                        local cond = protection:getCondition() - ZombRandBetween(0,2);
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

        --

			for partId, armorPartId in pairs({
				["SuspensionFrontLeft"] = "DAMNFenderFrontLeft",
				["SuspensionFrontRight"] = "DAMNFenderFrontRight",
                ["Muffler"] = "DAMNFenderRearLeft",
				["GasTank"] = "DAMNFenderRearRight",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
                        local cond = protection:getCondition() - ZombRandBetween(0,2);
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

		--

			for partId, armorPartId in pairs({
				["HeadlightLeft"] = "DAMNBumperFront",
				["HeadlightRight"] = "DAMNBumperFront",
				["HeadlightRearLeft"] = "DAMNBumperRear",
				["HeadlightRearRight"] = "DAMNBumperRear",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
					end
				end
			end

		--

		for i, freezeState in ipairs ({"DAMNSpareTire", "MST69Roofrack", "DAMNGasCanOne", "DAMNGasCanTwo", "MST69Spikes", "MST69Holster", "MST69InteriorCrates", "MST69RearStorage"})
				do
					if vehicle:getPartById(freezeState) then
						local part = vehicle:getPartById(freezeState)
						local freezeCond = tonumber(part:getModData().saveCond)
					    	if freezeCond and part:getCondition() < freezeCond then
					    		DAMN.Armor:setPartCondition(part, freezeCond);
							end
					end
			end

		--

        for partId, armorPartId in pairs({
				["TireFrontLeft"] = "DAMNHubcapFrontLeft",
				["TireFrontRight"] = "DAMNHubcapFrontRight",
				["TireRearLeft"] = "DAMNHubcapRearLeft",
				["TireRearRight"] = "DAMNHubcapRearRight",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
                        local cond = protection:getCondition() - ZombRandBetween(0,2);
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

		--
end

DAMN.Armor:add("Base.69fordMustangBoss302", MST69.activeArmor);
DAMN.Armor:add("Base.69fordMustangBoss429", MST69.activeArmor);
DAMN.Armor:add("Base.69fordMustangMach1", MST69.activeArmor);
DAMN.Armor:add("Base.69fordMustangEV6", MST69.activeArmor);
DAMN.Armor:add("Base.69fordMustangTBC", MST69.activeArmor);
DAMN.Armor:add("Base.69fordMustangUBC", MST69.activeArmor);