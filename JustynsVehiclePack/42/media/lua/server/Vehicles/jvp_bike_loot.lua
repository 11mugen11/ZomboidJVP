require "Vehicles/VehicleDistributions"
local empty={rolls=0,items={}}
VehicleDistributions.JVPBikeCases={
    BikeCaseFrontLeft=empty,BikeCaseFrontRight=empty,
    BikeCaseRearLeft=empty,BikeCaseRearRight=empty,
    SeatFrontLeft=empty,
}
if VehicleDistributions[1] then
    VehicleDistributions[1].JVP_Tenere={Normal=VehicleDistributions.JVPBikeCases}
end
