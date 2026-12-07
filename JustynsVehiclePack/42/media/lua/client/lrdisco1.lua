local function info()

	-- The Camel Trophy is the only Discovery in the pack (plain and bull-bar removed 2026-11-26).
	ISCarMechanicsOverlay.CarList["Base.lrdisco1camel"] = {imgPrefix = "suv_", x=10,y=0};

end


Events.OnInitWorld.Add(info);