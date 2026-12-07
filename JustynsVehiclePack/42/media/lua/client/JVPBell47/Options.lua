-- The JVPBell47's options, in Options > Mods > JVPBell47 (B42's own PZAPI.ModOptions - no dependency).
--
-- 10-17 (Jay: "cant seem to lower volume of heli through vanilla settings need a way for all 5 new helis in game
-- options"): a volume slider, 0-100, read by Audio.lua for every rotor sound (on top of the game's own Sound and
-- Vehicle engine sliders, which Audio.lua applies by hand - they never reach a mod's sound file by themselves).
--
-- The game reads the saved values only when its options screen opens, so load() runs here once, at boot; saving is
-- the options screen's job. Without PZAPI (the tests, an old build) the volume is full.

require "JVPBell47/Config"

local O = {}
JVPBell47.Options = O

O.DEFAULT_VOLUME = 100
local options = nil

function O.register()
    if options or not (PZAPI and PZAPI.ModOptions) then return end
    options = PZAPI.ModOptions:create("JVPBell47Helicopter", "IGUI_JVPBell47_Options")
    options:addDescription("IGUI_JVPBell47_OptionsHelp")
    options:addSlider("volume", "IGUI_JVPBell47_Volume", 0, 100, 5, O.DEFAULT_VOLUME)
    PZAPI.ModOptions:load()
end

-- 0..1: the volume slider (100 until the player moves it).
function O.volume()
    local opt = options and options:getOption("volume")
    local v = opt and tonumber(opt:getValue())
    if not v then v = O.DEFAULT_VOLUME end
    if v < 0 then v = 0 elseif v > 100 then v = 100 end
    return v / 100
end

local ok, err = pcall(O.register)
if not ok then
    options = nil
    JVPBell47.log("OPTIONS ERROR, the volume stays full: " .. tostring(err))
end

return O
