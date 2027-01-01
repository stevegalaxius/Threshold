--[[
	Player settings that outlive a save: the window and the help overlay.
	Kept in settings.lua in LÖVE's save folder, written as a plain Lua table
	(the same encoding as saves) and read back in an empty sandbox.

	  Settings.load()        read the file and apply it (at start-up)
	  Settings.set(key, v)   change one, apply it and write the file
	  Settings.store(key, v) just write it (the windows' places)
	  Settings.loaded        a plain launch: the file is in use
	  Settings.LIST          what the settings menu shows, in order
]]
local Save = require("src.save")

local Settings = { values = { fullscreen = false, vsync = true, showHelp = true,
	richPlanets = true, litHulls = true, glow = true, sound = 75, music = 50,
	windows = {} } }      -- where the UI's windows were left (src/ui/windows.lua)
local FILE = "settings.lua"

Settings.LIST = {
	{ key = "fullscreen", label = "Fullscreen" },
	{ key = "vsync", label = "VSync" },
	{ key = "richPlanets", label = "Detailed planets" },
	{ key = "litHulls", label = "Lit hulls, stations and rocks" },
	{ key = "glow", label = "Glow" },
	{ key = "sound", label = "Sound", steps = { 0, 25, 50, 75, 100 } },
	{ key = "music", label = "Music", steps = { 0, 25, 50, 75, 100 } },
	{ key = "showHelp", label = "Controls help on the HUD (H)" },
}

local function apply(v)
	if love.window.getFullscreen() ~= v.fullscreen then love.window.setFullscreen(v.fullscreen, "desktop") end
	love.window.setVSync(v.vsync and 1 or 0)
	require("src.hud").showHelp = v.showHelp
	require("src.planet_look").on = v.richPlanets
	local Light = require("src.render_light")
	Light.hulls, Light.glow = v.litHulls, v.glow
	require("src.sound").volume = (v.sound / 100) ^ 1.5   -- (even steps to the ear)
	require("src.sound").musicVolume = (v.music / 100) ^ 1.5
end

function Settings.load()
	local src = love.filesystem.read(FILE)
	local t = src and Save.decode(src)
	if type(t) == "table" then
		for k, d in pairs(Settings.values) do
			if type(t[k]) == type(d) then Settings.values[k] = t[k] end
		end
	end
	Settings.loaded = true
	apply(Settings.values)
end

function Settings.get(key)
	-- H toggles the help overlay in play, so read that one back live
	if key == "showHelp" then return require("src.hud").showHelp end
	return Settings.values[key]
end

function Settings.set(key, value)
	Settings.values[key] = value
	if key ~= "showHelp" then Settings.values.showHelp = require("src.hud").showHelp end
	apply(Settings.values)
	Settings.store(key, value)
end

-- Keep a value without applying anything.
function Settings.store(key, value)
	Settings.values.showHelp = require("src.hud").showHelp
	Settings.values[key] = value
	love.filesystem.write(FILE, "return " .. Save.encode(Settings.values) .. "\n")
end

return Settings
