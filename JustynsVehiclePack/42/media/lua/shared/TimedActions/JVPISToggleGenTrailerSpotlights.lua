require "TimedActions/ISBaseTimedAction"

-- Toggle the generator trailer's work lights (ported from Autotsar Trailers'
-- ISToggleSpotlights).

JVPISToggleGenTrailerSpotlights = ISBaseTimedAction:derive("JVPISToggleGenTrailerSpotlights")

function JVPISToggleGenTrailerSpotlights:isValid()
    return self.trailer ~= nil
end

function JVPISToggleGenTrailerSpotlights:start()
end

function JVPISToggleGenTrailerSpotlights:stop()
    ISBaseTimedAction.stop(self)
end

function JVPISToggleGenTrailerSpotlights:perform()
    self.trailer:getSquare():playSound("LightSwitch")
    ISBaseTimedAction.perform(self)
end

function JVPISToggleGenTrailerSpotlights:complete()
    JVPGenTrailerCommands.setSpotlights(self.trailer, not self.trailer:getHeadlightsOn())
    return true
end

function JVPISToggleGenTrailerSpotlights:getDuration()
    return 1
end

function JVPISToggleGenTrailerSpotlights:new(character, trailer)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.trailer = trailer
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = false
    o.maxTime = o:getDuration()
    return o
end
