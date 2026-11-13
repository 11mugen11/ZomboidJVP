-- Navara D40 cabin interior: a nodisplay part whose model is the cabin mesh seen through the glass.
JVPNavaraInterior = JVPNavaraInterior or {}
function JVPNavaraInterior.Init(vehicle, part)
    part:setModelVisible("Default", true)
end
