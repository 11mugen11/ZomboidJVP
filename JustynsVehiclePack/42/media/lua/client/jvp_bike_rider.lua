require "jvp_bike_bikes"
require "Vehicles/TimedActions/ISEnterVehicle"
require "Vehicles/TimedActions/ISExitVehicle"
require "Vehicles/TimedActions/ISStopVehicle"
require "Vehicles/TimedActions/ISPathFindAction"
require "Vehicles/TimedActions/ISHotwireVehicle"
require "Vehicles/ISUI/ISVehicleMenu"
require "jvp_bike_settling"
JVPBike = JVPBike or {}
if JVPBike.Rider then return JVPBike.Rider end
local R = {}; JVPBike.Rider = R
local mounted, anchored, lastSide = setmetatable({}, {__mode="k"}), setmetatable({}, {__mode="k"}), setmetatable({}, {__mode="k"})
function R.IsBike(v)
    local s = v and v:getScript()
    return s and JVPBike.Bikes.IsNormal(s:getFullName())
end
function R.Prime(c, v, seat)
    seat = seat or v:getSeat(c)
    if seat < 0 then return end
    if mounted[c] == nil then mounted[c] = c:isHideWeaponModel() end
    local driverPose = "TENERE0"
    c:setVariable("JVP_BIKEType", seat == 0 and driverPose or "BIKEP")
    c:setVariable("JVP_BIKEPassenger", v:getCharacter(seat == 0 and 1 or 0) and "stop" or "none")
    local speed = v:getCurrentSpeedKmHour()
    c:setVariable("JVP_BIKEMotion", speed > 1 and "forward" or speed < -1 and "backward" or "stop")
    c:setHideWeaponModel(true)
end
function R.Clear(c)
    anchored[c] = nil
    if mounted[c] == nil then return end
    for _, k in ipairs({"JVP_BIKEType", "JVP_BIKEPassenger", "JVP_BIKEMotion", "JVP_BIKESide"}) do c:clearVariable(k) end
    c:setHideWeaponModel(mounted[c]); mounted[c] = nil
end
-- Custom animation variables are client-local. Rebuild them for observed riders
-- from the replicated vehicle/seat, including players already seated on join.
function R.UpdateRemote(c)
    local v = c:getVehicle()
    if not R.IsBike(v) then R.Clear(c); return end
    local seat = v:getSeat(c)
    if seat < 0 then R.Clear(c); return end
    R.Prime(c, v, seat)
    if c:getVariableString("bEnteringVehicle") == "true" or c:getVariableString("bExitingVehicle") == "true" then return end
    -- Network updates may replace the observer's passenger offset. Restore the
    -- script's seat locally; only the owning player transmits seat positions.
    v:setCharacterPosition(c, seat, "inside")
end
function R.UpdateRemotePlayers()
    if not isClient() then return end
    local players = getOnlinePlayers()
    if not players then return end
    for i = 0, players:size() - 1 do
        local c = players:get(i)
        if c and not c:isLocalPlayer() then R.UpdateRemote(c) end
    end
    for c in pairs(mounted) do
        if not c:isLocalPlayer() and not R.IsBike(c:getVehicle()) then R.Clear(c) end
    end
end
function R.Update(c)
    if not c then return end
    if not c:isLocalPlayer() then R.UpdateRemote(c); return end
    local v = c:getVehicle()
    if not R.IsBike(v) then R.Clear(c); return end
    JVPBike.Settling.DriverUpdate(v, c)
    if c:getVariableString("bEnteringVehicle") == "true" or c:getVariableString("bExitingVehicle") == "true" then return end
    local seat = v:getSeat(c); R.Prime(c, v, seat)
    local prev = anchored[c]
    if seat >= 0 and (not prev or prev.vehicle ~= v or prev.seat ~= seat) then
        v:setCharacterPosition(c, seat, "inside"); v:transmitCharacterPosition(seat, "inside")
        anchored[c] = {vehicle=v, seat=seat}
    end
end
function R.NearestSide(c, v, seat)
    local p, dist = Vector3f.new(), {}
    for _, side in ipairs({"left", "right"}) do
        v:getPassengerPositionWorldPos(v:getPassengerPosition(seat, side == "right" and "outside2" or "outside"), p)
        dist[side] = (c:getX()-p:x())^2 + (c:getY()-p:y())^2
    end
    return dist.right < dist.left and "right" or "left"
