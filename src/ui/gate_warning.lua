--[[
	The window at a wildcat site's gate in (src/sites.lua, a gate piece with
	warning = true): the site's flavour text, and that there's no way back
	until the whole crew is beaten. Held at the breech while it's up, like
	the driver's targeting window (game.driverMenu = { driver, warning }).
	Enter or Engage goes through (Game:engageGate); Esc or Turn back
	drifts you free (Game:closeDriverMenu).
]]
local HUD = require("src.hud")
local Kit = require("src.ui.kit")
local Station = require("src.ui.station")
local lg = love.graphics
local W = {}

function W.isOpen(game) return game.driverMenu ~= nil and game.driverMenu.warning == true end

local function layout()
	local x, y, w, h = Station.body()
	h = math.max(h, 210)
	local bw = math.floor((w - 24) / 2)
	return { x = x, y = y, w = w, h = h,
		engage = { x = x, y = y + h - 44, w = bw, h = 40 },
		back = { x = x + w - bw, y = y + h - 44, w = bw, h = 40 } }
end
local inside = require("src.ui.kit").inside

local function button(r, label, hot, color)
	lg.setColor(color[1], color[2], color[3], hot and 0.35 or 0.15)
	lg.rectangle("fill", r.x, r.y, r.w, r.h, 4, 4)
	lg.setColor(color)
	lg.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 4, 4)
	lg.printf(label, r.x, r.y + 12, r.w, "center")
end

function W.title(game) return "Acceleration gate: " .. (game.driverMenu and game.driverMenu.driver.name or "gate") end
function W.draw(game)
	if not W.isOpen(game) then return end
	local g = game.driverMenu.driver
	local L = layout()
	local mx, my = Kit.mouse()
	lg.setFont(HUD.font(13))
	lg.setColor(HUD.INK)
	lg.printf(g.warning or "", L.x, L.y + 4, L.w)
	lg.setColor(HUD.WARN)
	lg.printf("There is no way back through this gate. The only way out is past every hostile inside.",
		L.x, L.y + L.h - 92, L.w)
	lg.setFont(HUD.font(13))
	button(L.engage, "ENGAGE  [Enter]", inside(L.engage, mx, my), HUD.WARN)
	button(L.back, "TURN BACK  [Esc]", inside(L.back, mx, my), HUD.AQUA)
	return L.h
end

function W.keypressed(game, key)
	if not W.isOpen(game) then return false end
	if key == "escape" then game:closeDriverMenu()
	elseif key == "return" or key == "kpenter" then game:engageGate()
	else return false end
	return true
end

function W.mousepressed(game, mx, my, button)
	if not W.isOpen(game) then return false end
	if button ~= 1 then return true end
	local L = layout()
	if inside(L.engage, mx, my) then game:engageGate()
	elseif inside(L.back, mx, my) then game:closeDriverMenu() end
	return true
end

return W
