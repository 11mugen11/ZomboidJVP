-- World spawns for the Navara D40 steel-tray ute.
if VehicleZoneDistribution then
    local id = "Base.JVPNavaraTray"
    local zones = {
        parkingstall = 4,
        trailerpark  = 6,
        medium       = 4,
        good         = 2,
        bad          = 4,
        junkyard     = 3,
        farm         = 6,
        trades       = 6,
        trafficjamw  = 2,
        trafficjame  = 2,
        trafficjamn  = 2,
        trafficjams  = 2,
    }
    for zone, chance in pairs(zones) do
        local dist = VehicleZoneDistribution[zone]
        if dist and dist.vehicles then
            dist.vehicles[id] = { index = -1, spawnChance = chance }
        end
    end
end