end
-- Both entrances are inside vanilla's two-metre outside2 shortcut. Select the
-- nearest side, then retain native installed/occupied/obstructed-seat checks.
local oldOnEnter = ISVehicleMenu.onEnter
function ISVehicleMenu.onEnter(c, v, seat)
    if not R.IsBike(v) or v:isSeatOccupied(seat) then return oldOnEnter(c, v, seat) end
    if isShiftKeyDown() and seat ~= 0 then seat = 0 end
    if v:isSeatOccupied(seat) then return oldOnEnter(c, v, seat) end
    local menu = getPlayerRadialMenu(c:getPlayerNum())
    if menu and menu:isReallyVisible() then menu:undisplay() end
    if R.NearestSide(c, v, seat) == "right" then return ISVehicleMenu.processEnter2(c, v, seat) end
    return ISVehicleMenu.processEnter(c, v, seat)
end
local function queueEntry(c, v, seat, right)
    local slot = seat == 0 and "Front" or "Rear"
    ISTimedActionQueue.add(ISPathFindAction:pathToVehicleArea(c, v, "Seat"..slot..(right and "Right" or "Left")))
    local a = ISEnterVehicle:new(c, v, seat)
    a.jvpBikeSide = right and "right" or "left"; a.jvpBikeOutside = right and "outside2" or "outside"
    ISTimedActionQueue.add(a)
end
local oldAux, oldAux2 = ISVehicleMenu.onEnterAux, ISVehicleMenu.onEnterAux2
function ISVehicleMenu.onEnterAux(c, v, seat)
    if R.IsBike(v) then return queueEntry(c, v, seat, false) end
    return oldAux(c, v, seat)
end
function ISVehicleMenu.onEnterAux2(c, v, seat)
    if R.IsBike(v) then return queueEntry(c, v, seat, true) end
    return oldAux2(c, v, seat)
end
local enterStart, enterUpdate = ISEnterVehicle.start, ISEnterVehicle.update
local enterPerform, enterStop = ISEnterVehicle.perform, ISEnterVehicle.stop
local function releaseTransition(action, entering)
    -- Release ONLY this transition's action flag, before the native perform
    -- starts the next queued action. Do not clear a character-wide lock or
    -- cancel an unrelated repair, hotwire or inventory action.
    if action.action then action.action:setBlockMovementEtc(false) end
    action.character:clearVariable(entering and "bEnteringVehicle" or "bExitingVehicle")
    action.character:clearVariable(entering and "EnterAnimationFinished" or "ExitAnimationFinished")
end
function ISEnterVehicle:start()
    if R.IsBike(self.vehicle) then
        anchored[self.character] = nil
        self.jvpBikeSide = self.jvpBikeSide or R.NearestSide(self.character, self.vehicle, self.seat)
        self.jvpBikeOutside = self.jvpBikeSide == "right" and "outside2" or "outside"
        R.Prime(self.character, self.vehicle, self.seat)
        self.character:setVariable("JVP_BIKESide", self.jvpBikeSide); self.jvpBikeStart = getTimestampMs()
    end
    local result = enterStart(self)
    if self.jvpBikeStart and self.vehicle:getCharacter(self.seat) == self.character then
        self.vehicle:setCharacterPosition(self.character, self.seat, self.jvpBikeOutside)
        self.vehicle:transmitCharacterPosition(self.seat, self.jvpBikeOutside)
    end
    return result
end
function ISEnterVehicle:update()
    if self.jvpBikeStart then
        if self.vehicle:getCharacter(self.seat) ~= self.character then self:forceStop(); return end
        if getTimestampMs()-self.jvpBikeStart > 5000 then self.character:setVariable("EnterAnimationFinished", "true") end
        local done = self.character:getVariableString("EnterAnimationFinished") == "true"
        self.vehicle:setCharacterPosition(self.character, self.seat, done and "inside" or self.jvpBikeOutside)
    end
    return enterUpdate(self)
end
function ISEnterVehicle:perform()
    if self.jvpBikeStart then
        releaseTransition(self, true)
        JVPBike.Settling.ReleaseExit(self.vehicle)
    end
    local result = enterPerform(self)
    if self.jvpBikeStart then
        lastSide[self.character] = {vehicle=self.vehicle, seat=self.seat, side=self.jvpBikeSide}
        R.Prime(self.character, self.vehicle, self.seat); self.jvpBikeStart = nil
    end
    return result
end
function ISEnterVehicle:stop()
    local ours = self.jvpBikeStart ~= nil
    if ours then releaseTransition(self, true); JVPBike.Settling.ReleaseExit(self.vehicle) end
    local result = enterStop(self)
    if ours then R.Clear(self.character); self.jvpBikeStart = nil end
    return result
end
function R.ExitBlocked(c, v, seat, side)
    if side == "right" then return v:isExitBlocked2(seat) end
    return v:isExitBlocked(c, seat)
