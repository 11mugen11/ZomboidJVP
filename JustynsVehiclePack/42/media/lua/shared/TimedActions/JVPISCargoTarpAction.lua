require "TimedActions/ISBaseTimedAction"
require "JVPMilitaryTrailers"

-- Rolls the olive cargo trailer's tarp up (rollUp = true) or down. Networked: the server rebuilds
-- this action from new()'s parameter names and sets the tarp part's modData, which reaches the
-- clients with the part.
JVPISCargoTarpAction = ISBaseTimedAction:derive("JVPISCargoTarpAction")

local T = JVPMilitaryTrailers

function JVPISCargoTarpAction:isValid()
    if not self.vehicle or not T.tarpPart(self.vehicle) then
        return false
    end
    return T.isTarpRolled(self.vehicle) ~= self.rollUp
end

function JVPISCargoTarpAction:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function JVPISCargoTarpAction:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.LightWork)
end

function JVPISCargoTarpAction:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Mid")
    self.sound = self.character:playSound("PutItemInBag")
end

function JVPISCargoTarpAction:stop()
    if self.sound then
        self.character:stopOrTriggerSound(self.sound)
    end
    ISBaseTimedAction.stop(self)
end

function JVPISCargoTarpAction:perform()
    if self.sound then
        self.character:stopOrTriggerSound(self.sound)
    end
    ISBaseTimedAction.perform(self)
end

function JVPISCargoTarpAction:complete()
    local part = self.vehicle and T.tarpPart(self.vehicle)
    if not part then
        return false
    end
    part:getModData().rolled = self.rollUp and true or false
    self.vehicle:transmitPartModData(part)
    return true
end

function JVPISCargoTarpAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 300
end

function JVPISCargoTarpAction:new(character, vehicle, rollUp)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.rollUp = rollUp and true or false
    o.maxTime = o:getDuration()
    return o
end
