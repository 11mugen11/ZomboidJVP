-- Hunter MRAP: keep the gunner's body lined up with the M2 turret while aiming.
-- Each frame IsoPlayer.updateInternal2 fires OnPlayerUpdate, THEN runs updateWhileInVehicle, which
--   1. when NOT aiming, resets the passenger's facing to the vehicle's forward;
--   2. copies the facing into the animation player (AnimationPlayer.setTargetAndCurrentDirection),
--      which is the body's rendered heading;
--   3. when aiming, recomputes the facing from the mouse (setAngleFromAim).
-- The Military Tool Kit reads that facing as its aim direction in OnPlayerUpdate, and its eight M2
-- poses turn the body by the turret's angle relative to the VEHICLE. Not aiming, the heading is the
-- vehicle's forward and the pose is right; while aiming, the heading followed the mouse and the pose
-- turned the body a second time, so the gunner faced the wrong way until aiming stopped.
-- Here, for the MRAP gunner (seat 1) while right mouse is held, the facing is set back to the
-- vehicle's forward AFTER the tool kit has read it (this handler is added after the tool kit's, a
-- required mod loading first): step 2 then renders the body vehicle-relative, exactly as when not
-- aiming, and step 3 restores the mouse aim for the tool kit's next read. The tool kit's own pose
-- choice is left alone. Single and multiplayer: OnPlayerUpdate fires for local players only.

JVPHunter = JVPHunter or {}
local G = JVPHunter.Gunner or {}
JVPHunter.Gunner = G

G.SCRIPT = "Base.JVPHunterMRAP"
G.SEAT = 1

function G.update(player)
    if not player or not isMouseButtonDown(1) then return end
    local v = player:getVehicle()
    if not v or v:getSeat(player) ~= G.SEAT then return end
    local script = v:getScript()
    if not script or script:getFullName() ~= G.SCRIPT then return end
    G.fwd = G.fwd or Vector3f.new()
    local f = v:getForwardVector(G.fwd)
    player:setForwardDirection(f:x(), f:z())
end

if G._hook then Events.OnPlayerUpdate.Remove(G._hook) end
G._hook = function(player)
    local ok, err = pcall(G.update, player)
    if not ok and not G.warned then
        G.warned = true
        print("[JVPHunter] gunner: " .. tostring(err))
    end
end
Events.OnPlayerUpdate.Add(G._hook)
