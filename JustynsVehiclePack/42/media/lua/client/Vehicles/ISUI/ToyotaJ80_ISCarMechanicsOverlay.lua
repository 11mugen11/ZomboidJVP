local function BZ_LCJ80MechanicsOverlay()
      
    
    require "Vehicles/ISUI/ISCarMechanicsOverlay"
    
    local xoffset = 10*1; --BaseOffSet * PictureScaling
    local yoffset = 200*1;

    ISCarMechanicsOverlay.CarList["Base.ToyotaJ80"] = {imgPrefix = "ToyotaJ80_", x=xoffset,y=yoffset, PartList = {}};

    ISCarMechanicsOverlay.PartList.DoorFrontLeft.vehicles.ToyotaJ80_       = {x=xoffset+65,    y=yoffset+239,  x2=xoffset+75,  y2=yoffset+311};
    ISCarMechanicsOverlay.PartList.DoorFrontRight.vehicles.ToyotaJ80_      = {x=xoffset+188,   y=yoffset+240,  x2=xoffset+200, y2=yoffset+311};
    ISCarMechanicsOverlay.PartList.DoorRearLeft.vehicles.ToyotaJ80_        = {x=xoffset+65,    y=yoffset+316,  x2=xoffset+75,  y2=yoffset+375};
    ISCarMechanicsOverlay.PartList.DoorRearRight.vehicles.ToyotaJ80_       = {x=xoffset+188,   y=yoffset+312,  x2=xoffset+200, y2=yoffset+375};

    ISCarMechanicsOverlay.PartList.WindowFrontLeft.vehicles.ToyotaJ80_     = {x=xoffset+75,    y=yoffset+275,  x2=xoffset+84, y2=yoffset+310};
    ISCarMechanicsOverlay.PartList.WindowFrontRight.vehicles.ToyotaJ80_    = {x=xoffset+181,   y=yoffset+275,  x2=xoffset+186, y2=yoffset+310};
    ISCarMechanicsOverlay.PartList.WindowRearLeft.vehicles.ToyotaJ80_      = {x=xoffset+75,    y=yoffset+321,  x2=xoffset+84, y2=yoffset+368};
    ISCarMechanicsOverlay.PartList.WindowRearRight.vehicles.ToyotaJ80_     = {x=xoffset+181,   y=yoffset+321,  x2=xoffset+186, y2=yoffset+368};

    ISCarMechanicsOverlay.PartList.WindshieldRear.vehicles.ToyotaJ80_      = {x=xoffset+93,    y=yoffset+455,  x2=xoffset+170, y2=yoffset+453};
    ISCarMechanicsOverlay.PartList.Windshield.vehicles.ToyotaJ80_          = {x=xoffset+90,    y=yoffset+240,  x2=xoffset+174, y2=yoffset+270};

    ISCarMechanicsOverlay.PartList.Engine.vehicles.ToyotaJ80_              = {x=xoffset+132,   y=yoffset+32,  x2=xoffset+230, y2=yoffset+105};
    ISCarMechanicsOverlay.PartList.EngineDoor.vehicles.ToyotaJ80_          = {x=xoffset+80,    y=yoffset+150,  x2=xoffset+183, y2=yoffset+225};
    --ISCarMechanicsOverlay.PartList.TruckBed.vehicles.ToyotaJ80_            = {x=xoffset+94,    y=yoffset+418,  x2=xoffset+192, y2=yoffset+469};
    ISCarMechanicsOverlay.PartList.Battery.vehicles.ToyotaJ80_             = {x=xoffset+34,    y=yoffset+54, x2=xoffset+122, y2=yoffset+90};
    ISCarMechanicsOverlay.PartList.GasTank.vehicles.ToyotaJ80_             = {x=xoffset+44,     y=yoffset+500, x2=xoffset+130, y2=yoffset+555};
    ISCarMechanicsOverlay.PartList.Muffler.vehicles.ToyotaJ80_             = {x=xoffset+162,    y=yoffset+493, x2=xoffset+200, y2=yoffset+562};

    ISCarMechanicsOverlay.PartList.HeadlightLeft.vehicles.ToyotaJ80_       = {x=xoffset+82,     y=yoffset+140, x2=xoffset+130, y2=yoffset+150};
    ISCarMechanicsOverlay.PartList.HeadlightRight.vehicles.ToyotaJ80_      = {x=xoffset+160,    y=yoffset+140, x2=xoffset+180, y2=yoffset+150};

    ISCarMechanicsOverlay.PartList.SuspensionFrontLeft.vehicles.ToyotaJ80_ = {x=xoffset+9,     y=yoffset+160,  x2=xoffset+47, y2=yoffset+200};
    ISCarMechanicsOverlay.PartList.BrakeFrontLeft.vehicles.ToyotaJ80_      = {x=xoffset+9,     y=yoffset+200,  x2=xoffset+47, y2=yoffset+235};

    ISCarMechanicsOverlay.PartList.SuspensionRearLeft.vehicles.ToyotaJ80_  = {x=xoffset+9,     y=yoffset+350,  x2=xoffset+47, y2=yoffset+400};
    ISCarMechanicsOverlay.PartList.BrakeRearLeft.vehicles.ToyotaJ80_       = {x=xoffset+9,     y=yoffset+386,  x2=xoffset+47, y2=yoffset+438};

    ISCarMechanicsOverlay.PartList.SuspensionFrontRight.vehicles.ToyotaJ80_= {x=xoffset+220,   y=yoffset+160,  x2=xoffset+257, y2=yoffset+200};
    ISCarMechanicsOverlay.PartList.BrakeFrontRight.vehicles.ToyotaJ80_     = {x=xoffset+220,   y=yoffset+200,  x2=xoffset+257, y2=yoffset+235};
    
    ISCarMechanicsOverlay.PartList.SuspensionRearRight.vehicles.ToyotaJ80_ = {x=xoffset+220,   y=yoffset+350,  x2=xoffset+257, y2=yoffset+400};
    ISCarMechanicsOverlay.PartList.BrakeRearRight.vehicles.ToyotaJ80_      = {x=xoffset+220,   y=yoffset+386,  x2=xoffset+257, y2=yoffset+438};

    ISCarMechanicsOverlay.PartList.TireFrontLeft.vehicles.ToyotaJ80_       = {x=xoffset+60,   y=yoffset+173,  x2=xoffset+70, y2=yoffset+225};
    ISCarMechanicsOverlay.PartList.TireRearLeft.vehicles.ToyotaJ80_        = {x=xoffset+60,   y=yoffset+384,  x2=xoffset+70, y2=yoffset+441};

    ISCarMechanicsOverlay.PartList.TireFrontRight.vehicles.ToyotaJ80_      = {x=xoffset+195,   y=yoffset+173,  x2=xoffset+205, y2=yoffset+225};
    ISCarMechanicsOverlay.PartList.TireRearRight.vehicles.ToyotaJ80_       = {x=xoffset+195,   y=yoffset+384,  x2=xoffset+205, y2=yoffset+441};

    end
    Events.OnInitWorld.Add(BZ_LCJ80MechanicsOverlay) 