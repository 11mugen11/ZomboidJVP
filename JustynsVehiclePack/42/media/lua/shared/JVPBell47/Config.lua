-- JVPBell47 (JVP Bell 47G, 2026-12-03).  Identity and every tunable number in one place.
--
-- A clone of JVP's EC135 flight system (client/shared/server JVPEC135, renamed JVPEC135 -> JVPBell47) flying
-- the Bell 47G from MrChow's FS25 mod (tools/bell47kit). Every flight-feel number is the EC135's, unchanged;
-- only the airframe block, the reach, the rotor pivots, the light and the name below are the Bell's own,
-- measured from its converted mesh (tools/bell47kit/report.txt). Notes: 42/BELL47.txt.
--
-- A flyable JVPBell47, Lua only - no jar, no ZombieBuddy. The flight system is a clone of the same
-- author's MH-92 Nightfang (its own namespace, files and vehicle Base.JVPBell47Helicopter), so the two -
-- and any other helicopter built the same way - can be enabled together and neither touches the
-- other. For this first version every flight-feel number below is the Nightfang's exactly; only the
-- airframe numbers are this aircraft's own.
--
-- Units: metres, seconds, radians, newtons - unless the name says otherwise.
-- World axes used by the flight code are Bullet's: x = world X, y = UP, z = world Y.
--
-- Numbers marked "Java VX-9" are the regular VX-9's own (AircraftHeli.lua), converted from its
-- altitude units (1 unit = 1.7 m) where needed, so the two fly alike.

JVPBell47 = JVPBell47 or {}

