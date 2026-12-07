-- Exact whitelist: paint variants share flight systems, never other aircraft.
C172Variants = {}
local V=C172Variants
V.ids={"Base.Cessna172","Base.Cessna172Blue","Base.Cessna172Green","Base.Cessna172Yellow",
    "Base.Cessna172Desert"}
-- The color string doubles as the model-name suffix (C172BushDetail1Desert, Cessna172_PropDesert...).
V.colors={ ["Base.Cessna172"]="", ["Base.Cessna172Blue"]="Blue",
    ["Base.Cessna172Green"]="Green", ["Base.Cessna172Yellow"]="Yellow",
    ["Base.Cessna172Desert"]="Desert" }
-- Human-readable paint name where it differs from the suffix (suffixes cannot hold spaces).
V.labels={ ["Base.Cessna172Desert"]="RAF Desert", ["Base.Cessna172Blue"]="Blue Floatplane" }
function V.label(id) return V.labels[id] or V.colors[id] end
function V.isName(name) return name~=nil and V.colors[name]~=nil end
function V.isVehicle(v) return v~=nil and V.isName(v:getScriptName()) end
function V.model(v,base) return base..(V.colors[v:getScriptName()] or "") end

-- AMPHIBIOUS FLOATPLANE (blue). Everything that differs from the bush taildragger, in mesh units
-- (x the model scale in the world): a level four-point stance on the float wheels instead of the
-- 12.94 degree tail-down one, how far the wheel bottoms (groundY) and the waterline (draftY) sit
-- below the body origin, and the hub lines of the three rolling wheel assemblies (the two dual main
-- pairs and the bow pair). Numbers come from the float mesh (C172Floats.x) - see
-- 42/CESSNA_FLOATPLANE.txt.
V.floats={ ["Base.Cessna172Blue"]={
    parkPitchDeg=0, groundY=0.79, draftY=0.61, gearDatumMax=2.0, groundedMax=2.45, loadSpot=-4.6, loadReach=3.4,
    wheels={
        { id="C172WheelPort", cy=-0.72, cz=-0.45, radius=0.07 },
        { id="C172WheelStarboard", cy=-0.72, cz=-0.45, radius=0.07 },
        { id="C172WheelTail", cy=-0.74, cz=0.66, radius=0.05 },
    } } }
function V.floatSpec(v) return v~=nil and V.floats[v:getScriptName()] or nil end
function V.isFloat(v) return V.floatSpec(v)~=nil end
-- How high the body origin may stand over its floor and still count as down on its gear (m): the
-- bike carrier and the parking brake both refuse an aircraft above it. The bush gear rests at about
-- 1.15 m (limit 1.9); the floatplane stands half a metre taller, so it gets the same margin higher.
V.GROUNDED_MAX_M=1.9
function V.groundedMax(v) local f=V.floatSpec(v); return f and f.groundedMax or V.GROUNDED_MAX_M end

-- The original contact controller toggles all Cessnas together. Keep the same
-- behavior for the three additional, otherwise identical VehicleScripts.
function V.footprints(small,full,clear)
    if not ScriptManager or not ScriptManager.instance then return end
    for _,id in ipairs(V.ids) do
        local script=ScriptManager.instance:getVehicle(id)
        if script then
            local e=script:getExtents()
            if small then e:set(clear,full[2],clear)
            else e:set(full[1],full[2],full[3]) end
        end
    end
end
return V
