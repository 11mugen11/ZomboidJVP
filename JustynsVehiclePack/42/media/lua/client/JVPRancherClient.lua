-- Dash Rancher Overland: the mechanics screen uses the vanilla Rancher's overlay images.
local function overlay()
    local list = ISCarMechanicsOverlay and ISCarMechanicsOverlay.CarList
    if list and list["Base.OffRoad"] then list["Base.JVPRancher"] = list["Base.OffRoad"] end
end
Events.OnInitWorld.Add(overlay)
