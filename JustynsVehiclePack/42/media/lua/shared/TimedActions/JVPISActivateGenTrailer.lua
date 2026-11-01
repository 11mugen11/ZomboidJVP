require "TimedActions/ISBaseTimedAction"

-- Start or stop the generator trailer's motor (ported from Autotsar Trailers'
-- ISActivateTrailerGenerator).

JVPISActivateGenTrailer = ISBaseTimedAction:derive("JVPISActivateGenTrailer")

function JVPISActivateGenTrailer:isValid()
    if self.activate == self.generator:isActivated() then return false end
    if self.activate and not self.generator:isConnected() then return false end
    return self.generator:getObjectIndex() ~= -1
end

function JVPISActivateGenTrailer:waitToStart()
    self.character:faceThisObject(self.generator)
    return self.character:shouldBeTurning()
end

function JVPISActivateGenTrailer:update()
    self.character:faceThisObject(self.generator)
end

function JVPISActivateGenTrailer:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
end

function JVPISActivateGenTrailer:stop()
    ISBaseTimedAction.stop(self)
end

function JVPISActivateGenTrailer:perform()
    ISBaseTimedAction.perform(self)
end

function JVPISActivateGenTrailer:complete()
    local gasTank = self.trailer:getPartById("GasTank")
    if gasTank and gasTank:getContainerCapacity() > 0 then
        self.generator:setFuel(gasTank:getContainerContentAmount() / gasTank:getContainerCapacity() * 100)
    end
    -- Only starting can fail; the original also "failed" when switching off
    -- an empty generator.
    if self.activate and (self.generator:getCondition() < 1 or self.generator:getFuel() <= 0
            or (self.generator:getCondition() <= 50 and ZombRand(3) == 0)) then
        self.generator:failToStart()
    else
        JVPGenTrailerCommands.setEngine(self.trailer, self.activate)
    end
    return true
end

function JVPISActivateGenTrailer:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 30
end

function JVPISActivateGenTrailer:new(character, trailer, generator, activate)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.trailer = trailer
    o.generator = generator
    o.activate = activate
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = false
    o.maxTime = o:getDuration()
    return o
end
