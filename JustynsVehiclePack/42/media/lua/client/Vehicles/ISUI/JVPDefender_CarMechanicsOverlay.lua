require "DAMN_MechOverlay";
--
--##########JVPDefender90##########
--
DAMN.MechOverlay:addParts({
    ["Base.JVPDefender90"] = "JVPDefender90_",
}, {
    Battery = {img="battery", x=13,y=103,x2=55,y2=134},
    --
    SuspensionFrontLeft = {img="suspension_front_left", x=13,y=143,x2=55,y2=181},
    SuspensionFrontRight = {img="suspension_front_right", x=228,y=143,x2=270,y2=181},
    SuspensionRearLeft = {img="suspension_rear_left", x=13,y=316,x2=55,y2=354},
    SuspensionRearRight = {img="suspension_rear_right", x=228,y=316,x2=270,y2=354},
    --
    BrakeFrontLeft = {img="brake_front_left", x=14,y=181,x2=55,y2=218},
    BrakeFrontRight = {img="brake_front_right", x=228,y=181,x2=270,y2=218},
    BrakeRearLeft = {img="brake_rear_left", x=13,y=354,x2=55,y2=391},
    BrakeRearRight = {img="brake_rear_right", x=228,y=354,x2=270,y2=391},
    --
    TireFrontLeft = {img="wheel_front_left", x=13,y=218,x2=55,y2=258},
    TireFrontRight = {img="wheel_front_right", x=228,y=218,x2=270,y2=258},
    TireRearLeft = {img="wheel_rear_left", x=13,y=391,x2=55,y2=431},
    TireRearRight = {img="wheel_rear_right", x=228,y=391,x2=270,y2=431},
    --
    DoorFrontLeft = {img="door_front_left", x=78,y=225,x2=85,y2=292},
    DoorFrontRight = {img="door_front_right", x=197,y=225,x2=202,y2=292},
    --
    Engine = {img="engine", x=141,y=142,x2=193,y2=223},
    --
    EngineDoor = {img="hood", x=90,y=142,x2=141,y2=223},
    --
    TrunkDoor = {img="trunk", x=92,y=396,x2=190,y2=399},
    --
    WindowFrontLeft = {img="window_front_left", x=85,y=249,x2=90,y2=289},
    WindowFrontRight = {img="window_front_right", x=190,y=249,x2=197,y2=289},
    --
    Windshield = {img="window_windshield", x=95,y=230,x2=187,y2=243},
    --
    GasTank = {img="gastank", x=212,y=490,x2=270,y2=527},
    --
    Muffler = {img="muffler", x=13,y=490,x2=83,y2=527},
    --
    DAMNBumperFront = {img="bullbar", x=98,y=48,x2=141,y2=86},
    DAMNWindshieldArmor = {img="windshield_armor", x=144,y=48,x2=187,y2=86},
    DAMNFrontLeftArmor = {img="door_front_left_armor", x=13,y=268,x2=55,y2=306},
    DAMNFrontRightArmor = {img="door_front_right_armor", x=228,y=268,x2=270,y2=306},
    DAMNWindshieldRearArmor = {img="windshield_rear_armor",x=120,y=490,x2=163,y2=527},
}, 10, 0);
--
-- JVP: only the Defender 90 is in this pack (KI5 also lists the 110, 130, Wolf and trailer).
