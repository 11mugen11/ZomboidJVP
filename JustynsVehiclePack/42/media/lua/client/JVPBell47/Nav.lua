-- The navigation map - the Java VX-9's, ported; since 0.2.4 a screen built into the cockpit display.
--
-- It is the game's own minimap (ISMiniMapInner: same tiles, fog of war, "HideUnvisited" and
-- symbols), embedded as a CHILD of the cockpit panel (HUD.lua) on its map screen rather than a
-- floating window, built exactly as ISMiniMap.InitPlayer builds the player's own. Our own
-- instance: the player's minimap, its position, zoom and toggle are never touched.
-- ISMiniMapInner:prerenderHack() centres on the vehicle the player is in, so it follows the
-- aircraft with no extra code. The two cockpit sizes give it different screens (a wide one in
-- MINI, a big square one in the cluster): the same map is moved and resized, never rebuilt.
--
-- K shows / hides it (only while flying one of these). Not N as on the Java VX-9: N is the
-- vanilla engine key, and hiding the map must never start or stop the engine. K is the one
-- letter 42.21 binds to nothing (B is the crafting window).
--
-- It is cockpit instrumentation, so it shows whatever the sandbox minimap setting is. If the
-- map data cannot be built, the cockpit simply has no map screen and nothing else is affected.

require "ISUI/Maps/ISMiniMap"
require "JVPBell47/Config"

local N = { inner = nil, failed = false, wanted = true, KEY = Keyboard.KEY_K }
JVPBell47.Nav = N

local function piloting()
    local p = getSpecificPlayer(0)
    local v = p and p:getVehicle()
    return v ~= nil and JVPBell47.isAircraft(v) and v:isDriver(p)
end

function N.isWanted() return N.wanted end

-- Build the map once and parent it into the panel at this rect (h: w if not given); afterwards
-- just keep it there.
function N.attach(panel, x, y, w, h)
    if N.failed or not panel then return N.inner end
    h = h or w
    local inner = N.inner
    if inner then
        if inner:getX() ~= x then inner:setX(x) end
        if inner:getY() ~= y then inner:setY(y) end
        if inner:getWidth() ~= w then inner:setWidth(w) end
        if inner:getHeight() ~= h then inner:setHeight(h) end
        return inner
    end
    local ok, err = pcall(function()
        inner = ISMiniMapInner:new(x, y, w, h, 0)
        panel:addChild(inner)             -- instantiates it (creates the UIWorldMap)
        local api = inner.mapAPI
        local dirs = getLotDirectories()
        for i = 1, dirs:size() do
            local file = "media/maps/" .. dirs:get(i - 1) .. "/worldmap.xml"
            if fileExists(file) then api:addData(file) end
            api:endDirectoryData()
            api:addImages("media/maps/" .. dirs:get(i - 1))
        end
        api:setBoundsFromWorld()
        api:setZoom(19)
        api:setBoolean("HideUnvisited", true)
        api:setBoolean("Players", true)
        if isClient() then
            api:setBoolean("RemotePlayers", true)
            api:setBoolean("PlayerNames", true)
        end
        api:setBoolean("Symbols", false)
        api:setBoolean("MiniMapSymbols", true)
        api:setBoolean("ImagePyramid", false)
        MapUtils.initDefaultStyleV1(inner)
        -- An instrument, not an interactive map: dragging would scroll it off the aircraft and
        -- its context menu would fight the vehicle radial. Clicks pass through.
        inner.onMouseDown = function() return false end
        inner.onMouseUp = function() return false end
        inner.onMouseMove = function() end
        inner.onMouseMoveOutside = function() end
        inner.onRightMouseDown = function() return false end
        inner.onRightMouseUp = function() return false end
        inner.onMouseWheel = function() return false end
    end)
    if not ok then
        N.failed = true
        if inner then pcall(function() inner:removeFromUIManager() end) end
        N.inner = nil
        JVPBell47.log("navigation map unavailable: " .. tostring(err))
        return nil
    end
    N.inner = inner
    JVPBell47.log("navigation map built (" .. tostring(w) .. " x " .. tostring(h) .. " px)")
    return inner
end

function N.update()
    if N.inner then pcall(function() N.inner:prerenderHack() end) end
end

function N.setVisible(visible)
    if N.inner then pcall(function() N.inner:setVisible(visible) end) end
end

-- K, and the MAP button on the cockpit panel
function N.toggle()
    N.wanted = not N.wanted
    JVPBell47.log("navigation map " .. (N.wanted and "shown" or "hidden"))
    return N.wanted
end

Events.OnKeyStartPressed.Add(function(key)
    if key ~= N.KEY or JVPBell47.typing() or not piloting() then return end
    N.toggle()
end)

-- A different save can be loaded without restarting Lua: drop the map built for the old one.
Events.OnGameStart.Add(function()
    if N.inner then
        pcall(function() N.inner:removeFromUIManager() end)
        pcall(function() N.inner:detachFromParent() end)
    end
    N.inner, N.failed = nil, false
end)

return N
