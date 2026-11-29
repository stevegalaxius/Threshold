--[[
	The Moorings tab, docked at one of your forward bases (src/satellites.lua,
	kind "fob"). One row per mooring (Sat.moorings), then one per ship on
	your own berths (src/berths.lua):

	  a moored ship      Fly (the ship you're in takes the mooring), or
	                     Take aboard onto a free berth of yours
	  an empty mooring   shown as free
	  a carried ship     Moor here, while a mooring is free

	Beside them, Order a hull: what the shipyards have on their lots
	(src/ship_delivery.lua, SD.catalogue), which an NPC hauler flies out to
	this base and puts on a free mooring;
	and your orders to this base, with Cancel while they're still listed.

	This only draws and reports clicks; src/ui/cargo.lua owns the tabs.
]]
local data = require("src.data")
local HUD = require("src.hud")
local Station = require("src.ui.station")
local Sheet = require("src.ui.shipsheet")
local Hangar = require("src.ui.hangar")
local Sat = require("src.satellites")

local SD = require("src.ship_delivery")

local View = { scroll = 0 }
local cache = { at = nil, key = nil, list = {} }
local function catalogue(game, target)
	local u = game.universe
	local now = math.floor((u.clock or 0) / 30)
	if cache.at ~= now or cache.key ~= target then
		cache.at, cache.key, cache.list = now, target, target and SD.catalogue(u, target, u.clock or 0) or {}
	end
	return cache.list
end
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
	local L = { x = x, y = y, w = w, h = h, station = st, rows = {}, shop = {}, orders = {} }
	local list = Sat.fobShips(game, st)
	local ry = y + HEAD
	local leftW = math.floor((w - PAD * 3) * 0.55)
	local function row(t)
		t.x, t.y, t.w, t.h = x + PAD, ry, leftW, ROW_H - 8
		local bw = 150
		t.buttons = {}
		for i, b in ipairs(t.actions or {}) do
			t.buttons[i] = { x = t.x + t.w - (bw + 10) * (#t.actions - i + 1), y = t.y + 18, w = bw, h = 30, act = b[1], label = b[2] }
		end
		L.rows[#L.rows + 1] = t
		ry = ry + ROW_H
	end
	local B = require("src.berths")
	local r = Sat.get(game.universe, st.sat)
	for m, berth in ipairs(Sat.moorings(r)) do
		local i
		for k, rec in ipairs(list) do if rec.fobBerth == m then i = k end end
		local len, wid = B.size(berth)
		local fits = ("Mooring %d  \194\183  up to %d x %d"):format(m, len, wid)
		if i then
			local acts = { { { fly = i }, "Fly" } }
			if B.count(p.hull) > 0 then acts[#acts + 1] = { { load = i }, "Take aboard" } end
			row({ rec = list[i], label = fits, actions = acts })
		else
			row({ label = fits, empty = true })
		end
	end
	for slot, rec in pairs(p.carried or {}) do
		row({ rec = rec, label = ("On your berth %d"):format(slot), carried = true,
			actions = { { { unload = slot }, "Moor here" } }, full = not Sat.freeMooring(r, list, rec.hull) })
	end
	-- the order column
	local u = game.universe
	local cx, cw = x + PAD * 2 + leftW, w - PAD * 3 - leftW
	L.col = { x = cx, y = y + HEAD, w = cw }
	L.target = SD.fobTarget(u, st.sat)
	local oy = y + HEAD + 24
	for _, order in ipairs(SD.fobOrders(u, st.sat)) do
		if order.status == "listed" or order.status == "in transit" then
			L.orders[#L.orders + 1] = { order = order, x = cx, y = oy, w = cw, h = 26,
				cancel = order.status == "listed" and { x = cx + cw - 70, y = oy + 1, w = 66, h = 24 } or nil }
			oy = oy + 30
		end
	end
	L.shopY = oy + 30
	local options = catalogue(game, L.target)
	local visible = math.max(1, math.floor((y + h - PAD - L.shopY) / 40))
	View.scroll = math.max(0, math.min(View.scroll, #options - visible))
	for i = 1, visible do
		local o = options[i + View.scroll]
		if not o then break end
		local q = {}
		for k, v in pairs(o) do q[k] = v end
		q.fob = st.sat
		L.shop[#L.shop + 1] = { quote = q, x = cx, y = L.shopY + (i - 1) * 40, w = cw, h = 36 }
	end
	L.more = #options - visible - View.scroll
	return L
end

local drawOrders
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
	lg.print("Your spare hulls wait here: fly one out and leave yours, or bring one on a carrier.", L.x + PAD, L.y + 36)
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
	drawOrders(game, L, mx, my)
end

function drawOrders(game, L, mx, my)
	local u = game.universe
	local c = L.col
	lg.setFont(HUD.font(16))
	lg.setColor(HUD.INK)
	lg.print("Order a hull", c.x, c.y - 4)
	lg.setFont(HUD.font(12))
	lg.setColor(HUD.DIM)
	local Lc = require("src.locations")
	lg.printf(L.target and "A hauler brings it out here" or "No route out here: no deliveries", c.x, c.y, c.w, "right")
	for _, r in ipairs(L.orders) do
		local hull = data.hulls[r.order.hull]
		lg.setColor(HUD.INK)
		lg.print((hull and hull.name or r.order.hull) .. "  9483  " .. r.order.status, r.x, r.y + 6)
		if r.cancel then Sheet.button(r.cancel, "Cancel", inRect(r.cancel, mx, my), Sheet.GREEN, true) end
	end
	lg.setColor(HUD.DIM)
	lg.print(#L.shop > 0 and "On the lots now" or (L.target and "Nothing a hauler can bring here right now" or ""), c.x, L.shopY - 20)
	for _, r in ipairs(L.shop) do
		local o = r.quote
		local hull = data.hulls[o.hull]
		local hot = inRect(r, mx, my)
		lg.setColor(0, 0, 0, hot and 0.45 or 0.3)
		lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
		lg.setColor(HUD.INK)
		lg.print(hull and hull.name or o.hull, r.x + 8, r.y + 3)
		lg.setColor(HUD.DIM)
		local src = Lc.byId[o.source]
		lg.print(src and src.name or o.source, r.x + 8, r.y + 19)
		local cost = o.price + o.fee
		lg.setColor(u.credits >= cost and HUD.INK or HUD.WARN)
		lg.printf(HUD.credits(cost), r.x, r.y + 10, r.w - 8, "right")
	end
	if L.more > 0 then
		lg.setColor(HUD.DIM)
		lg.print(("+%d more (mouse wheel)"):format(L.more), c.x, L.y + L.h - PAD - 14)
	end
end

function View.wheelmoved(game, y) View.scroll = math.max(0, View.scroll - y) end

-- What a click asks for: { fly = i }, { load = i }, { unload = slot },
-- { order = quote }, { cancel = order id } or nil.
function View.mousepressed(game, mx, my, button)
	local L = View.layout(game)
	if not L or button ~= 1 then return nil end
	for _, r in ipairs(L.orders) do
		if r.cancel and inRect(r.cancel, mx, my) then return { cancel = r.order.id } end
	end
	for _, r in ipairs(L.shop) do
		if inRect(r, mx, my) then return { order = r.quote } end
	end
	for _, r in ipairs(L.rows) do
		for _, b in ipairs(r.buttons) do
			if inRect(b, mx, my) then return b.act end
		end
	end
end

return View
