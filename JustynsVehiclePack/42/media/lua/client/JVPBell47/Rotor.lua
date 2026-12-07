-- Spinning rotors without Java.
--
-- A part model is drawn at the `offset` and `rotate` written in its script block, and Lua can
-- write to those. Writing to the shared script would spin every aircraft of this type at once,
-- so each aircraft gets a private copy of the rotor part (the turret trick from the M1 Abrams
-- mod) and only its own copy is turned.
--
-- The blade and tail meshes are centred on their own axis (tools/convert_model.py), so the
-- offset never changes - it is the pivot - and turning is one angle per rotor.
-- The engine uses rotate = (x, -y, -z) in degrees; both rotors are symmetric, so the sign of
-- the spin only decides which way they go round.
-- The main rotor turns about the mesh's up axis, as the Nightfang's does. The JVPBell47's tail rotor
-- axis leans CFG.TAIL_CANT (7 deg) up from straight across, so its angle is turned into the three
-- rotate angles that spin it about that leaning axis (Quat.cantedSpin) - spun about plain x, the
-- disc would wobble.

require "JVPBell47/Config"
require "JVPBell47/Quat"
require "JVPBell47/Runtime"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime

local Rotor = { lastMs = nil }
JVPBell47.Rotor = Rotor

local PART = "JVPBell47_Rotor"

local function definition()
    local m, t = C.MAIN_PIVOT, C.TAIL_PIVOT
    local main = string.format("%.4f %.4f %.4f", m[1], m[2], m[3])
    local tail = string.format("%.4f %.4f %.4f", t[1], t[2], t[3])
    return "vehicle JVPBell47_RotorRender {\n"
        .. " part " .. PART .. " {\n"
        .. "  category = nodisplay,\n"
        .. "  lua { init = JVPBell47Parts.Init.Show, }\n"
        .. "  model blades { file = JVPBell47_Blades, offset = " .. main .. ", rotate = 0.0 0.0 0.0, }\n"
        .. "  model hub { file = JVPBell47_Hub, offset = " .. main .. ", rotate = 0.0 0.0 0.0, }\n"
        .. "  model swashring { file = JVPBell47_SwashRing, offset = 0.0 0.0 0.0, rotate = 0.0 0.0 0.0, }\n"
        .. "  model tail { file = JVPBell47_Tail, offset = " .. tail .. ", rotate = 0.0 0.0 0.0, }\n"
        .. " }\n"
        .. "}"
end

-- 2026-10-06 (Jay: "all helis now have a stationary rotor with a spinning one after I came back to
-- the area from a short drive"). When an aircraft comes back into range the game shows the still, shared
-- rotor on a fresh rotor part and then swaps that part out for the one it kept while the aircraft was
-- away (see JVPBell47Parts.ShownRotors in shared/JVPBell47/Parts.lua) - leaving the still rotor in the draw list with
-- no part behind it. Before the spinning copy goes on, any rotor part the init hook showed that is NOT
-- the aircraft's part now is taken out of the draw list (BaseVehicle.setModelVisible matches the part
-- and the script model by identity), so there is always exactly one rotor.
local MODEL_IDS = { "blades", "hub", "swashring", "tail" }
local function dropOrphans(v, part)
    local shown = JVPBell47Parts.ShownRotors
    local rec = shown and shown[v:getId()]
    if not rec or rec.vehicle ~= v then return 0 end
    shown[v:getId()] = nil
    local dropped = 0
    for _, old in ipairs(rec.parts) do
        local sp = old ~= part and old:getScriptPart() or nil
        if sp then
            for _, id in ipairs(MODEL_IDS) do
                local m = sp:getModelById(id)
                if m then v:setModelVisible(old, m, false) end
            end
            dropped = dropped + 1
        end
    end
    if dropped > 0 then JVPBell47.log("left-over still rotor removed (the aircraft came back into range)") end
    return dropped
end
Rotor._dropOrphans = dropOrphans

-- Give this aircraft its own rotor part. Returns false if this build cannot do it, in which
-- case the rotors simply stay still - nothing else depends on them.
local function install(s)
    local v = s.vehicle
    local part = v:getPartById(PART)
    if not part then return false end
    dropOrphans(v, part)
    local owned = VehicleScript.new()
    owned:setModule(v:getScript():getModule())
    owned:InitLoadPP("JVPBell47_RotorRender")
    owned:Load("JVPBell47_RotorRender", definition())
    local scriptPart = owned:getPartById(PART)
    if not scriptPart then return false end
    part:setAllModelsVisible(false)
    part:setScriptPart(scriptPart)
    local blades, hub, tail = scriptPart:getModelById("blades"), scriptPart:getModelById("hub"),
        scriptPart:getModelById("tail")
    if not (blades and hub and tail) then return false end
    part:setAllModelsVisible(true)
    s.rotor = { owned = owned, part = part, blades = blades, hub = hub, tail = tail, main = 0, rear = 0 }
    return true
end

local function turn(angle, hz, rpm, dt)
    angle = angle + 360 * hz * rpm * dt
    return angle - math.floor(angle / 360) * 360
end

local function spin(s, dt)
    if s.rotorFailed then return end
    local r = s.rotor
    -- a parked, silent aircraft is left exactly as the game loaded it
    if not r and s.model.rpm <= 0 then return end
    if not r then
        local ok, done = pcall(install, s)
        if not (ok and done) then
            s.rotorFailed = true
            JVPBell47.log("rotor spin unavailable: " .. tostring(done))
            return
        end
        r = s.rotor
    end
    local rpm = s.model.rpm
    if rpm <= 0 then return end
    r.main = turn(r.main, C.ROTOR_HZ, rpm, dt)
    r.rear = turn(r.rear, C.TAIL_HZ, rpm, dt)
    r.blades:getRotate():set(0, r.main, 0)
    r.hub:getRotate():set(0, r.main, 0)
    local tx, ty, tz = JVPBell47.Quat.cantedSpin(r.rear, C.TAIL_CANT)
    r.tail:getRotate():set(tx, ty, tz)
end

local function frame()
    local now = getTimestampMs()
    local dt = Rotor.lastMs and (now - Rotor.lastMs) / 1000 or 0
    Rotor.lastMs = now
    if dt <= 0 or isGamePaused() then return end
    if dt > 0.1 then dt = 0.1 end
    for _, s in pairs(R.states) do
        if not s.vehicle:isRemovedFromWorld() then spin(s, dt) end
    end
end

-- Called once per DRAWN frame (the game ticks its logic less often than it draws, and a rotor
-- stepped on the logic tick stutters). Real elapsed time, so the speed is the same at any fps.
-- An error here switches the spin off for the session; nothing else depends on it.
function Rotor.frame()
    if Rotor.disabled then return end
    local ok, err = pcall(frame)
    if not ok then
        Rotor.disabled = true
        JVPBell47.log("ROTOR ERROR, spin switched off: " .. tostring(err))
    end
end

Events.OnPostRender.Add(Rotor.frame)
Events.OnMainMenuEnter.Add(function() Rotor.lastMs, Rotor.disabled = nil, false end)

return Rotor
