--[[
	The Business window: everything you own or have on order, at every
	station at once. Open it anywhere. It's a place to look; the work is
	done where the thing is. The two exceptions are the ones that don't need
	you there: sending a hauler to refuel a satellite, and calling off an
	order nobody has picked up.

	Sections: satellites and forward bases, market stalls, stakes, goods
	and ships on their way, parked ships, storage, and where you wake if
	you die. One with nothing in it says how to start.
]]
local data = require("src.data")
local L = require("src.locations")
local HUD, Station = require("src.hud"), require("src.ui.station")
local Kit = require("src.ui.kit")
local Hold = require("src.inventory.hold")
local StallView = require("src.ui.stall")
local text, inside = Kit.text, Kit.inside
local View = { buttons = {} }

local function placed(id) return require("src.ui.station_info").placed(L.canonical(id)) end
local function item(id) return data.items[id] and data.items[id].name or id end
local function plural(n, one) return ("%d %s%s"):format(n, one, n == 1 and "" or "s") end

local ORDER = { open = "on the board", hauling = "a hauler has it" }
local SHIP = { listed = "waiting for a carrier", ["in transit"] = "on its way" }

-- The sections, each { title, rows = { { left, right, detail, fuel, button } }, empty }.
local function sections(game)
	local u = game.universe
	local out = {}
	local function section(title, empty) local s = { title = title, rows = {}, empty = empty }; out[#out + 1] = s; return s.rows end
	local Sat, J, Fields = require("src.satellites"), require("src.sat_jobs"), require("src.fields")

	local mine = Sat.mine(u)
	local rows = section(("SATELLITES  \194\183  %d of %d"):format(#mine, Sat.playerCap), "None up. Buy a satellite package at a logistics station and use it in orbit.")
	for _, r in ipairs(mine) do
		local fuel, o = Sat.fuel(u, r), J.offer(u, "satrefuel", r.id)
		local row = { left = Fields[r.field] and Fields[r.field].name or r.field, right = HUD.credits(r.earned or 0) .. " earned", fuel = fuel }
		if o and o.owner then row.detail = "A hauler is on its way with fuel"
		elseif o and (o.npcClaimAt or 0) <= (u.clock or 0) then row.detail = "Refuel job on the board"
		elseif fuel < 0.95 then
			row.detail = ("Fuel %d%%"):format(math.floor(fuel * 100 + 0.5))
			row.button = { label = "Send hauler", ok = (u.credits or 0) >= J.pay, sat = r.id }
		else row.detail = "Fuel full" end
		rows[#rows + 1] = row
	end
	local bases = Sat.fobs(u)
	if #bases > 0 then
		rows = section("FORWARD BASES")
		for _, r in ipairs(bases) do
			rows[#rows + 1] = { left = r.name or "Forward base", right = plural(#Sat.moored(u, r), "ship") .. " moored",
				detail = Fields[r.field] and Fields[r.field].name or r.field }
		end
	end

	local Stall = require("src.stalls")
	rows = section("MARKET STALLS", "None. Rent one from a station's market screen once they're friendly with you.")
	for id, s in pairs(u.stalls or {}) do
		local n, cr = Stall.recent(u, s)
		local stock = 0
		for _, k in pairs(s.stock or {}) do stock = stock + k end
		rows[#rows + 1] = { left = placed(id), right = HUD.credits(s.earned or 0) .. " earned",
			detail = ("%s today for %s  \194\183  %s out  \194\183  rent %s an hour"):format(plural(n, "sale"), HUD.credits(cr), plural(stock, "unit"), HUD.credits(Stall.rent)) }
	end

	rows = section("STAKES", "None. A station short of money sells a share of itself: look under Ownership in its Station window.")
	for id, s in pairs(u.stakes or {}) do
		if (s.held or 0) > 0 then
			rows[#rows + 1] = { left = placed(id), right = ("%d%% yours"):format(math.floor(s.held * 100 + 0.5)), detail = HUD.credits(s.paid or 0) .. " in dividends so far" }
		end
	end

	local Orders, SD = require("src.buy_orders"), require("src.ship_delivery")
	rows = section("ON THE WAY", "Nothing ordered. Order goods from a station's market screen, and ships from its ships screen.")
	for _, o in ipairs(Orders.open(u)) do
		local st = Orders.status(u, o)
		local base = o.fob and Sat.get(u, o.fob)
		rows[#rows + 1] = { left = ("%s \195\151%d"):format(item(o.item), o.amount), right = ORDER[st] or st,
			detail = "To " .. (o.deliver == "stall" and "your stall" or "storage") .. " at " .. (base and base.name or placed(o.target)),
			button = st == "open" and { label = "Cancel", ok = true, order = o } or nil }
	end
	for _, o in ipairs(SD.allPlayerOrders(u)) do
		if SHIP[o.status] then
			local base = o.fob and Sat.get(u, o.fob)
			rows[#rows + 1] = { left = data.hulls[o.hull] and data.hulls[o.hull].name or o.hull, right = o.waitingParking and "waiting for parking" or SHIP[o.status],
				detail = "To " .. (base and base.name or placed(o.target)), button = o.status == "listed" and { label = "Cancel", ok = true, ship = o.id } or nil }
		end
	end

	-- parked ships and storage, off the stations' own records
	local ships, stores = {}, {}
	for id, rec in pairs(u.stations or {}) do
		if L.byId[id] then
			local names = {}
			for _, r in ipairs(rec.hangar or {}) do names[#names + 1] = data.hulls[r.hull] and data.hulls[r.hull].name or r.hull end
			if #names > 0 then ships[#ships + 1] = { left = placed(id), right = plural(#names, "ship"), detail = table.concat(names, ", ") } end
			local totals = rec.storage and Hold.totals(rec.storage) or {}
			local list, n = {}, 0
			for i, k in pairs(totals) do if k > 0 then list[#list + 1] = { i, k }; n = n + k end end
			if n > 0 then
				table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
				local said = {}
				for i = 1, math.min(4, #list) do said[i] = ("%s \195\151%d"):format(item(list[i][1]), list[i][2]) end
				if #list > 4 then said[#said + 1] = ("%d more kinds"):format(#list - 4) end
				stores[#stores + 1] = { left = placed(id), right = plural(n, "item"), detail = table.concat(said, ", ") }
			end
		end
	end
	for _, t in ipairs({ { "PARKED SHIPS", ships, "None. The ship you fly is the only one you have." }, { "STORAGE", stores, "Nothing in storage anywhere." } }) do
		rows = section(t[1], t[3])
		for _, r in ipairs(t[2]) do rows[#rows + 1] = r end
	end

	rows = section("IF YOU DIE")
	local reg = u.cloneRegistration
	rows[1] = { left = reg and placed(reg) or "The clone bay nearest the last station you docked at", right = HUD.credits(require("src.tuning").cloneFee) .. " to wake",
		detail = reg and "You're registered there" or "Register at a clone bay to choose (its Station window)" }
	for _, s in ipairs(out) do if s.title ~= "SATELLITES" then table.sort(s.rows, function(a, b) return a.left < b.left end) end end
	return out
end

local ROW = 44
function View.draw(game)
	local x, y, w = Station.body()
	local top = y
	local mx, my = Kit.mouse()
	View.buttons = {}
	for _, s in ipairs(sections(game)) do
		local h = 36 + (#s.rows > 0 and #s.rows * ROW or 40)
		StallView.card(x, y, w, h, s.title)
		if #s.rows == 0 then text(x + 14, y + 38, w - 28, s.empty or "", 12, HUD.DIM) end
		for i, r in ipairs(s.rows) do
			local ry = y + 34 + (i - 1) * ROW
			local bw = r.button and 104 or 0
			local rightW = math.min(170, w * 0.4)
			local f = HUD.font(14)
			text(x + 14, ry, w, Kit.fit(f, r.left, w - 36 - rightW - bw), 14)
			text(x + w - 14 - bw - rightW, ry + 1, rightW, r.right or "", 13, HUD.AQUA, "right")
			text(x + 14, ry + 19, w, Kit.fit(HUD.font(12), r.detail or "", w - 28 - bw - (r.fuel and 120 or 0)), 12, HUD.DIM)
			if r.fuel then
				StallView.bar(x + w - 14 - bw - 110, ry + 24, 110, 6, r.fuel, r.fuel <= 0 and HUD.WARN or r.fuel < require("src.satellites").refuelAt and StallView.GOLD or HUD.AQUA)
			end
			if r.button then
				local b = r.button
				b.x, b.y, b.w, b.h = x + w - 14 - 96, ry + 5, 96, 26
				View.buttons[#View.buttons + 1] = b
				love.graphics.setFont(HUD.font(12))
				Station.button(b, b.label, inside(b, mx, my), b.ok)
			end
		end
		y = y + h + 10
	end
	return y - top - 10
end

function View.press(game, mx, my, button)
	if button ~= 1 then return end
	local u = game.universe
	for _, b in ipairs(View.buttons) do
		if inside(b, mx, my) then
			local ok, why
			if b.sat then
				ok, why = require("src.satellites").orderRefuel(u, b.sat)
				if ok then why = "REFUEL JOB POSTED: " .. HUD.credits(require("src.sat_jobs").pay) .. " WHEN IT'S DONE" end
			elseif b.order then
				ok, why = require("src.buy_orders").cancel(u, b.order)
				if ok then why = "ORDER CANCELLED: REFUNDED" end
			else
				ok, why = require("src.ship_delivery").cancelPlayer(u, b.ship)
				if ok then why = "SHIP ORDER CANCELED. FUNDS RETURNED" end
			end
			game:toast(tostring(why or "CAN'T"):upper(), 2.5)
			return
		end
	end
end

return View
