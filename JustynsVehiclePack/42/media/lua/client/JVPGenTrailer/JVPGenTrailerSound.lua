-- Client-side sound for the generator trailer motor (ported from Autotsar
-- Trailers' TrailersEngineSound).
--
-- Vanilla engine audio is driven by the VehicleEngine, which this trailer
-- doesn't have (see JVPGenEngine), so the motor would run silently. The
-- running flag lives in JVPGenEngine's modData, which is transmitted to
-- clients; a throttled tick reconciles the loop so it also stops when the
-- motor stalls on its own (out of fuel, broken engine).

local loopPlaying = {}   -- vehicleId -> true while GeneratorLoop is playing
local soundTick = 0

local function isMotorRunning(vehicle)
    local motor = vehicle:getPartById("JVPGenEngine")
    return motor ~= nil and motor:getModData().jvpEngineRunning == true
end

local function syncLoop(vehicle, firstSeen)
    local id = vehicle:getId()
    local emitter = vehicle:getEmitter()
    if not emitter then return end
    if isMotorRunning(vehicle) then
        if not loopPlaying[id] then
            -- No start sound for a generator that was already running when it
            -- streamed in.
            if not firstSeen then emitter:playSound("GeneratorStarting") end
            emitter:playSoundLooped("GeneratorLoop")
            loopPlaying[id] = true
        end
    elseif loopPlaying[id] then
        emitter:stopSoundByName("GeneratorLoop")
        emitter:playSound("GeneratorStopping")
        loopPlaying[id] = false
    end
end

local function pollEngineSounds()
    soundTick = soundTick + 1
    if soundTick % 60 ~= 0 then return end
    local cell = getCell()
    local vehicles = cell and cell:getVehicles()
    if not vehicles then return end
    local seen = {}
    local iter = vehicles:iterator()
    while iter:hasNext() do
        local v = iter:next()
        if v and v:getPartById("JVPGenEngine") then
            local id = v:getId()
            seen[id] = true
            syncLoop(v, loopPlaying[id] == nil)
            if loopPlaying[id] == nil then loopPlaying[id] = false end
        end
    end
    -- Forget vehicles that are gone; their emitter went with them.
    for id in pairs(loopPlaying) do
        if not seen[id] then loopPlaying[id] = nil end
    end
end

Events.OnTick.Add(pollEngineSounds)