JVPBell47.VERSION = "0.1.1"
JVPBell47.MOD_ID  = "JustynsVehiclePack"   -- JVP: the mod this copy ships in (was the Heli Pack's id)
JVPBell47.SCRIPT  = "Base.JVPBell47Helicopter"
JVPBell47.RELEASE = false     -- a release build (none yet) sets this; it must ship without the test spawn
JVPBell47.NAME    = "BELL 47G"

JVPBell47.CFG = {
    -- ---- engine constants (read out of the 42.21 jar and measured, not tuned) ----
    Z_METRES     = 2.44949,  -- Bullet height units per tile level
    PHYSICS_STEP = 0.01,     -- one Bullet substep
    IMPULSE_GAIN = 30.0,     -- applyAccumulatedImpulses multiplies the queued sum by this

    -- ---- airframe (must match scripts/vehicles/jvpbell47_vehicle.txt x its model scale 2.5) ----
    -- Every number in this block is the JVPBell47's own, measured from its model (tools/airframe.json)
    -- or from the vehicle script's physics boxes; tools/tests/check_scripts.py holds them to the
    -- script and tools/tests/engine_facts.lua re-measures them on the game's physics library.
    MASS         = 1200,     -- kg, the script's mass (the Nightfang's: the flight feel is unchanged)
    REST_HEIGHT  = 0.525,    -- body origin above the ground when parked: the rails' bottom (-0.21) x 2.5
    EXTENTS      = { 1.65, 2.25, 5.0 },  -- script extents x 2.5 (what getExtents() returns): the cabin and engine bay, nose to boom root
    -- Rotational inertia per kg about the body's side / up / nose axes. Bullet takes the
    -- collision boxes' bounding box (Bell 47: 2.68 x 2.91 x 10.45 m, skid rails to tail): I = m/12 (a^2 + b^2),
    -- worked out from the script's boxes the way the EC135's were (its were measured on the physics library).
    INERTIA      = { 9.81, 9.70, 1.31 },

    -- ---- rotor (Java VX-9) ----
    SPOOL_UP_SEC   = 6.5,
    SPOOL_DOWN_SEC = 9.0,
    RPM_READY      = 0.92,   -- collective does nothing below this
    LIFT_MARGIN    = 1.7,    -- full-rpm lift as a multiple of weight
    -- Engine stopped in the air: the rotor keeps windmilling (autorotation) instead of spinning
    -- down to nothing, and it still carries the aircraft down at a survivable rate.
    AUTOROTATION_RPM  = 0.7,
    AUTOROTATION_LIFT = 1.25,  -- most lift then, as a multiple of weight (enough to flare)
    ENGINE_OUT_DESCENT = 0.94, -- m/s (Java VX-9: ENGINE_OUT_MAX_DESCENT 0.55 units/s)

    -- ---- vertical ----
    GRAVITY        = 10.0,   -- the game's physics world, measured: exactly 10
    CLIMB_RATE     = 3.4,    -- m/s with the collective held up   (Java VX-9: 2.0 units/s; was 4.0)
    -- Jay (0.2.3): "descending takes too long" - 1.7 m/s, slowing from 3 m up to 0.34 m/s, was
    -- ~13 s down from the ceiling. Now the full DESCEND_RATE higher up, braking at a steady
    -- DESCEND_DECEL into 0.2.3's own approach (DESCEND_LOW_RATE easing off from DESCEND_EASE to
    -- DESCEND_MIN of it): ~7 s from the ceiling. The last metre is 0.2.3's exactly - faster there
    -- and a body heavier or lighter than the game says touches down hard or dips at the ground.
    -- 0.21.1 (Jay, flown: "landing the last few feet seem glitchy"): 0.21.0 braked from 3 m/s to a
    -- crawl inside 2.4 m (up to 3.75 m/s^2 asked) - the lift lagged, the trim took the lag for a
    -- heavy body (+0.87), and it stalled at 0.6 m and floated back up when DOWN was let go. Brake
    -- gently and evenly instead, and feed that braking to the lift (FlightModel, CLIMB_FF_MAX).
    -- 3.0 -> 4.5 (Jay 10-14: "improve land speed it takes a while for most"): down from the 20 m top in ~6 s instead of ~9; the last metres - the
    -- braking (DESCEND_DECEL) into the near-ground approach below - are as before, so the touchdown is the same.
    DESCEND_RATE      = 4.5,   -- m/s with it held down, up high   (Java VX-9: 1.0 units/s; 0.2.3: 1.7; 0.2.0: 3.0)
    DESCEND_LOW_RATE  = 1.7,   -- m/s the near-ground approach is shaped from (0.2.3's DESCEND_RATE)
    DESCEND_EASE      = 3.0,   -- m     below this that eases off in proportion to the height ...
    DESCEND_MIN       = 0.2,   --       ... to no less than this share of it (0.34 m/s, the touchdown)
    DESCEND_DECEL     = 1.2,   -- m/s^2 the braking from DESCEND_RATE: full rate above ~4.35 m ...
    DESCEND_FAST_FROM = 0.6,   -- m     ... braked to nothing by here (0.2.3's approach is slower below)
    -- 13.6 -> 20.0 (10-14, Jay: "could all my aircraft use the new height" - the Cessna's HEIGHT TEST flew 18 and
    -- 20 m fine). The old limit was where the game stopped DRAWING an aircraft; Presentation.lua draws it (and its
    -- crew) itself whenever the engine skips them, and the crew's look-ahead (Look.lua L.face) keeps the map
    -- loaded ahead of where it is drawn.
    CEILING        = 20.0,   -- m above the surface below (was 13.6, the Java VX-9's 8 units)
    CEILING_SERVER = 17.0,   -- on a server: the screen's top edge nearer the ground it has (Jay 10-14: "getting rid of a little height help for server" - black ground on servers)
    KV_VERTICAL    = 2.6,    -- 1/s   vertical speed error -> acceleration
    KH_HOLD        = 0.9,    -- 1/s   altitude error -> vertical speed, collective centred
    KI_TRIM        = 1.2,    -- 1/s^2 trim for a hover lift that is steadily off
    TRIM_MAX       = 3.0,    -- m/s^2
    CLIMB_FF_MAX   = 2.0,    -- m/s^2 most the feed-forward of the collective's speed changes adds
    HOVER_FLOOR    = 0.4,    -- m     lowest height it will hold hands-off

    -- ---- flight phases (one state every system reads - see FlightModel) ----
    HOVER_HEIGHT   = 1.0,    -- m of air under the rails: TAKEOFF -> AIRBORNE (Java VX-9: 0.6 units)
    LANDING_HEIGHT = 1.0,    -- m: descending below this is LANDING
    -- Ground objects - fences, plants, bushes, zombies, corpses, parked cars - stop touching the
    -- aircraft once its rails are this high, and touch it again below CLEAR_EXIT. Zombie head
    -- height is ~1.8 m. (The physics library's own walls, fences and tree trunks are one full
    -- storey, 2.45 m, tall; those still stop it below that, exactly as they stop a car.)
    CLEAR_HEIGHT   = 2.0,
    CLEAR_EXIT     = 1.6,

    -- ---- horizontal (the Java VX-9's speeds) ----
    FWD_SPEED      = 20.1,   -- m/s  ~45 mph
    BACK_SPEED     = 10.05,
    STRAFE_SPEED   = 10.05,
    SPEED_CAP      = 22.5,   -- forward + strafe together
    KV_DRIVE       = 1.1,    -- 1/s   speed error -> acceleration
    ACCEL          = 6.15,   -- m/s^2 while speeding up
    DECEL          = 7.9,    -- m/s^2 while slowing or reversing
    TURN_CARRY     = 1.0,    -- 0..1  how much of the speed follows the nose round a turn
    ACCEL_LIMIT    = 32.0,   -- m/s^2 hard limit on everything horizontal together
    -- Vanilla calls it a CRASH (damage, crash sound) when a vehicle that is touching something
    -- changes its horizontal speed by more than 1 m/s. Touching down at 1 m/s or less is
    -- therefore a landing; anything faster is a crash as far as the game is concerned.
    LOW_SPEED      = 0.5,    -- m/s   fastest it may go right down at the ground
    LOW_BAND       = 2.5,    -- m     height over which that opens up to full speed
    KV_OVERSPEED   = 4.0,    -- 1/s   braking when it is over that limit

    -- ---- yaw (Java VX-9) ----
    YAW_RATE       = 70,     -- deg/s
    YAW_ACCEL      = 440,    -- deg/s^2 building a turn   (full rate in ~0.16 s; was 260)
    YAW_DECEL      = 520,    -- deg/s^2 letting go of one (was 260)

    -- ---- attitude (how the body is held, and how much it leans for show) ----
    LEAN_PITCH     = 7,      -- deg nose down at full forward acceleration
    LEAN_ROLL      = 7,      -- deg into a full strafe
    LEAN_TURN      = 6,      -- deg into a full-rate turn at speed
    LEAN_TAU       = 0.35,   -- s
    KP_ATT         = 12.0,   -- 1/s^2  angle error -> angular acceleration
    KD_ATT         = 7.0,    -- 1/s    rate error  -> angular acceleration
    ATT_ACCEL_MAX  = 5.0,    -- rad/s^2 (pitch, roll)
    YAW_ACCEL_MAX  = 10.0,   -- rad/s^2 - room for YAW_ACCEL / YAW_DECEL above (520 deg/s^2 = 9.1)
    TIP_LIMIT      = 0.55,   -- up.y below this = tipped over (56 deg): no lift-off

    -- ---- terrain look-ahead: buildings taller than it is flying (client/JVPBell47/Terrain.lua) ----
    -- Over open ground the ceiling stays CEILING: higher than that the game stops drawing the
    -- aircraft. On course for a building that sticks up above it, it climbs over by itself,
    -- slowing first only if it cannot climb in time. Near a tall building the ceiling rises
    -- above the roof, so UP can take it over. Holding DOWN switches this off.
    TERRAIN_AVOID     = true,
    TERRAIN_CLEARANCE = 2.0,   -- m of air kept between the rails and the top of what is ahead
    TERRAIN_MARGIN    = 0.6,   -- m: it slows down only if it cannot get at least this high in time
    TERRAIN_HEADROOM  = 3.0,   -- m more that UP may climb above that, near a tall building
    TERRAIN_LOOKAHEAD = 4.0,   -- s of flight scanned ahead, past the nose
    TERRAIN_BUFFER    = 3.0,   -- m short of the building by which the climb must be done
    TERRAIN_RADIUS    = 9.0,   -- m: tall buildings this close raise the ceiling too (hovering)
    TERRAIN_HOLD      = 3.0,   -- s a raised ceiling outlasts the building going out of the scan
    TERRAIN_ROOF      = 1.0,   -- m allowed above a roof that has things on it (slopes, vents)
    TERRAIN_SCAN      = 0.25,  -- s between scans
    -- How far the physics boxes reach from the body origin (script values x 2.5):
    BODY_FRONT        = 2.37,  -- m, the bubble's nose ahead of the origin (the rotor axis)
    BODY_REAR         = 8.20,  -- m, the tail rotor guard - flying backwards
    BODY_SIDE         = 1.35,  -- m, sideways (the skids and the cargo benches)

    -- ---- ground ----
    LAND_SECONDS   = 0.65,
    PERCH_LEVEL    = 0.985,  -- 10-17: a stuck "landing" needs it this level (up.y; 10 deg) - tilted, it is on an edge

    -- ---- controls: flip a sign here if a control runs backwards in game ----
    INVERT_YAW     = false,  -- A/D turn the wrong way
    INVERT_STRAFE  = false,  -- left/right arrows slide the wrong way
    INVERT_LEAN    = false,  -- it leans away from where it is going (looks only)

    -- ---- visuals ----
    ROTOR_HZ       = 1.875,    -- main rotor revolutions per second at full rpm (Java VX-9)
    TAIL_HZ        = 0.9,
    -- Where the two rotor axes are on the airframe, as part-model offsets (the script's x is the
    -- mesh's x mirrored): tools/airframe.json rotors.main / rotors.tail .part_offset_script,
    -- measured by tools/convert_model.py from the blade copies. The main rotor's mast is on the
    -- centreline; the tail rotor sits on the RIGHT of the tail pylon (x negative).
    MAIN_PIVOT     = { 0.0, 0.0, 0.0 },
    TAIL_PIVOT     = { -0.0234, 0.5801, -2.8759 },   -- Bell 47: the tail rotor hub, on the right of the tail (script x negative)
    -- The tail rotor's axis is not straight across: it leans up this many degrees toward the
    -- top of the fin (airframe.json rotors.tail.cant_deg; the real aircraft's is 20). Rotor.lua
    -- spins it about that leaning axis, or the disc would wobble.
    TAIL_CANT      = 0,

    -- ---- noise: the rotor is heard by zombies through the game's own world sounds (Java VX-9) ----
    NOISE_INTERVAL      = 1.0,   -- s between pulses
    NOISE_RADIUS_START  = 30,    -- tiles, spooling up
    NOISE_RADIUS_GROUND = 55,    -- running on the ground
    NOISE_RADIUS_HOVER  = 90,    -- taking off, hovering, landing
    NOISE_RADIUS_FLIGHT = 110,   -- moving in the air
    NOISE_VOLUME        = 100,
    -- What YOU hear (Audio.lua): its own sounds fade out with the nearest player's distance - full
    -- to SOUND_FADE_START tiles, silent at SOUND_FADE_END (the game's own fade never gets there).
    SOUND_FADE_START    = 10,    -- 10-17 (Jay: "it takes a while before i stop hearing the heli"): was 30 / 90
    SOUND_FADE_END      = 40,

    -- ---- searchlight (F) - the Java VX-9's beam (a vehicle spotlight reshaped for height) plus,
    --      since 0.2.2, one tight spot that glides where it is aimed (client/JVPBell47/Lights.lua) ----
    LIGHT_FORWARD   = 1.96,  -- m ahead of the body origin: the Bell 47's landing light under the bubble
    LIGHT_DIST_LOW  = 45,    LIGHT_DIST_HIGH = 147,
    LIGHT_DOT_LOW   = 0.35,  LIGHT_DOT_HIGH  = 0.04,
    LIGHT_INT_LOW   = 1.0,   LIGHT_INT_HIGH  = 0.40,   -- was 0.55: a dimmer wash, the spot stands out
    LIGHT_FOCUSING  = 100,
    LIGHT_RGB       = { 1.00, 0.97, 0.86 },
    LIGHT_STEP      = 0.10,  -- m of (smoothed) height change before the beam is reshaped
    LIGHT_EASE      = 0.6,   -- s: the height the beam is shaped for follows the real one this smoothly
    SPOT_RADIUS     = 8,     -- tiles: the searchlight spot (four world lights blended)
    SPOT_POWER      = 0.5,   -- 0..0.5: the game doubles a world light's colour and caps it at 1
    SPOT_FOLLOWS_AIM = true, -- the spot goes where the mouse points (false: ahead of the nose)
    SPOT_AHEAD_MIN  = 5,     -- tiles ahead of the nose when it is not on the crosshair ...
    SPOT_AHEAD_PER_M = 1.0,  -- ... plus this per metre of height ...
    SPOT_AHEAD_MAX  = 18,    -- ... up to this
    SPOT_EASE       = 0.12,  -- s: how softly it follows its aim point
    SPOT_SLEW       = 45,    -- tiles/s at most
    SPOT_TICK       = 0,     -- s between spot updates (0: every tick - it moves in small steps)

    -- ---- instruments (display only - they change no physics; Java VX-9) ----
    HUD_AIRSPEED_MULT = 3.6,   -- indicated airspeed: 45 mph of real speed reads ~162
    HUD_ALT_MULT      = 3.0,   -- feet shown per real foot (13.6 m reads ~134 ft)
    PILOT_ZOOM_STEPS  = 2,     -- camera zoom-out steps while you sit in the pilot seat

    -- ---- the 3D camera mods, PZ3D and Project Viewpoint (client/JVPBell47/View3D.lua) ----
    -- Both optional: without them none of this does anything, and nothing here changes the flight.
    -- PZ3D puts its vehicle camera max(4, 0.85 x L + 2) m x zoom behind the vehicle, L being the
    -- script footprint's length - 8.1 m here, and -3 m while flying clear (Collision.lua) - so it
    -- sat inside the 14.7 m airframe. Between ticks, while PZ3D draws, it is handed the drawn length.
    PZ3D_CAMERA_LENGTH = 10.57, -- m, nose to tail as drawn (BODY_FRONT + BODY_REAR)
    PZ3D_THIRD_PERSON  = true,  -- inside the aircraft, PZ3D's first person becomes its third person
    PZ3D_ZOOM_OUT      = true,  -- PZ3D's camera scrolled all the way out on boarding, back on leaving
    PZ3D_ZOOM_STEPS    = 18,    -- wheel steps that takes (its 0.45 .. 3.0 range, 0.15 a step)
    CAM3D_PINNED_SEC = 0.4, -- s the mouse sits pinned to the screen centre = Viewpoint mouse-look
    CAM3D_CURSOR_SEC = 1.5, -- s a Viewpoint cursor pick counts as "its 3D view is on" after the last
}

function JVPBell47.isAircraft(v)
    return v ~= nil and v:getScriptName() == JVPBell47.SCRIPT
end

-- Guard against NaN / infinity coming back from the engine.
function JVPBell47.num(x, fallback)
    if type(x) ~= "number" then x = tonumber(tostring(x)) end
    if not x or x ~= x or x == math.huge or x == -math.huge then
        return fallback or 0
    end
    return x
end

function JVPBell47.clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

function JVPBell47.log(msg)
    print("[JVPBell47] " .. tostring(msg))
end

-- Is a text box taking the keyboard? Raw key polls see keys typed into chat, so every flight
-- and hotkey read goes through this. Fails open: if it cannot tell, keys work.
function JVPBell47.typing()
    local core = getCore()
    if core and core:isDoingTextEntry() then return true end
    if UIManager.isModalVisible() then return true end
    local chat = ISChat and ISChat.instance
    local entry = chat and chat.textEntry
    if entry and entry.isFocused and entry:isFocused() then return true end
    return false
end

return JVPBell47
