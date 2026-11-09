-- Report actual registration once a saved game has started.
JVPBike = JVPBike or {}
local tag = "[JVP] "

function JVPBike.CheckRegistration()
    if not ScriptManager or not ScriptManager.instance then
        print(tag .. "ScriptManager unavailable")
        return
    end
    local manager = ScriptManager.instance
    local ok, err = pcall(function()
        print(tag .. "Yamaha Tenere vehicle=" .. tostring(manager:getVehicle("Base.JVP_Tenere") ~= nil)
            .. "; carrier=" .. tostring(manager:getVehicle("Base.JVP_TenereCarrier") ~= nil)
            .. "; model=" .. tostring(manager:getModelScript("Base.JVP_TenereBody") ~= nil))
    end)
    if not ok then print(tag .. "Registration check failed: " .. tostring(err)) end
end

if Events and Events.OnGameStart then
    Events.OnGameStart.Add(JVPBike.CheckRegistration)
end
