-- Hunter MRAP gunner pose relay (see client/JVPHunterGunnerSync.lua): a gunner's client reports its
-- Military Tool Kit M2 pose; the server checks the sender is in the MRAP gunner seat (seat 1) and
-- forwards the pose to every client, which applies it to its copy of that player.

if not isServer() then return end

local MODULE = "JVPHunterGunner"
local SCRIPT = "Base.JVPHunterMRAP"
local SEAT = 1
local VALID = { ["360"] = true, ["045"] = true, ["090"] = true, ["135"] = true,
    ["180"] = true, ["225"] = true, ["270"] = true, ["315"] = true }

local function inGunnerSeat(player)
    local v = player and player:getVehicle()
    local script = v and v:getScript()
    return script ~= nil and script:getFullName() == SCRIPT and v:getSeat(player) == SEAT
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= MODULE or command ~= "pose" or not player then return end
    local pose = type(args) == "table" and args.pose or ""
    if not VALID[pose] or not inGunnerSeat(player) then pose = "" end
    local rot = type(args) == "table" and tonumber(args.rot) or nil
    if rot and (rot < 0 or rot >= 360) then rot = nil end
    sendServerCommand(MODULE, "pose", { id = player:getOnlineID(), pose = pose, rot = rot })
end)
