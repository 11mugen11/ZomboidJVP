-- The server's half of flying on a server (0.23.0). Jay, 10-12: "make them fly on servers".
--
-- HOW AN JVPBell47 FLIES IN MULTIPLAYER (the Cessna's and the MiG's way, which Jay has flown in co-op):
--   * the PILOT's game flies it, exactly as in single player (client/JVPBell47/Runtime.lua). In multiplayer
--     the driver's game moves the vehicle's physics body, and the game itself sends its position, height,
--     turn, engine and damage to the server and on to everyone else - nothing here repeats any of that;
--   * what the game does NOT carry is the flight's own state: in the air or not, clear of the ground,
--     rotor speed, phase. The pilot's game sends it here every 0.5 s and on every change
--     (client/JVPBell47/Net.lua); this file checks the sender really is that JVPBell47's pilot, keeps the
--     server's ground footprint off while one flies clear, and passes it on to every other game;
--   * a hard landing's engine damage is applied HERE (part condition belongs to the server).
--
-- GROUND CONTACTS. The game tests a vehicle against the GROUND under it with the vehicle script's
-- footprint (`extents`), ignoring height (client/JVPBell47/Collision.lua has the list): bushes scraped,
-- fences broken, zombies "attacking" it from below. The flying game shrinks its own copy of the
-- footprint while clear - but every game has its OWN copy of the script, and the server's would stay
-- full size and keep "hitting" everything under the flight path. So the server shrinks its copy the
-- same way while any JVPBell47 reports clear; a report counts for FRESH_MS only, so a pilot who drops
-- out mid-air stops counting and the next check puts it back. Checks: every flight report, every
-- JVPBell47 fuel-tank update (shared/JVPBell47/Parts.lua - part updates run here) and once a game minute.
-- LIMIT, as on the client: while one JVPBell47 is clear, every JVPBell47 on the server is contact-free.
--
-- Loaded everywhere (server/ Lua loads in single player and on clients too); it only ever acts on a
-- client command, which single player never sends, and only touches the footprint where isServer().

require "JVPBell47/Config"

local C = JVPBell47.CFG
local num, clamp = JVPBell47.num, JVPBell47.clamp

JVPBell47Server = JVPBell47Server or {}
local S = JVPBell47Server
S.MODULE = "JVPBell47"
S.CLEAR_EXTENTS = -3.0      -- m, as Collision.CLEAR_EXTENTS: anything <= -2.6 zeroes the scan radius
S.FRESH_MS = 1500           -- three missed 0.5 s reports
S.MAX_AGL = 400             -- m: anything higher is not a real report
S.MAX_HARD_DAMAGE = 80      -- as Runtime's hard landing
S.PHASES = { GROUNDED = true, TAKEOFF = true, AIRBORNE = true, LANDING = true }
S.small = false
S.extents = nil             -- the server script's live extents vector
S.full = nil                -- its real values
S.clear = {}                -- vehicle id -> server ms of its last "clear" report
S.heard = {}                -- player name -> true once their first report arrived (one log line each)

local function log(msg) print("[JVPBell47][server] " .. tostring(msg)) end
S.log = log

local function nowMs()
    local ok, ms = pcall(getTimestampMs)
    return (ok and type(ms) == "number") and ms or 0
end
S._nowMs = nowMs

-- The aircraft this player is the pilot of, if it is the one the command names.
local function pilotsIt(player, id)
    if not player or type(id) ~= "number" then return nil end
    local ok, v = pcall(function() return player:getVehicle() end)
    if not (ok and v) then return nil end
    if v:getId() ~= id or not JVPBell47.isAircraft(v) or not v:isDriver(player) then return nil end
    return v
end
S._pilotsIt = pilotsIt

-- ---- the footprint ----
local function capture(v)
    if S.extents then return true end
    local ok, e = pcall(function() return v:getScript():getExtents() end)
    if not (ok and e) then return false end
    S.extents = e
    local f = C.EXTENTS
    S.full = { f[1], f[2], f[3] }
    if math.abs(num(e:x()) - f[1]) > 0.01 or math.abs(num(e:z()) - f[3]) > 0.01 then
        e:set(f[1], f[2], f[3])
        log("ground footprint was not the script's - put back")
    end
    return true
