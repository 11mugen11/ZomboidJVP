-- Flying on a server, this game's half (0.23.0; the server's half is server/JVPBell47/Server.lua, which says
-- how it all fits together). Jay, 10-12: "make them fly on servers".
--
--   THE PILOT'S GAME (Runtime.update)  flies the aircraft as in single player and sends the flight's own
--       state - in the air, clear of the ground, rotor speed, phase, height above the ground - every
--       SEND_SEC and at once on any change. The game itself already sends position, height, turn, engine
--       and damage; none of that is repeated. A hard landing's damage is sent too (the server owns parts).
--   EVERY OTHER GAME (Runtime.observe)  keeps each JVPBell47 it can see as an aircraft somebody else is
--       flying: the latest report (passed on by the server) says whether it is in the air and clear -
--       so its rotor turns at the pilot's speed, it is drawn when zoomed in, a passenger cannot step out
--       in mid-air, and this game's own ground footprint for it is off while it flies clear (Collision).
--       A report counts for FRESH_MS; after that it is an aircraft on the ground again.
-- Nothing is sent in single player.

require "JVPBell47/Config"
require "JVPBell47/Runtime"

local num, clamp = JVPBell47.num, JVPBell47.clamp
local R = JVPBell47.Runtime

local N = { MODULE = "JVPBell47", SEND_SEC = 0.5, FRESH_MS = 2000 }
JVPBell47.Net = N

-- What the pilot's game reports about one aircraft.
function N.packet(s)
    local m = s.model
    return { id = s.id, armed = m.armed == true, clear = m.armed == true and m.clear == true,
             rpm = math.floor(clamp(num(m.rpm), 0, 1) * 100 + 0.5) / 100, phase = m.phase,
             agl = math.floor(math.max(0, num(m.agl)) * 10 + 0.5) / 10 }
end

-- Called by Runtime.update for the aircraft this game's player is flying, every tick.
function N.publish(s, p, dt)
    if not isClient() then return end
    local m = s.model
    s.netClock = (s.netClock or N.SEND_SEC) + dt
    local changed = s.netArmed ~= m.armed or s.netClear ~= m.clear or s.netPhase ~= m.phase
    if not changed and s.netClock < N.SEND_SEC then return end
    s.netClock = 0
    s.netArmed, s.netClear, s.netPhase = m.armed, m.clear, m.phase
    sendClientCommand(p, N.MODULE, "flight", N.packet(s))
    if not N.sentOnce then
        N.sentOnce = true
        JVPBell47.log("multiplayer: flight reports going to the server")
    end
end

function N.hardLanding(s, p, damage)
    sendClientCommand(p, N.MODULE, "hardLanding", { id = s.id, damage = damage })
end

-- A report about somebody else's aircraft, passed on by the server.
local function receive(module, command, args)
    if module ~= N.MODULE or command ~= "flight" or type(args) ~= "table" then return end
    if type(args.id) ~= "number" then return end
    local s = R.states[args.id]
    if not s or s.vehicle:isRemovedFromWorld() or s.vehicle:getId() ~= args.id then return end
    local p = getSpecificPlayer(0)
    if p and s.vehicle:isDriver(p) then return end          -- this game flies it: its own report
    local r = s.remote or {}
    r.armed = args.armed == true
    r.clear = r.armed and args.clear == true
    r.rpm = clamp(num(args.rpm), 0, 1)
    r.agl = clamp(num(args.agl), 0, 400)
    r.phase = (args.phase == "TAKEOFF" or args.phase == "AIRBORNE" or args.phase == "LANDING") and args.phase
        or "GROUNDED"
    r.at = getTimestampMs()
    s.remote = r
end
N._receive = receive

function N.onServerCommand(module, command, args)
    if N.off then return end
    local ok, err = pcall(receive, module, command, args)
    if not ok then
        N.off = true
        JVPBell47.log("NET ERROR, reports from other pilots switched off: " .. tostring(err))
    end
end

-- The latest report about an aircraft, while it is fresh.
function N.fresh(s, now)
    local r = s.remote
    if not r then return nil end
    if now - r.at > N.FRESH_MS or now < r.at then return nil end
    return r
end

Events.OnServerCommand.Add(N.onServerCommand)
Events.OnMainMenuEnter.Add(function() N.off, N.sentOnce = false, false end)

return N