end
-- Wait for the real native stopped condition before starting the existing
-- dismount animation. Small rollback can otherwise invalidate ISExitVehicle
-- between the click and the first animation tick.
local StopForExit = ISStopVehicle:derive("ISBikeStopForExit")
function StopForExit:isValid()
    return self.character:getVehicle() == self.jvpBikeVehicle
        and self.jvpBikeVehicle:isDriver(self.character)
end
function StopForExit:start()
    self.jvpBikeStarted = getTimestampMs()
    self.jvpBikeVehicle:setForceBrake()
    JVPBike.Settling.PrepareExit(self.jvpBikeVehicle)
end
function StopForExit:update()
    local v, now = self.jvpBikeVehicle, getTimestampMs()
    if JVPBike.Settling.HasDriveInput(v) then self:forceStop(); return end
    v:setForceBrake()
    JVPBike.Settling.UpdateVehicle(v, now, true)
    if v:isStopped() then
        self.jvpBikeStoppedSince = self.jvpBikeStoppedSince or now
        if JVPBike.Settling.IsHeld(v) or now - self.jvpBikeStoppedSince >= 1000 then
            self:forceComplete(); return
        end
    else self.jvpBikeStoppedSince = nil end
    if now - self.jvpBikeStarted > 15000 then self:forceStop() end
end
function StopForExit:stop()
    JVPBike.Settling.ReleaseExit(self.jvpBikeVehicle)
    self.jvpBikeVehicle:updateHasExtendOffsetForExitEnd(self.character)
    ISBaseTimedAction.stop(self)
end
function StopForExit:new(c, v)
    local a = ISStopVehicle.new(self, c)
    a.jvpBikeVehicle = v
    a.stopOnAim = false
    return a
end
function R.RequestExit(c, side)
    local v = c and c:getVehicle()
    if not R.IsBike(v) or c:isBlockMovement() then return end
    local seat, explicit = v:getSeat(c), side ~= nil
    if not side then
        local prev = lastSide[c]
        side = prev and prev.vehicle == v and prev.seat == seat and prev.side or (seat == 0 and "left" or "right")
    end
    v:updateHasExtendOffsetForExit(c)
    if R.ExitBlocked(c, v, seat, side) and not explicit then side = side == "left" and "right" or "left" end
    if R.ExitBlocked(c, v, seat, side) then
        HaloTextHelper.addBadText(c, getText("IGUI_Bike_ExitBlocked")); v:updateHasExtendOffsetForExitEnd(c); return
    end
    if seat ~= 0 and not v:isStopped() then
        HaloTextHelper.addBadText(c, getText("IGUI_PlayerText_CanNotExitFromMovingCar")); v:updateHasExtendOffsetForExitEnd(c); return
    end
    v:setForceBrake(); JVPBike.Settling.PrepareExit(v)
    if seat == 0 and (not JVPBike.Settling.IsHeld(v) or not v:isStopped()) then
        ISTimedActionQueue.add(StopForExit:new(c, v))
    end
    local menu = getPlayerRadialMenu(c:getPlayerNum())
    if menu and menu:isReallyVisible() then menu:undisplay() end
    local a = ISExitVehicle:new(c); a.jvpBikeSide, a.jvpBikeSeat = side, seat; ISTimedActionQueue.add(a)
end
local oldExit = ISVehicleMenu.onExit
function ISVehicleMenu.onExit(c, seat)
    if R.IsBike(c and c:getVehicle()) then return R.RequestExit(c) end
    return oldExit(c, seat)
end
local exitStart, exitUpdate, exitValid = ISExitVehicle.start, ISExitVehicle.update, ISExitVehicle.isValid
local exitPerform, exitStop = ISExitVehicle.perform, ISExitVehicle.stop
function ISExitVehicle:isValid()
    if not exitValid(self) then return false end
    if self.jvpBikeSide and R.IsBike(self.vehicle) then return not R.ExitBlocked(self.character, self.vehicle, self.jvpBikeSeat, self.jvpBikeSide) end
    return true
end
function ISExitVehicle:start()
    local v = self.character:getVehicle()
    if R.IsBike(v) then
        self.jvpBikeSeat = v:getSeat(self.character)
        self.jvpBikeSide = self.jvpBikeSide or (self.jvpBikeSeat == 0 and "left" or "right")
        self.jvpBikeVehicle = v; R.Prime(self.character, v, self.jvpBikeSeat)
        self.character:setVariable("JVP_BIKESide", self.jvpBikeSide); self.jvpBikeStart = getTimestampMs(); v:setForceBrake()
    end
    return exitStart(self)
