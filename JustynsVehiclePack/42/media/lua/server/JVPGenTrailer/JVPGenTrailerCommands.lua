require "JVPGenTrailer/JVPGenTrailer"

-- Server-authoritative generator trailer actions. Called from the shared
-- timed actions' complete(), which runs on the server in multiplayer and
-- locally in single player.

JVPGenTrailerCommands = JVPGenTrailerCommands or {}

local log = JVPGenTrailer.log

function JVPGenTrailerCommands.setSpotlights(trailer, isOn)
    if not trailer then return end
    trailer:setHeadlightsOn(isOn)
    local part = trailer:getPartById("HeadlightLeft")
    if part then part:setLightActive(isOn) end
end

function JVPGenTrailerCommands.setEngine(trailer, activate)
    if not trailer then
        log('trailer not found for setEngine')
        return
    end
    if not trailer:getPartById("JVPGenEngine") then
        log('generator engine missing')
        return
    end
    if activate then
        -- A running generator anchors an IsoGenerator to a world square, so it
        -- must not start while hitched.
        if JVPGenTrailer.isHitched(trailer) then
            log('refusing to start the generator while the trailer is hitched')
            return
        end
        local batteryPart = trailer:getPartById("Battery")
        local batteryItem = batteryPart and batteryPart:getInventoryItem()
        if not batteryItem then
            log('trailer battery is missing')
            return
        end
        if batteryItem:getCurrentUsesFloat() > 0.001 then
            batteryItem:setUsedDelta(math.max(0, batteryItem:getCurrentUsesFloat() - 0.02))
            trailer:transmitPartUsedDelta(batteryPart)
        end
        JVPGenTrailer.setEngineRunning(trailer, true)
        -- Keep the part scripts (fuel burn, generator sync) running from now on.
        trailer:setNeedPartsUpdate(true)
    else
        JVPGenTrailer.setEngineRunning(trailer, false)
        -- Cut the generator now rather than waiting for the next part update.
        local generator = JVPGenTrailer.getGenerator(trailer:getPartById("JVPGenEarthing"))
        if generator then
            generator:setActivated(false)
        end
    end
    trailer:updateParts()
end

function JVPGenTrailerCommands.connect(trailer)
    if not trailer then
        log('trailer not found for connect')
        return
    end
    if JVPGenTrailer.isHitched(trailer) then
        log('refusing to connect the generator while the trailer is hitched')
        return
    end
    local earthing = trailer:getPartById("JVPGenEarthing")
    local gasTank = trailer:getPartById("GasTank")
    local sqr = trailer:getSquare()
    if not earthing or not gasTank or not sqr then return end
    -- Already connected: never stack a second generator on the square.
    if JVPGenTrailer.getGenerator(earthing) then return end

    local generator = IsoGenerator.new(instanceItem(JVPGenTrailer.POWER_UNIT), sqr:getCell(), sqr)
    JVPGenTrailer.syncGeneratorFuel(generator, gasTank)
    local motor = trailer:getPartById("JVPGenEngine")
    generator:setCondition(motor and motor:getCondition() or 80)
    generator:setConnected(true)
    generator:getModData().jvpTrailerId = trailer:getId()

    earthing:getModData().generatorID = "#" .. sqr:getX() .. "-" .. sqr:getY() .. "-" .. sqr:getZ()
    earthing:setInventoryItem(instanceItem(JVPGenTrailer.EARTHING_ITEM))
    trailer:transmitPartModData(earthing)
    trailer:transmitPartItem(earthing)
    trailer:updateParts()
    if isServer() then
        generator:transmitCompleteItemToClients()
        generator:transmitModData()
        generator:transmitUpdatedSpriteToClients()
    end
end

function JVPGenTrailerCommands.disconnect(trailer)
    if not trailer then
        log('trailer not found for disconnect')
        return
    end
    -- Disconnecting also stops the motor so the running flag can't outlive it.
    JVPGenTrailer.setEngineRunning(trailer, false)
    local earthing = trailer:getPartById("JVPGenEarthing")
    if not earthing or not earthing:getModData().generatorID then
        log('earthing not connected for disconnect')
        return
    end
    local generator = JVPGenTrailer.SearchGenerator(earthing)
    if generator then
        local sqr = generator:getSquare()
        generator:setActivated(false)
        generator:setConnected(false)
        generator:remove()
        if sqr then
            sqr:transmitRemoveItemFromSquare(generator)
        end
    end
    JVPGenTrailer.Generators[earthing:getModData().generatorID] = nil
    earthing:getModData().generatorID = nil
    earthing:setInventoryItem(nil)
    trailer:transmitPartModData(earthing)
    trailer:transmitPartItem(earthing)
end
