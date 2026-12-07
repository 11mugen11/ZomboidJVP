-- The Tenere on the Bell 47's right bench, drawn as part of the aircraft (2026-12-04).
--
-- User: "the tenere moves way too much when on the rack and flying - i need the tenere to be 100% static like it is
-- when mounted on the cessna". The real bike now rides hidden (shared/JVPBell47Carrier.lua hidden = true, the
-- Cessna's invisible Base.JVP_TenereAircraft profile) and the Bell draws the Tenere itself: parts JVPBell47Bike01..33
-- (scripts/vehicles/jvp_bell47_bike.txt), each with one model per paint, p0..p4 in the Tenere's skin order
-- (0 Tech Titanium, 1 Tenere Blue, 2 Forest Green, 3 Red, 4 Dark Grey). Being the aircraft's own parts they move
-- with it exactly, in the air as on the ground, in the iso view and in a 3D camera alike.
--
-- Every 250 ms, for each Bell in the cell: carrying (its carrier record says role "car") -> show the set matching
-- the paired bike's skin; otherwise none. A paired bike that is not streamed in yet keeps the last paint seen
-- (Tech Titanium if none). Client only (nothing is drawn on a server); every client works it out from the
-- replicated pairing record and skin, so other players see the same. Native part-model packets can reset
-- client-side model visibility (C172BushVisuals.lua says the same of the Cessna), so the state is re-applied
-- every 2 s even when nothing changed.
require "JVPBell47/Config"
require "jvp_bike_carrier"

local D = {}
JVPBell47.BikeDisplay = D

D.SCRIPT = "Base.JVPBell47Helicopter"
D.PARTS = 33
D.PAINTS = 5
D.SCAN_MS = 250
D.REFRESH_MS = 2000

local nextAt = 0
local partIds = {}
for i = 1, D.PARTS do partIds[i] = string.format("JVPBell47Bike%02d", i) end
local modelIds = {}
for k = 0, D.PAINTS - 1 do modelIds[k] = "p" .. k end

local shown = setmetatable({}, { __mode = "k" })   -- aircraft (object) -> { paint =, at = }  (paint -1 = none)
local lastPaint = {}    -- aircraft id -> the carried bike's paint when it was last seen

local function show(v, paint)
    for i = 1, D.PARTS do
        local part = v:getPartById(partIds[i])
        if part then
            for k = 0, D.PAINTS - 1 do part:setModelVisible(modelIds[k], k == paint) end
        end
    end
end

local function tick()
    if isServer() then return end
    local now = getTimestampMs()
    if now < nextAt then return end
    nextAt = now + D.SCAN_MS
    local C = JVPBike and JVPBike.Carrier
    local cell = getCell()
    local list = cell and cell:getVehicles()
    if not C or not list then return end
    -- getCell():getVehicles() is a Java Set in 42: iterate it, never get(i)
    local bells, bikes = {}, {}
    local it = list:iterator()
    while it:hasNext() do
        local v = it:next()
        local s = v:getScript()
        local n = s and s:getFullName()
        if n == D.SCRIPT then
            bells[#bells + 1] = v
        elseif C.IsBike(v) then
            local r = C.Record(v)
            if r and r.role == "bike" and r.token then bikes[r.token] = v end
        end
    end
    local keep = {}
    for _, v in ipairs(bells) do
        local id = v:getId()
        keep[id] = true
        local r = C.Record(v)
        local paint = -1
        if r and r.role == "car" and r.token then
            local bike = bikes[r.token]
            if bike then
                paint = bike:getSkinIndex()
                if paint < 0 or paint >= D.PAINTS then paint = 0 end
                lastPaint[id] = paint
            else
                paint = lastPaint[id] or 0
            end
        end
        local st = shown[v]
        if not st or st.paint ~= paint or now - st.at >= D.REFRESH_MS or now < st.at then
            show(v, paint)
            shown[v] = { paint = paint, at = now }
        end
    end
    for id in pairs(lastPaint) do
        if not keep[id] then lastPaint[id] = nil end
    end
end

-- One error switches it off for the session (logged once) rather than erroring every tick.
function D.tick()
    if D.off then return end
    local ok, err = pcall(tick)
    if not ok then
        D.off = true
        JVPBell47.log("bench Tenere display switched off: " .. tostring(err))
    end
end

Events.OnTick.Add(D.tick)
Events.OnGameStart.Add(function() shown, lastPaint, nextAt, D.off = setmetatable({}, { __mode = "k" }), {}, 0, false end)

return D
