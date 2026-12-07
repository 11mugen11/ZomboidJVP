-- What the aircraft sounds like to the world.
--
-- THE ROTOR IS HEARD. Zombies hear through the game's own world sounds, so a running VX-9 puts
-- out one pulse a second at its position - quiet while it spools, loud on the ground, louder
-- hovering and loudest moving in flight, scaled by rotor speed - and zombies come to it through
-- their normal hearing. No zombie scanning, no pathing, nothing per frame. (Java VX-9's numbers.)
--
-- WHAT YOU HEAR is the vehicle's own sound slots (scripts/vehicles/jvpbell47_vehicle.txt:
-- engine = the rotor loop, engineStart / engineTurnOff = rotor start and wind-down), so no car
-- engine ever plays. The car-crash, scrape and thump sounds the old build made in flight came
-- from ground contacts the engine kept testing under the aircraft; those are switched off at
-- the source while it is clear of the ground (see Collision.lua), not muted. One that had
-- already started - a bush brushed on the way up - is stopped once it is clear (hush), instead
-- of playing on in the air. Crashes into walls and buildings are real and are left alone.
--
-- THE ROTOR YOU HEAR, AND HOW FAR (0.21.1). Jay: "i can still hear the heli even tho i walked far
-- away from it", "I or anyone in MP shouldn't have to deal with that". Read out of 42.21:
--   * a vehicle's engine loop is NOT on the vehicle's emitter: VehicleSounds plays it on an emitter
--     of its own (getVehicleSoundEmitter), keeps it going while ANY listener is within 200 tiles
--     (BaseVehicle.isEngineSounding -> isListenerInRange(200)), and sets its volume to the global
--     VehicleSounds.SOUND_VOLUME every frame - nothing from Lua can fade it;
--   * a sound FILE plays with FMOD's default inverse rolloff, which never reaches silence and stops
--     fading at all past distanceMax (4 / 150 tiles held the rotor at ~3 % out to 200).
-- 0.2.4 faded the vehicle's own emitter (setVolumeAll) - the wrong emitter: no effect.
-- So the script's engine slot is a silent loop (JVPBell47_EngineSlot - an empty slot would fall back to
-- a car engine) and THIS file plays the rotor loop itself, on the vehicle's emitter, on every
-- machine that has a player near it: while the engine runs, at the volume the nearest local player's
-- distance gives (full to SOUND_FADE_START tiles, silent from SOUND_FADE_END, a level counting 3),
-- set every tick with setVolume on its own handle. Everything here is LOCAL: playSoundLoopedImpl
-- and stopSoundLocal (stopSound would tell every other player to stop it too). Its own OnTick loop
-- (the flight loop runs in single player only); a dedicated server plays no sound and does nothing.
--
-- HOW LOUD (10-17). Jay: "cant seem to lower volume of heli through vanilla settings need a way for all 5 new helis in
-- game options", and "it takes a while before i stop hearing the heli when i walk away". Read out of 42.21: the game's
-- Sound and Vehicle engine sliders are FMOD Studio VCAs (SoundManager.setSoundVolume: vca:/Settings_Sfx) over the
-- game's own sound banks; a mod's sound FILE plays on a channel group of its own (FMODManager.
-- channelGroupInGameNonBankSounds, made outside them), so neither slider ever reached the rotor. Every rotor sound
-- here is now set to both by hand, times this aircraft's own slider (Options > Mods > JVPBell47), and it fades out
-- over a shorter way (SOUND_FADE_START / _END: 10 / 40 tiles, was 30 / 90). The start-up and wind-down go through here
-- too (A.level, update).

require "JVPBell47/Config"
require "JVPBell47/Options"

local C = JVPBell47.CFG
local num = JVPBell47.num

local A = {}
JVPBell47.Audio = A

function A.radius(s)
    local m = s.model
    local r
    if m.armed then
        local o = s.obs
        local moving = o.vx * o.vx + o.vz * o.vz > 9      -- over 3 m/s
        r = (m.phase == "AIRBORNE" and moving) and C.NOISE_RADIUS_FLIGHT or C.NOISE_RADIUS_HOVER
    elseif m.rpm > 0.5 then
        r = C.NOISE_RADIUS_GROUND
    else
        r = C.NOISE_RADIUS_START
    end
    return math.floor(r * math.max(0.35, m.rpm))
