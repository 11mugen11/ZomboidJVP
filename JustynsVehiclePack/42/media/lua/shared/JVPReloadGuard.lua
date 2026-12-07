-- Crash guard for vanilla ISReloadWeaponAction.setReloadSpeed (42.22).
--
-- Vanilla bug: with any fast-reload item equipped/worn (a rig or vest tagged RELOAD_FAST_MAGAZINES,
-- RELOAD_FAST_SHELLS or RELOAD_FAST_BULLETS) but NO ammo strap worn, reloading a shotgun-shell
-- weapon or a loose-round weapon (no magazine: bolt actions, revolvers, bows) reaches
-- `strap:getClothingItemName()` with strap = nil (ISReloadWeaponAction.lua lines 100/102). The
-- reload action then never finishes initialising and errors every frame (stuck, can't move or aim).
-- A weapon-pack/armor-pack compatibility mod guards part of this, but not the fast-magazine tags.
--
-- This wraps setReloadSpeed. Only in that exact situation does it compute the speed itself, the
-- same way vanilla does with the missing strap treated as "no strap"; every other call goes
-- through the normal chain untouched. It is wrapped as early as possible, so mods that wrap the
-- function later still run their own adjustments on top of it. Shared: reload actions run on the
-- client and, in multiplayer, on the server.

require "TimedActions/ISReloadWeaponAction"

JVPReloadGuard = JVPReloadGuard or {}
local M = JVPReloadGuard

local function equippedOrWorn(c, tag)
    return c:hasEquippedTag(tag) or c:hasWornTag(tag)
end

-- Would vanilla dereference the missing ammo strap for this character and gun?
function M.wouldCrash(character)
    local gun = character:getPrimaryHandItem()
    if not gun or not instanceof(gun, "HandWeapon") then return false end
    if character:getWornItem(ItemBodyLocation.AMMO_STRAP) then return false end
    local reloadFast = character:hasEquippedTag(ItemTag.RELOAD_FAST_SHELLS)
        or character:hasEquippedTag(ItemTag.RELOAD_FAST_BULLETS)
        or character:hasEquippedTag(ItemTag.RELOAD_FAST_MAGAZINES)
    if not (reloadFast or character:hasWornTag(ItemTag.RELOAD_FAST_MAGAZINES)) then return false end
    local shell = gun:getAmmoType() == AmmoType.SHOTGUN_SHELLS
    local magazine = not shell and gun:getMagazineType() ~= nil
    if shell then return not equippedOrWorn(character, ItemTag.RELOAD_FAST_SHELLS) end
    if magazine then return false end
    return not equippedOrWorn(character, ItemTag.RELOAD_FAST_BULLETS)
end

-- Vanilla's calculation for that case (no strap, so only the tags can give the 15% bonus,
-- and wouldCrash() already established they do not).
function M.safeSpeed(character, rack)
    local speed = 0.8
    local reloading = character:getPerkLevel(Perks.Reloading)
    if rack then
        speed = speed + reloading * 0.04
    else
        speed = speed + reloading * 0.10
        speed = speed - character:getMoodles():getMoodleLevel(MoodleType.PANIC) * 0.05
    end
    local vehicle = character:getVehicle()
    if vehicle and vehicle:getDriver() == character then
        speed = speed * 0.8
    end
    character:setVariable("ReloadSpeed", speed)
end

function M.install()
    if not ISReloadWeaponAction or not ISReloadWeaponAction.setReloadSpeed then return end
    if ISReloadWeaponAction.JVPReloadGuarded then return end
    ISReloadWeaponAction.JVPReloadGuarded = true
    local original = ISReloadWeaponAction.setReloadSpeed
    ISReloadWeaponAction.setReloadSpeed = function(character, rack, ...)
        local ok, crash = pcall(M.wouldCrash, character)
        if ok and crash then
            return M.safeSpeed(character, rack)
        end
        return original(character, rack, ...)
    end
end

M.install()
Events.OnGameBoot.Add(M.install)
