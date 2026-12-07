require "Cessna172/C172Variants"
require "Cessna172/C172Parking"
require "Cessna172/C172Util"
-- Floatplane, server side. On the water the aircraft is moved by the client flying it
-- (client/Cessna172/C172Floatplane.lua); the server only has to keep one that nobody is flying
-- from being simulated in the middle of the water's collision blocks. That is the parking brake's
-- job, and normally the pilot's client asks for it through the brake's own command. This covers the
-- pilot who left the controls before it was set: the client says so, and the server anchors it.
local function onClientCommand(module, command, player, args)
    if module ~= "cessna172" or command ~= "floatAnchor" or type(args) ~= "table" then return end
    local v = getVehicleById(args.vehicleId)
    if not (v and player and C172Variants.isFloat(v)) then return end
    if v:getDriver() ~= nil then return end
    local dx, dy = player:getX() - v:getX(), player:getY() - v:getY()
    if dx * dx + dy * dy > 64 then return end
    C172Util.setFlightState(v, 0, "GROUND")
    if not C172Parking.isParked(v) then C172Parking.set(v, true, true) end
end
Events.OnClientCommand.Add(onClientCommand)
