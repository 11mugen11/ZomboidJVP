--[[
    The crew you can see through the JVPBell47's cockpit glass (0.1.3).

    Jay, after flying every helicopter: "on both choppers glass isnt good cant see player inside".
    The MiG-29's JetPilotView (seen working in Jay's game: "i can see my self in mig now") in the
    Cessna 172's two-seat form (C172PilotView). The cockpit windows are glass now
    (tools/convert_model.py + the JVPBell47_vehicle shader) and the two cockpit seats say
    showPassenger = true: seat 0 (the pilot) in the left seat, seat 1 in the right. The four cabin
    seats are not drawn.

    Two things in how B42 draws a seated character would still hide them, and this file deals with
    both, every tick, for every JVPBell47 with someone in a cockpit seat:

    1. DRAW ROOT. A seated character is drawn from his seat's offset (the "root"), and the aircraft
       from its own body. So the vehicle script puts BOTH cockpit seats' "inside" root at one point
       on the centre line, under the body origin at ground level, and each seat's pose clip
       (JVPBell47_PilotL / JVPBell47_PilotR, tools/build_pilot_pose.py) carries the body from there onto
       its own seat - asked for through the character variable JVPBell47Pose = L / R, set again when
       he changes seat. Vanilla's own clips for every other state (aim, eat, read...) know nothing
       of that, so while one runs that seat's root moves to the script's "vanillastates" position,
       which puts their pelvis on the same seat. While getting in, the engine's own "outside" root
       is left alone.
       Over a building the engine (and Presentation.lua, which pins the level the aircraft is drawn
       on to the roof) puts the aircraft on that building's storey, and B42 draws a seated character
       a whole storey higher per level while the aircraft is not moved: the root is then lowered by
       the same amount, along world down in the aircraft's own frame, so he stays in his seat.
       The root is per aircraft (Passenger.offset, set through setCharacterPosition); it is what
       the game draws him from, and where it keeps his position while he rides.
    2. DEPTH. B42 sorts the aircraft from its body at its true height, and a seated character from
       his own position at the floor of his level; in the air he sorts behind his own cockpit and
       vanishes. The aircraft's shader moves every model of it (airframe and both rotors) in depth
       to agree with him - by P, worked out below from the engine's own equations and sent through
       the aircraft's paint colour: saturation exactly 0.321 marks it, hue = 0.5 + P / 200. The
       skin's alpha is 255 outside the glass, so paint tints nothing on it. Both cockpit seats
       share ONE root, so one P fits both. Parked, P is ~0 and the aircraft sorts exactly as before.

       THE EQUATIONS, read from the 42.21 jar (ModelSlotRenderData.init / initModel, Model.DrawVehicle,
       Model.CharacterModelCameraBegin, IsoDepthHelper.getSquareDepthData, BaseVehicle.update /
       getWorldPos). A model vertex's depth = its anchor's square depth + the depth of the vertex
       relative to the model's draw origin (0.0001 less for a character):
         aircraft:  anchor (x, y, H / 2.44949) at the vehicle's x, y and physics height H;
                    origin = the body, H - 0.7 up
         character: anchor (cx, cy, cz) = his OWN position, which BaseVehicle.update sets every
                    frame to getPassengerPositionWorldPos(his root) - the root's world x, y and the
                    floor of the vehicle's level; origin = his root, drawn from the vehicle's x, y
                    and level vz, i.e. vz * 2.44949 + H - 0.7 + R * root up
         square depth = getChunkDepthData + calculateDepth, and the chunk term's own -minLevel and
                    -chunk steps cancel calculateDepth's: it is LINEAR, const - (x + y) * CHUNK / 16
                    - z * LEVEL (one tile of x or y = 1.22474 physics height units of depth).
       So, in physics height units toward the camera, with (dx, dy, dup) = getWorldPos(root) -
       getWorldPos(0, 0, 0) (getWorldPos adds the rotated local y to z unconverted):
         P = 0.0848 - H - dup + 1.22474 * ((cx - x - dx) + (cy - y - dy)) + 2.44949 * (cz - vz)
       The middle term is 0 once his position has caught up with his root; it is there for the one
       frame after the root moves.
       (The MiG's and the Cessna's form of this assumed the character's anchor at the VEHICLE's x, y
       and only calculateDepth's level-pair term: the same numbers parked and below two storeys,
       level, which is where Jay saw it work; this one holds at any height and attitude.)
       Cost of it: in the air the aircraft sorts against the WORLD as if it stood at its crew's
       level, which is how B42 already sorts the crew themselves.

    Client only, drawing only: nothing is sent to the server or to other players, and every client
    works this out for every JVPBell47 it can see - in single player the Runtime's list (it finds every
    JVPBell47 in the loaded cell once a second), in multiplayer, where the Runtime stands down, a scan of
    the cell's vehicles once a second: a crew nobody posed would be drawn sitting on the ground
    under the middle of the aircraft (the shared root, with vanilla's seated clip).
    Registered from OnGameStart, so it runs after Presentation.lua's OnTick (registered when that
    file loads), which sets the level the aircraft will be drawn on.
    Any error switches it off for the session; the aircraft still flies and draws as before.

    THE SEAT WINDOW never sees the shared root: client/JVPBell47/SeatChart.lua lends that window each
    seat's own "seatui" place while it draws this aircraft.
]]

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local PV = {}
JVPBell47.PilotView = PV

