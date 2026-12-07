-- The seat window, for this aircraft only (0.1.2, Jay: "the black hawks seat chart is bad").
--
-- Vanilla's seat window (ISVehicleSeatUI: "Enter Vehicle" on the V menu outside, "Switch Seat"
-- inside) draws ANY vehicle from three things in its script, and picks what the mouse is on from
-- the same numbers:
--   the footprint (extents)   a black box with a white outline, 350 px for its length;
--   each seat's "inside"      that seat's icon (41 x 59 px), at the seat's offset x that scale;
--   each seat's "outside"     with the player aboard, that seat's exit arrow (64 x 64 px).
-- On the JVPBell47 that came out wrong three ways:
--   - its seats sit 3.6 to 5.6 m ahead of the centre, past the footprint's front end (4.05 m):
--     the cockpit pair was drawn off the top of the window and the six icons overlapped in two
--     clumps, so a click could pick the seat behind the one it was on;
--   - the exits stand beside the doors, 2.05 m out and 2.6 to 5.0 m ahead: up at the top, out of
--     line with their seats;
--   - in flight client/JVPBell47/Collision.lua turns the footprint inside out (-3 x -3 m, so the
--     ground checks find nothing), and the window then drew its box wider than itself and every
--     icon mirrored.
-- So while that window draws a JVPBell47, and for that one call only, the script holds what a chart
-- needs: the real footprint (Config EXTENTS), each seat's "seatui" place as its "inside" and its
-- "seatuiexit" place as its "outside" (scripts/vehicles/jvpbell47_vehicle.txt: the cockpit pair at
-- the front, the door gunners, the troop seats - three rows of two inside the box, each exit
-- beside its own seat outside it). Then every value is put back exactly as it was.
--
-- No game logic runs while a UI element draws, so nothing else ever reads the swapped values.
-- The one engine call vanilla's draw makes that could keep something - BaseVehicle.getPoly, the
-- pathfinding outline, rebuilt from the footprint when it is stale - is made here first, with the
-- footprint the flight wants, so the draw only ever finds it fresh. If a draw stops half way (an
-- error in it), the swap is undone at the start of the next frame (OnTickEvenPaused, before the
-- world updates) and at the start of the next draw. Every other vehicle is drawn exactly as the
-- game draws it. The Cessna 172 does the same for its seat window (C172PilotView.lua, 1.10.0).

require "JVPBell47/Config"

local SC = {}
JVPBell47.SeatChart = SC

-- script position the window reads -> the place this file lends it while the window draws
local LENT = { { "inside", "seatui" }, { "outside", "seatuiexit" } }
SC.LENT = LENT

local held = nil        -- while the window draws a JVPBell47: { { vec =, x =, y =, z = }, ... }

-- Put back everything lent, last first. Safe to call at any time.
local function giveBack()
    local h = held
    if not h then return end
    held = nil
    for i = #h, 1, -1 do
        local e = h[i]
        e.vec:set(e.x, e.y, e.z)
    end
end
SC.giveBack = giveBack

local function lend(h, vec, x, y, z)
    h[#h + 1] = { vec = vec, x = vec:x(), y = vec:y(), z = vec:z() }
    vec:set(x, y, z)
end

-- Lend the window the chart's numbers for this vehicle (nothing for any other vehicle).
local function lendFor(v)
    giveBack()
    if v == nil or not JVPBell47.isAircraft(v) then return end
    local script = v:getScript()
    if script == nil then return end
    v:getPoly()             -- fresh, from the footprint the flight wants (see above)
    local h = {}
    held = h                -- recorded as it goes, so a half-done lend is still given back
    local E = JVPBell47.CFG.EXTENTS
    lend(h, script:getExtents(), E[1], E[2], E[3])
    for i = 0, script:getPassengerCount() - 1 do
        local pas = script:getPassenger(i)
        if pas ~= nil then
            for k = 1, #LENT do
                local seatPos = pas:getPositionById(LENT[k][1])
                local chartPos = pas:getPositionById(LENT[k][2])
                if seatPos ~= nil and chartPos ~= nil then
                    local chartOff = chartPos:getOffset()
                    lend(h, seatPos:getOffset(), chartOff:x(), chartOff:y(), chartOff:z())
                end
            end
        end
    end
end
SC.lendFor = lendFor

-- Wrapped once, late (vanilla's file can load after this one), keeping whatever was there.
local function install()
    local UI = ISVehicleSeatUI
    if type(UI) ~= "table" or UI.__jvpbell47SeatChart or type(UI.render) ~= "function" then return end
    UI.__jvpbell47SeatChart = true
    local base = UI.render
    UI.render = function(self, ...)
        lendFor(self.vehicle)
        base(self, ...)
        giveBack()
    end
end
SC.install = install

Events.OnGameBoot.Add(install)
Events.OnGameStart.Add(function()
    giveBack()
    install()
end)
-- the start of every frame, paused or not, before the world updates: nothing lent survives into it
Events.OnTickEvenPaused.Add(giveBack)
Events.OnMainMenuEnter.Add(giveBack)

return SC
