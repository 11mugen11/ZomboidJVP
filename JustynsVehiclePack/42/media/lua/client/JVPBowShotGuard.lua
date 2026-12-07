-- Multiplayer fix for the archery mod's bows and crossbows: "ghost arrows" after a reload.
--
-- Symptom (multiplayer client): sometimes after a reload the bow fires an arrow that does nothing
-- (no flight registered by the server, no hit), and from then on it keeps firing such arrows with
-- no reload at all.
--
-- Cause: the archery mod builds its launchers on vanilla firearms with MaxAmmo = 1,
-- RackAfterShoot = false and a chamber ("bolt action, no magazine"). A launcher is meant to hold one
-- arrow: either nocked (chambered) or loaded but not yet nocked (magazine count 1), never both. If
-- the client ever sees a bow both chambered AND holding a count of 1 (a reload/rack whose syncs
-- crossed in multiplayer), vanilla ISReloadWeaponAction.onShoot does this on every shot:
--     setRoundChambered(false)
--     count >= 1  ->  setRoundChambered(true)      -- re-chambers from the "magazine"
--     if not isClient() then count = count - 1     -- ...but only the server takes the round away
--     syncHandWeaponFields(...)                    -- and the client pushes chambered = true back
-- so on a multiplayer client the count never drops and the bow re-chambers forever. The archery
-- mod's server spends its one record of the nocked arrow on the first shot and rejects every later
-- one ("nothing nocked"): the ghost arrows.
--
-- Fix (no file of the archery mod is edited, and nothing happens when it isn't installed):
--   1. Right after vanilla's onShoot (an OnWeaponSwingHitPoint handler added after vanilla's), a
--      launcher that was just re-chambered from its count is un-chambered again and synced, so a shot
--      always empties the string. The leftover loaded arrow is then nocked by a real rack, which the
--      server performs on its own copy and syncs back (the archery mod's own "finish the nock").
--   2. Before any shot: a launcher seen chambered with a count while no timed action is running is
--      the same impossible state. It is un-chambered on this client only (not synced) and a rack is
--      queued; the server's rack returns the nocked arrow to the inventory and nocks the loaded one,
--      so nothing is lost or created, and the client gets the server's real state back.
-- Single player is untouched (vanilla takes the round away there, so the state can't loop).
-- Each correction prints one line to console.txt, tagged [JVP BowShotGuard].

JVPBowShotGuard = JVPBowShotGuard or {}
local M = JVPBowShotGuard

M.CHECK_EVERY_TICKS = 10      -- the pre-shot check (2.) runs this often
M.corrections = M.corrections or 0

-- Is this one of the archery mod's launchers? Asked through its own API; false when it isn't loaded.
function M.isLauncher(item)
    if not item or not instanceof(item, "HandWeapon") or not item:isRanged() then return false end
    local F = Fletcher
    if not (F and F.isBow) then return false end
    local ok, yes = pcall(F.isBow, item)
    return ok and yes and true or false
end

-- Nocked and loaded at once: the state that makes vanilla re-chamber for free.
function M.doubleLoaded(bow)
    return bow:haveChamber() and bow:isRoundChambered() and bow:getCurrentAmmoCount() > 0
end

local function note(what, bow)
    M.corrections = M.corrections + 1
    print(string.format("[JVP BowShotGuard] %s: %s was nocked with %d loaded (correction %d)",
        what, tostring(bow:getFullType()), bow:getCurrentAmmoCount(), M.corrections))
end

-- Queue the rack that nocks the loaded arrow (the archery mod's own helper: it checks the queue is
-- empty and any crossbow cocker is carried). If it can't queue now, its own heal retries in a second.
local function queueNock(player, bow)
    local F = Fletcher
    if F and F.finishNock then pcall(F.finishNock, player, bow) end
end

-- 1. After a shot (runs after vanilla's onShoot: vanilla's handler was added when its shared file
-- loaded, before any client file).
function M.onSwingHitPoint(character, weapon)
    if not isClient() then return end
    if not (character and instanceof(character, "IsoPlayer") and character:isLocalPlayer()) then return end
    if not M.isLauncher(weapon) then return end
    if getDebug() and character:isUnlimitedAmmo() then return end    -- (vanilla's cheat path: left alone)
    if not M.doubleLoaded(weapon) then return end
    weapon:setRoundChambered(false)
    if syncHandWeaponFields then pcall(syncHandWeaponFields, character, weapon) end
    note("free re-chamber after a shot undone", weapon)
    queueNock(character, weapon)
end

-- 2. Before a shot: catch the state as soon as a sync leaves it, so the first shot isn't a ghost.
local ticks = 0
function M.onTick()
    if not isClient() then return end
    ticks = ticks + 1
    if ticks % M.CHECK_EVERY_TICKS ~= 0 then return end
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        local bow = p and p:isLocalPlayer() and p:getPrimaryHandItem()
        if bow and M.isLauncher(bow) and M.doubleLoaded(bow)
            and #ISTimedActionQueue.getTimedActionQueue(p).queue == 0 then
            bow:setRoundChambered(false)          -- (this client only: the server's rack decides)
            note("nocked + loaded launcher found", bow)
            queueNock(p, bow)
        end
    end
end

-- Registered once (the handlers look the functions up by name, so a Lua reload uses the new code).
if not M.registered then
    M.registered = true
    Events.OnWeaponSwingHitPoint.Add(function(c, w) pcall(M.onSwingHitPoint, c, w) end)
    Events.OnTick.Add(function() pcall(M.onTick) end)
end
