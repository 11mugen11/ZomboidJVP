-- Hunter MRAP: armoured bonnet, doors and glass.
-- On every zombie hit and every crash the game takes the same condition off as on a civilian car
-- (BaseVehicle.addDamageFrontHitAChr / addDamageFront); no script setting changes that, neither
-- frontEndHealth nor mass. This file, on the server (and in single player), gives most of each loss
-- straight back: an armoured part keeps only FACTOR of what it loses (the fractional rest carries
-- over to the next loss). Armoured parts are the ones with a door or a window (bonnet, doors, rear
-- door, windscreen, windows), found from the vehicle's own parts. Only occupied vehicles are
-- tracked, and the tracked state is dropped as soon as the vehicle is empty, so a part changed
-- while parked is never taken for a loss. A window destroyed in one go (part removed by the game)
-- is not given back.

if isClient() then return end

JVPHunter = JVPHunter or {}
local A = JVPHunter.Armor or {}         -- hot reload: keep the old table
JVPHunter.Armor = A

A.PREFIX = "JVPHunter"
A.FACTOR = 0.2                          -- share of each loss that is kept: 0.2 = five times tougher
A.state = A.state or {}                 -- [vehicle] = { [part id] = { c = last seen condition, carry = rest } }
A.ids = A.ids or {}                     -- [script name] = armoured part ids

local function isHunter(v)
    local name = v:getScriptName()
    return name ~= nil and string.find(name, A.PREFIX, 1, true) ~= nil
end

local function armoredIds(v)
    local name = v:getScriptName()
    local ids = A.ids[name]
    if ids then return ids end
    ids = {}
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if part:getDoor() or part:getWindow() then ids[#ids + 1] = part:getId() end
    end
    A.ids[name] = ids
    return ids
end

function A.check(v, st)
    for _, id in ipairs(armoredIds(v)) do
        local part = v:getPartById(id)
        local s = st[id]
        if not s then
            s = { carry = 0 }
            st[id] = s
        end
        if not part or not part:getInventoryItem() then
            s.c = nil
        else
            local c = part:getCondition()
            if s.c and c < s.c then
                s.carry = s.carry + (s.c - c) * A.FACTOR
                local lost = math.floor(s.carry + 0.000001)
                s.carry = s.carry - lost
                local back = s.c - lost
                if back > c then
                    part:setCondition(back)
                    v:transmitPartCondition(part)
                    c = back
                end
            end
            s.c = c
        end
    end
end

local seen = {}

local function visit(p)
    local v = p and p:getVehicle()
    if v and not seen[v] and isHunter(v) then
        seen[v] = true
        local st = A.state[v]
        if not st then
            st = {}
            A.state[v] = st
        end
        A.check(v, st)
    end
end

function A.tick()
    seen = {}
    if isServer() then
        local list = getOnlinePlayers()
        if list then
            for i = 0, list:size() - 1 do visit(list:get(i)) end
        end
    else
        for n = 0, getNumActivePlayers() - 1 do visit(getSpecificPlayer(n)) end
    end
    local gone = nil
    for v in pairs(A.state) do
        if not seen[v] then
            gone = gone or {}
            gone[#gone + 1] = v
        end
    end
    if gone then
        for _, v in ipairs(gone) do A.state[v] = nil end
    end
end

if A._tick then Events.OnTick.Remove(A._tick) end
A._tick = function()
    local ok, err = pcall(A.tick)
    if not ok and not A.warned then
        A.warned = true
        print("[JVPHunter] armour: " .. tostring(err))
    end
end
Events.OnTick.Add(A._tick)
