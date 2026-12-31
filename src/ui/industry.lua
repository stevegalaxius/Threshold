--[[
	The Industry pane of the station screen's Manage tab (src/ui/stall.lua),
	at stations with installed production facilities (src/world_layout.lua
	facilities, src/industry.lua). Station services (food, water) are on
	the Services pane instead (src/ui/services.lua). One
	card per production line: its capacity and policy, whether it is a
	shared line (one capacity split across several products) or a line of
	its own, then each recipe with its share of the capacity, what it's doing now (Industry.status),
	what it needs (available / on hand) and what it makes (stock / room
	and the local price, or the ship and where it goes).

	Above the cards, the station's industry slots (src/station_slots.lua,
	B-084): what each runs. At a station you own outright
	(Stakes.ownsAll), each slot has Change and Retool buttons
	(src/retool.lua, B-065). src/ui/stall.lua owns the panes and sends
	clicks here.
]]

local data = require("src.data")
local HUD = require("src.hud")
local Kit = require("src.ui.kit")
local Station = require("src.ui.station")

local View = { scroll = 0 }

local lg = love.graphics
local floor, max, min = math.floor, math.max, math.min
local PAD, GAP = 14, 12
local GOOD, WAIT = { 0.4, 1, 0.55 }, { 1, 0.78, 0.3 }

local POLICY = {
	fixed = "Fixed shares", profit = "Follows profit", adaptive = "Follows demand", orders = "Builds to order",
}

local function station(game)
	local p = game.player
	return p and p.dockState and p.dockState.station
end

function View.has(st)
	if not st then return false end
	local I, Services = require("src.industry"), require("src.station_needs")
	local key = require("src.stockpile").key(st)
	for id in pairs(I.installations(key)) do
		if not Services.isService(id) then return true end
	end
	-- an empty station still shows its slots: what it could be made to run
	local p = key and require("src.locations").byId[key]
	return p ~= nil and next(require("src.station_slots").of(p, p.area)) ~= nil
end

local function itemName(id) return data.items[id] and data.items[id].name or id end