end

local function setSmall(small)
    if not (S.extents and S.full) then return end
    if small then
        S.extents:set(S.CLEAR_EXTENTS, S.full[2], S.CLEAR_EXTENTS)
    else
        S.extents:set(S.full[1], S.full[2], S.full[3])
    end
    S.small = small
    log("ground contacts " .. (small and "OFF (an JVPBell47 is flying clear)" or "ON"))
end

-- Any fresh "clear" report left (stale ones dropped).
local function wanted()
    local now, any = nowMs(), false
    for id, at in pairs(S.clear) do
        if now - at > S.FRESH_MS or now < at then S.clear[id] = nil else any = true end
    end
    return any
end
S._wanted = wanted

-- The footprint as wanted: also when something else has written the script's extents since (they are
-- read back, not trusted).
local function apply(want)
    local shown = S.extents and num(S.extents:x()) < 0
    if want ~= S.small or want ~= shown then setSmall(want) end
end

function S.report(v, clear)
    if not isServer() then return end
    S.clear[v:getId()] = clear and nowMs() or nil
    if not capture(v) then return end
    apply(wanted())
end

-- Put the footprint back once the last report has lapsed.
function S.check()
    if not S.extents then return end
    apply(wanted())
end

-- ---- the commands ----
-- A flight report from a pilot's game: checked, then the footprint, then passed on to everyone.
function S.flight(player, args)
    if type(args) ~= "table" then return false end
    local v = pilotsIt(player, args.id)
    if not v then return false end
    local agl = num(args.agl, -1)
    if agl < 0 or agl > S.MAX_AGL then return false end
    if type(args.armed) ~= "boolean" or type(args.clear) ~= "boolean" then return false end
    if not S.PHASES[args.phase] then return false end
    local out = { id = args.id, armed = args.armed, clear = args.clear and args.armed,
                  rpm = clamp(num(args.rpm), 0, 1), phase = args.phase, agl = agl }
    local name = tostring(player:getUsername())
    if not S.heard[name] then
        S.heard[name] = true
        log("flight reports arriving from " .. name .. " (JVPBell47 id " .. tostring(args.id) .. ")")
    end
    pcall(S.report, v, out.clear)
    sendServerCommand(S.MODULE, "flight", out)
    return true
end

-- A hard landing, as the pilot's game measured it: the engine damage, applied where it counts.
function S.hardLanding(player, args)
    if type(args) ~= "table" then return false end
    local v = pilotsIt(player, args.id)
    if not v then return false end
    local damage = math.floor(clamp(num(args.damage), 0, S.MAX_HARD_DAMAGE))
    if damage <= 0 then return false end
    local engine = v:getPartById("Engine")
    if not engine then return false end
    engine:setCondition(math.max(0, engine:getCondition() - damage))
    v:transmitPartCondition(engine)
    log(string.format("hard landing (%s): engine -%d", tostring(player:getUsername()), damage))
    return true
end

local function onClientCommand(module, command, player, args)
    if module ~= S.MODULE then return end
    if command == "flight" then
        S.flight(player, args)
    elseif command == "hardLanding" then
        S.hardLanding(player, args)
    end
end
function S.onClientCommand(module, command, player, args)
    local ok, err = pcall(onClientCommand, module, command, player, args)
    if not ok then log("command error (" .. tostring(command) .. "): " .. tostring(err)) end
end

Events.OnClientCommand.Add(S.onClientCommand)
Events.EveryOneMinute.Add(function() pcall(S.check) end)
-- (a server never goes to the main menu; single player does, and a new world's script is a new object)
Events.OnMainMenuEnter.Add(function()
    if S.small then pcall(setSmall, false) end
    S.extents, S.full, S.small, S.clear, S.heard = nil, nil, false, {}, {}
end)

if isServer() then
    log("JVPBell47 server Lua loaded: flight reports, ground contacts, hard landings")
end

return S
