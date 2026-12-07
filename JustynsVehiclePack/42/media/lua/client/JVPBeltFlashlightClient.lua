-- Belt-mounted flashlights, client side (see shared/JVPBeltFlashlight.lua for the overview).
--   1. Belt Left / Belt Right hotbar slots accept every vanilla flashlight.
--   2. Angle-head flashlights keep fitting every slot that accepts vanilla "Webbing" items.
--   3. Switching a belt light on/off swaps its model to the lit/unlit texture right away.
-- Using it: wear a belt, right-click a flashlight > Attach > Belt Left/Right, then press that hotbar
-- slot's number key (or use the light-source radial menu / inventory "Turn On") to switch it on.
require "Hotbar/ISHotbarAttachDefinition"
require "JVPBeltFlashlight"

local M = JVPBeltLight

local BELT_SLOTS = {
    SmallBeltLeft = M.LOCATION_LEFT,
    SmallBeltRight = M.LOCATION_RIGHT,
}

local function patchAttachments(attachments, slotType)
    if type(attachments) ~= "table" then return end
    local beltLocation = slotType and BELT_SLOTS[slotType]
    if beltLocation then
        attachments[M.TYPE_STRAIGHT] = beltLocation
        attachments[M.TYPE_ANGLE] = beltLocation
    elseif attachments.Webbing and not attachments[M.TYPE_ANGLE] then
        -- Vanilla webbing slots and any mod's slot that takes angle-heads by their old type.
        attachments[M.TYPE_ANGLE] = attachments.Webbing
    end
end

-- Re-run at boot / world init so slot definitions added by mods loaded after this one are covered.
function M.applyHotbarDefinitions()
    for _, def in ipairs(ISHotbarAttachDefinition) do
        patchAttachments(def.attachments, def.type)
    end
    if type(ISHotbarAttachDefinition.replacements) == "table" then
        for _, rep in ipairs(ISHotbarAttachDefinition.replacements) do
            if type(rep.replacement) == "table" and rep.replacement.Webbing and not rep.replacement[M.TYPE_ANGLE] then
                rep.replacement[M.TYPE_ANGLE] = rep.replacement.Webbing
            end
        end
    end
end

M.applyHotbarDefinitions()
Events.OnGameBoot.Add(M.applyHotbarDefinitions)
Events.OnInitWorld.Add(M.applyHotbarDefinitions)

-- Flashlights created before the item scripts were patched (normally none) get the new type here.
local function fixPlayerItems(playerIndex, player)
    if not player then return end
    local found = player:getInventory():getAllEvalRecurse(function(item)
        return M.ITEMS[item:getFullType()] ~= nil
    end, ArrayList.new())
    for i = 0, found:size() - 1 do
        M.fixItemInstance(found:get(i))
    end
end
Events.OnCreatePlayer.Add(fixPlayerItems)

-- Attached items only rebuild their model when the attachment changes, so a belt light switched on
-- would keep its unlit texture. Watch the on/off state of attached lights (local and remote players,
-- remote changes arrive via vanilla syncItemActivated) and refresh the equipped models on a change.
local lastState = {}   -- player online/local key -> signature of attached lit items
local tick = 0

local function attachedLightSignature(player)
    local attached = player:getAttachedItems()
    if not attached then return "" end
    local sig = ""
    for i = 0, attached:size() - 1 do
        local entry = attached:get(i)
        local item = entry and entry:getItem()
        if item and item:canEmitLight() and item:canBeActivated() then
            sig = sig .. tostring(item:getID()) .. (item:isActivated() and "+" or "-")
        end
    end
    return sig
end

local function checkPlayer(key, player)
    if not player then return end
    local sig = attachedLightSignature(player)
    local prev = lastState[key]
    if prev ~= nil and prev ~= sig then
        player:resetEquippedHandsModels()
    end
    lastState[key] = sig
end

-- Multiplayer: attaching sends the whole item (id + on/off) to the server and nearby clients, and
-- vanilla syncItemActivated relays on/off changes, which remote clients resolve among the player's
-- attached items by id (SyncItemActivatedPacket.getItem). Those relays only reach clients near the
-- player at that moment, so someone arriving later could see a stale state. Re-send each attached
-- light's state every few seconds; the receiving side changes nothing (and plays no sound) when the
-- state already matches.
local RESYNC_MS = 10000
local nextResync = 0

local function resyncAttachedLights(player)
    local attached = player:getAttachedItems()
    if not attached then return end
    for i = 0, attached:size() - 1 do
        local entry = attached:get(i)
        local item = entry and entry:getItem()
        if item and item:canEmitLight() and item:canBeActivated() then
            syncItemActivated(player, item)
        end
    end
end

local function onTick()
    tick = tick + 1
    if tick < 10 then return end
    tick = 0
    local resync = false
    if isClient() then
        local now = getTimestampMs()
        if now >= nextResync then
            nextResync = now + RESYNC_MS
            resync = true
        end
    end
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        checkPlayer("local" .. i, player)
        if resync and player and not player:isDead() then
            resyncAttachedLights(player)
        end
    end
    if isClient() then
        local online = getOnlinePlayers()
        if online then
            for i = 0, online:size() - 1 do
                local p = online:get(i)
                if p and not p:isLocalPlayer() then
                    checkPlayer("online" .. tostring(p:getOnlineID()), p)
                end
            end
        end
    end
end
Events.OnTick.Add(onTick)
