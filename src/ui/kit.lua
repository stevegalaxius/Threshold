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
	  Kit.fit(font, s, w)                 one line cut to fit, with an ellipsis
	  Kit.mouse()                         the pointer, or far off the screen
	                                      while drawing something it's not over
	                                      (a window behind another)
	  Kit.clip(x, y, w, h), Kit.unclip()  a scissor inside the one already set
	                                      (a list in a window stays in it)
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

-- One line of text cut to fit, with an ellipsis.
function Kit.fit(font, s, w)
	if font:getWidth(s) <= w then return s end
	local n = #s
	repeat
		n = n - 1
		-- (never half a UTF-8 character: LÖVE can't measure or print one)
		while n > 0 and s:byte(n + 1) >= 128 and s:byte(n + 1) < 192 do n = n - 1 end
	until n <= 0 or font:getWidth(s:sub(1, n) .. "...") <= w
	n = math.max(0, n)
	return s:sub(1, n) .. "..."
end

local away = false
function Kit.pointer(here) away = not here end
function Kit.mouse()
	if away then return -1e5, -1e5 end
	return love.mouse.getPosition()
end

local clips = {}
function Kit.clip(x, y, w, h)
	local lg = love.graphics
	local a, b, c, d = lg.getScissor()
	clips[#clips + 1] = a and { a, b, c, d } or false
	w, h = math.max(0, w), math.max(0, h)
	if a then lg.intersectScissor(x, y, w, h) else lg.setScissor(x, y, w, h) end
end
function Kit.unclip()
	local s = table.remove(clips)
	if s then love.graphics.setScissor(s[1], s[2], s[3], s[4]) else love.graphics.setScissor() end
end

return Kit
