require "Vehicles/ISVehicleTrailerUtils"
require "Vehicles/ISUI/ISVehicleMenu"
require "JVPMilitaryTrailers"

-- Attach / detach walking for the Hunter MRAP and the olive military trailers.
-- Vanilla (ISVehicleTrailerUtils.walkToTrailer) stands the player beside a back (or front) corner
-- of the vehicle whose menu was used (BaseVehicle.getPlayerTrailerLocalPos: half the extents
-- + 0.35 m out, at the body box end, not at the hitch) and only accepts a side when
-- PolygonalMap2.lineClearCollide from there to the hitch is clear. The MRAP's body box is 5.3 m
-- long and its hitch sits just behind it, so the trailer backed up to it blocks both lines and
-- vanilla says "Can't find a way to the trailer". For these vehicles, when both sides fail that
-- line test, walk to the same corner spots anyway (the path finder still refuses unreachable
-- ones) and run the attach/detach from there; ISAttachTrailerToVehicle has no distance check.

local T = JVPMilitaryTrailers
local MRAP = "Base.JVPHunterMRAP"

local function involved(vehicle)
    if not vehicle then return false end
    local script = vehicle:getScript()
    if script and script:getFullName() == MRAP then return true end
    if T.isTrailer(vehicle) then return true end
    local other = vehicle:getVehicleTowing() or vehicle:getVehicleTowedBy()
    return other ~= nil and (T.isTrailer(other) or (other:getScript() and other:getScript():getFullName() == MRAP))
end

local original = ISVehicleTrailerUtils.walkToTrailer

function ISVehicleTrailerUtils.walkToTrailer(playerObj, vehicle, attachment, nextAction)
    if ISVehicleMechanics.cheat or not involved(vehicle) then
        return original(playerObj, vehicle, attachment, nextAction)
    end
    if vehicle:getPlayerTrailerWorldPos(attachment, true, Vector3f.new())
        or vehicle:getPlayerTrailerWorldPos(attachment, false, Vector3f.new()) then
        return original(playerObj, vehicle, attachment, nextAction)
    end
    local locations = {}
    local z = math.floor(vehicle:getZ())
    for _, left in ipairs({ true, false }) do
        local lp = vehicle:getPlayerTrailerLocalPos(attachment, left, Vector3f.new())
        if lp then
            local wp = vehicle:getWorldPos(lp:x(), lp:y(), lp:z(), Vector3f.new())
            table.insert(locations, wp:x())
            table.insert(locations, wp:y())
            table.insert(locations, z)
        end
    end
    if #locations == 0 then
        return original(playerObj, vehicle, attachment, nextAction)
    end
    local action = ISPathFindAction:pathToNearest(playerObj, locations)
    action:setOnFail(ISVehicleTrailerUtils.onTrailerPathFail, playerObj)
    ISTimedActionQueue.add(action)
    if nextAction then
        ISTimedActionQueue.add(nextAction)
    end
    return true
end
