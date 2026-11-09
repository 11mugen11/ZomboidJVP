-- Shared behavior registry for both adventure motorcycles.
JVPBike = JVPBike or {}
local R = {}
JVPBike.Bikes = R
R.profiles = {
    ["Base.JVP_Tenere"] = {normal="Base.JVP_Tenere", mounted="Base.JVP_TenereCarrier", aircraft="Base.JVP_TenereAircraft"},
}
R.profiles["Base.JVP_TenereCarrier"] = R.profiles["Base.JVP_Tenere"]
R.profiles["Base.JVP_TenereAircraft"] = R.profiles["Base.JVP_Tenere"]
function R.IsNormal(name)
    local p = R.profiles[name]
    return p ~= nil and name == p.normal
end
function R.IsMounted(name)
    local p = R.profiles[name]
    return p ~= nil and (name == p.mounted or name == p.aircraft)
end
return R
