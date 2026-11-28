--[[
	The Moorings tab, docked at one of your forward bases (src/satellites.lua,
	kind "fob"). One row per mooring (Sat.fobBerths), then one per ship on
	your own berths (src/berths.lua):

	  a moored ship      Fly (the ship you're in takes the mooring), or
	                     Take aboard onto a free berth of yours
	  an empty mooring   shown as free
	  a carried ship     Moor here, while a mooring is free

	This only draws and reports clicks; src/ui/cargo.lua owns the tabs.
]]
local data = require("src.data")
local HUD = require("src.hud")
local Station = require("src.ui.station")
local Sheet = require("src.ui.shipsheet")
local Hangar = require("src.ui.hangar")
local Sat = require("src.satellites")

local View = {}
local lg = love.graphics
local PAD, ROW_H, HEAD = 14, 72, 52

local function inRect(r, x, y)
	return r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
end

function View.has(st) return st ~= nil and st.fob == true end

function View.layout(game)
	local p = game.player
	local st = p and p.dockState and p.dockState.station
	if not st or not st.fob then return nil end
	local x, y, w, h = Station.body()
	local L = { x = x, y = y, w = w, h = h, station = st, rows = {} }
	local list = Sat.fobShips(game, st)
	local ry = y + HEAD
	local function row(t)
		t.x, t.y, t.w, t.h = x + PAD, ry, w - PAD * 2, ROW_H - 8
		local bw = 150
		t.buttons = {}
		for i, b in ipairs(t.actions or {}) do
			t.buttons[i] = { x = t.x + t.w - (bw + 10) * (#t.actions - i + 1), y = t.y + 18, w = bw, h = 30, act = b[1], label = b[2] }
		end
		L.rows[#L.rows + 1] = t
		ry = ry + ROW_H
	end
	local B = require("src.berths")
	for i = 1, Sat.fobBerths do
		local rec = list[i]
		if rec then
			local acts = { { { fly = i }, "Fly" } }
			if B.count(p.hull) > 0 then acts[#acts + 1] = { { load = i }, "Take aboard" } end
			row({ rec = rec, label = ("Mooring %d"):format(i), actions = acts })
		else
			row({ label = ("Mooring %d"):format(i), empty = true })
		end
	end
	for slot, rec in pairs(p.carried or {}) do
		row({ rec = rec, label = ("On your berth %d"):format(slot), carried = true,
			actions = { { { unload = slot }, "Moor here" } }, full = #list >= Sat.fobBerths })
	end
	return L
end

function View.draw(game, mx, my)
	local L = View.layout(game)
	if not L then return end
	local p = game.player
	Station.panel(L.x, L.y, L.w, L.h)
	lg.setFont(HUD.font(18))
	lg.setColor(HUD.INK)
	lg.print("Moorings \194\183 " .. L.station.name, L.x + PAD, L.y + 12)
	lg.setFont(HUD.font(13))
	lg.setColor(HUD.DIM)
	lg.printf("Your spare hulls wait here. Bring one in on a carrier's berth, or fly one out and leave yours.", L.x, L.y + 18, L.w - PAD, "right")
	for _, r in ipairs(L.rows) do
		lg.setColor(0, 0, 0, 0.3)
		lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
		local hull = r.rec and data.hulls[r.rec.hull]
		if hull then Hangar.drawHull(hull, r.x + 8, r.y + 8, 90, r.h - 16, false, r.rec.color or p.color, 1) end
		lg.setFont(HUD.font(16))
		lg.setColor(r.empty and HUD.DIM or HUD.INK)
		lg.print(hull and hull.name or "Empty", r.x + 112, r.y + 10)
		lg.setFont(HUD.font(12))
		lg.setColor(HUD.DIM)
		local armor = r.rec and r.rec.armor and hull and hull.armor and ("  \194\183  armor %d/%d"):format(math.floor(r.rec.armor), hull.armor) or ""
		lg.print(r.label .. armor, r.x + 112, r.y + 34)
		for _, b in ipairs(r.buttons) do
			local ok = not (b.act.unload and r.full)
			Sheet.button(b, b.label, inRect(b, mx, my), Sheet.GREEN, ok)
		end
	end
end

-- What a click asks for: { fly = i }, { load = i }, { unload = slot } or nil.
function View.mousepressed(game, mx, my, button)
	local L = View.layout(game)
	if not L or button ~= 1 then return nil end
	for _, r in ipairs(L.rows) do
		for _, b in ipairs(r.buttons) do
			if inRect(b, mx, my) then return b.act end
		end
	end
end

return View
