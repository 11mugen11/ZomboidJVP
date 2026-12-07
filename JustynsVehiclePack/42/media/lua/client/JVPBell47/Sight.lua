-- Sight.lua - every zombie out in the open around you while you fly (10-15; Jay, flying the AH-1 on a
-- server: "I can't always see zombies, I have to try hard ... if I'm lower it's better, but I should be
-- able to see them all around me").
-- The game shows a character only what HE can see: a cone in front of him, worked out from where the
-- aircraft really is - on the ground under it - and everything else is faded out
-- (IsoGameCharacter.updateSeenVisibility sets each zombie's target alpha to 0 and IsoZombie.update eases
-- the alpha down to it). From the air the view is all the way round, so while a local player is in this
-- aircraft in the air, every zombie standing outdoors within RADIUS tiles is held at full sight: alpha and
-- target set after the game's own update (OnTick), every tick, for the frame drawn next. Zombies indoors
-- are left as the game has them - nobody sees through a roof.
-- The list is rebuilt every SCAN_MS from the cell's zombies; an error switches it off for the session.
require "JVPBell47/Runtime"

local R = JVPBell47.Runtime
JVPBell47.Sight = JVPBell47.Sight or {}
local V = JVPBell47.Sight

V.RADIUS = 80          -- tiles around the player: the screen is centred on the aircraft as DRAWN, up to ~35 tiles up
                       -- the screen from where it really is, 40 tiles out; a client
                       -- has nothing loaded much further out anyway
V.SCAN_MS = 250        -- how often the list of zombies to show is rebuilt
V.list, V.scanAt, V.off = {}, 0, false

-- The local players flying in one of these aircraft.
local function flyers()
    local out = {}
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        local v = p and not p:isDead() and p:getVehicle() or nil
        if v and R.isAirborne(v) then out[#out + 1] = p end
    end
    return out
end
local function scan(players)
    local out = {}
    local cell = getCell()
    local zs = cell and cell:getZombieList()
    if not zs then return out end
    local r2 = V.RADIUS * V.RADIUS
    for i = 0, zs:size() - 1 do
        local z = zs:get(i)
        if z and not z:isDead() then
            local sq = z:getCurrentSquare()
            if sq and sq:isOutside() then
                local zx, zy = z:getX(), z:getY()
                for k = 1, #players do
                    local p = players[k]
                    local dx, dy = zx - p:getX(), zy - p:getY()
                    if dx * dx + dy * dy <= r2 then out[#out + 1] = z; break end
                end
            end
        end
    end
    return out
end
local function step()
    local players = flyers()
    if #players == 0 then
        if #V.list > 0 then V.list = {} end
        return
    end
    local now = getTimestampMs()
    if now >= V.scanAt then V.scanAt = now + V.SCAN_MS; V.list = scan(players) end
    local list = V.list
    for i = 1, #list do
        local z = list[i]
        if not z:isDead() then
            for k = 1, #players do z:setAlphaAndTarget(players[k]:getPlayerNum(), 1) end
        end
    end
end
function V.tick()
    if V.off then return end
    local ok, err = pcall(step)
    if not ok then
        V.off, V.list = true, {}
        print("[JVPBell47] sight switched off: " .. tostring(err))
    end
end
function V.reset() V.list, V.scanAt, V.off = {}, 0, false end
Events.OnTick.Add(V.tick)
Events.OnMainMenuEnter.Add(V.reset)
