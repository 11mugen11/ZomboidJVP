-- Flying OVER things without Java.
--
-- The body really is up in the air, so the physics library never touches a fence or a car
-- below it. But the game's Java side keeps testing the vehicle against the GROUND level under
-- it, ignoring height entirely - every one of these reads the vehicle script's `extents`:
--
--   BaseVehicle.breakingObjects()   every tick: grass and bushes ("VehicleScrapePastPlant",
--       "VehicleHitHedge" and a braking impulse), fences / signs / mailboxes broken
--       ("VehicleHitObject"), zombies marked to be run down ("VehicleHitCharacter"), corpses
--   BaseVehicle.damageObjects()     on a crash
--   BaseVehicle.isCharacterAdjacentTo()  a zombie may attack the vehicle - window and body
--       thumps ("ZombieThumpVehicle"), and through a broken window, the pilot
--   testCollisionWithCharacter / ProneCharacter / Corpse
--
-- That is the crunching heard while flying, and part of the speed lost over bushes.
--
-- THE FIX. While an aircraft is clear of the ground (FlightModel's `clear`), the footprint's
-- width and length are set NEGATIVE (CLEAR_EXTENTS). Read back from the jar, that makes:
--   breakingObjects / damageObjects  scan radius max(x, z)/2 + 1.3 < 0 -> zero squares scanned
--   isCharacterAdjacentTo            needs x >= +1 AND x < -1 -> never: no zombie attacks it
--   testCollisionWithCharacter / Prone / Object   early-out on that same negative radius
-- and leaves alone what must not change:
--   height (extents.y)        - spawn height and the draw test read it
--   VehiclePoly (pathfinding) - re-winds the corners, so zombies still path round a small box
-- It is put back the moment the aircraft is low again, so landing, taking off and skimming the
-- ground still hit things exactly as before.
--
-- Headlights are placed at offset x extents/2, so the search light is re-anchored whenever the
-- footprint changes (Lights.anchorAll) - otherwise it would jump behind the aircraft.
--
-- LIMIT: extents belong to the vehicle SCRIPT, so every Base.JVPBell47Helicopter shares them. While
-- one is clear, any other JVPBell47 nearby is contact-free too. It only affects this one
-- vehicle type, and a parked or grounded one with its engine off hits nothing anyway.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local C = JVPBell47.CFG
local R = JVPBell47.Runtime

local CLEAR_EXTENTS = -3.0     -- m; anything <= -2.6 zeroes the scan radius (see above)

local X = { small = false, extents = nil, full = nil }
JVPBell47.Collision = X
X.CLEAR_EXTENTS = CLEAR_EXTENTS

-- First sight of the script: its real footprint is the configured one (EXTENTS mirrors the
-- script, tools/tests/check_scripts.py). If the script is not showing it (a session that ended
-- mid-flight without the restore running, or with the 3D-camera length lent - View3D), put it back.
local function capture(v)
    X.extents = v:getScript():getExtents()
    local x, y, z = JVPBell47.num(X.extents:x()), JVPBell47.num(X.extents:y()), JVPBell47.num(X.extents:z())
    X.full = { C.EXTENTS[1], C.EXTENTS[2], C.EXTENTS[3] }
    if math.abs(x - X.full[1]) > 0.01 or math.abs(y - X.full[2]) > 0.01 or math.abs(z - X.full[3]) > 0.01 then
        JVPBell47.log(string.format("footprint was %.2f %.2f %.2f, put back to %.2f %.2f %.2f", x, y, z,
            X.full[1], X.full[2], X.full[3]))
        X.extents:set(X.full[1], X.full[2], X.full[3])
    end
end

local function setSmall(small)
    if small then
        X.extents:set(CLEAR_EXTENTS, X.full[2], CLEAR_EXTENTS)
    else
        X.extents:set(X.full[1], X.full[2], X.full[3])
    end
    X.small = small
    JVPBell47.log("ground contacts " .. (small and "OFF (flying clear)" or "ON"))
    if JVPBell47.Lights then JVPBell47.Lights.anchorAll() end
end

-- Half the footprint's length as the engine currently sees it (for the light anchor).
function X.halfLength()
    if X.extents then return JVPBell47.num(X.extents:z(), C.EXTENTS[3]) / 2 end
    return C.EXTENTS[3] / 2
end

function X.update()
    local want = false
    for _, s in pairs(R.states) do
        if not X.extents then capture(s.vehicle) end
        if s.model.clear then want = true end
    end
    if X.extents and want ~= X.small then setSmall(want) end
end

-- The footprint the flight needs right now (small while clear, else the full one), written back
-- without a word - View3D gives it back this way before every world update after lending it.
function X.reapply()
    if not X.extents then return end
    if X.small then
        X.extents:set(CLEAR_EXTENTS, X.full[2], CLEAR_EXTENTS)
    else
        X.extents:set(X.full[1], X.full[2], X.full[3])
    end
end

local function restore()
    if X.extents and X.small then setSmall(false) end
    -- whatever was lent or set, the script leaves with its real footprint
    if X.extents and X.full then X.extents:set(X.full[1], X.full[2], X.full[3]) end
end
X.restore = restore

-- Script data is never saved, so there is nothing to undo on a save. Leaving the world is
-- different: the script outlives it, so put the footprint back and forget the vector.
Events.OnMainMenuEnter.Add(function()
    restore()
    X.extents, X.full, X.small = nil, nil, false
end)

return X
