-- Belt-mounted flashlights: every vanilla flashlight can be attached to a belt slot (Belt Left /
-- Belt Right on the hotbar) and switched on there for hands-free light.
--
-- How it works (engine facts, B42.21):
--   * IsoGameCharacter.getActiveLightItems already counts ATTACHED items that are switched on, and the
--     light cone follows the character's forward direction, so a lit flashlight on the belt lights the
--     way ahead with the same range/strength as in the hand. Battery drain also runs for attached items
--     (DrainableComboItem.update checks isHandItem OR isAttachedItem).
--   * Vanilla already toggles an attached, activatable item when its hotbar key is pressed
--     (ISHotbar:activateSlot), and the light-source radial menu / inventory "Turn On" work too.
--   * What was missing: the flashlights had no AttachmentType a belt slot accepts, and no model
--     attachment points to hang them on the hip facing forward. This file adds both.
--
-- Model placement maths (verified against the vanilla angle-head flashlight on webbing, whose lens
-- comes out pointing forward with the same calculation):
--   item matrix = bone(Bip01_Pelvis) * bodyAttachment * itemAttachment * mesh   (no inversion;
--   ModelInstanceRenderData.invertAttachmentSelfTransform is false), rotate = JOML rotateXYZ degrees.
--   Bip01_Pelvis axes: +X up, +Y character's left, +Z forward. .x meshes load in their authored axes.
--   The body attachment (rotate 180 0 -90) gives a "belt frame": local -Z = forward, +Y = up, +X = left.
--   Straight flashlight meshes have the lens at mesh +Y, so they use item rotate -90 0 0; the angle-head
--   mesh already has its lens at mesh -Z and its body along +Y, so it uses no rotation.
--
-- Tuning: if a light sits too close to / too far from the body, change BODY_MOUNT or the item's
-- `out` (sideways distance from the mount), `alongY` / `alongZ` (which point of the mesh sits on the mount).

JVPBeltLight = JVPBeltLight or {}
local M = JVPBeltLight

-- AttachmentType values. Straight flashlights get their own type; angle-heads get one too so the
-- client can keep every slot that accepts vanilla "Webbing" accepting them (see the client file).
M.TYPE_STRAIGHT = "JVPFlashlight"
M.TYPE_ANGLE = "JVPAngleLight"

-- Attached locations (group "Human") and the matching model attachment names.
M.LOCATION_LEFT = "JVP Flashlight Belt Left"
M.LOCATION_RIGHT = "JVP Flashlight Belt Right"
M.ATTACH_LEFT = "jvp_flashlight_belt_left"
M.ATTACH_RIGHT = "jvp_flashlight_belt_right"

-- Character-side mount, in Bip01_Pelvis space (x = up, y = left, z = forward), model units.
-- Side of the hip at belt height, just outside the body mesh (hip half-width ~0.094 at fwd 0).
-- v1: fwd 0.025 sat the lights in front of the hip in game; now centred on the hip side like the
-- vanilla walkie/belt items (walkie_belt_right is at fwd -0.003).
local BODY_MODELS = { "FemaleBody", "MaleBody" }
local BODY_MOUNT = {
    bone = "Bip01_Pelvis",
    rotate = { 180.0, 0.0, -90.0 },
    left = { 0.03, 0.09, -0.005 },
    right = { 0.03, -0.09, -0.005 },
}

-- Every vanilla flashlight. `models` = its StaticModel and StaticModelOn (attached items draw the On
-- model while lit). Fit values are from the meshes' vertex bounds:
--   alongY / alongZ = mesh point placed on the mount, out = sideways distance away from the hip.
M.ITEMS = {
    ["Base.HandTorch"] = { kind = "straight", models = { "HandTorch", "HandTorchOn" },
        alongY = 0.03, alongZ = 0.0, out = 0.038 },
    -- The big lantern-style torch hangs from its handle (mesh origin), body below.
    ["Base.Torch"] = { kind = "straight", models = { "FlashLight", "FlashLightOn" },
        alongY = 0.0, alongZ = 0.0, out = 0.062 },
    ["Base.PenLight"] = { kind = "straight", models = { "PenLight_Hand", "PenLight_HandOn" },
        alongY = 0.025, alongZ = 0.0, out = 0.018 },
    ["Base.Flashlight_Crafted"] = { kind = "straight", models = { "FlashLight_Improvised", "FlashLight_ImprovisedOn" },
        alongY = 0.06, alongZ = 0.003, out = 0.052 },
    -- Angle-heads stand upright on the side of the hip, head on top, centred front-to-back on the
    -- mount (mesh z spans -0.043..0.015, centre -0.014).
    ["Base.FlashLight_AngleHead"] = { kind = "angle", models = { "FlashLight_AngleHead", "FlashLight_AngleHeadOn" },
        alongY = 0.045, alongZ = -0.014, out = 0.034 },
    ["Base.FlashLight_AngleHead_Army"] = { kind = "angle", models = { "FlashLight_AngleHead_Army", "FlashLight_AngleHead_ArmyOn" },
        alongY = 0.045, alongZ = -0.014, out = 0.034 },
}

