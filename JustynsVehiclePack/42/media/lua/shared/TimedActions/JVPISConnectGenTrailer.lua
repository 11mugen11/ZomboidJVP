require "TimedActions/ISBaseTimedAction"

-- Connect the generator trailer to the local power grid (ported from
-- Autotsar Trailers' ISPlugTrailerGenerator).

JVPISConnectGenTrailer = ISBaseTimedAction:derive("JVPISConnectGenTrailer")

function JVPISConnectGenTrailer:isValid()
    -- Connecting anchors a generator to this square; a hitched trailer would be
    -- towed away from it. Re-checked for the whole action, so hitching mid-way
    -- aborts it. Self-contained because server Lua isn't loaded on MP clients.
    local trailer = self.trailer
    if not trailer then return false end
    return trailer:getVehicleTowedBy() == nil and trailer:getVehicleTowing() == nil
end

function JVPISConnectGenTrailer:waitToStart()
    self.character:faceThisObject(self.trailer)
    return self.character:shouldBeTurning()
end

function JVPISConnectGenTrailer:update()
    self.character:faceThisObject(self.trailer)
end

function JVPISConnectGenTrailer:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
end

-- Heavy while staking down so it can't be shoved off its square mid-action.
function JVPISConnectGenTrailer:serverStart()
    self.trailer:setMass(10000)
end

function JVPISConnectGenTrailer:serverStop()
    self.trailer:setMass(1000)
end

function JVPISConnectGenTrailer:stop()
    ISBaseTimedAction.stop(self)
end

function JVPISConnectGenTrailer:perform()
    ISBaseTimedAction.perform(self)
end

function JVPISConnectGenTrailer:complete()
    self.trailer:setMass(1000)
    JVPGenTrailerCommands.connect(self.trailer)
    return true
end

function JVPISConnectGenTrailer:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 300
end

function JVPISConnectGenTrailer:new(character, trailer)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.trailer = trailer
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = false
    o.maxTime = o:getDuration()
    return o
end