local function recipeName(c)
	local out = {}
	for _, o in ipairs(require("src.commodities").outputs(c)) do
		out[#out + 1] = o.kind == "ship" and data.hulls[o.hull].name or itemName(o.item)
	end
	return table.concat(out, " + ")
end

local function statusColor(text)
	if text:find("^Producing") or text:find("^Building") or text:find("^Consuming") then return GOOD end
	if text:find("^Waiting") or text:find("^Queued") or text:find("^Paused") or text:find("^Idle") then return WAIT end
	return HUD.DIM
end

-- Each installation as a block of rows, built fresh each frame.
local function cards(game, st)
	local I, C, S = require("src.industry"), require("src.commodities"), require("src.stockpile")
	local u, key = game.universe, S.key(st)
	local ids = {}
	local Services = require("src.station_needs")
	local insts = I.installations(key)
	for id in pairs(insts) do if not Services.isService(id) then ids[#ids + 1] = id end end
	-- works down on the planet or moon (surface=true) come after the
	-- station's own, as their own group: their output is shipped up
	table.sort(ids, function(a, b)
		local sa, sb = insts[a].surface and 1 or 0, insts[b].surface and 1 or 0
		if sa ~= sb then return sa < sb end
		return a < b
	end)
	local Fields = require("src.fields")
	local area = st.locationId and require("src.locations").byId[st.locationId]
	area = area and area.area
	local body = area and Fields[area] and Fields[area].name or "the surface"
	local out = {}
	for _, id in ipairs(ids) do
		local inst = I.installations(key)[id]
		local def = I.definition(id, inst)
		local shared = #def.recipes > 1
		local card = { id = id, name = inst.name, capacity = inst.capacity, policy = POLICY[def.policy] or def.policy, recipes = {},
			shared = shared, kind = shared and ("Shared line \194\183 %d products"):format(#def.recipes) or "Own line" }
		if inst.surface then card.kind = ("Surface (shipped up from %s) \194\183 %s"):format(body, card.kind) end
		for _, rid in ipairs(def.recipes) do
			local c = C.byId[rid]
			if c then
				if not c.stockless then S.count(u, key, c.item) end   -- catch production up
				local r = { name = recipeName(c), share = I.scale(u, key, c), status = I.status(u, key, id, c), time = c.time or 1, lines = {} }
				for _, input in ipairs(C.inputs(c)) do
					r.lines[#r.lines + 1] = { "in", ("%s %s each"):format(input.n < 1 and ("%.2f"):format(input.n) or input.n, itemName(input.item)),
						("%d available / %d on hand"):format(S.available(u, key, input.item), S.count(u, key, input.item)) }
				end
				for _, o in ipairs(C.outputs(c)) do
					if o.kind == "ship" then
						local lot, dealer = require("src.dealers").state(u, key)
						r.lines[#r.lines + 1] = { "out", "1 " .. data.hulls[o.hull].name,
							lot and ("to the lot \194\183 %d there"):format(#lot.lots) or "to the dealership" }
					else
						local price = c.market ~= false and require("src.markets").price(u, key, o.item)
						r.lines[#r.lines + 1] = { "out", ("%d %s"):format(o.n, itemName(o.item)),
							("%d / %d in stock%s"):format(S.count(u, key, o.item), o.cap or c.cap or 0,
								price and ("  \194\183  %s each"):format(HUD.credits(floor(price + 0.5))) or "") }
					end
				end
				card.recipes[#card.recipes + 1] = r
			end
		end
		out[#out + 1] = card
	end
	return out
end

-- The slots panel: a row per slot, with retool buttons where you own the
-- whole station. View.picks holds a row's chosen plant until you retool.
View.picks = {}
local inside = require("src.ui.kit").inside
local function plant(type) return type and (type:gsub("_", " ")) or "empty" end
local function pickFor(k, sl, i)
	local p = View.picks[k .. "|" .. i]
	if p == nil then return sl.type end
	return p ~= false and p or nil
end
local function slotRows(game, st, x, y, w)
	local Retool = require("src.retool")
	local u, k = game.universe, require("src.stockpile").key(st)
	local owner = require("src.stakes").ownsAll(u, k)
	local rows = {}
	for i, sl in ipairs(Retool.slots(u, k)) do
		local ry = y + 52 + (i - 1) * 30
		rows[#rows + 1] = { slot = sl, i = i, y = ry,
			change = owner and { x = x + w - 250, y = ry, w = 110, h = 26 },
			go = owner and { x = x + w - 130, y = ry, w = 110, h = 26 } }
	end
	return rows, k, owner
end
local function drawSlots(game, st, mx, my, x, y, w)
	local Retool, T = require("src.retool"), require("src.tuning")
	local rows, k, owner = slotRows(game, st, x, y, w)
	if #rows == 0 then return 0 end
	local u = game.universe
	local h = 60 + #rows * 30
	Station.panel(x, y, w, h)
	lg.setFont(HUD.font(18)); lg.setColor(HUD.INK)
	lg.print("Industry slots", x + PAD, y + 10)
	lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
	local job = u.retool and u.retool.jobs[k]
	local note
	if job then
		local left = max(0, math.ceil((job.ready - (u.clock or 0)) / 60))
		local have = require("src.stockpile").count(u, k, Retool.TOOLS)
		note = ("Refitting a %s slot%s: %d min left, industrial tools %d/%d on hand"):format(job.slot,
			job.add and (" for " .. plant(job.add)) or "", left, min(have, job.tools), job.tools)
		lg.setColor(WAIT)
	elseif owner then
		note = ("A retool costs %s, %d crates of industrial tools delivered, and at least %d min idle."):format(
			HUD.credits(T.retoolCost), T.retoolTools, T.retoolMinutes)
	else
		note = "What this station's design and body let it run. Own the whole station to retool it."
	end
	lg.printf(note, x, y + 14, w - PAD, "right")
	for _, r in ipairs(rows) do
		local sl = r.slot
		local pick = pickFor(k, sl, r.i)
		lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
		lg.print(sl.kind, x + PAD, r.y + 5)
		lg.setFont(HUD.font(14)); lg.setColor(sl.type and HUD.INK or HUD.DIM)
		lg.print(sl.job and ("refitting: " .. plant(sl.job.add)) or plant(sl.type), x + 110, r.y + 4)
		if pick ~= sl.type then lg.setColor(WAIT); lg.print("to be: " .. plant(pick), x + 380, r.y + 4) end
		if r.change then
			Station.button(r.change, "Change", inside(r.change, mx, my), not job and not sl.job)
			Station.button(r.go, "Retool", inside(r.go, mx, my), pick ~= sl.type and (Retool.canStart(u, k, sl, pick)) or false)
		end
	end
	return h
end

-- Clicks on the slots panel (Change cycles the plant, Retool starts it).
function View.mousepressed(game, mx, my)
	local st = station(game)
	if not st or not View.area then return end
	local Retool = require("src.retool")
	local a = View.area
	local rows, k = slotRows(game, st, a.x, a.y - View.scroll, a.w)
	local u = game.universe
	for _, r in ipairs(rows) do
		local sl = r.slot
		if r.change and inside(r.change, mx, my) then
			-- cycle: what runs now, each type the slot could take, then empty
			local list = { sl.type or false }
			for _, t in ipairs(Retool.choices(u, k, sl.kind)) do if t ~= sl.type then list[#list + 1] = t end end
			if sl.type then list[#list + 1] = false end
			local cur, at = pickFor(k, sl, r.i) or false, 1
			for j, t in ipairs(list) do if t == cur then at = j end end
			View.picks[k .. "|" .. r.i] = list[at % #list + 1]
			return true
		end
		if r.go and inside(r.go, mx, my) then
			local pick = pickFor(k, sl, r.i)
			if pick ~= sl.type then
				local ok, why = Retool.start(u, k, sl, pick)
				game:toast(ok and "RETOOL STARTED: THE OLD PLANT IS SHUT" or (why or ""):upper(), 2.5)
				if ok then View.picks = {} end
			end
			return true
		end
	end
end

local function cardHeight(card)
	local h = 58
	for _, r in ipairs(card.recipes) do h = h + 46 + #r.lines * 18 + 8 end
	return h
end

-- Drawn into the rectangle given (a pane of the Station window), or the
-- whole body.
function View.draw(game, mx, my, x, y, w, h)
	local st = station(game)
	if not st then return end
	if not x then x, y, w, h = Station.body() end
	local list = cards(game, st)
	View.area = { x = x, y = y, w = w, h = h }
	Kit.clip(x, y, w, h)
	local top = drawSlots(game, st, mx, my, x, y - View.scroll, w)
	Kit.unclip()
	if top > 0 then top = top + GAP end
	if #list == 0 then
		Station.panel(x, y + top - View.scroll, w, 60)
		lg.setFont(HUD.font(15)); lg.setColor(HUD.DIM)
		lg.printf("Nothing is produced here.", x + PAD, y + top - View.scroll + PAD, w - PAD * 2)
		View.maxScroll = max(0, top + 60 - h)
		return
	end
	-- two columns of cards, packed top to bottom
	local cols = w >= 900 and 2 or 1
	local cw = floor((w - GAP * (cols - 1)) / cols)
	local colY = {}
	for i = 1, cols do colY[i] = y + top - View.scroll end
	local bottom = y + top
	Kit.clip(x, y, w, h)
	for _, card in ipairs(list) do
		local k = 1
		for i = 2, cols do if colY[i] < colY[k] then k = i end end
		local cx, cy, ch = x + (k - 1) * (cw + GAP), colY[k], cardHeight(card)
		Station.panel(cx, cy, cw, ch)
		lg.setFont(HUD.font(18)); lg.setColor(HUD.INK)
		lg.print(card.name or (card.id:gsub("_", " "):gsub("^%l", string.upper)), cx + PAD, cy + 10)
		lg.setFont(HUD.font(13)); lg.setColor(card.shared and WAIT or GOOD)
		lg.print(card.kind, cx + PAD, cy + 31)
		lg.setColor(HUD.DIM)
		lg.printf(("%s \194\183 %g units / hour%s"):format(card.policy, card.capacity, card.shared and " shared" or ""), cx, cy + 14, cw - PAD, "right")
		local ry = cy + 58
		for _, r in ipairs(card.recipes) do
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.08)
			lg.rectangle("fill", cx + 8, ry - 4, cw - 16, 46 + #r.lines * 18, 4, 4)
			lg.setFont(HUD.font(15)); lg.setColor(HUD.INK)
			lg.print(r.name, cx + PAD, ry)
			lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
			lg.printf((card.shared and "%d%% of the shared capacity \194\183 %g h per batch" or "full capacity \194\183 %g h per batch"):format(
				card.shared and floor(r.share * 100 + 0.5) or r.time, r.time), cx, ry + 2, cw - PAD, "right")
			-- share bar
			lg.setColor(0, 0, 0, 0.35); lg.rectangle("fill", cx + PAD, ry + 21, cw - PAD * 2, 3)
			lg.setColor(HUD.AQUA); lg.rectangle("fill", cx + PAD, ry + 21, (cw - PAD * 2) * min(1, max(0, r.share)), 3)
			lg.setFont(HUD.font(13)); lg.setColor(statusColor(r.status))
			lg.print(r.status, cx + PAD, ry + 26)
			local ly = ry + 46
			for _, line in ipairs(r.lines) do
				lg.setFont(HUD.font(12))
				lg.setColor(HUD.DIM); lg.print(line[1] == "in" and "NEEDS" or "MAKES", cx + PAD, ly)
				lg.setColor(HUD.INK); lg.print(line[2], cx + PAD + 56, ly)
				lg.setColor(HUD.DIM); lg.printf(line[3], cx, ly, cw - PAD, "right")
				ly = ly + 18
			end
			ry = ly + 8
		end
		colY[k] = cy + ch + GAP
		bottom = max(bottom, colY[k] + View.scroll)
	end
	Kit.unclip()
	View.maxScroll = max(0, bottom - y - h)
	View.scroll = min(View.scroll, View.maxScroll)
end

function View.wheelmoved(game, dy)
	View.scroll = max(0, min(View.maxScroll or 0, View.scroll - dy * 40))
end

return View
