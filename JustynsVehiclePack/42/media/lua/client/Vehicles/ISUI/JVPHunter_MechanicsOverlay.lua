-- Hunter MRAP: mechanics window overlay (left-hand panel). Images:
-- media/ui/vehicles/mechanic overlay/jvphunter_*.png. The turret parts have no overlay spot.
require "Vehicles/ISUI/ISCarMechanicsOverlay"

local P = "jvphunter_"
local L = ISCarMechanicsOverlay

L.CarList["Base.JVPHunterMRAP"] = {imgPrefix = P, x = 10, y = 0}


if not L.PartList["Battery"] then L.PartList["Battery"] = {img = "battery", vehicles = {}} end
L.PartList["Battery"].vehicles = L.PartList["Battery"].vehicles or {}
L.PartList["Battery"].vehicles[P] = {x = 55, y = 72, x2 = 86, y2 = 92}
if not L.PartList["BrakeFrontLeft"] then L.PartList["BrakeFrontLeft"] = {img = "brake_front_left", vehicles = {}} end
L.PartList["BrakeFrontLeft"].vehicles = L.PartList["BrakeFrontLeft"].vehicles or {}
L.PartList["BrakeFrontLeft"].vehicles[P] = {x = 21, y = 213, x2 = 53, y2 = 245}
if not L.PartList["BrakeFrontRight"] then L.PartList["BrakeFrontRight"] = {img = "brake_front_right", vehicles = {}} end
L.PartList["BrakeFrontRight"].vehicles = L.PartList["BrakeFrontRight"].vehicles or {}
L.PartList["BrakeFrontRight"].vehicles[P] = {x = 231, y = 213, x2 = 264, y2 = 245}
if not L.PartList["BrakeRearLeft"] then L.PartList["BrakeRearLeft"] = {img = "brake_rear_left", vehicles = {}} end
L.PartList["BrakeRearLeft"].vehicles = L.PartList["BrakeRearLeft"].vehicles or {}
L.PartList["BrakeRearLeft"].vehicles[P] = {x = 21, y = 402, x2 = 53, y2 = 433}
if not L.PartList["BrakeRearRight"] then L.PartList["BrakeRearRight"] = {img = "brake_rear_right", vehicles = {}} end
L.PartList["BrakeRearRight"].vehicles = L.PartList["BrakeRearRight"].vehicles or {}
L.PartList["BrakeRearRight"].vehicles[P] = {x = 231, y = 402, x2 = 264, y2 = 433}
if not L.PartList["DoorFrontLeft"] then L.PartList["DoorFrontLeft"] = {img = "door_front_left", vehicles = {}} end
L.PartList["DoorFrontLeft"].vehicles = L.PartList["DoorFrontLeft"].vehicles or {}
L.PartList["DoorFrontLeft"].vehicles[P] = {x = 94, y = 266, x2 = 103, y2 = 316}
if not L.PartList["DoorFrontRight"] then L.PartList["DoorFrontRight"] = {img = "door_front_right", vehicles = {}} end
L.PartList["DoorFrontRight"].vehicles = L.PartList["DoorFrontRight"].vehicles or {}
L.PartList["DoorFrontRight"].vehicles[P] = {x = 183, y = 266, x2 = 192, y2 = 316}
if not L.PartList["DoorRearLeft"] then L.PartList["DoorRearLeft"] = {img = "door_rear_left", vehicles = {}} end
L.PartList["DoorRearLeft"].vehicles = L.PartList["DoorRearLeft"].vehicles or {}
L.PartList["DoorRearLeft"].vehicles[P] = {x = 94, y = 319, x2 = 103, y2 = 364}
if not L.PartList["DoorRearRight"] then L.PartList["DoorRearRight"] = {img = "door_rear_right", vehicles = {}} end
L.PartList["DoorRearRight"].vehicles = L.PartList["DoorRearRight"].vehicles or {}
L.PartList["DoorRearRight"].vehicles[P] = {x = 183, y = 319, x2 = 191, y2 = 364}
if not L.PartList["Engine"] then L.PartList["Engine"] = {img = "engine", vehicles = {}} end
L.PartList["Engine"].vehicles = L.PartList["Engine"].vehicles or {}
L.PartList["Engine"].vehicles[P] = {x = 145, y = 52, x2 = 233, y2 = 104}
if not L.PartList["EngineDoor"] then L.PartList["EngineDoor"] = {img = "hood", vehicles = {}} end
L.PartList["EngineDoor"].vehicles = L.PartList["EngineDoor"].vehicles or {}
L.PartList["EngineDoor"].vehicles[P] = {x = 99, y = 155, x2 = 186, y2 = 267}
if not L.PartList["GasTank"] then L.PartList["GasTank"] = {img = "gastank", vehicles = {}} end
L.PartList["GasTank"].vehicles = L.PartList["GasTank"].vehicles or {}
L.PartList["GasTank"].vehicles[P] = {x = 54, y = 504, x2 = 131, y2 = 546}
if not L.PartList["HeadlightLeft"] then L.PartList["HeadlightLeft"] = {img = "headlight_left", vehicles = {}} end
L.PartList["HeadlightLeft"].vehicles = L.PartList["HeadlightLeft"].vehicles or {}
L.PartList["HeadlightLeft"].vehicles[P] = {x = 97, y = 168, x2 = 104, y2 = 168}
if not L.PartList["HeadlightRight"] then L.PartList["HeadlightRight"] = {img = "headlight_right", vehicles = {}} end
L.PartList["HeadlightRight"].vehicles = L.PartList["HeadlightRight"].vehicles or {}
L.PartList["HeadlightRight"].vehicles[P] = {x = 181, y = 168, x2 = 189, y2 = 168}
if not L.PartList["Muffler"] then L.PartList["Muffler"] = {img = "muffler", vehicles = {}} end
L.PartList["Muffler"].vehicles = L.PartList["Muffler"].vehicles or {}
L.PartList["Muffler"].vehicles[P] = {x = 187, y = 492, x2 = 206, y2 = 554}
if not L.PartList["SuspensionFrontLeft"] then L.PartList["SuspensionFrontLeft"] = {img = "suspension_front_left", vehicles = {}} end
L.PartList["SuspensionFrontLeft"].vehicles = L.PartList["SuspensionFrontLeft"].vehicles or {}
L.PartList["SuspensionFrontLeft"].vehicles[P] = {x = 22, y = 181, x2 = 54, y2 = 213}
if not L.PartList["SuspensionFrontRight"] then L.PartList["SuspensionFrontRight"] = {img = "suspension_front_right", vehicles = {}} end
L.PartList["SuspensionFrontRight"].vehicles = L.PartList["SuspensionFrontRight"].vehicles or {}
L.PartList["SuspensionFrontRight"].vehicles[P] = {x = 233, y = 181, x2 = 264, y2 = 213}
if not L.PartList["SuspensionRearLeft"] then L.PartList["SuspensionRearLeft"] = {img = "suspension_rear_left", vehicles = {}} end
L.PartList["SuspensionRearLeft"].vehicles = L.PartList["SuspensionRearLeft"].vehicles or {}
L.PartList["SuspensionRearLeft"].vehicles[P] = {x = 22, y = 369, x2 = 54, y2 = 401}
if not L.PartList["SuspensionRearRight"] then L.PartList["SuspensionRearRight"] = {img = "suspension_rear_right", vehicles = {}} end
L.PartList["SuspensionRearRight"].vehicles = L.PartList["SuspensionRearRight"].vehicles or {}
L.PartList["SuspensionRearRight"].vehicles[P] = {x = 233, y = 369, x2 = 264, y2 = 401}
if not L.PartList["TireFrontLeft"] then L.PartList["TireFrontLeft"] = {img = "wheel_front_left", vehicles = {}} end
L.PartList["TireFrontLeft"].vehicles = L.PartList["TireFrontLeft"].vehicles or {}
L.PartList["TireFrontLeft"].vehicles[P] = {x = 80, y = 187, x2 = 85, y2 = 237}
if not L.PartList["TireFrontRight"] then L.PartList["TireFrontRight"] = {img = "wheel_front_right", vehicles = {}} end
L.PartList["TireFrontRight"].vehicles = L.PartList["TireFrontRight"].vehicles or {}
L.PartList["TireFrontRight"].vehicles[P] = {x = 201, y = 187, x2 = 206, y2 = 238}
if not L.PartList["TireRearLeft"] then L.PartList["TireRearLeft"] = {img = "wheel_rear_left", vehicles = {}} end
L.PartList["TireRearLeft"].vehicles = L.PartList["TireRearLeft"].vehicles or {}
L.PartList["TireRearLeft"].vehicles[P] = {x = 80, y = 369, x2 = 99, y2 = 424}
if not L.PartList["TireRearRight"] then L.PartList["TireRearRight"] = {img = "wheel_rear_right", vehicles = {}} end
L.PartList["TireRearRight"].vehicles = L.PartList["TireRearRight"].vehicles or {}
L.PartList["TireRearRight"].vehicles[P] = {x = 187, y = 369, x2 = 206, y2 = 424}
if not L.PartList["TruckBed"] then L.PartList["TruckBed"] = {img = "trunk", vehicles = {}} end
L.PartList["TruckBed"].vehicles = L.PartList["TruckBed"].vehicles or {}
L.PartList["TruckBed"].vehicles[P] = {x = 99, y = 367, x2 = 186, y2 = 443}
if not L.PartList["WindowFrontLeft"] then L.PartList["WindowFrontLeft"] = {img = "window_front_left", vehicles = {}} end
L.PartList["WindowFrontLeft"].vehicles = L.PartList["WindowFrontLeft"].vehicles or {}
L.PartList["WindowFrontLeft"].vehicles[P] = {x = 98, y = 278, x2 = 105, y2 = 309}
if not L.PartList["WindowFrontRight"] then L.PartList["WindowFrontRight"] = {img = "window_front_right", vehicles = {}} end
L.PartList["WindowFrontRight"].vehicles = L.PartList["WindowFrontRight"].vehicles or {}
L.PartList["WindowFrontRight"].vehicles[P] = {x = 180, y = 278, x2 = 188, y2 = 309}
if not L.PartList["WindowRearLeft"] then L.PartList["WindowRearLeft"] = {img = "window_rear_left", vehicles = {}} end
L.PartList["WindowRearLeft"].vehicles = L.PartList["WindowRearLeft"].vehicles or {}
L.PartList["WindowRearLeft"].vehicles[P] = {x = 98, y = 337, x2 = 105, y2 = 353}
if not L.PartList["WindowRearRight"] then L.PartList["WindowRearRight"] = {img = "window_rear_right", vehicles = {}} end
L.PartList["WindowRearRight"].vehicles = L.PartList["WindowRearRight"].vehicles or {}
L.PartList["WindowRearRight"].vehicles[P] = {x = 180, y = 337, x2 = 187, y2 = 353}
if not L.PartList["Windshield"] then L.PartList["Windshield"] = {img = "window_windshield", vehicles = {}} end
L.PartList["Windshield"].vehicles = L.PartList["Windshield"].vehicles or {}
L.PartList["Windshield"].vehicles[P] = {x = 105, y = 260, x2 = 181, y2 = 276}
