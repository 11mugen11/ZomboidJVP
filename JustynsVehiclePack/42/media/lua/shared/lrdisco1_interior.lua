-- Fitted cabin shell, Defender dash and roof load; removable seats use the native Seat part models.
JVPDiscoveryInterior = JVPDiscoveryInterior or {}
function JVPDiscoveryInterior.Init(vehicle,part)
    part:setModelVisible("Default",true)
end
-- JVPInteriorCabin (2026-12-06): the shell plus the Defender dash / wheel / console / load floor (model DefDash).
-- Both parts are nodisplay with setAllModelsVisible = false, so nothing else ever shows these models.
function JVPDiscoveryInterior.InitCabin(vehicle,part)
    part:setModelVisible("Default",true)
    part:setModelVisible("DefDash",true)
end
