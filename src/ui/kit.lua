--[[
	The UI kit: the small pieces every screen draws and hit-tests with, so a
	change to how a button looks or what counts as inside a rect is made
	once. The station frame (header, ledgers, body) is in src/ui/station.lua,
	which builds on this.

	  Kit.inside(r, x, y)                 is (x, y) in rect r? (nil-safe; the
	                                      right and bottom edges are outside)
	  Kit.text(x, y, w, s, size, color, align)   wrapped text in HUD's font
	  Kit.button(r, label, selected, enabled)    the flat aqua button
	  Kit.scroll(value, dy, step, maxValue)      a wheel step, clamped
]]
local HUD = require("src.hud")
local Kit = {}

function Kit.inside(r, x, y)
	return r ~= nil and x >= r.x and y >= r.y and x < r.x + r.w and y < r.y + r.h
end

function Kit.text(x, y, w, s, size, color, align)
	local lg = love.graphics
	lg.setFont(HUD.font(size or 14)); lg.setColor(color or HUD.INK)
	lg.printf(s, x, y, w, align or "left")
end

function Kit.button(r, label, selected, enabled)
	local lg = love.graphics
	lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], selected and .35 or .15)
	lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
	lg.setColor(enabled == false and HUD.DIM or HUD.INK)
	lg.printf(label, r.x, r.y + (r.h - 14) / 2, r.w, "center")
end

function Kit.scroll(value, dy, step, maxValue)
	return math.max(0, math.min(maxValue or math.huge, (value or 0) - dy * (step or 40)))
end

return Kit
