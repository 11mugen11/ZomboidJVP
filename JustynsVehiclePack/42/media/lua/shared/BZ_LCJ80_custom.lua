BOLT = BOLT or {};
BZ_LCJ80 = BZ_LCJ80 or {};

function BOLT:savePartCondByValue(part, value)
    if part then
        local vehicle = part:getVehicle()
        if vehicle then
            BOLT:sendArmorCommandWrapper(getPlayer(), part, "setPartModData", {
                data = {
                    saveCond = value
                }
            })
        end
    end
end

function BOLT:savePartCond(part)
    if part then
        local vehicle = part:getVehicle()
        if vehicle then
            BOLT:sendArmorCommandWrapper(getPlayer(), part, "setPartModData", {
                data = {
                    saveCond = tonumber(part:getCondition())
                }
            })
        end
    end
end

function BOLT:savePartCondByID(vehicle, partID)
    if vehicle and partID then
        BOLT:savePartCond(vehicle:getPartById(partID))
    end
end

function BOLT:sendVehicleCommandWrapper(player, part, methodName, args)

    local args = args or {}
    args.part = part:getId()
    args.vehicle = part:getVehicle():getId()
    sendClientCommand(player, "vehicle", methodName, args)
end

function BOLT:sendArmorCommandWrapper(player, part, methodName, args)
    local args = args or {}
    args.part = part:getId()
    args.vehicle = part:getVehicle():getId()

    sendClientCommand(player, "BOLT_custom", methodName, args)
end

--- compares the condition of a part and its protection, transferring damage first to protection
function BOLT:checkDelta(player, part, protection, args)
    local partCond = tonumber(part:getCondition())
    local protectionCond = tonumber(protection:getCondition())
    local modData = part:getModData()
    local recordedPartCond = tonumber(modData.saveCond)

    if not recordedPartCond then
        BOLT:savePartCondByID(player:getVehicle(), part:getId())
    elseif partCond < recordedPartCond then
        if protectionCond > 65 then
            local condDelta = recordedPartCond - partCond
            BOLT:sendVehicleCommandWrapper(player, part, "setPartCondition", {
                condition = recordedPartCond
            })
            BOLT:sendVehicleCommandWrapper(player, protection, "setPartCondition", {
                condition = protectionCond - (condDelta * args.factor)
            })
        elseif protectionCond > 0 then
            local condDelta = recordedPartCond - partCond
            if protectionCond >= condDelta then
                BOLT:sendVehicleCommandWrapper(player, part, "setPartCondition", {
                    condition = recordedPartCond - (condDelta* (1 - args.absorption))
                })
                BOLT:sendVehicleCommandWrapper(player, protection, "setPartCondition", {
                    condition = protectionCond - (condDelta * args.factor)
                })
            elseif protectionCond < condDelta then
                BOLT:sendVehicleCommandWrapper(player, part, "setPartCondition", {
                    condition = partCond
                })
                BOLT:sendVehicleCommandWrapper(player, protection, "setPartCondition", {
                    condition = 0
                })
            end
            BOLT:savePartCondByID(player:getVehicle(), part:getId())
        end
    end
end

function BOLT:checkFrontProtection(player, vehicle)
    local bumper = vehicle:getPartById("BZ_LCJ80FrontBumper")
    local bumperInventoryItem = bumper:getInventoryItem()
    local hood = vehicle:getPartById("EngineDoor")
    local windshield = vehicle:getPartById("Windshield")
