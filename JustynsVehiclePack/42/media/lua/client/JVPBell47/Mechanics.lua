-- The Vehicle Mechanics window, for this aircraft only - the Java VX-9's, ported.
--
--   SCHEMATIC  ISVehicleMechanics:renderCarOverlay looks the vehicle up by script name in
--              ISCarMechanicsOverlay.CarList and draws <imgPrefix>base.png plus one image per
--              part. Without an entry the left panel is empty. Our images are this JVPBell47's own
--              top-down schematic and transparent per-part layers, drawn from its mesh by
--              tools/build_mechanics_overlay.py under a jvpbell47_ prefix, and each part's
--              click/hover rectangle gets a "jvpbell47_" entry - vanilla's own per-vehicle
--              mechanism - so the hitboxes sit on the helicopter, not a car.
--   PART NAMES Translations are ONE global namespace, so renaming "SeatFrontLeft" in a json
--              would rename every car's driver seat. Instead initParts() is wrapped: the
--              original builds the list untouched, then - only when the vehicle is exactly
--              this script - the rows are relabelled ("Pilot Seat", "Door Gunner (Left)").
--
-- Every table touched only gains keys for this one vehicle; every other vehicle is untouched.

require "JVPBell47/Config"

local M = {}
JVPBell47.Mechanics = M

local PREFIX = "jvpbell47_"

-- The parts this aircraft has, as click boxes on the schematic. Bell 47: WRITTEN BY
-- tools/bell47kit (overlay.exe, Overlay.cs PARTS) from the same rectangles as the part images - edit
-- the PARTS there and re-run it, never these numbers by hand.
local HOTSPOTS = {
    { part = "Battery", x = 115, y = 119, x2 = 148, y2 = 130 },
    { part = "DoorFrontLeft", x = 87, y = 86, x2 = 99, y2 = 119 },
    { part = "DoorFrontRight", x = 164, y = 86, x2 = 176, y2 = 119 },
    { part = "Engine", x = 99, y = 170, x2 = 164, y2 = 227 },
    { part = "GasTank", x = 87, y = 130, x2 = 176, y2 = 170 },
    { part = "HeadlightLeft", x = 121, y = 15, x2 = 130, y2 = 27 },
    { part = "HeadlightRight", x = 133, y = 15, x2 = 142, y2 = 27 },
    { part = "Muffler", x = 91, y = 213, x2 = 115, y2 = 232 },
    { part = "WindowFrontLeft", x = 87, y = 59, x2 = 99, y2 = 86 },
    { part = "WindowFrontRight", x = 164, y = 59, x2 = 176, y2 = 86 },
    { part = "Windshield", x = 95, y = 19, x2 = 168, y2 = 59 },
}

-- The Bell 47's seats, in the vehicle script's seat order: pilot, passenger and the middle of the three-place bench.
M.NAMES = {
    SeatFrontLeft = "Pilot Seat",
    SeatFrontRight = "Passenger Seat",
    SeatMiddleLeft = "Middle Seat",
    PassengerCompartment = "Cockpit Bubble",
    GloveBox = "Map Case",
    Engine = "Piston Engine",
    GasTank = "Fuel Tanks",
    Battery = "Electrical System",
    Muffler = "Exhaust",
    EngineDoor = "Engine Cowling",
    Windshield = "Bubble Canopy",
    WindowFrontLeft = "Door Window (Left)",
    WindowFrontRight = "Door Window (Right)",
    DoorFrontLeft = "Pilot Door",
    DoorFrontRight = "Passenger Door",
    HeadlightLeft = "Landing Light",
    HeadlightRight = "Landing Light (Spare)",
    Radio = "Avionics / Radio",
    Heater = "Cabin Heater",
}

local function ours(v) return v ~= nil and JVPBell47.isAircraft(v) end

local function nameFor(part)
    return part and M.NAMES[part:getId()] or nil
end

local function registerOverlay()
    local O = ISCarMechanicsOverlay
    if type(O) ~= "table" or type(O.CarList) ~= "table" or type(O.PartList) ~= "table" then return false end
    if not O.CarList[JVPBell47.SCRIPT] then
        O.CarList[JVPBell47.SCRIPT] = { imgPrefix = PREFIX, x = 10, y = 0 }
    end
    for _, h in ipairs(HOTSPOTS) do
        local pp = O.PartList[h.part]
        if pp then
            pp.vehicles = pp.vehicles or {}
            pp.vehicles[PREFIX] = { x = h.x, y = h.y, x2 = h.x2, y2 = h.y2 }
        end
    end
    return true
end

-- Relabel what initParts just built, and widen the lists for the longer names (vanilla's own
-- width arithmetic, ISVehicleMechanics:initParts).
local function relabel(self)
    for _, cat in pairs(self.vehiclePart or {}) do
        for _, entry in ipairs(cat.parts or {}) do
            local nm = nameFor(entry.part)
            if nm then entry.name = nm end
        end
    end
    local tm = getTextManager()
    local maxWidth = (800 - (self.xCarTexOffset or 300) - 10 - 20) / 2
    local scroll = (self.listbox and self.listbox.vscroll) and self.listbox.vscroll:getWidth() or 0
    local function each(list)
        if not list or not list.items then return end
        for _, row in ipairs(list.items) do
            local nm = row.item and row.item.part and nameFor(row.item.part)
            if nm then
                row.text = nm
                row.item.name = nm
            end
            local width = 20 + tm:MeasureStringX(UIFont.Small, row.text) + 2
                + tm:MeasureStringX(UIFont.Small, "(100%)")
            maxWidth = math.max(maxWidth, width + scroll + 2)
        end
    end
    each(self.listbox)
    each(self.bodyworklist)
    self.listWidth = maxWidth
    self:updateLayout()
end
M._relabel = relabel

local function install()
    registerOverlay()
    local V = ISVehicleMechanics
    if type(V) ~= "table" or V.__jvpbell47Names then return end
    local baseInit, baseTip = V.initParts, V.renderCarOverlayTooltip
    if type(baseInit) ~= "function" then return end
    V.__jvpbell47Names = true
    V.initParts = function(self, ...)
        local r = baseInit(self, ...)
        if self and ours(self.vehicle) then
            local ok, err = pcall(relabel, self)
            if not ok then JVPBell47.log("mechanics names skipped: " .. tostring(err)) end
        end
        return r
    end
    if type(baseTip) == "function" then
        V.renderCarOverlayTooltip = function(self, partProps, part, carType, ...)
            local r = baseTip(self, partProps, part, carType, ...)
            if self and ours(self.vehicle) and self.tooltip then
                local nm = nameFor(part)
                if nm then pcall(function() self.tooltip:setName(nm) end) end
            end
            return r
        end
    end
end

Events.OnGameBoot.Add(install)
Events.OnGameStart.Add(install)

return M