end
function ISExitVehicle:update()
    if self.jvpBikeStart then
        local v = self.character:getVehicle()
        if not R.IsBike(v) then self:forceStop(); return end
        v:setForceBrake()
        if getTimestampMs()-self.jvpBikeStart > 5000 then self.character:setVariable("ExitAnimationFinished", "true") end
    end
    return exitUpdate(self)
end
function ISExitVehicle:perform()
    local v, seat, side = self.jvpBikeVehicle, self.jvpBikeSeat, self.jvpBikeSide
    if v then releaseTransition(self, false) end
    local result = exitPerform(self)
    if v then
        JVPBike.Settling.FinishExit(v)
        v:setCharacterPosition(self.character, seat, side == "right" and "outside2" or "outside")
        R.Clear(self.character); self.jvpBikeStart = nil
    end
    return result
end
function ISExitVehicle:stop()
    if self.jvpBikeVehicle then
        releaseTransition(self, false)
        JVPBike.Settling.ReleaseExit(self.jvpBikeVehicle)
    end
    local result = exitStop(self)
    if self.jvpBikeVehicle then
        self.jvpBikeVehicle:updateHasExtendOffsetForExitEnd(self.character)
        self.jvpBikeStart = nil; R.Update(self.character)
    end
    return result
end
-- Use the actual native timed action, including server complete()/tryHotwire().
-- Do not cancel it when the player looks around on an open vehicle.
local hotwireNew = ISHotwireVehicle.new
-- Parameter named `character` as in vanilla: B42 rebuilds networked timed actions on the
-- server from the fields named by new()'s parameters (see jvp_bike_drive.lua).
function ISHotwireVehicle:new(character)
    local a = hotwireNew(self, character)
    if R.IsBike(character:getVehicle()) then a.stopOnAim = false end
    return a
end
function R.CanHotwire(c, v)
    return v:isDriver(c) and not v:isHotwired() and not v:isEngineStarted() and not v:isEngineRunning()
        and not SandboxVars.VehicleEasyUse and not v:isKeysInIgnition() and not c:getInventory():haveThisKeyId(v:getKeyId())
end
local radial = ISVehicleMenu.showRadialMenu
function ISVehicleMenu.showRadialMenu(c)
    local result = radial(c); local v = c and c:getVehicle()
    if not R.IsBike(v) then return result end
    local menu = getPlayerRadialMenu(c:getPlayerNum())
    if not menu or not menu:isReallyVisible() then return result end
    local texture = getTexture("media/ui/vehicles/vehicle_exit.png")
    menu:addSlice(getText("IGUI_Bike_ExitLeft"), texture, R.RequestExit, c, "left")
    menu:addSlice(getText("IGUI_Bike_ExitRight"), texture, R.RequestExit, c, "right")
    if R.CanHotwire(c, v) then
        local found = false
        for _, s in ipairs(menu.slices or {}) do
            if s.text == getText("ContextMenu_VehicleHotwire") or s.text == getText("ContextMenu_VehicleHotwireSkill") then found = true end
        end
        if not found then
            local skilled = (c:getPerkLevel(Perks.Electricity) >= 1 and c:getPerkLevel(Perks.Mechanics) >= 2) or c:hasTrait(CharacterTrait.BURGLAR)
            menu:addSlice(getText(skilled and "ContextMenu_VehicleHotwire" or "ContextMenu_VehicleHotwireSkill"), getTexture("media/ui/vehicles/vehicle_ignitionON.png"), skilled and ISVehicleMenu.onHotwire or nil, c)
        end
    end
    return result
end
Events.OnPlayerUpdate.Add(R.Update)
Events.OnTick.Add(R.UpdateRemotePlayers)
Events.OnCreatePlayer.Add(function(index, c) R.Update(c) end)
Events.OnEnterVehicle.Add(R.Update)
Events.OnExitVehicle.Add(function(c) if c then R.Clear(c) end end)
Events.OnRefreshInventoryWindowContainers.Add(function(page, stage)
    if stage ~= "buttonsAdded" or not page or not page.backpacks or #page.backpacks > 0 then return end
    local c = getSpecificPlayer(page.player); local v = c and c:getVehicle()
    if not R.IsBike(v) then return end
    local part = v:getPartById("BikeCaseFrontLeft"); local container = part and part:getItemContainer()
    if container then
        local title = getText("IGUI_VehiclePartBikeCaseFrontLeft")
        local button = page:addContainerButton(container, nil, title, title)
        if button and page.inventoryPane then page.inventoryPane.inventory = container end
    end
end)
return R
