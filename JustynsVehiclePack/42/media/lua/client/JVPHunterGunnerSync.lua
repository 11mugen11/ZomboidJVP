-- Hunter MRAP: show the gunner's standing M2 pose to the OTHER players in multiplayer.
--
-- Why it was missing: the Military Tool Kit picks the gunner's pose by setting the local player's
-- animation variables (M2_045Anim ... M2_360Anim = "true"/"false") in its OnPlayerUpdate aim code.
-- Animation variables are not sent over the network (only the turret part's animation is, through
-- the tool kit's own turret_sync command), so on every other client the gunner kept the plain
-- seated passenger pose and sat sunk into the roof hatch below the gun.
--
-- What this does (multiplayer only; single player needs nothing):
--   * the gunner's own client reads which M2 pose variable is on, plus the turret's angle relative
--     to the MRAP, and sends them to the server when they change (and every 2 s as a heartbeat, so
--     players who arrive later catch up);
--   * the server (server/Vehicles/JVPHunterGunnerSyncServer.lua) checks the sender really is in the
--     MRAP gunner seat and relays it to every client;
--   * each other client sets the same pose variables on its copy of that player, every tick while
--     they stay in the gunner seat, and clears them when they leave.
-- Heading: the tool kit's poses turn the body by the turret's angle relative to the body heading.
-- The gunner's own client renders the body facing the MRAP's forward (JVPHunterGunner.lua), but
-- other clients see the heading the network sends, which is the aim direction while aiming. So the
-- remote pose is chosen relative to the heading the remote copy actually has:
--   pose angle = turret angle + (remote heading - MRAP heading), in the tool kit's angle convention
--   (getDirectionAngle degrees; turret world angle = vehicle angle - turret angle).
-- Aiming, that is ~0 (M2_360: the body already faces the gun); not aiming, it is the turret angle.

JVPHunter = JVPHunter or {}
local S = JVPHunter.GunnerSync or {}
JVPHunter.GunnerSync = S

S.MODULE = "JVPHunterGunner"
S.SCRIPT = "Base.JVPHunterMRAP"
S.SEAT = 1
S.POSES = { "360", "045", "090", "135", "180", "225", "270", "315" }
S.HEARTBEAT_MS = 2000
S.MIN_GAP_MS = 100
S.sent = S.sent or {}
S.remote = S.remote or {}

local function isMrap(v)
    local script = v and v:getScript()
    return script ~= nil and script:getFullName() == S.SCRIPT
end

local function gunnerVehicle(player)
    local v = player and player:getVehicle()
    if v and isMrap(v) and v:getSeat(player) == S.SEAT then return v end
    return nil
end

local function poseName(deg)
    local s = (math.floor((deg + 22.5) / 45) * 45) % 360
    if s == 0 then return "360" end
    return string.format("%03d", s)
end

local function poseAngle(pose)
    local n = tonumber(pose)
    if not n then return nil end
    return n % 360
end

-- the tool kit's vehicle heading (global calculateVehicleRotation), or nil if unavailable
local function vehicleRotation(v)
    if type(calculateVehicleRotation) ~= "function" then return nil end
    return calculateVehicleRotation(v:getAngleX(), v:getAngleY(), v:getAngleZ())
end

-- ---------------------------------------------------------------- gunner's own client: send
local function currentPose(player)
    for _, p in ipairs(S.POSES) do
        if player:getVariableString("M2_" .. p .. "Anim") == "true" then return p end
    end
    return ""
end

-- turret angle relative to the MRAP (tool kit: world angle = vehicle angle - turret angle)
local function turretRelative(v)
    local world = type(turretAngles) == "table" and turretAngles[v:getId()] or nil
    local vr = world and vehicleRotation(v)
    if not vr then return nil end
    return math.floor((vr - world + 720) % 360 + 0.5)
end

function S.localUpdate(player)
    if not isClient() or not player or not player:isLocalPlayer() then return end
    local v = gunnerVehicle(player)
    local pose = v and currentPose(player) or ""
    local rot = (v and pose ~= "") and turretRelative(v) or nil
    local key = player:getPlayerNum()
    local st = S.sent[key]
    if not st then
        st = { pose = "", rot = nil, at = 0 }
        S.sent[key] = st
    end
    local now = getTimestampMs()
    local changed = pose ~= st.pose
        or (rot and (not st.rot or math.abs(((rot - st.rot + 540) % 360) - 180) >= 5))
    local due = pose ~= "" and now - st.at >= S.HEARTBEAT_MS
    if (changed and now - st.at >= S.MIN_GAP_MS) or due or (pose == "" and st.pose ~= "") then
        sendClientCommand(player, S.MODULE, "pose", { pose = pose, rot = rot })
        st.pose, st.rot, st.at = pose, rot, now
    end
end

-- ----------------------------------------------------------- everyone else: apply to copies
local function setPose(p, pose)
    for _, name in ipairs(S.POSES) do
        p:setVariable("M2_" .. name .. "Anim", name == pose and "true" or "false")
    end
    if pose ~= "" then p:setVariable("M2_idle", "false") end
end

function S.remotePose(p, v, rec)
    local rel = rec.rot or poseAngle(rec.pose)
    if not rel then return rec.pose end
    local vr = vehicleRotation(v)
    if not vr then return rec.pose end
    local heading = (p:getDirectionAngle() + 720) % 360
    return poseName((rel + heading - vr + 720) % 360)
end

function S.onServerCommand(module, command, args)
    if module ~= S.MODULE or command ~= "pose" or type(args) ~= "table" then return end
    local id = tonumber(args.id)
    if not id then return end
    local p = getPlayerByOnlineID(id)
    if p and p:isLocalPlayer() then return end
    local pose = type(args.pose) == "string" and args.pose or ""
    if pose == "" then
        S.remote[id] = nil
        if p then setPose(p, "") end
        return
    end
    S.remote[id] = { pose = pose, rot = tonumber(args.rot), shown = nil }
end

function S.tick()
    for id, rec in pairs(S.remote) do
        local p = getPlayerByOnlineID(id)
        if not p or p:isLocalPlayer() then
            S.remote[id] = nil
        else
            local v = gunnerVehicle(p)
            if not v then
                setPose(p, "")
                S.remote[id] = nil
            else
                local pose = S.remotePose(p, v, rec)
                -- re-assert every tick: a remote copy can be rebuilt (re-entering view, respawn)
                setPose(p, pose)
                rec.shown = pose
            end
        end
    end
end

local warned = false
local function guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not warned then
        warned = true
        print("[JVPHunter] gunner sync: " .. tostring(err))
    end
end

if S._onPlayerUpdate then Events.OnPlayerUpdate.Remove(S._onPlayerUpdate) end
S._onPlayerUpdate = function(player) guard(S.localUpdate, player) end
Events.OnPlayerUpdate.Add(S._onPlayerUpdate)

if S._onServerCommand then Events.OnServerCommand.Remove(S._onServerCommand) end
S._onServerCommand = function(module, command, args) guard(S.onServerCommand, module, command, args) end
Events.OnServerCommand.Add(S._onServerCommand)

if S._onTick then Events.OnTick.Remove(S._onTick) end
S._onTick = function() if isClient() then guard(S.tick) end end
Events.OnTick.Add(S._onTick)
