--[[
	The main menu: the THRESHOLD title (the intro's word, at rest) over
	Continue, New Game, Load Game, Settings and Quit. Picking a game runs
	the intro's dive into the H, and the slow start-up (content, universe,
	the save) happens behind it as before.

	MainMenu.open(start) shows it; start(slot) is called with the save slot
	to load, or nil for a new game.
]]
local Intro = require("src.ui.intro")
local List = require("src.ui.menu_list")
local Save = require("src.save")
local HUD = require("src.hud")
local Scene = require("src.ui.menu_scene")

local MainMenu = {}
local list, starter

local WIDTH = 360

local function go(slot)
	list = nil
	love.mouse.setVisible(false)
	starter(slot)
end

local function root()
	local newest = Save.newest()
	return { items = {
		{ label = "Continue", enabled = newest ~= nil, run = function() go(newest) end },
		{ label = "New Game", run = function() go(nil) end },
		{ label = "Load Game", enabled = newest ~= nil,
			run = function() return List.slots("LOAD GAME", false, go, function() return "Esc to go back" end) end },
		{ label = "Settings", run = function() return List.settings end },
		{ label = "Quit", run = function() love.event.quit() end },
	} }
end

function MainMenu.open(start)
	starter = start
	list = List.new(root)
	if not Save.newest() then list.sel = 2 end
	love.mouse.setVisible(true)
end

function MainMenu.isOpen() return list ~= nil end

local function origin()
	local w = love.graphics.getWidth()
	return (w - WIDTH) / 2, Intro.titleBottom() + 40
end

function MainMenu.draw()
	love.graphics.clear(Intro.SKY)
	Scene.update(love.timer.getDelta())
	Scene.draw()
	Intro.drawTitle()
	local x, y = origin()
	list:draw(x, y, WIDTH)
	love.graphics.setFont(HUD.font(11)); love.graphics.setColor(HUD.DIM)
	love.graphics.printf("Arrows and Enter, or click", 0, love.graphics.getHeight() - 28, love.graphics.getWidth(), "center")
	love.graphics.setColor(1, 1, 1)
end

function MainMenu.keypressed(key)
	list:keypressed(key)
end

function MainMenu.mousepressed(mx, my, button)
	if button ~= 1 then return end
	local x, y = origin()
	list:mousepressed(x, y, WIDTH, mx, my)
end

return MainMenu
