-- Camel Discovery (Base.lrdisco1camel): bonnet, front end and glass twice as durable (2026-11-26).
-- Also the Dash Rancher Overland (Base.JVPRancher, 2026-11-29): same parts, same share.
--
-- Why Lua and not the parts' script "durability": in 42.21 the engine only reads a part's durability
-- for weapon hits (BaseVehicle.applyDamageToPart -> CombatManager.calculateDamageToVehicle, damage
-- divided by durability). Crashes go through BaseVehicle.crash -> addDamageFront/addDamageRear ->
-- VehiclePart.damage with a random amount from the impact, and zombies hit windows with
-- VehicleWindow.damage(zombie strength); neither looks at any script value. (frontEndHealth only feeds
-- a counter, currentFrontEndDurability, that nothing else reads; it is doubled in the script anyway.)
--
-- So every condition loss on the parts below is halved here: a short poll gives back half of each drop
-- right after it happens, whatever caused it (crash, zombie, weapon). The front end is covered through
-- the parts a front crash damages that sit in the Discovery's bumper/grille and bonnet: the bonnet
-- (EngineDoor, which also shields the engine - the engine only takes crash damage once the bonnet is
-- below 25) and both headlights.
-- Limit: one single hit big enough to take a window straight to 0 still breaks it, because the game
-- removes the glass in the same call. Repairs and part swaps only move the baseline.
-- Runs where part conditions are decided: single player and the multiplayer server.

JVPRoverArmour = JVPRoverArmour or {}
local A = JVPRoverArmour

A.PARTS = { "EngineDoor", "HeadlightLeft", "HeadlightRight",
            "Windshield", "WindshieldRear",
            "WindowFrontLeft", "WindowFrontRight", "WindowRearLeft", "WindowRearRight" }
A.KEEP = 0.5          -- share of each loss that is kept (0.5 = twice as durable)
A.POLL_MS = 100

-- JVP Ambulance (Base.JVPAmbulance, 2026-12-05, user: "make the ambulance extra resistance to crashes and to hitting
-- zombies"): its own, heavier profile. Running a zombie down (BaseVehicle.damageFromHitChr -> addDamageFrontHitAChr /
-- addDamageRearHitAChr, 42.21) damages the bonnet, the engine, the windshield and the front tyres; crashes add the
-- headlights, doors and glass. Every one of those keeps only a quarter of each loss (four times as durable).
A.AMBULANCE_PARTS = { "EngineDoor", "Engine", "HeadlightLeft", "HeadlightRight",
                      "Windshield", "WindshieldRear", "WindowFrontLeft", "WindowFrontRight",
                      "DoorFrontLeft", "DoorFrontRight", "DoorRear",
                      "TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight" }

-- script -> { parts = list, keep = share kept } (true = the Camel profile above)
A.SCRIPTS = { ["Base.lrdisco1camel"] = true,
              ["Base.JVPRancher"] = true,    -- Dash Rancher Overland (2026-11-29): same armour as the Camel
              ["Base.JVPAmbulance"] = { parts = A.AMBULANCE_PARTS, keep = 0.25 } }

local function profile(name)
    local p = A.SCRIPTS[name]
    if p == true then return A.PARTS, A.KEEP end
    if type(p) == "table" then return p.parts or A.PARTS, p.keep or A.KEEP end
    return nil
end

local state = {}      -- [vehicle id] = { [part id] = { item = item id, cond = condition, frac = carried refund } }
local lastPoll = 0

local function watch(v, vs, parts, keep)
    for _, id in ipairs(parts) do
        local part = v:getPartById(id)
        local item = part and part:getInventoryItem()
        if not item then
            vs[id] = nil
        else
            local cond = part:getCondition()
            local itemId = item:getID()
            local s = vs[id]
            if s and s.item == itemId then
                if cond < s.cond then
                    local refund = (s.cond - cond) * (1 - keep) + s.frac
                    local whole = math.floor(refund)
                    s.frac = refund - whole
                    if whole > 0 then
                        cond = math.min(s.cond, cond + whole)
                        part:setCondition(cond)
                        v:transmitPartCondition(part)
                    end
                end
                s.cond = cond
            else
                vs[id] = { item = itemId, cond = cond, frac = 0 }
            end
        end
    end
end

function A.poll()
    local now = getTimestampMs()
    if now - lastPoll < A.POLL_MS then return end
    lastPoll = now
    local cell = getCell()
    local set = cell and cell:getVehicles()
    if not set then return end
    local fresh = {}
    local it = set:iterator()
    while it:hasNext() do
        local v = it:next()
        local script = v and v:getScript()
        local parts, keep
        if script then parts, keep = profile(script:getFullName()) end
        if parts then
            local vid = v:getId()
            local vs = state[vid] or {}
            watch(v, vs, parts, keep)
            fresh[vid] = vs
        end
    end
    state = fresh
end

if not isClient() then
    local warned = false
    Events.OnTick.Add(function()
        local ok, err = pcall(A.poll)
        if not ok and not warned then
            warned = true
            print("[JVPRoverArmour] " .. tostring(err))
        end
    end)
end
