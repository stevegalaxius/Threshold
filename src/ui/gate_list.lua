--[[
	The list at a planet's gate to deadspace (src/deadspace.lua): the
	destinations you know there, up while the gate holds you at its breech
	(game.driverMenu = { driver, deep }). Pick one and it fires you at it
	(Game:engageGate); Esc or Leave drifts you free (Game:closeDriverMenu).
]]
local HUD = require("src.hud")
local Kit = require("src.ui.kit")
local lg = love.graphics
local inside = Kit.inside
local W = {}

function W.isOpen(game) return game.driverMenu ~= nil and game.driverMenu.deep == true end

local ROW = 54
local function layout(game)
	local w, h = lg.getDimensions()
	local list = require("src.deadspace").known(game.universe, game.driverMenu.driver.gate.deep)
	local pw, ph = 520, 156 + math.max(1, #list) * ROW
	local x, y = math.floor((w - pw) / 2), math.floor((h - ph) / 2)
	local L = { x = x, y = y, w = pw, h = ph, list = list, rows = {},
		leave = { x = x + pw - 204, y = y + ph - 58, w = 180, h = 38 } }
	for i in ipairs(list) do L.rows[i] = { x = x + 24, y = y + 60 + (i - 1) * ROW, w = pw - 48, h = ROW - 8 } end
	return L
end

-- What a row says under the name: how long it will stay open.
local function detail(game, inst)
	local left = require("src.deadspace").timeLeft(game.universe, inst)
	return left and ("Closes in about %d min"):format(math.max(1, math.ceil(left / 60))) or "Open"
end

function W.draw(game)
	if not W.isOpen(game) then return end
	local menu = game.driverMenu
	local L = layout(game)
	local mx, my = love.mouse.getPosition()
	menu.pick = math.max(1, math.min(menu.pick or 1, math.max(1, #L.list)))
	HUD.panel(L.x, L.y, L.w, L.h)
	local col = require("src.deadspace").COLOR
	Kit.text(L.x + 24, L.y + 20, L.w - 48, (menu.driver.name or "GATE"):upper(), 16, col)
	if #L.list == 0 then
		Kit.text(L.x + 24, L.y + 66, L.w - 48, "No known destinations.", 14)
	end
	for i, inst in ipairs(L.list) do
		local r = L.rows[i]
		if inside(r, mx, my) then menu.pick = i end
		local on = menu.pick == i
		lg.setColor(col[1], col[2], col[3], on and 0.28 or 0.1)
		lg.rectangle("fill", r.x, r.y, r.w, r.h, 4, 4)
		lg.setColor(col[1], col[2], col[3], on and 1 or 0.5)
		lg.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 4, 4)
		Kit.text(r.x + 14, r.y + 7, r.w - 28, require("src.sites").name(inst), 14)
		Kit.text(r.x + 14, r.y + 26, r.w - 28, detail(game, inst), 11, HUD.DIM)
		if on then Kit.text(r.x + 14, r.y + 15, r.w - 28, "FIRE  [Enter]", 12, col, "right") end
	end
	Kit.button(L.leave, "LEAVE  [Esc]", inside(L.leave, mx, my))
end

function W.keypressed(game, key)
	if not W.isOpen(game) then return false end
	local menu = game.driverMenu
	local list = require("src.deadspace").known(game.universe, menu.driver.gate.deep)
	local n = #list
	menu.pick = math.max(1, math.min(menu.pick or 1, math.max(1, n)))
	if key == "escape" then game:closeDriverMenu()
	elseif key == "down" or key == "s" then menu.pick = menu.pick % math.max(1, n) + 1
	elseif key == "up" or key == "w" then menu.pick = (menu.pick - 2) % math.max(1, n) + 1
	elseif (key == "return" or key == "kpenter") and list[menu.pick] then game:engageGate(list[menu.pick].id) end
	return true
end

function W.mousepressed(game, mx, my, button)
	if not W.isOpen(game) then return false end
	if button ~= 1 then return true end
	local L = layout(game)
	if inside(L.leave, mx, my) then game:closeDriverMenu() return true end
	for i, r in ipairs(L.rows) do
		if inside(r, mx, my) then game:engageGate(L.list[i].id) return true end
	end
	return true
end

return W
