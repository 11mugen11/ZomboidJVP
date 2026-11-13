--[[



BZ_LCJ80F = BZ_LCJ80F or {}
BZ_LCJ80F.Armor = BZ_LCJ80F.Armor or {}
BZ_LCJ80F.Event = BZ_LCJ80F.Event or {}

-- Armor Processing Functions --

function BZ_LCJ80F.Armor.ProcessCell(player)
	if not player then return false end

	local result = false
	local vehicles = player:getCell():getVehicles()
	
	for v=0, vehicles:size()-1 do
		if BZ_LCJ80F.Armor.ProcessVehicle(player, vehicles:get(v)) then
			result = true
		end
	end

	return result
end

function BZ_LCJ80F.Armor.ProcessVehicle(player, vehicle)
	if not player or not vehicle then return false end

	local result = false

	for p=0, vehicle:getPartCount()-1 do
		if BZ_LCJ80F.Armor.ProcessPart(player, vehicle, vehicle:getPartByIndex(p)) then
			result = true
		end
	end

	return result
end

function BZ_LCJ80F.Armor.ProcessPart(player, vehicle, part)
	if not player or not vehicle or not part then return false end
	if vehicle ~= part:getVehicle() then return false end

	local armor = part:getTable("armor")
	if type(armor) ~= "table" then return false end

	-- Only process LCJ_80 armor
	if not armor.logic or armor.logic ~= "LCJ_80" then return false end

	local check = part:getInventoryItem()
	if not check then return false end

	-- Check if guard part is required and exists
	if armor.needs and type(armor.needs) == "table" then
		if armor.needs.part then
			local guard = vehicle:getPartById(armor.needs.part)

			if not guard or not guard:getInventoryItem() then
				return false
			end

			if armor.needs.condition then
				local condition = tonumber(armor.needs.condition)
				if not condition or guard:getCondition() < condition then
					return false
				end
			end
		end
	end

	local result = false

	-- Auto-repair if below condition threshold
	if armor.condition then
		local partCondition = tonumber(armor.condition)
		if not partCondition then
			return false
		elseif part:getCondition() < partCondition then
			print("[BZ_LCJ80F] Auto-repair " .. vehicle:getId() .. ":" .. part:getId() .. " : " .. part:getCondition() .. " -> " .. partCondition)
			
			sendClientCommand(player, "vehicle", "setPartCondition", { 
				vehicle = vehicle:getId(), 
				part = part:getId(), 
				condition = partCondition 
			})

			-- Damage guard part after repair
			BZ_LCJ80F.Event.PostAutoRepair(player, vehicle, part, armor)
			
			result = true
		end
	end

	return result
end

-- Event Callback --

function BZ_LCJ80F.Event.PostAutoRepair(player, vehicle, part, armor)
	if not player or not vehicle or not part or not armor then return true end

	print("[BZ_LCJ80F] PostAutoRepair : " .. vehicle:getScript():getFullName() .. " : " .. part:getId())

	if type(armor.needs) == "table" and armor.needs.part then
		local repairAmount = armor.condition - part:getCondition()
		local damageChance = math.min(repairAmount * 2, 80) -- 2% chance per point repaired, max 80%
		
		if ZombRand(100) < damageChance then
			local guard = vehicle:getPartById(armor.needs.part)
			if guard then
				local guardCondition = guard:getCondition() - ZombRand(8)

				print("[BZ_LCJ80F] Guard condition: " .. guard:getId() .. " => " .. guardCondition .. " (chance: " .. damageChance .. ")")
				sendClientCommand(player, "vehicle", "setPartCondition", { 
					vehicle = vehicle:getId(), 
					part = guard:getId(), 
					condition = guardCondition 
				})
			end
		end
	end

	return true
end

-- Update Loop --

local tick = 0

function BZ_LCJ80F.Armor.OnPlayerUpdate(player)
	if tick < 250 then
		tick = tick + 1
	else
		tick = 0
	end

	local vehicle = player:getVehicle() or player:getNearVehicle()
	if (vehicle and BZ_LCJ80F.Armor.ProcessVehicle(player, vehicle)) or (tick == 0) then
		BZ_LCJ80F.Armor.ProcessCell(player)
	end
end

Events.OnPlayerUpdate.Add(BZ_LCJ80F.Armor.OnPlayerUpdate)

--]]