local Z = 2.44949          -- physics units per level (and per unit of getWorldPos's z)
local K = 1.22474          -- depth of one tile of x or y, in physics height units: (CHUNK_DEPTH / 16) / (LEVEL_DEPTH / Z)
local BIAS = 0.0848        -- the engine draws characters 0.0001 of depth nearer: 0.0001 / 0.0011786
local SIGNAL_SAT, SIGNAL_VAL = 0.321, 0.5
local PUSH_SCALE = 200     -- hue = 0.5 + P / PUSH_SCALE (the shader multiplies by the same)
local P_MAX = 99.5         -- so the hue stays inside 0..1
local RESEND = 0.02        -- physics units: a push this close to the one sent is not sent again
local POSE_VAR = "JVPBell47Pose"
local POSES = { [0] = "L", [1] = "R", [2] = "M" }           -- drawn seat -> the clip that seats him (Bell 47: 2 = the bench's middle)
local SHOWN = { 0, 1, 2 }
local OWN_STATES = { idle = true, exit = true }
local EXIT_LIMIT_MS = 3000
local SCAN_SEC = 1         -- multiplayer: how often the cell's vehicles are looked through
PV.Z, PV.K, PV.BIAS, PV.POSES, PV.SHOWN = Z, K, BIAS, POSES, SHOWN
PV.SIGNAL_SAT, PV.PUSH_SCALE, PV.P_MAX, PV.POSE_VAR = SIGNAL_SAT, PUSH_SCALE, P_MAX, POSE_VAR

local floor, abs = math.floor, math.abs

local A, B, LP
local function vecs()
    if not A then A, B, LP = Vector3f.new(), Vector3f.new(), Vector3f.new() end
end

local marked = setmetatable({}, { __mode = "k" })     -- character -> the pose he was asked for
local placed = {}                                      -- vehicle id -> seat -> { char =, root =, wx =, wy =, wz = }
local sent = {}                                        -- vehicle id -> last P sent through the paint
local exitSince = setmetatable({}, { __mode = "k" })
local was = { v = nil, id = nil }                      -- the JVPBell47 this player sat in last tick
local near = { list = {}, at = -1 }                    -- multiplayer: the JVPBell47s in the cell, rescanned
PV._placed, PV._sent, PV._marked = placed, sent, marked

local ours = JVPBell47.isAircraft         -- a JVPBell47 (Base.JVPBell47Helicopter)?

-- Model.CharacterModelCameraBegin draws a seated character from the vehicle's x, y and LEVEL plus
-- comY = the aircraft's FULL physics height - 0.7, so on a building's storey (level L) he is drawn
-- L storeys higher than the aircraft, which is drawn from its height alone. This is the vector, in
-- the script frame the root is written in (x = the aircraft's left, as getWorldPos), that takes
-- him back down: L * Z straight down in the world. (getWorldPos's z of a unit axis, less the
-- origin's, is that axis's world-up component.)
local function levelShift(v, L)
    vecs()
    v:getWorldPos(0, 0, 0, A)
    local base = A:z()
    v:getWorldPos(1, 0, 0, B); local ux = B:z() - base
    v:getWorldPos(0, 1, 0, B); local uy = B:z() - base
    v:getWorldPos(0, 0, 1, B); local uz = B:z() - base
    local d = -L * Z
    return ux * d, uy * d, uz * d
end
PV._levelShift = levelShift

-- How far (physics height units, + = toward the camera) the aircraft must move in depth so that
-- the character c in `seat`, drawn from his current root, agrees with it. See THE EQUATIONS above.
function PV.depthPush(v, seat, c)
    vecs()
    local lp = v:getPassengerLocalPos(seat, LP)
    if not lp then return 0 end
    v:getWorldPos(0, 0, 0, A)
    v:getWorldPos(lp:x(), lp:y(), lp:z(), B)
    local H = A:z() * Z
    local dx, dy, dup = B:x() - A:x(), B:y() - A:y(), B:z() - A:z()
    local lag = (c:getX() - v:getX() - dx) + (c:getY() - v:getY() - dy)
    return BIAS - H - dup + K * lag + Z * (c:getZ() - v:getZ())
end

-- Only on a change (the engine copies the colour to the shader every frame anyway), or when the
-- aircraft no longer carries the signal - a vehicle streamed in again in multiplayer comes back
-- with the server's paint.
local function signal(v, P)
    local id = v:getId()
    if P > P_MAX then P = P_MAX elseif P < -P_MAX then P = -P_MAX end
    local last = sent[id]
    if last and abs(last - P) < RESEND and abs(v:getColorSaturation() - SIGNAL_SAT) < 0.0005 then return end
    sent[id] = P
    v:setColorHSV(0.5 + P / PUSH_SCALE, SIGNAL_SAT, SIGNAL_VAL)
end
PV._signal = signal

-- Put this aircraft's root for `seat` at the script position `root`, moved by the script-frame
-- vector (wx, wy, wz). setCharacterPosition copies the script position into the aircraft's own
-- seat, so the shared script offset is moved for that one call and put straight back.
local function placeRoot(v, c, seat, root, wx, wy, wz)
    local script = v:getScript()
    local pas = script and script:getPassenger(seat)
    local pos = pas and pas:getPositionById(root)
    if not pos then return false end
    if wx == 0 and wy == 0 and wz == 0 then
        v:setCharacterPosition(c, seat, root)
        return true
    end
    local o = pos:getOffset()
    local ox, oy, oz = o:x(), o:y(), o:z()
    o:set(ox + wx, oy + wy, oz + wz)
    v:setCharacterPosition(c, seat, root)
    o:set(ox, oy, oz)
    return true
end

local function rootWanted(v, seat, root, wx, wy, wz)
    local script = v:getScript()
    local pas = script and script:getPassenger(seat)
    local pos = pas and pas:getPositionById(root)
    if not pos then return nil end
    local o = pos:getOffset()
    return o:x() + wx, o:y() + wy, o:z() + wz
end

-- One occupant of a drawn seat. Returns the root he is drawn from ("inside" / "vanillastates"),
-- or nil while he is getting in.
local function poseSeat(v, seat, c, wx, wy, wz)
    local id = v:getId()
    local seats = placed[id]
    local state = c:getAnimationStateName()
    if state == "enter" then
        -- drawn from the seat's OUTSIDE root, which the engine sets; nothing here applies
        if seats then seats[seat] = nil end
        return nil
    end
    local want = POSES[seat]
    -- JVP: also when the variable was cleared or replaced behind our back (save/load, another
    -- vehicle's pose code) - the Cessna's v1.0.37 fix. Without it the crew drops to the
    -- ground-level shared root and sits in the floor.
    if marked[c] ~= want or c:getVariableString(POSE_VAR) ~= want then
        c:setVariable(POSE_VAR, want)
        marked[c] = want
    end
    local root = (state == nil or state == "" or OWN_STATES[state]) and "inside" or "vanillastates"
    if not seats then seats = {}; placed[id] = seats end
    -- re-seat when the root changes, or the aircraft's own seat no longer holds what was put
    -- there (the engine and the network both call setCharacterPosition)
    local p = seats[seat]
    local again = p == nil or p.char ~= c or p.root ~= root
        or abs(p.wx - wx) + abs(p.wy - wy) + abs(p.wz - wz) > 0.05
    if not again then
        vecs()
        local lp = v:getPassengerLocalPos(seat, LP)
        local x, y, z = rootWanted(v, seat, root, wx, wy, wz)
        again = lp == nil or x == nil or abs(lp:x() - x) + abs(lp:y() - y) + abs(lp:z() - z) > 0.01
    end
    if again and placeRoot(v, c, seat, root, wx, wy, wz) then
        seats[seat] = { char = c, root = root, wx = wx, wy = wy, wz = wz }
    end
    return root
end

-- An aircraft with nobody in a drawn seat sorts exactly like before.
local function unpose(v)
    local id = v:getId()
    placed[id] = nil
    local last = sent[id]
    if last == 0 then return end
    if last == nil then
        -- first sight this session: only a push saved in the paint (a save made with somebody
        -- aboard in flight) is put back to 0 - any other paint is left exactly as it is
        sent[id] = 0
        if abs(v:getColorSaturation() - SIGNAL_SAT) >= 0.0005 then return end
        if abs(v:getColorHue() - 0.5) * PUSH_SCALE < RESEND then return end
    end
    -- exactly 0, even after a push too small to have been re-sent (parked: ~0.00005)
    sent[id] = nil
    signal(v, 0)
end

-- Every drawn seat of one aircraft, then its one push: for the local player if he is drawn from
-- the shared "inside" root, else for any seat drawn from it, else for a seat drawn from its
-- "vanillastates" root (two of those have two different roots; the first one's is used).
local function serve(v, player)
    local L = floor(v:getZ())
    local wx, wy, wz = 0, 0, 0
    local any, inside, other = false, nil, nil
    for _, seat in ipairs(SHOWN) do
        local c = v:getCharacter(seat)
        if c then
            if not any and L ~= 0 then wx, wy, wz = levelShift(v, L) end
            any = true
            local root = poseSeat(v, seat, c, wx, wy, wz)
            if root == "inside" then
                if inside == nil or c == player then inside = seat end
            elseif root == "vanillastates" and other == nil then
                other = seat
            end
        else
            local seats = placed[v:getId()]
            if seats then seats[seat] = nil end
        end
    end
    local from = inside or other
    if not any then
        unpose(v)
    elseif from ~= nil then
        signal(v, PV.depthPush(v, from, v:getCharacter(from)))
    else
        signal(v, 0)
    end
end

-- The exit clip is ours while the pose is on; ISExitVehicle waits for its End event. If it has
-- not come well after the 0.4 s clip, hand vanilla the variable it waits for, so nobody can ever
-- be stranded in the seat (BackcountryATV's, the MiG's and the Cessna's watchdog). Local player only.
local function watchExit(player)
    if not player:getVariableBoolean("bExitingVehicle") then
        exitSince[player] = nil
        return
    end
    local now = getTimestampMs()
    local since = exitSince[player]
    if not since then exitSince[player] = now; return end
    if since > 0 and now - since > EXIT_LIMIT_MS then
        exitSince[player] = -1
        player:SetVariable("ExitAnimationFinished", "true")
        JVPBell47.log("seat exit animation did not finish in " .. EXIT_LIMIT_MS .. " ms - completing it")
    end
end

function PV.tick()
    local player = getSpecificPlayer(0)
    if not player then return end
    local own = player:getVehicle()
    if not ours(own) then own = nil end
    local ownId = own and own:getId() or nil
    local seen = {}
    if own then
        seen[ownId] = true
        serve(own, player)
    end
    -- just got out (or changed aircraft): serve the one he left once more, so its push goes back
    -- to 0 even if the Runtime does not know it (multiplayer)
    local left = was.v
    if left and was.id ~= ownId and not seen[was.id] and not left:isRemovedFromWorld() then
        seen[was.id] = true
        serve(left, player)
    end
    was.v, was.id = own, ownId
    -- every other JVPBell47: in single player the ones the Runtime knows (it finds them all within the
    -- loaded cell once a second); in multiplayer it stands down, so the cell's vehicle set is walked
    -- here once a second instead (with its iterator: it is a java.util.Set)
    local others = near.list
    if isClient() then
        local t = getTimestampMs() / 1000
        if t - near.at >= SCAN_SEC or t < near.at then
            near.at = t
            others = {}
            local cell = getCell()
            if cell then
                local it = cell:getVehicles():iterator()
                while it:hasNext() do
                    local a = it:next()
                    if ours(a) and not a:isRemovedFromWorld() then others[#others + 1] = a end
                end
            end
            near.list = others
        end
    else
        others = {}
        local R = JVPBell47.Runtime
        for _, s in pairs(R and R.states or {}) do others[#others + 1] = s.vehicle end
    end
    for _, v in ipairs(others) do
        local id = v and v:getId()
        if id ~= nil and not seen[id] and not v:isRemovedFromWorld() and ours(v) then
            seen[id] = true
            serve(v, player)
        end
    end
    -- anyone who has left a drawn seat stops asking for its clips (collected first: the table is
    -- not changed while it is being walked)
    local gone
    for c, pose in pairs(marked) do
        local v = c:getVehicle()
        if c:isDead() or not ours(v) or POSES[v:getSeat(c)] ~= pose then
            gone = gone or {}
            gone[#gone + 1] = c
        end
    end
    if gone then
        for _, c in ipairs(gone) do
            c:clearVariable(POSE_VAR)
            marked[c] = nil
        end
    end
    if own and POSES[own:getSeat(player)] then watchExit(player) end
end

function PV.safeTick()
    if PV.off then return end
    local ok, err = pcall(PV.tick)
    if not ok then
        PV.off = true
        PV.lastError = tostring(err)
        JVPBell47.log("PILOT VIEW ERROR, switched off for this session: " .. PV.lastError)
    end
end

local function forget()
    for k in pairs(placed) do placed[k] = nil end
    for k in pairs(sent) do sent[k] = nil end
    was.v, was.id = nil, nil
    near.list, near.at = {}, -1
    PV.off, PV.lastError = false, nil
end

-- Registered once a game is running, so it runs after Presentation.lua's OnTick (registered when
-- its file loads) and reads the level the aircraft will be drawn on.
Events.OnGameStart.Add(function()
    forget()
    if not PV.registered then
        PV.registered = true
        Events.OnTick.Add(PV.safeTick)
    end
end)
Events.OnMainMenuEnter.Add(forget)

return PV
