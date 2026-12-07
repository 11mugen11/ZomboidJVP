-- Carry look for the archery mod's compound bow when it is slung on the character.
--
-- That mod draws a bow attached to a hotbar slot with its own "<bow>_Back" model, sat on the
-- slot's body attachment point with no item-side correction. For the compound bow that leaves it
-- upright on the right shoulder blade, edge-on to the body (string toward the back), so it sticks
-- out from the character. This file adds item-side attachments to that one model script, so
-- nothing of the other mod is edited and nothing changes when it is not installed:
--   * on the back (vanilla Back slot, and the weapon pack's "Belt carry (back)" slot): flat against
--     the back, upright, on the left side; string toward the spine, stabilizer pointing out left.
--   * on the front (the weapon pack's "Belt carry (front)" slot): flat on the chest, slung
--     diagonally like a rifle, top cam by the left shoulder and the foot toward the right hip.
--
-- Backpacks: a worn bag with AttachmentReplacement = Bag moves the back slots to their "with bag"
-- points (vanilla "Rifle On Back with Bag", the weapon pack's "BritaBeltRifleBag"), and for the
-- vanilla one the archery mod swaps in a separate bow model set out on the pack. Brita's armor-pack
-- backpacks (BRITA_BAGS) are ignored: while one is worn the bow is drawn with JVP's own copy of the
-- back model (Base.JVPCompoundBowFlat, scripts/jvp_bow_carry_models.txt), whose "with bag"
-- attachments put it in exactly the same flat place as without a bag. Other backpacks keep the
-- archery mod's on-pack look.
--
-- Multiplayer: model scripts are client-side static data and this file runs on every client (it
-- ships with the mod everyone has). The archery mod picks each attached bow's model on every client
-- for every player and zombie it sees (Fletcher.syncAttachedSprites), and worn items are synced, so
-- the bag check below gives every client the same answer. Nothing is sent.
--
-- Maths (same method as JVPBeltFlashlight.lua):
--   item matrix = bone * bodyAttachment * itemAttachment * mesh (no inversion), rotate = JOML
--   rotateXYZ degrees. Solved offline in the STANDING pose: bones posed from Bob_Idle.X frame 0
--   (quaternions conjugated, D3D convention) and the body skinned with its SkinWeights. Do not use
--   the FrameTransformMatrix pose of MaleBody.x: it is not the skin's bind pose (bone * offset is
--   off by up to 0.14 on the spine), which is why v1-v3 stood off the back. Idle body (male):
--   back surface -0.09..-0.104, chest +0.037..+0.057, both near vertical from hip to shoulder.
--     back: upright, centre 0.69 up and 0.02 left, plane 0.12 behind, so the limbs sit ~0.01 off
--           the back (the bulky grip/sight block on the body side sinks into the torso, unseen).
--           String toward the spine, stabilizer out to the left. Female bodies sit ~0.03 deeper
--           (vanilla's female back point is further forward; the item side is shared).
--     back with bag: all on Bip01_BackPack like the plain points, so the item side cancels the bag
--           point and lands on the same pose (female within about 0.01).
--     front: 35 degrees from vertical, centred on the chest at 0.63 up, plane 0.08 in front, so the
--           limbs sit 0.01-0.02 off the chest evenly from top to bottom.
--   Bow mesh (FletcherCompound_Back.x): length axis (0.005, 0.870, -0.494), width axis
--   (0.989, 0.069, 0.132) with the stabilizer on +width, about 0.66 long.
--
-- Tuning: change the numbers below; each entry is the item-side attachment for one body point.

JVPBowCarry = JVPBowCarry or {}
local M = JVPBowCarry

M.BOW = "Fletcher.CompoundBow"
M.MODEL = "Fletcher.FletcherCompound_Back"   -- the archery mod's own back model
M.FLAT_MODEL = "Base.JVPCompoundBowFlat"     -- JVP copy, used while a Brita backpack is worn

-- id = the body attachment point's name (the item side must use the same name).
local BACK       = { offset = { -0.0101, 0.1517, 0.0516 },  rotate = { 48.65, -67.60, 89.35 } }
local BELT_BACK  = { offset = { -0.0253, 0.0701, 0.0293 },  rotate = { 82.16, 62.13, -126.60 } }
local BELT_FRONT = { offset = { -0.0004, 0.0943, 0.0032 },  rotate = { 8.72, -52.32, 66.21 } }
local BACK_BAG      = { offset = { 0.1359, 0.1024, 0.0395 },  rotate = { 39.97, 1.68, -8.39 } }
local BELT_BACK_BAG = { offset = { -0.0696, 0.1157, 0.0310 }, rotate = { 39.32, 8.07, -0.66 } }

M.ATTACHMENTS = {
    [M.MODEL] = {
        rifle_back = BACK,                     -- vanilla hotbar "Back" ("Rifle On Back")
        brita_belt_rifleback = BELT_BACK,      -- weapon pack hotbar "Belt carry (back)"
        brita_belt_riflefront = BELT_FRONT,    -- weapon pack hotbar "Belt carry (front)"
    },
    [M.FLAT_MODEL] = {
        rifle_back = BACK,
        brita_belt_rifleback = BELT_BACK,
        brita_belt_riflefront = BELT_FRONT,
        rifle_back_bag = BACK_BAG,             -- "Rifle On Back with Bag"
        brita_belt_riflebag = BELT_BACK_BAG,   -- "BritaBeltRifleBag"
    },
}

-- Brita's armor-pack backpacks (all AttachmentReplacement = Bag).
M.BRITA_BAGS = {
    ["Base.Bag_Sniper_Pack"] = true, ["Base.Bag_ARVN_Rucksack"] = true, ["Base.Bag_ST53_Set"] = true,
    ["Base.Bag_SCBA"] = true, ["Base.Bag_ZIP"] = true, ["Base.Bag_SSO"] = true, ["Base.Bag_Savotta"] = true,
    ["Base.Bag_Bush"] = true, ["Base.Bag_Hunting"] = true, ["Base.Bag_Radio_Pack"] = true,
    ["Base.Bag_Tactical_Alice"] = true, ["Base.Bag_Cat_Pack"] = true, ["Base.Bag_Robbie_Pack"] = true,
}

-- Add (or update in place, so re-running is harmless) one attachment on a model script.
local function setAttachment(modelScript, id, offset, rotate)
    local att = modelScript:getAttachmentById(id)
    if not att then
        att = modelScript:addAttachment(ModelAttachment.new(id))
    end
    att:getOffset():set(offset[1], offset[2], offset[3])
    att:getRotate():set(rotate[1], rotate[2], rotate[3])
end

function M.applyModels()
    if not getScriptManager or not ModelAttachment then return end
    local sm = getScriptManager()
    if not sm:getModelScript(M.MODEL) then return end -- archery mod not active
    for modelName, list in pairs(M.ATTACHMENTS) do
        local ms = sm:getModelScript(modelName)
        if ms then
            for id, a in pairs(list) do setAttachment(ms, id, a.offset, a.rotate) end
        end
    end
end

function M.wearsBritaBag(character)
    local worn = character and character.getWornItems and character:getWornItems()
    if not worn then return false end
    for i = 0, worn:size() - 1 do
        local it = worn:getItemByIndex(i)
        if it and M.BRITA_BAGS[it:getFullType()] then return true end
    end
    return false
end

-- Wrap the archery mod's model picker: while a Brita backpack is worn, its lookup tables name the
-- JVP flat model for the compound bow for the length of the call, so it sets that model and its own
-- "already right?" comparison stays stable (no model rebuild every pass). Client side only.
function M.hookPicker()
    local F = Fletcher
    if not (F and F.syncAttachedSprites and F.BACK_SPRITES and F.BACK_BAG_SPRITES) then return end
    if F.JVPBowCarryHooked then return end
    F.JVPBowCarryHooked = true
    local original = F.syncAttachedSprites
    F.syncAttachedSprites = function(character, held)
        local ok, brita = pcall(M.wearsBritaBag, character)
        if not (ok and brita) then return original(character, held) end
        local back, bag = F.BACK_SPRITES[M.BOW], F.BACK_BAG_SPRITES[M.BOW]
        F.BACK_SPRITES[M.BOW], F.BACK_BAG_SPRITES[M.BOW] = M.FLAT_MODEL, M.FLAT_MODEL
        local okCall, result = pcall(original, character, held)
        F.BACK_SPRITES[M.BOW], F.BACK_BAG_SPRITES[M.BOW] = back, bag
        if not okCall then error(result) end
        return result
    end
end

function M.apply()
    M.applyModels()
    M.hookPicker()
end

-- Scripts may not be loaded yet when this file runs, and they are reloaded with the world, so
-- apply now and again at boot / world init / game start (the archery mod's client picker exists by
-- game start).
M.apply()
Events.OnGameBoot.Add(M.apply)
Events.OnInitWorld.Add(M.apply)
Events.OnGameStart.Add(M.apply)
