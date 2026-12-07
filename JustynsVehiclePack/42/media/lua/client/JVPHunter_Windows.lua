-- Hunter MRAP: cracked armoured glass.
-- The game does not draw damage textures on the Hunter's glass, and hides every model of a
-- destroyed part. So each window part has its "Default" model (tinted glass), and the part
-- HunterGlassCracks (hidden from the mechanics window, never destroyed) carries, for each window,
-- "<Part>C1" (light cracks) and "<Part>C2" (heavy cracks). This client file shows the right model
-- for the window's state:
--   condition >= 80: intact; 40..79: light cracks; < 40 or broken: heavy cracks;
--   window lowered or removed: nothing (the cabin shows through).
-- Window condition is synced by the game in multiplayer: each client works out the display
-- itself, nothing is sent.

JVPHunter = JVPHunter or {}
local W = JVPHunter.Windows or {}       -- hot reload: keep the old table
JVPHunter.Windows = W

W.PARTS = { "Windshield", "WindowFrontLeft", "WindowFrontRight", "WindowRearLeft", "WindowRearRight" }
-- animated doors: the cracks for a window in a door live in a child part of that door, so they
-- follow the door when it opens; the windscreen's stay in HunterGlassCracks
W.CRACKS = { WindowFrontLeft = "HunterGlassCracksFrontLeft", WindowFrontRight = "HunterGlassCracksFrontRight", WindowRearLeft = "HunterGlassCracksRearLeft", WindowRearRight = "HunterGlassCracksRearRight" }
W.CRACK1 = 80
W.CRACK2 = 40
W.EVERY = 30            -- ticks between passes

local VIS = {
    ok = { true, false, false },
    c1 = { false, true, false },
    c2 = { false, false, true },
    none = { false, false, false },
}
W.shown = {}            -- [vehicle .. part] = state shown (the key changes if the vehicle is recreated)
local shown = W.shown

local function wanted(part)
    local w = part:getWindow()
    if not w then return nil end
    if w:isDestroyed() then return "c2" end
    if not part:getInventoryItem() then return "none" end
    if w:isOpen() then return "none" end
    local c = part:getCondition()
    if c < W.CRACK2 then return "c2" end
    if c < W.CRACK1 then return "c1" end
    return "ok"
end

function W.update(v)
    local base = tostring(v)
    for _, id in ipairs(W.PARTS) do
        local part = v:getPartById(id)
        local cracks = v:getPartById(W.CRACKS[id] or "HunterGlassCracks")
        local st = part and wanted(part)
        local key = base .. id
        if st and shown[key] ~= st then
            local vis = VIS[st]
            part:setModelVisible("Default", vis[1])
            if cracks then
                cracks:setModelVisible(id .. "C1", vis[2])
                cracks:setModelVisible(id .. "C2", vis[3])
            end
            shown[key] = st
        end
    end
end

local function isHunterVehicle(v)
    local name = v and v:getScriptName()
    return name ~= nil and string.find(name, "JVPHunter", 1, true) ~= nil
end

-- getCell():getVehicles() is a Java set with no get(i) or iterator from Lua, so the squares
-- around each local player are scanned instead (square:getVehicleContainer()), like the vanilla
-- debug menus.
W.RADIUS = 30
function W.scan()
    local cell = getCell()
    if not cell then return end
    local seen = {}
    for n = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(n)
        if p then
            local px, py, pz = math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
            for x = px - W.RADIUS, px + W.RADIUS do
                for y = py - W.RADIUS, py + W.RADIUS do
                    local sq = cell:getGridSquare(x, y, pz)
                    local v = sq and sq:getVehicleContainer()
                    if v and not seen[v] then
                        seen[v] = true
                        if isHunterVehicle(v) then W.update(v) end
                    end
                end
            end
        end
    end
end

W.ticks = 0
if W._tick then Events.OnTick.Remove(W._tick) end
W._tick = function()
    W.ticks = W.ticks + 1
    if W.ticks % W.EVERY == 0 then
        local ok, err = pcall(W.scan)
        if not ok and not W.warned then
            W.warned = true
            print("[JVPHunter] windows: " .. tostring(err))
        end
    end
end
Events.OnTick.Add(W._tick)
