local distributionTable = VehicleDistributions[1]

VehicleDistributions.MST69GloveBox = {
    rolls = 1,
    items = {
        "Base.69fordMustangMagazine", 60,
        "Base.Pen", 4,
        "Base.Pencil", 4,
        "Base.Cigarettes", 5,
        "Base.Lighter", 5,
        "Base.Matches", 3,
        "Base.Tissue", 2,
    },
    junk = ClutterTables.GloveBoxJunk,
}

VehicleDistributions.MST69holster = {
    rolls = 1,
    items = {
    	"Base.Shotgun", 120,
    }
}

VehicleDistributions.MST69 = {

	GloveBox = VehicleDistributions.MST69GloveBox;
	MST69Trunk = VehicleDistributions.TrunkSports;
    MST69TrunkAP = VehicleDistributions.TrunkSports;
	MST69Roofrack = VehicleDistributions.TrunkSports;
    MST69Holster = VehicleDistributions.MST69holster;
    MST69InteriorCrates = VehicleDistributions.TrunkHeavy;
    MST69RearStorage = VehicleDistributions.TrunkHeavy;
}

distributionTable["69fordMustangEV6"] = { Normal = VehicleDistributions.MST69; }
