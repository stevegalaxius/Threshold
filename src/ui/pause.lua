--[[
	The pause menu. Esc (or Start on a gamepad) stops the game and opens
	it; Esc again, or Resume, carries on. Nothing moves while it's up.

	  1  Resume
	  2  Save game      (pick a slot: the quick save or slots 1-3)
	  3  Load game      (any save, the autosave too)
	  4  Settings       (the same page as the main menu's)
	  5  Reset window layout (src/ui/windows.lua)
	  6  Quit           (saves on the way out, like closing the window)
]]

local HUD = require("src.hud")
local Cargo = require("src.ui.cargo")
local List = require("src.ui.menu_list")

local Pause = { open = false }

local lg = love.graphics
local list

local function note() return Pause.note or "Esc to go back" end

local function root(game)
	return function()
		return { title = "PAUSED", note = Pause.note or "Esc to resume", items = {
			{ label = "Resume", run = function() Pause.toggle(game) end },
			{ label = "Save game", run = function()
				Pause.note = nil
				return List.slots("SAVE GAME", true, function(slot)
					Cargo.clearTrade(game)
					Pause.note = game:saveTo(slot) and "Game saved" or "Save failed"
				end, note)
			end },
			{ label = "Load game", run = function()
				Pause.note = nil
				return List.slots("LOAD GAME", false, function(slot)
					Cargo.clearTrade(game)      -- (or your offer turns up in the loaded world too)
					Cargo.close(game)
					if game:loadFrom(slot) then Pause.open = false else Pause.note = "Couldn't load that save" end
				end, note)
			end },
			{ label = "Settings", run = function() return List.settings end },
			{ label = "Reset window layout", run = function()
				require("src.ui.windows").reset()
				Pause.note = "Windows are back where they started"
			end },
			{ label = "Quit to desktop", run = function() love.event.quit() end },
		} }
	end
end

local WIDTH = 360

local function layout()
	local w, h = lg.getDimensions()
	local ph = 110 + list:height()
	return (w - WIDTH) / 2, (h - ph) / 2, ph
end

function Pause.isOpen() return Pause.open end

-- Esc / Start: open it, or close it if it's up. (Start on the death
-- screen still relaunches, see main.lua.)
function Pause.toggle(game)
	Pause.open, Pause.note = not Pause.open, nil
	if Pause.open then list = List.new(root(game)) end
end

function Pause.draw(game)
	if not Pause.open then return end
	local w, h = lg.getDimensions()
	lg.setColor(0, 0, 0, 0.55)
	lg.rectangle("fill", 0, 0, w, h)
	local x, y, ph = layout()
	HUD.panel(x - 30, y, WIDTH + 60, ph)
	list:draw(x, y + 64, WIDTH)
end

function Pause.keypressed(game, key)
	if not Pause.open then return false end
	if (key == "escape" or key == "backspace") and list:depth() == 1 then Pause.toggle(game) return true end
	list:keypressed(key)
	return true
end

function Pause.mousepressed(game, mx, my, button)
	if not Pause.open then return false end
	if button ~= 1 then return true end
	local x, y = layout()
	list:mousepressed(x, y + 64, WIDTH, mx, my)
	return true
end

return Pause
