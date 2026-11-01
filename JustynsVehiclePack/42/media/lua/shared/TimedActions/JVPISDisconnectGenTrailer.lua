require "TimedActions/ISBaseTimedAction"

-- Disconnect the generator trailer and remove its world generator (ported
-- from Autotsar Trailers' ISUnplugTrailerGenerator).

JVPISDisconnectGenTrailer = ISBaseTimedAction:derive("JVPISDisconnectGenTrailer")

function JVPISDisconnectGenTrailer:isValid()
    return self.trailer ~= nil
end

function JVPISDisconnectGenTrailer:waitToStart()
    self.character:faceThisObject(self.trailer)
    return self.character:shouldBeTurning()
end

function JVPISDisconnectGenTrailer:update()
    self.character:faceThisObject(self.trailer)
end

function JVPISDisconnectGenTrailer:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
end

function JVPISDisconnectGenTrailer:stop()
    ISBaseTimedAction.stop(self)
end

function JVPISDisconnectGenTrailer:perform()
    ISBaseTimedAction.perform(self)
end

function JVPISDisconnectGenTrailer:complete()
    JVPGenTrailerCommands.disconnect(self.trailer)
    return true
end

function JVPISDisconnectGenTrailer:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 300
end

function JVPISDisconnectGenTrailer:new(character, trailer)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.trailer = trailer
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = false
    o.maxTime = o:getDuration()
    return o
end
