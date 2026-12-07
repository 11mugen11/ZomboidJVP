-- The Vehicle Mechanics window, for this aircraft only - the Java VX-9's, ported.
--
--   SCHEMATIC  ISVehicleMechanics:renderCarOverlay looks the vehicle up by script name in
--              ISCarMechanicsOverlay.CarList and draws <imgPrefix>base.png plus one image per
--              part. Without an entry the left panel is empty. Our images are this JVPEC135's own
--              top-down schematic and transparent per-part layers, drawn from its mesh by
--              tools/build_mechanics_overlay.py under a jvpec135_ prefix, and each part's
--              click/hover rectangle gets a "jvpec135_" entry - vanilla's own per-vehicle
--              mechanism - so the hitboxes sit on the helicopter, not a car.
--   PART NAMES Translations are ONE global namespace, so renaming "SeatFrontLeft" in a json
--              would rename every car's driver seat. Instead initParts() is wrapped: the
--              original builds the list untouched, then - only when the vehicle is exactly
--              this script - the rows are relabelled ("Pilot Seat", "Door Gunner (Left)").
--
-- Every table touched only gains keys for this one vehicle; every other vehicle is untouched.

require "JVPEC135/Config"

local M = {}
JVPEC135.Mechanics = M

local PREFIX = "jvpec135_"

-- The parts this aircraft has, as click boxes on the schematic. WRITTEN BY
-- tools/build_mechanics_overlay.py from the same rectangles as the part images - edit
-- the REGIONS there and re-run it, never these numbers by hand.
local HOTSPOTS = {
    { part = "Battery", x = 120, y = 79, x2 = 143, y2 = 99 },
    { part = "DoorFrontLeft", x = 90, y = 100, x2 = 98, y2 = 135 },
    { part = "DoorFrontRight", x = 165, y = 100, x2 = 173, y2 = 135 },
    { part = "Engine", x = 106, y = 170, x2 = 157, y2 = 225 },
    { part = "GasTank", x = 110, y = 138, x2 = 153, y2 = 161 },
    { part = "HeadlightLeft", x = 113, y = 28, x2 = 129, y2 = 40 },
    { part = "HeadlightRight", x = 134, y = 28, x2 = 150, y2 = 40 },
    { part = "Muffler", x = 108, y = 229, x2 = 154, y2 = 249 },
    { part = "WindowFrontLeft", x = 90, y = 75, x2 = 98, y2 = 100 },
    { part = "WindowFrontRight", x = 165, y = 75, x2 = 173, y2 = 100 },
    { part = "Windshield", x = 110, y = 42, x2 = 153, y2 = 73 },
}

-- The JVPEC135's seats, in the vehicle script's seat order: two pilots side by side, two behind them.
M.NAMES = {
    SeatFrontLeft = "Pilot Seat",
    SeatFrontRight = "Co-Pilot Seat",
    SeatRearLeft = "Rear Seat (Left)",
    SeatRearRight = "Rear Seat (Right)",
    PassengerCompartment = "Troop Cabin",
    GloveBox = "Cockpit Stowage",
    Engine = "Twin Turboshaft Engines",
    GasTank = "Fuel System",
    Battery = "Electrical System",
    Muffler = "Exhaust / IR Suppressors",
    EngineDoor = "Engine Cowling",
    Windshield = "Cockpit Windshield",
    WindowFrontLeft = "Cockpit Window (Left)",
    WindowFrontRight = "Cockpit Window (Right)",
    DoorFrontLeft = "Pilot Door",
    DoorFrontRight = "Co-Pilot Door",
    HeadlightLeft = "Landing Light (Left)",
    HeadlightRight = "Landing Light (Right)",
    Radio = "Avionics / Radio",
    Heater = "Cabin Heater",
}

local function ours(v) return v ~= nil and JVPEC135.isAircraft(v) end

local function nameFor(part)
    return part and M.NAMES[part:getId()] or nil
end

local function registerOverlay()
    local O = ISCarMechanicsOverlay
    if type(O) ~= "table" or type(O.CarList) ~= "table" or type(O.PartList) ~= "table" then return false end
    if not O.CarList[JVPEC135.SCRIPT] then
        O.CarList[JVPEC135.SCRIPT] = { imgPrefix = PREFIX, x = 10, y = 0 }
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
    if type(V) ~= "table" or V.__jvpec135Names then return end
    local baseInit, baseTip = V.initParts, V.renderCarOverlayTooltip
    if type(baseInit) ~= "function" then return end
    V.__jvpec135Names = true
    V.initParts = function(self, ...)
        local r = baseInit(self, ...)
        if self and ours(self.vehicle) then
            local ok, err = pcall(relabel, self)
            if not ok then JVPEC135.log("mechanics names skipped: " .. tostring(err)) end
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