end

-- What BaseVehicle plays on the vehicle's own emitter when it touches things on the ground
-- (42.21: playScrapePastPlantSound, checkCollisionWithPlant, the fence / sign hit).
local GROUND_SOUNDS = { "VehicleScrapePastPlant", "VehicleHitHedge", "VehicleHitObject" }
A.GROUND_SOUNDS = GROUND_SOUNDS

local function hush(s, dt)
    if not s.model.clear then
        s.hushClock = nil
        return
    end
    s.hushClock = (s.hushClock or 0.25) + dt
    if s.hushClock < 0.25 then return end
    s.hushClock = 0
    local emitter = s.vehicle:getEmitter()
    if not emitter then return end
    for i = 1, #GROUND_SOUNDS do
        local name = GROUND_SOUNDS[i]
        if emitter:isPlaying(name) then
            emitter:stopOrTriggerSoundByName(name)
            s.hushed = (s.hushed or 0) + 1
            JVPBell47.log("stopped a ground-contact sound in the air: " .. name)
        end
    end
end

function A.update(s, dt)
    if not A.hushOff then
        local ok, err = pcall(hush, s, dt)
        if not ok then
            A.hushOff = true
            JVPBell47.log("HUSH ERROR, switched off: " .. tostring(err))
        end
    end
    if A.off then return end
    if not s.obs.engine then
        s.noiseClock = nil
        return
    end
    s.noiseClock = (s.noiseClock or C.NOISE_INTERVAL) + dt
    if s.noiseClock < C.NOISE_INTERVAL then return end
    s.noiseClock = 0
    local v = s.vehicle
    local ok, err = pcall(function()
        getWorldSoundManager():addSound(v, math.floor(v:getX()), math.floor(v:getY()),
            math.floor(v:getZ()), A.radius(s), C.NOISE_VOLUME)
    end)
    if not ok then
        A.off = true
        JVPBell47.log("NOISE ERROR, zombie noise switched off: " .. tostring(err))
    end
end

-- ---- the rotor loop, and how far you hear it ----
local ROTOR = "JVPBell47_RotorLoop"
A.ROTOR = ROTOR
local loops = {}        -- vehicle id -> { v = the vehicle, handle = the loop playing, vol = volume set }
A.loops = loops

-- 1 near, 0 far, smooth in between.
function A.fadeFor(dist)
    local a, b = C.SOUND_FADE_START, C.SOUND_FADE_END
    if dist <= a then return 1 end
    if dist >= b then return 0 end
    local t = (dist - a) / (b - a)
    return 1 - t * t * (3 - 2 * t)
end

-- Tiles to the nearest player on this machine (split screen: any of them); a level counts 3,
-- as the game counts it for sound.
-- 2026-10-05 (Jay: "heli sounds static going over stuff"): the aircraft is now DRAWN on level 0
-- over a building while its pilot stays on the roof's level (Presentation), so comparing logical
-- levels put the pilot "a storey per level" away from his own aircraft - the volume jumped every
-- time it crossed a building edge. Whoever sits in it hears it in full; everyone else is measured
-- to its TRUE height (getWorldPos z, in levels), not to a logical level.
local HERE
local function nearest(v)
    HERE = HERE or Vector3f.new()
    v:getWorldPos(0, 0, 0, HERE)
    local x, y, z = num(v:getX()), num(v:getY()), num(HERE:z())
    local best = nil
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then
            local d = 0
            if p:getVehicle() ~= v then
                local dx, dy, dz = num(p:getX()) - x, num(p:getY()) - y, (num(p:getZ()) - z) * 3
                d = math.sqrt(dx * dx + dy * dy + dz * dz)
            end
            if not best or d < best then best = d end
        end
    end
    return best
end

local function track(v)
    local e = loops[v:getId()]
    if e and e.v == v then return end       -- ids are reused when chunks reload
    if e then A.forget(e) end
    loops[v:getId()] = { v = v }
end

-- Stop this machine's copy of the loop (never anyone else's).
function A.silence(e)
    if e.handle then
        local h = e.handle
        e.handle, e.vol = nil, nil
        local v = e.v
        pcall(function()
            local emitter = v:getEmitter()
            if emitter then emitter:stopSoundLocal(h) end
        end)
    end
end

