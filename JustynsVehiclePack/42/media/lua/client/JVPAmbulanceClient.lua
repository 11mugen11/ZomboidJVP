-- JVP Ambulance: the mechanics screen and the seat chooser use the vanilla ambulance's layout.
local function overlay()
    local list = ISCarMechanicsOverlay and ISCarMechanicsOverlay.CarList
    if list and list["Base.VanAmbulance"] then list["Base.JVPAmbulance"] = list["Base.VanAmbulance"] end
    if SeatOffsetX and SeatOffsetX["Base.VanAmbulance"] then SeatOffsetX["Base.JVPAmbulance"] = SeatOffsetX["Base.VanAmbulance"] end
    if SeatOffsetY and SeatOffsetY["Base.VanAmbulance"] then SeatOffsetY["Base.JVPAmbulance"] = SeatOffsetY["Base.VanAmbulance"] end
end
Events.OnInitWorld.Add(overlay)