function M.typeFor(fullType)
    local def = M.ITEMS[fullType]
    if not def then return nil end
    return def.kind == "angle" and M.TYPE_ANGLE or M.TYPE_STRAIGHT
end

function M.isBeltLightType(attachmentType)
    return attachmentType == M.TYPE_STRAIGHT or attachmentType == M.TYPE_ANGLE
end

-- Item scripts: give the flashlights their belt AttachmentType. The value is copied onto each item
-- when it is created/loaded (it is not saved per item), so existing saves pick it up too.
function M.applyItemScripts()
    local sm = getScriptManager and getScriptManager()
    if not sm then return end
    for fullType, _ in pairs(M.ITEMS) do
        local scriptItem = sm:getItem(fullType)
        if scriptItem then
            scriptItem:DoParam("AttachmentType = " .. M.typeFor(fullType))
        end
    end
end

-- Items created before applyItemScripts ran keep the old value; fix those instances directly.
function M.fixItemInstance(item)
    if not item then return end
    local wanted = M.typeFor(item:getFullType())
    if wanted and item:getAttachmentType() ~= wanted then
        item:setAttachmentType(wanted)
    end
end

function M.applyLocations()
    if not AttachedLocations then return end
    local group = AttachedLocations.getGroup("Human")
    if not group then return end
    group:getOrCreateLocation(M.LOCATION_LEFT):setAttachmentName(M.ATTACH_LEFT)
    group:getOrCreateLocation(M.LOCATION_RIGHT):setAttachmentName(M.ATTACH_RIGHT)
end

local function getModelScript(name)
    local sm = getScriptManager()
    return sm:getModelScript(name) or sm:getModelScript("Base." .. name)
end

-- Add (or update in place, so re-running is harmless) one attachment on a model script.
local function setAttachment(modelScript, id, offset, rotate, bone)
    local att = modelScript:getAttachmentById(id)
    if not att then
        att = modelScript:addAttachment(ModelAttachment.new(id))
    end
    att:getOffset():set(offset[1], offset[2], offset[3])
    att:getRotate():set(rotate[1], rotate[2], rotate[3])
    if bone then att:setBone(bone) end
end

-- Item-side offset for one side. `side` = +1 left, -1 right (belt-frame +X is the character's left).
--   straight (rotate -90 0 0 maps mesh (x,y,z) to belt (x, z, -y)): offset = (side*out, -alongZ, alongY)
--   angle    (no rotation):                                       offset = (side*out, -alongY, -alongZ)
local function itemOffset(def, side)
    if def.kind == "angle" then
        return { side * def.out, -def.alongY, -def.alongZ }
    end
    return { side * def.out, -def.alongZ, def.alongY }
end

function M.applyModelAttachments()
    if not getScriptManager or not ModelAttachment then return end
    for _, name in ipairs(BODY_MODELS) do
        local ms = getModelScript(name)
        if ms then
            setAttachment(ms, M.ATTACH_LEFT, BODY_MOUNT.left, BODY_MOUNT.rotate, BODY_MOUNT.bone)
            setAttachment(ms, M.ATTACH_RIGHT, BODY_MOUNT.right, BODY_MOUNT.rotate, BODY_MOUNT.bone)
        end
    end
    for _, def in pairs(M.ITEMS) do
        local rotate = def.kind == "angle" and { 0.0, 0.0, 0.0 } or { -90.0, 0.0, 0.0 }
        for _, modelName in ipairs(def.models) do
            local ms = getModelScript(modelName)
            if ms then
                setAttachment(ms, M.ATTACH_LEFT, itemOffset(def, 1), rotate, nil)
                setAttachment(ms, M.ATTACH_RIGHT, itemOffset(def, -1), rotate, nil)
            end
        end
    end
end

function M.applyAll()
    M.applyItemScripts()
    M.applyLocations()
    M.applyModelAttachments()
end

-- Scripts may not be loaded yet when this file runs, and they are reloaded with the world, so apply
-- now and again at boot / world init (both run on clients and servers, before any save is loaded).
M.applyAll()
Events.OnGameBoot.Add(M.applyAll)
Events.OnInitWorld.Add(M.applyAll)