-- 0..1: how loud the player on this machine wants the aircraft (10-17): its own slider and the game's Sound and
-- Vehicle engine sliders, which never reach a mod's sound file on their own (top of the file).
local function unit(x, scale)
    x = tonumber(x)
    if not x then return 1 end
    x = x / scale
    if x < 0 then return 0 elseif x > 1 then return 1 end
    return x
end
function A.level()
    local O = JVPBell47.Options
    local v = (O and O.volume) and O.volume() or 1
    local core = getCore()
    return v * unit(core:getOptionSoundVolume(), 10) * unit(core:getOptionVehicleEngineVolume(), 10)
end

-- The rotor's start-up and wind-down (10-17): the script's engineStart / engineTurnOff slots are silent and these are
-- played here when the engine starts or stops, so they have a handle to be set by too (the game plays a slot's
-- sound with none given back). An aircraft first met already running plays neither.
local SPOOL_UP, SPOOL_DOWN = "JVPBell47_Startup", "JVPBell47_Shutdown"
A.SPOOL_UP, A.SPOOL_DOWN = SPOOL_UP, SPOOL_DOWN

local function stopSpool(e)
    if e.spool then
        local h = e.spool
        e.spool, e.spoolVol = nil, nil
        local v = e.v
        pcall(function()
            local emitter = v:getEmitter()
            if emitter then emitter:stopSoundLocal(h) end
        end)
    end
end

local function update(e)
    local v = e.v
    local running = v:isEngineRunning()
    local emitter = v:getEmitter()
    local d, level = nil, nil
    local function loudness()
        if not level then
            d = nearest(v)
            level = d and A.fadeFor(d) * A.level() or 0
        end
        return level
    end
    if e.running ~= nil and running ~= e.running then
        stopSpool(e)
        if emitter and loudness() > 0 then
            e.spool = emitter:playSoundImpl(running and SPOOL_UP or SPOOL_DOWN, v)
        end
    end
    e.running = running
    if e.spool then
        if not (emitter and emitter:isPlaying(e.spool)) then
            e.spool, e.spoolVol = nil, nil
        elseif loudness() <= 0 then
            stopSpool(e)
        elseif e.spoolVol ~= level then
            emitter:setVolume(e.spool, level)
            e.spoolVol = level
        end
    end
    local vol = running and loudness() or 0
    if vol <= 0 then
        A.silence(e)
        return
    end
    if not emitter then return end
    if not (e.handle and emitter:isPlaying(e.handle)) then
        e.handle = emitter:playSoundLoopedImpl(ROTOR)
        e.vol = nil
    end
    if e.vol ~= vol then
        emitter:setVolume(e.handle, vol)
        e.vol = vol
    end
end

-- The loop and the start-up / wind-down: the aircraft is gone or the game is leaving.
function A.forget(e)
    A.silence(e)
    stopSpool(e)
end

local function rotorTick()
    if isServer() then return end
    local cell = getCell()
    local p = getSpecificPlayer(0)
    if not (cell and p) then return end
    -- the one you are in at once, every other one within a second
    local mine = p:getVehicle()
    if mine and JVPBell47.isAircraft(mine) then track(mine) end
    local now = getTimestampMs()
    if not A.scanAt or now - A.scanAt >= 1000 or now < A.scanAt then
        A.scanAt = now
        local it = cell:getVehicles():iterator()
        while it:hasNext() do
            local v = it:next()
            if JVPBell47.isAircraft(v) and not v:isRemovedFromWorld() then track(v) end
        end
    end
    local gone = nil
    for id, e in pairs(loops) do
        local v = e.v
        if v:isRemovedFromWorld() then
            A.forget(e)
            gone = gone or {}
            gone[#gone + 1] = id
        else
            update(e)
        end
    end
    if gone then
        for _, id in ipairs(gone) do loops[id] = nil end
    end
end

function A.rotorTick()
    if A.rotorOff then return end
    local ok, err = pcall(rotorTick)
    if not ok then
        A.rotorOff = true
        JVPBell47.log("ROTOR SOUND ERROR, switched off: " .. tostring(err))
    end
end

Events.OnTick.Add(A.rotorTick)
Events.OnMainMenuEnter.Add(function()
    for id, e in pairs(loops) do
        A.forget(e)
        loops[id] = nil
    end
    A.off, A.hushOff, A.rotorOff = false, false, false
    A.scanAt = nil
end)

return A