--- need variable impact absorption
    if bumper and hood and bumperInventoryItem and hood:getInventoryItem() and hood:getModData() then
        if bumperInventoryItem:getFullType() == "Base.BZ_LCJ80FrontBumper0" then
            local hoodArgs = {factor = 0.85,
                              absorption = 0.2}
            BOLT:checkDelta(player, hood, bumper, hoodArgs)
        elseif bumperInventoryItem:getFullType() == "Base.BZ_LCJ80FrontBumper1" then
            local hoodArgs = {factor = 0.5,
                            absorption = 0.8}
            BOLT:checkDelta(player, hood, bumper, hoodArgs)
        end
        if windshield then
            if windshield:getModData() then
                if bumperInventoryItem:getFullType() == "Base.BZ_LCJ80FrontBumper0" then
                    local windshieldArgs = {factor = 0.5,
                                            absorption = 0.5}
                    BOLT:checkDelta(player, windshield, bumper, windshieldArgs)
                elseif bumperInventoryItem:getFullType() == "Base.BZ_LCJ80FrontBumper1" then
                    local windshieldArgs = {factor = 0.5,
                                            absorption = 0.5}
                    BOLT:checkDelta(player, windshield, bumper, windshieldArgs)
                end
            end
        end
    end

    for partID, protectionID in pairs({
        ["HeadlightLeft"] = "BZ_LCJ80FrontBumper",
        ["HeadlightRight"] = "BZ_LCJ80FrontBumper",
    }) do
        local headlight = vehicle:getPartById(partID)
        local protection = vehicle:getPartById(protectionID)
        if protection and headlight and protection:getInventoryItem() then
            local headlightArgs = {factor = 0.5,
                                    absorption = 0.5}
            BOLT:checkDelta(player, headlight, protection, headlightArgs)
        end
    end
end

function BOLT:checkRearProtection(player, vehicle)
    local bumper = vehicle:getPartById("BZ_LCJ80RearBumper")
    local bumperInventoryItem = bumper:getInventoryItem()
    local trunkDoor = vehicle:getPartById("TrunkDoor")
    local truckBed = vehicle:getPartById("TruckBed")

    if bumper and bumperInventoryItem and trunkDoor and trunkDoor:getInventoryItem() and truckBed then
        if bumperInventoryItem:getFullType() == "Base.BZ_LCJ80RearBumper2" then
            local doorArgs = {factor = 1.0,
                                absorption = 0.5}
            BOLT:checkDelta(player, trunkDoor, bumper, doorArgs)
            local bumperCond = tonumber(bumper:getCondition())
            local trunkCond = tonumber(truckBed:getCondition())
            local partCond = tonumber(trunkDoor:getCondition())
            if partCond > 0 and trunkCond < 100 and bumperCond > 0 and truckBed then
                local trunkArgs = {factor = 1.0,
                                   absorption = 0.5}
                BOLT:checkDelta(player, truckBed, trunkDoor, trunkArgs)

            end
        end
    end
end

function BZ_LCJ80.checkCond(player)
    local vehicle = player:getVehicle()
    if (vehicle and string.find(vehicle:getScriptName(), "BZ_LCJ80")) then
        for i, partID in ipairs({
            "Engine", "EngineDoor", "TrunkDoor", "TruckBed", "HeadlightLeft", "HeadlightRight", "Windshield",
        }) do
            BOLT:savePartCondByID(vehicle, partID)
        end
    end
end

function BZ_LCJ80.checkMiscParts(player)
    local vanillaExit = ISExitVehicle["perform"];
        ISExitVehicle["perform"] = function(self)
            local vehicle = self.vehicle
                if (vehicle and string.find( vehicle:getScriptName(), "BZ_LCJ80" )) then
                    for i, partID in ipairs ({
                        "BZ_LCJ80SpareTireMounted", "BZ_LCJ80Roofrack", "BZ_LCJ80Sidesteps",
                    }) do
                        local part = vehicle:getPartById(partID)
                        BOLT:savePartCondByValue(part, false)
                end
            end
        vanillaExit(self);
        end
end

function BZ_LCJ80.activeArmor(player)
    local vehicle = player:getVehicle()
    if (vehicle and string.find(vehicle:getScriptName(), "BZ_LCJ80")) then
        BOLT:checkFrontProtection(player, vehicle)
        BOLT:checkRearProtection(player, vehicle)
    end
end

Events.OnEnterVehicle.Add(BZ_LCJ80.checkCond);
Events.OnPlayerUpdate.Add(BZ_LCJ80.activeArmor);
Events.OnGameStart.Add(BZ_LCJ80.checkMiscParts);

