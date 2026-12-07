local distributionTable = VehicleDistributions[1]

VehicleDistributions.JVPDEF89gunrack = {
    rolls = 1,
    items = {
    	"Base.AssaultRifle", 100,
    }
}

VehicleDistributions.JVPDEF89GloveBox = {
    rolls = 1,
    items = {
        "Base.JVPDefenderMagazine", 60,
        "Base.Pen", 4,
        "Base.Pencil", 4,
        "Base.Cigarettes", 5,
        "Base.Lighter", 5,
        "Base.Matches", 3,
        "Base.Tissue", 2,
    },
    junk = ClutterTables.GloveBoxJunk,
}

VehicleDistributions.JVPDEF89 = {

	GloveBox = VehicleDistributions.JVPDEF89GloveBox;
	JVPDEF89Trunk = VehicleDistributions.TrunkHeavy;
    JVPDEF89Trunk130 = VehicleDistributions.TrunkHeavy;
    JVPDEF89TruckBedAddon = VehicleDistributions.TrunkHeavy;
    JVPDEF89Roofrack = VehicleDistributions.GloveBox;
    JVPDEF89CenterConsole = VehicleDistributions.GloveBox;
    JVPDEF89StorageLeft = VehicleDistributions.GloveBox;
    JVPDEF89StorageRight = VehicleDistributions.GloveBox;
    DAMNGunrack = VehicleDistributions.JVPDEF89gunrack;
}

-- JVP: only the Defender 90 is in this pack.
distributionTable["JVPDefender90"] = { Normal = VehicleDistributions.JVPDEF89; }
