--[[
	Goods, laid out in grids you move things between by hand, in two windows
	(src/ui/windows.lua, src/ui/desk.lua):

	  Inventory   (Tab, anywhere; window id "hold") always your ship's hold,
	              with what's fitted to it on the left, and in its other half
	              whatever you're beside, one at a time from the row of tabs:
	                storage   this station's, or a forward base's locker
	                parked    the hold of a ship you have parked here
	                loot      a wreck or container you opened with a tap of
	                          E. Your tractor beam tries to keep it in reach,
	                          and it goes if it slips out of range anyway.
	                inner     a loaded cargo container opened with a
	                          double-click (a Hauler's wreck packs its cargo
	                          in them). A ship with room can move the whole
	                          container across instead.
	              A stack dropped on a tab goes in there. The game keeps
	              running: you fly, aim and shoot with it open.
	  Market      the trade grid and the station's shelf. Drag your goods in
	              from the inventory. Both sides put goods on the trade grid
	              (each stack keeps owner = "player" or "station"), and
	              Complete trade settles it (src/market.lua). The offer stays
	              while the market is closed; everything on it goes home when
	              you undock.

	Mouse:
	  drag            pick up a stack and drop it somewhere else; dropping
	                  on a part-full stack of the same item tops it up
	  R (dragging)    rotate
	  Shift-drag      take half the stack
	  Ctrl-click      quick move: between your hold and the other half, or with the
	                  market open to and from the trade grid
	  double-click    open a container, fit a module (docked), use a
	                  usable item, or else quick move like Ctrl-click
	  right-click     a menu of what you can do with the stack: use it
	                  (src/item_use.lua), open, fit, move/take across,
	                  split, eject one or all (in space)
	  drop outside    in space: eject it
	  Sort            tidy a hold (biggest items first, grouped by type)
	  wheel           scroll a window too small for its grid (Shift: sideways)

	Anything you're holding when a window closes goes back where it came
	from.
]]

local data = require("src.data")
local events = require("src.events")
local ShipEntry=require('src.inventory.ship_entry')
local function itemFor(id) return data.items[id] or ShipEntry.item(id) end
local Ship = require("src.ship")

-- The ammo the weapon in slot i can load, when there's a choice (else nil).
local function ammoList(p, i)
	local m = p.loadout[i] and data.modules[p.loadout[i]]
	local opts = m and data.ammoOptions(m)
	return opts and #opts > 0 and opts or nil
end

local function loadOptions(p, i)
	local m = p.loadout[i] and data.modules[p.loadout[i]]
	local opts = m and data.ammoOptions(m)
	return opts and #opts > 1 and opts or nil
end
local Grid = require("src.inventory.grid")
local Hold = require("src.inventory.hold")
local Tags = require('src.cargo_tags')
local ItemUse = require("src.item_use")
local Shapes = require("src.inventory.shapes")
local HullShape = require("src.hullshape")
local HUD = require("src.hud")
local Sheet = require("src.ui.shipsheet")
local Game = require("src.game")
local Station=require("src.ui.station")
local Kit=require("src.ui.kit")
local WM=require("src.ui.windows")
local stats = require("src.stats")
local T = require("src.tuning")

-- market: the market's shops are up (src/ui/desk.lua sets it). half: which
-- tab the inventory's other half is on ("storage", "parked", "loot",
-- "inner"); other, loot and inner are the parked ship, the wreck and the
-- container it can show. equipment: the fitted modules beside your hold
-- (nil: when there's room).
local Cargo = { scroll = setmetatable({}, { __mode = "k" }), pan = {}, half = "storage", loot = nil, other = nil, inner = nil,
	market = false, filter = "all", equipment = nil, equipScroll = 0 }
local function trading() return Cargo.market end

local lg = love.graphics
local floor, max, min = math.floor, math.max, math.min
local Icons = require("src.icons")

local GAP, PAD = 12, 10
local sendHome, drawTrade

-- Is your inventory (or the market) up?
function Cargo.isOpen(game)
	return game.player ~= nil and not game.player.dead and (WM.isOpen("hold") or trading() and game.state == "docked")
end

-- Is the pointer busy with the windows, so nothing out in the world should
-- light up under it? (Desk.over covers the bars too: src/ui/desk.lua)
function Cargo.covered(game)
	return Cargo.hand ~= nil or require("src.ui.desk").over(game, love.mouse.getPosition())
end

-- The market's trade grid. What's on it stays while you're docked, whatever
-- else you look at.
local function tradeHold()
	if not Cargo.trade then
		Cargo.trade = Hold.new({
   {key='sell',name='You give',w=T.tradeW,h=T.tradeH},
   {key='buy',name='You receive',w=T.tradeW,h=T.tradeH},
  })
  Cargo.trade.grids[1].tradeOwner='player';Cargo.trade.grids[2].tradeOwner='station'
	end
	return Cargo.trade
end

function Cargo.storageName(st) return st and st.fob and "Locker" or "Station storage" end

-- Every hold within reach: { title, hold, ship (if it's a ship's hold), key
-- (its tab), win (its window) }. Your own is first. The others are the tabs
-- of the inventory's other half: only the one with on = true shows.
local function sides(game)
	local p = game.player
	if not p or p.dead or not p.hold then return {} end
	local list = { { title = "Ship hold", hold = p.hold, ship = p, win = "hold", on = true } }
	local function add(side) side.win = "hold"; list[#list + 1] = side end
	local docked = game.state == "docked" and p.dockState
	if docked then
		-- (a satellite has no storage, but a forward base has its locker:
		-- src/satellites.lua)
		local st = p.dockState.station
		if not st.sat or st.fob then add({ key = "storage", title = Cargo.storageName(st), hold = game:stationStorage(st), storage = true, station = st }) end
		local found = false
		for _, rec in ipairs(game:hangar(st)) do
			if rec.hold then
				found = found or rec == Cargo.other
				add({ key = "parked", title = data.hulls[rec.hull].name, hold = rec.hold, parked = rec, station = st })
			end
		end
		if not found then Cargo.other = nil end
	elseif Cargo.loot then
		local e = Cargo.loot
		local title = e.kind == "husk" and "Wreck" or "Container"
		local o = e.origin
		if o then
			-- e.g. "Wreck · Freighter (Ferrous Freighter) · trader npc/47"
			title = title .. " \194\183 " .. (o.type and (o.type .. (o.hull and o.hull ~= o.type and " (" .. o.hull .. ")" or "")) or o.hull or "?")
			if o.npc then title = title .. " \194\183 " .. (o.role and (o.role .. " ") or "") .. o.npc end
		elseif e.kind == "husk" and e.hull and e.hull.name then
			title = title .. " \194\183 " .. e.hull.name
		end
		add({ key = "loot", title = title, hold = e.hold, entity = e })
	end
	-- an opened container, if it's still in one of these holds
	-- (Cargo.inner is the container's own hold: the stack table holding it
	-- changes whenever it's picked up and put down)
	local c = Cargo.inner
	if c then
		local parent
		for _, side in ipairs(list) do
			for _, g in ipairs(side.hold.grids) do
				for _, st in ipairs(g.stacks) do if st.inner == c then parent = side end end
			end
		end
		-- (picking up the open container mustn't close it under the cursor)
		if not parent and Cargo.hand and Cargo.hand.inner == c then
			for _, side in ipairs(list) do if side.hold == Cargo.hand.side.hold then parent = side end end
		end
		if parent then add({ key = "inner", title = "Cargo container", hold = c, innerOf = c, parent = parent })
		elseif not (Cargo.hand and Cargo.hand.inner == c) then Cargo.inner = nil end
	end
	-- the tab picked, or the first there is
	local on
	for i = 2, #list do
		local s = list[i]
		if s.key == Cargo.half and (s.key ~= "parked" or s.parked == Cargo.other) then on = on or s end
	end
	on = on or list[2]
	if on then on.on = true end
	if docked and trading() then
		local st = p.dockState.station
		Cargo.tradeStation = st
		list[#list + 1] = { title = "Trade offer", hold = tradeHold(), trade = true, station = st, win = "market", on = true }
		list[#list + 1] = { title = st.name, hold = game:stationMarket(st).hold, market = true, station = st, win = "market", on = true }
	end
	return list
end

-- Show one of the other half's tabs.
local function pickHalf(side) Cargo.half, Cargo.other = side.key, side.parked or Cargo.other end

local function stockMatch(stack)
 local item=itemFor(stack.id)
 local query=(Cargo.search or ''):lower()
 return query=='' or (item.name..' '..(item.maker or '')):lower():find(query,1,true)~=nil
end

-- The equipment panel's width, a slot's row and the hull outline's height, and
-- the row of buttons over a window's grid. One cell size for every grid.
local EW, ROW, HULL_H, TOOLS = 260, 30, 110, 30

-- The market shelf's filters: which stacks stand out.
local FILTERS = {
	{ id = "all", label = "All" }, { id = "ammo", label = "Ammo" }, { id = "weapons", label = "Weapons" },
	{ id = "modules", label = "Modules" }, { id = "misc", label = "Misc" },
}
local function filterOf(id)
	local item, m = itemFor(id), data.modules[id]
 if item.kind=="ship" then return "ships" end
	if item.kind == "ammo" then return "ammo" end
	if m then return m.family == "weapon" and "weapons" or "modules" end
	return "misc"
end

-- The market window: the trade offer, then the shelf beside it, each a panel
-- whose grids scroll by the row. In a window too narrow for that the shelf
-- goes over the offer (wide: that panel's width), with what you give and what
-- you get side by side, so neither is cut off.
local function marketLayout(L, side, x, y, h, wide)
	local cs = L.cs
	local grids = side.hold.grids
	local across = wide and side.trade
	side.x, side.y, side.ph, side.compact = x, y, h, across
	side.pw = wide or grids[1].w * cs + PAD * 2
	-- (stacked, the shelf does without its title: every row counts)
	local up = wide and side.market and 32 or 0
	side.titled = not wide
	local top = side.market and 142 - up or across and 28 or 62
	local room = h - top - (side.trade and (across and 50 or 194 + 24) or PAD)
	if side.trade then
		local by = y + h
		side.complete = { x = x + PAD, y = by - 46, w = side.pw - PAD * 2 - 108, h = 32 }
		side.clear = { x = x + side.pw - PAD - 100, y = by - 46, w = 100, h = 32 }
		if across then
			side.complete = { x = x + side.pw - PAD - 216, y = by - 40, w = 140, h = 30 }
			side.clear = { x = x + side.pw - PAD - 70, y = by - 40, w = 70, h = 30 }
		end
	else
		-- the station's shops: a dropdown (the menu opens below it)
		side.shopMenu = { x = x + PAD, y = y + 40 - up, w = side.pw - PAD * 2, h = 28 }
		side.shops = {}
		for i, shop in ipairs(Game.marketShops(side.station)) do
			table.insert(side.shops, { i = i, label = shop.name, desc = shop.description,
				x = side.shopMenu.x, y = side.shopMenu.y + side.shopMenu.h + 2 + (i - 1) * 44, w = side.shopMenu.w, h = 42 })
		end
		side.filters = {}
		local fx = x + PAD
		for _, f in ipairs(FILTERS) do
			local fw = HUD.font(11):getWidth(f.label) + 12
			table.insert(side.filters, { id = f.id, label = f.label, x = fx, y = y + 98 - up, w = fw, h = 20 })
			fx = fx + fw + 4
		end
	end
	local gx, gy = x + PAD, y + top
	for _, g in ipairs(grids) do
		local rows = max(1, min(g.h, floor(room / (across and 1 or #grids) / cs)))
		local off = max(0, min(Cargo.scroll[g] or 0, g.h - rows))
		Cargo.scroll[g] = off
		L.grids[#L.grids + 1] = { side = side, g = g, win = "market", rows = true, label = g.name,
			x = gx, y = gy - off * cs, vx = gx, vy = gy, vw = g.w * cs, vh = rows * cs }
		if across then gx = gx + g.w * cs + GAP else gy = gy + rows * cs + 24 end
	end
end

-- A side's grids, left to right in vw, a new line when the next won't fit:
-- where each goes, and how much room they take.
local function flow(side, vw, cs)
	local spots, x, y, rowH, right = {}, 0, 17, 0, 0
	for i, g in ipairs(side.hold.grids) do
		local gw, gh = g.w * cs, g.h * cs
		if x > 0 and x + gw > vw then x, y, rowH = 0, y + rowH + 24, 0 end
		spots[i] = { x, y }
		right, rowH = max(right, x + gw), max(rowH, gh)
		x = x + gw + GAP
	end
	return spots, right + 1, y + rowH + 2
end

-- One half of the inventory: its row of buttons, and its grids at full size
-- in a view that scrolls both ways when it's too small for them.
local function halfLayout(L, side, x, y, w, h, tools)
	side.x, side.y, side.pw, side.ph = x, y, w, h
	local v = { x = x, y = y + tools, w = max(0, w - 8), h = max(0, h - tools) }
	local key = side.ship and "hold" or "half"
	local pan = Cargo.pan[key] or { x = 0, y = 0 }
	Cargo.pan[key] = pan
	local spots, fw, fh = flow(side, v.w, L.cs)
	-- (a bar along the bottom takes a little room of its own)
	if fw > v.w then v.h = max(0, v.h - 8) end
	side.view, side.pan = v, pan
	side.overX, side.overY = max(0, fw - v.w), max(0, fh - v.h)
	pan.x, pan.y = max(0, min(pan.x, side.overX)), max(0, min(pan.y, side.overY))
	for i, g in ipairs(side.hold.grids) do
		L.grids[#L.grids + 1] = { side = side, g = g, win = "hold", label = g.name,
			x = v.x + spots[i][1] - pan.x, y = v.y + spots[i][2] - pan.y, vx = v.x, vy = v.y, vw = v.w, vh = v.h }
	end
end

-- The fitted modules, down the left of the inventory.
local function equipLayout(L, p, x, y, h)
	local E = { x = x, y = y, pw = EW, ph = h, slots = {}, win = "hold" }
	E.over = max(0, HULL_H + #p.hull.slots * ROW - h)
	Cargo.equipScroll = max(0, min(Cargo.equipScroll, E.over))
	local ey = y - Cargo.equipScroll
	E.hull = { x = x, y = ey, w = EW - 8, h = HULL_H - 12 }
	-- the hull outline's scale and middle, nose to the right
	local shape = p.hull.shape
	local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
	for k = 1, #shape, 2 do
		x1, x2 = min(x1, shape[k]), max(x2, shape[k])
		y1, y2 = min(y1, shape[k + 1]), max(y2, shape[k + 1])
	end
	local hb = E.hull
	E.sc = min((hb.w - 20) / (x2 - x1), (hb.h - 10) / (y2 - y1))
	E.ox, E.oy = hb.x + hb.w / 2 - (x1 + x2) / 2 * E.sc, hb.y + hb.h / 2 - (y1 + y2) / 2 * E.sc
	for i, slot in ipairs(p.hull.slots) do
		local r = { i = i, slot = slot, x = x, y = ey + HULL_H + (i - 1) * ROW, w = EW - 8, h = ROW - 4 }
		-- weapon slots get a button that picks which trigger fires them
		if slot.family == "hardpoint" or slot.family == "bay" then
			r.trig = { x = r.x + r.w - 46, y = r.y + 4, w = 40, h = r.h - 8 }
			-- and one that picks which ammo it loads
			r.load = { x = r.trig.x - 96, y = r.y + 4, w = 92, h = r.h - 8 }
		end
		-- its marker on the outline
		if slot.x then r.mx, r.my = E.ox + slot.x * E.sc, E.oy + (slot.y or 0) * E.sc end
		E.slots[i] = r
	end
	L.equip = E
end

-- The inventory: equipment on the left, then your hold over the other half,
-- or beside it in a window wide enough for both.
local function inventoryLayout(game, L)
	local c, cs = WM.content("hold"), L.cs
	local mine, half, tabs = L.sides[1], nil, {}
	for i = 2, #L.sides do
		local s = L.sides[i]
		if s.win == "hold" then tabs[#tabs + 1] = s; if s.on then half = s end end
	end
	local x, w = c.x, c.w
	local fits = c.w >= EW + 8 + (half and 380 or 250)
	L.gearOn = Cargo.equipment == nil and fits or Cargo.equipment == true
	if L.gearOn then
		equipLayout(L, game.player, c.x, c.y, c.h)
		x, w = c.x + EW + 8, max(0, c.w - EW - 8)
	end
	-- (buttons run from the right of a half's top row)
	local function buttons(side, y, list)
		local bx = side.x + side.pw
		for _, b in ipairs(list) do
			bx = bx - b[2]
			side[b[1]] = { x = bx, y = y, w = b[2], h = 22, label = b[3] }
			bx = bx - 6
		end
		side.textW = bx - side.x
	end
	if not half then
		halfLayout(L, mine, x, c.y, w, c.h, TOOLS)
		buttons(mine, c.y, { { "sort", 50, "Sort" }, { "gear", 84, "Equipment" } })
		return
	end
	-- the tabs, wrapped to the width they get
	local function tabRows(tx, ty, tw)
		local bx, by = tx, ty
		for _, s in ipairs(tabs) do
			local label = Kit.fit(HUD.font(13), s.title, max(60, tw - 24))
			local bw = HUD.font(13):getWidth(label) + 20
			if bx > tx and bx + bw > tx + tw then bx, by = tx, by + 28 end
			s.tab = { x = bx, y = by, w = bw, h = 24, label = label, side = s }
			bx = bx + bw + 6
		end
		return by + 28 - ty
	end
	local _, mw, mh = flow(mine, w - 8, cs)
	local _, hw, hh = flow(half, w - 8, cs)
	if w >= mw + hw + GAP + 16 or c.h < 380 and w >= 420 then
		local a = min(mw + 8, max(floor(w / 2), w - hw - 8 - GAP))
		halfLayout(L, mine, x, c.y, a, c.h, TOOLS)
		local rows = tabRows(x + a + GAP, c.y, w - a - GAP)
		halfLayout(L, half, x + a + GAP, c.y, w - a - GAP, c.h, rows + 26)
		buttons(half, c.y + rows, half.entity and { { "sort", 50, "Sort" }, { "take", 74, "Take All" } } or half.innerOf and { { "sort", 50, "Sort" }, { "take", 74, "Take All" } } or { { "sort", 50, "Sort" } })
	else
		-- your hold gets what it needs, up to half the height, or more when
		-- the other one is small
		local a = min(TOOLS + mh, max(floor(c.h / 2), c.h - hh - 28 - 26 - 10))
		halfLayout(L, mine, x, c.y, w, a, TOOLS)
		local y = c.y + a + 10
		L.divider = { x = x, y = y - 5, w = w }
		local rows = tabRows(x, y, w)
		halfLayout(L, half, x, y, w, c.y + c.h - y, rows + 26)
		buttons(half, y + rows, (half.entity or half.innerOf) and { { "sort", 50, "Sort" }, { "take", 74, "Take All" } } or { { "sort", 50, "Sort" } })
	end
	buttons(mine, c.y, { { "sort", 50, "Sort" }, { "gear", 84, "Equipment" } })
end

-- The inside of the market's frame, scrolled.
local function marketArea()
	local c = WM.content("market")
	return c.x, c.y - (WM.scroll.market or 0), c.w, c.h
end

-- Where everything is, in both windows.
local function layout(game)
	local list = sides(game)
	if #list == 0 then return nil end
	local L = { cs = Station.CELL, sides = list, grids = {}, equip = { slots = {}, hidden = true }, overflowX = 0 }
	if WM.isOpen("hold") then inventoryLayout(game, L) end
	local trade, shelf = list[#list - 1], list[#list]
	if shelf.market and WM.isOpen("market") then
		local x, y, w, h = marketArea()
		local tw, sw = trade.hold.grids[1].w * L.cs, shelf.hold.grids[1].w * L.cs
		local total = tw + sw + PAD * 4 + GAP + 6
		local stacked = w < total
		if stacked then total = max(tw * 2 + GAP + 6, sw) + PAD * 2 end
		L.overflowX = max(0, total - w)
		Cargo.panX = max(0, min(Cargo.panX or 0, L.overflowX))
		x = x - Cargo.panX
		if stacked then
			-- (the least that shows two rows of each)
			h = max(h, 110 + PAD + 178 + GAP + 2 * L.cs)
			local low = 78 + (h >= 640 and 3 or 2) * L.cs
			marketLayout(L, shelf, x, y, h - low - GAP, max(w, total))
			marketLayout(L, trade, x, y + h - low, low, max(w, total))
		else
			-- (the least that shows a row of each trade grid)
			h = max(h, 62 + 24 + 194 + 2 * L.cs)
			x = x + floor((w - total) / 2)
			marketLayout(L, trade, x, y, h)
			marketLayout(L, shelf, x + trade.pw + GAP, y, h)
		end
		L.marketH = h
	end
	return L
end

-- Which grid cell is under a screen point.
local function cellAt(L, mx, my)
	local top = WM.at(mx, my)
	if not top or not Kit.inside(WM.content(top), mx, my) then return end
	for _, r in ipairs(L.grids) do
		local cx, cy = floor((mx - r.x) / L.cs), floor((my - r.y) / L.cs)
		if r.win == top and cx >= 0 and cy >= 0 and cx < r.g.w and cy < r.g.h
			and mx >= r.vx and mx < r.vx + r.vw and my >= r.vy and my < r.vy + r.vh then return r, cx, cy end
	end
end

-- After any change to a ship's hold: the cargo counts, mass and HUD follow.
local changed
function changed(side)
	if side and side.ship then
		side.ship.cargo = Hold.totals(side.ship.hold)    -- a refit can swap the hold table
		Ship.updateMass(side.ship)
	elseif side and side.entity then
		side.entity.loot = Hold.totals(side.hold)
		side.entity.massDirty = true                     -- the game reweighs containers
	elseif side and side.parent then
		changed(side.parent)                             -- what a container holds weighs on its hold
	end
end

-- What your hands just did with an item, for the sound of it: "up" off its place,
-- "down" in a new one, "fit" to a slot of the ship or "unfit" from it.
local function did(what, item, count) events.emit("handled", what, item, count) end

-- Move a whole stack into a hold; returns how many went in. A loaded
-- container goes as itself (the same stack, so its cargo comes along).
-- (s keeps the origin of whatever didn't fit: src/cargo_tags.lua)
local function moveInto(hold, s)
	if s.inner then
		local copy = { id = s.id, n = s.n, inner = s.inner, origin = s.origin }
		return Hold.placeStack(hold, copy) and s.n or 0
	end
	local opts = { origin = Tags.copyOrigin(s.origin) }
	local k = Hold.add(hold, s.id, s.n, opts)
	s.origin = opts.origin
	return k
end
-- Units of a stack you put up for sale that this station won't buy go
-- straight back to your hold (or storage); the rest stays on offer.
local function keepRefused(game, c)
	local st = Cargo.tradeStation
	if not (st and c.owner == "player") or ShipEntry.item(c.id) then return end
	-- a station with only a quartermaster won't take goods it has no shelf for
	if not require('src.station_services').buys(require('src.stockpile').key(st), c.id) then
		local back = { id = c.id, n = c.n, inner = c.inner, origin = c.origin, wear = c.wear, owner = "player", home = c.home }
		c.n = 0
		sendHome(game, back)
		game:toast("NO MARKET HERE: THE QUARTERMASTER WON'T BUY THAT", 1.6)
		return
	end
	if not c.origin then return end
	local sellable, refused = Tags.sellable(game.universe, require('src.stockpile').key(st), c)
	if not next(refused) then return end
	local back = { id = c.id, n = 0, owner = "player", home = c.home }
	for _, p in pairs(refused) do
		local o, k = Tags.takeFrom(c, p.n, p)
		back.origin = Tags.combine(back.origin, o)
		c.n, back.n = c.n - k, back.n + k
	end
	if back.n > 0 then
		sendHome(game, back)
		local _, part = next(refused)
		game:toast(("%d KEPT BACK: %s"):format(back.n, Tags.refusal(game.universe, require('src.stockpile').key(st), part) or "NOT BOUGHT HERE"), 1.6)
	end
end

local function sideOf(L, hold)
	for _, side in ipairs(L.sides) do
		if side.hold == hold then return side end
	end
end

-- Market ---------------------------------------------------------------------

-- A stack off the trade grid goes back to whoever put it there: the
-- station's to its shelf, yours to your hold or else storage. Nothing is
-- ever lost: if there's truly no room, the grid grows a row.
function sendHome(game, s)
 if ShipEntry.item(s.id) then
  local home=s.owner=='station' and Cargo.shipStock or Cargo.shipOwned
  if home then
   while not Hold.placeStack(home,s) do Grid.addRows(home.grids[1],1) end
  end
  return
 end
	local st = Cargo.tradeStation
	if not st then return end
	if s.owner == "station" then
		local shelf = game:stationMarket(st).hold
		local c = { id = s.id, n = s.n, inner = s.inner, shipRecord=s.shipRecord, resale = s.resale, wear = s.wear, origin = s.origin }
		while not Hold.placeStack(shelf, c) do Grid.addRows(shelf.grids[1], 1) end
		return
	end
	local p = game.player
	local left = s.n
	local storage = game:stationStorage(st)
	-- (what you took out of storage goes back there)
	if s.home == "storage" then
		left = left - moveInto(storage, s)
		if left > 0 then s = { id = s.id, n = left, inner = s.inner, origin = s.origin } end
	end
	if left > 0 and p and not p.dead and p.hold then left = left - moveInto(p.hold, s) end
	while left > 0 do
		local rest = { id = s.id, n = left, inner = s.inner, origin = s.origin }
		left = left - moveInto(storage, rest)
		s.origin = rest.origin
		if left > 0 then Grid.addRows(storage.grids[1], 1) end
	end
	if p and p.hold then changed({ ship = p }) end
end

-- Everything on the trade grid goes home (undocking, saving, changing shop).
function Cargo.clearTrade(game)
	local t = Cargo.trade
	if not t then return end
	for _, g in ipairs(t.grids) do
		for i = #g.stacks, 1, -1 do
			local s = g.stacks[i]
			Grid.remove(g, s)
			sendHome(game, s)
		end
	end
end

-- What of the station's stock is out on the trade grid: { id = n }.
local function stockOut()
	local out = {}
	for _, g in ipairs(Cargo.trade and Cargo.trade.grids or {}) do
		for _, s in ipairs(g.stacks) do
			if s.owner == "station" and not s.resale and not ShipEntry.item(s.id) then out[s.id] = (out[s.id] or 0) + s.n end
		end
	end
	return out
end

-- Put a stack on the trade grid; true if there was room.
local function toTrade(L, r, s)
	local trade
	for _, side in ipairs(L.sides) do if side.trade then trade = side end end
	-- the station's shelf stacks without limit: take one ordinary stack off it
	local _, _, cap = Shapes.of(s.id)
	local n = r.side.market and min(s.n, cap) or s.n
	local origin = s.origin
	if n < s.n then origin = Tags.takeFrom({ n = s.n, origin = Tags.copyOrigin(s.origin) }, n, nil) end
	local c = { id = s.id, n = n, inner = s.inner, shipRecord=s.shipRecord, resale = s.resale, wear = s.wear, origin = origin, owner = r.side.market and "station" or "player",
		home = r.side.storage and "storage" or nil }
	local grid=trade.hold.grids[c.owner=='station' and 2 or 1]
 if not Hold.placeStack({grids={grid}},c) then return false end
	if n < s.n then Tags.takeFrom(s, n, nil);s.n = s.n - n else Grid.remove(r.g, s) end
	keepRefused(game, c)
	if c.n <= 0 then Grid.remove(grid, c) end
	changed(r.side)
	return true
end

-- Put what's in hand back where it came from. If its spot has been taken
-- meanwhile (you reeled something in) and the hold is full, the rest floats
-- out behind the ship, or at a station goes into storage.
local function returnHand(game)
	local h = Cargo.hand
	if not h then return end
	Cargo.hand = nil
	local f = h.from
	if f.slot then
		local p = game.player
		p.loadout[f.slot] = h.id
		Ship.refit(p)
		did("fit", h.id, 1)
		return
	end
	if f.stack and f.stack.n > 0 then
		local still = false
		for _, s in ipairs(f.grid.stacks) do if s == f.stack then still = true end end
		if still then f.stack.n = f.stack.n + h.n; f.stack.origin = Tags.combine(f.stack.origin, h.origin); return end
	end
	local fw, fh = h.w0, h.h0
	if Grid.isFree(f.grid, f.x, f.y, fw, fh) then
		Grid.place(f.grid, { id = h.id, n = h.n, x = f.x, y = f.y, w = fw, h = fh, rot = h.rot0, inner = h.inner, shipRecord=h.shipRecord,
			owner = h.side.trade and h.owner or nil, home = h.side.trade and h.home or nil, resale = h.resale, wear = h.wear, origin = h.origin })
		return
	end
	if h.side.trade or h.side.market then sendHome(game, h) return end
	local hold = (h.side and h.side.ship) and h.side.ship.hold or f.hold
	local left = h.n - moveInto(hold, h)
	local p = game.player
	if left > 0 and p and p.dockState and p.dockState.done then
		local rest = { id = h.id, n = left, inner = h.inner, origin = h.origin }
		left = left - moveInto(game:stationStorage(p.dockState.station), rest)
		h.origin = rest.origin
	end
	if left > 0 and p and not p.dead then game:eject(p, h.id, left, h.inner, Tags.dominant(h.origin)) end
end

local function finish(game, L)
	local fromSide = Cargo.hand and Cargo.hand.side
	returnHand(game)
	if L then
		for _, side in ipairs(L.sides) do changed(side) end
	elseif fromSide then
		changed(fromSide)
	end
end

-- Put away whatever is open for the moment: what's in hand, the menu, and
-- the wreck and container. (Before loading, teleporting and the like: your
-- windows stay where they are.)
function Cargo.close(game)
	Cargo.menu, Cargo.shopOpen = nil, false
	finish(game, layout(game))
	if Cargo.loot then Cargo.closeLoot(game) end
	Cargo.inner, Cargo.other, Cargo.half = nil, nil, "storage"
end

-- One of the two windows is closing: nothing may be left in hand from it.
function Cargo.windowClosed(game, id)
	if Cargo.hand then finish(game, nil) end
	Cargo.menu, Cargo.shopOpen = nil, false
	if id == "hold" then Cargo.loot, Cargo.holdForLoot, Cargo.inner = nil, nil, nil end
end

-- Open a wreck or container in your inventory's other half.
function Cargo.openLoot(game, e)
	if Cargo.hand then finish(game, layout(game)) end
	-- (an inventory it had to open closes with it)
	if not WM.isOpen("hold") then Cargo.holdForLoot = true end
	Cargo.loot, Cargo.half = e, "loot"
	WM.show(game, "hold")
end

function Cargo.closeLoot(game)
	if Cargo.hand then finish(game, nil) end
	Cargo.menu = nil
	local whole = Cargo.holdForLoot and not WM.pinned.hold
	Cargo.loot, Cargo.holdForLoot = nil, nil
	if whole then WM.close(game, "hold") end
end

-- Is the thing being looted still there and in reach?
local function lootInReach(game)
	local e, p = Cargo.loot, game.player
	if not e or e.removed or e.dead or not p or p.dead or game.state == "docked" then return false end
	local x, y = e.body:getPosition()
	return Ship.distanceTo(p, x, y) - e.radius < Ship.tractorRange(p) * 1.3
end

-- Called every frame: tidy up if the screen went away under us (undocked,
-- died) while something was in hand.
function Cargo.update(game)
	if game.openLoot then
		Cargo.openLoot(game, game.openLoot)
		game.openLoot = nil
	end
	if Cargo.loot and not lootInReach(game) then
		local h, p = Cargo.hand, game.player
		if h and h.side.entity and Cargo.loot.removed and p and p.hold then
			-- it blew up while you held something from it: that goes to your hold
			h.from = { grid = p.hold.grids[1], hold = p.hold, x = -1, y = -1 }
		end
		local docked = game.state == "docked"
		if not docked and Cargo.loot.removed then game:toast("IT'S GONE", 1.2) end
		Cargo.closeLoot(game)
	end
	game.looting = Cargo.loot      -- the tractor beam holds it in reach (Game:updateLootHold)
	if Cargo.hand and (not game.player or game.player.dead or game.state == "dead") then
		local h = Cargo.hand
		returnHand(game)
		changed(h.side)
	end
	local p = game.player
	local st = game.state == "docked" and p and p.dockState and p.dockState.station
	local offer = false
	for _, g in ipairs(Cargo.trade and Cargo.trade.grids or {}) do if #g.stacks > 0 then offer = true end end
	-- your offer stands while you're docked here, and goes home when you leave
	if offer and st ~= Cargo.tradeStation and not Cargo.hand then Cargo.clearTrade(game); offer = false end
	if st and (trading() or offer) then game:marketTick(st, stockOut()) end
end

-- Mouse ------------------------------------------------------------------

local inRect = require("src.ui.kit").inside

-- The market opens: a fresh trade grid if nothing is on it.
function Cargo.openMarket(game)
	Cargo.filter, Cargo.search, Cargo.shopOpen = "all", "", false
	for _, g in ipairs(tradeHold().grids) do if #g.stacks == 0 then g.w, g.h, g.cells = T.tradeW, T.tradeH, {} end end
end

local function playerSideOf(L)
	for _, side in ipairs(L.sides) do
		if side.ship then return side end
	end
end

-- Where a move across sends a stack: from your hold to the other half, from
-- anywhere else to your hold.
local function destination(L, r)
	if not r.side.ship then return playerSideOf(L) end
	for _, sd in ipairs(L.sides) do if sd.on and sd.tab then return sd end end
end

-- Ctrl-click: send a stack to the other side.
-- With the market up that's the trade grid, unless across is set.
local function quickMove(game, L, r, s, across)
	if trading() and game.state == "docked" and not across then
		local id, n = s.id, min(s.n, (select(3, Shapes.of(s.id))))
		if r.side.trade then
			Grid.remove(r.g, s)
			sendHome(game, s)
			did("down", id, n)
		elseif toTrade(L, r, s) then did("down", id, n)
		else game:toast("THE TRADE GRID IS FULL", 1.2) end
		return
	end
	local other = destination(L, r)
	if not other or other == r.side then return end
	if s.inner == other.hold then return end            -- not into itself
	local k = moveInto(other.hold, s)
	if k == 0 then game:toast("NO ROOM", 1) return end
	s.n = s.n - k
	if s.n <= 0 then Grid.remove(r.g, s) end
	changed(r.side); changed(other)
	did("down", s.id, k)
end

-- Take All: everything that fits goes into your hold.
local function takeAll(game, L, side)
	local mine = playerSideOf(L)
	if not mine then return end
	local full, most, item, count = false, 0, nil, nil
	for _, g in ipairs(side.hold.grids) do
		for i = #g.stacks, 1, -1 do
			local s = g.stacks[i]
			local k = moveInto(mine.hold, s)
			s.n = s.n - k
			local size = k * (itemFor(s.id).volume or 0.5)
			if size > most then most, item, count = size, s.id, k end
			if s.n <= 0 then Grid.remove(g, s) else full = true end
		end
	end
	if full then game:toast("HOLD FULL", 1.2) end
	changed(side); changed(mine)
	if item then did("down", item, count) end          -- (the biggest of it speaks for the lot)
end


-- Equipment ------------------------------------------------------------------

local function slotAt(L, mx, my)
	local E = L.equip
	if E.hidden or WM.at(mx, my) ~= E.win or not inRect({ x = E.x, y = E.y, w = E.pw, h = E.ph }, mx, my) then return end
	for _, r in ipairs(L.equip.slots) do
		if inRect(r, mx, my) then return r end
		-- or its marker on the hull outline
		if r.mx and (r.mx - mx) ^ 2 + (r.my - my) ^ 2 <= 81 then return r end
	end
end

-- A Cargo Pod with something in its grid can't come out.
local function podBusy(p, i)
	for _, g in ipairs(p.hold.grids) do
		if g.key == "slot" .. i and #g.stacks > 0 then return true end
	end
	return false
end

local function playerSide(L)
	for _, side in ipairs(L.sides) do
		if side.ship then return side end
	end
end

-- Pick a fitted module up off its slot (docked only).
local function takeFromSlot(game, L, r)
	local p = game.player
	local id = p.loadout[r.i]
	if not id then return end
	local w, h = Shapes.of(id)
	-- in flight the module stays fitted: the drag can only bind it to the
	-- hotbar (src/hotbar.lua); dropping it anywhere else says why not
	if game.state ~= "docked" then
		Cargo.hand = { id = id, n = 1, w = w, h = h, rot = false, w0 = w, h0 = h, rot0 = false,
			dx = 0, dy = 0, side = playerSide(L), from = { slot = r.i, bindOnly = true } }
		return
	end
	if podBusy(p, r.i) then game:toast("EMPTY THE CARGO POD FIRST", 1.4) return end
	Cargo.hand = { id = id, n = 1, w = w, h = h, rot = false, w0 = w, h0 = h, rot0 = false,
		dx = 0, dy = 0, side = playerSide(L), from = { slot = r.i } }
	p.loadout[r.i] = false
	Ship.refit(p)
	did("unfit", id, 1)
end

-- Fit the module in hand into slot i. Whatever was there goes where the
-- new one came from: the other slot, the same spot in the hold, or the
-- first free space (storage if the hold is full). Returns true if it fit.
local function fitHand(game, L, i)
	local p, h = game.player, Cargo.hand
	local m = data.modules[h.id]
	local slot = p.hull.slots[i]
	if game.state ~= "docked" then game:toast("DOCK AT A STATION TO REFIT", 1.4) return false end
	if not m or not data.fits(slot, m) then return false end
	if h.from.slot == i then return false end
	if h.owner == "station" or h.side.trade then game:toast("COMPLETE THE TRADE FIRST", 1.4) return false end
	local old = p.loadout[i]
	if old and podBusy(p, i) then game:toast("EMPTY THE CARGO POD FIRST", 1.4) return false end
	if old then
		local f = h.from
		local om = data.modules[old]
		if f.slot and data.fits(p.hull.slots[f.slot], om) then
			p.loadout[f.slot] = old
		else
			local ow, oh = Shapes.of(old)
			local placed = false
			if f.grid and not f.stack and Grid.isFree(f.grid, f.x, f.y, ow, oh) then
				Grid.place(f.grid, { id = old, n = 1, x = f.x, y = f.y, w = ow, h = oh, rot = false })
				placed = true
			end
			if not placed and Hold.add(p.hold, old, 1) == 1 then placed = true end
			if not placed and p.dockState and Hold.add(game:stationStorage(p.dockState.station), old, 1) == 1 then placed = true end
			if not placed then game:toast("NO ROOM FOR THE OLD MODULE", 1.4) return false end
		end
	end
	Cargo.hand = nil
	p.loadout[i] = h.id
	Ship.refit(p)
	did("fit", h.id, 1)
	for _, side in ipairs(L.sides) do changed(side) end
	return true
end

-- Double-click a module in a hold: fit it into the first matching empty
-- slot, or else swap it into the first matching one.
local function quickFit(game, L, r, s)
	local p = game.player
	local m = data.modules[s.id]
	if not m then return end
	local best
	for i, slot in ipairs(p.hull.slots) do
		if data.fits(slot, m) and not best and not p.loadout[i] then best = i end
	end
	for i, slot in ipairs(p.hull.slots) do
		if data.fits(slot, m) and not best then best = i end
	end
	if not best then game:toast("NO SLOT FITS " .. m.name:upper(), 1.4) return end
	Grid.remove(r.g, s)
	Cargo.hand = { id = s.id, n = 1, w = s.w, h = s.h, rot = s.rot, w0 = s.w, h0 = s.h, rot0 = s.rot,
		dx = 0, dy = 0, side = r.side, from = { grid = r.g, hold = r.side.hold, x = s.x, y = s.y } }
	if not fitHand(game, L, best) then finish(game, L) end
end


-- Right-click menu --------------------------------------------------------

-- Right-clicking a stack opens a small menu of what you can do with it.
-- Cargo.menu = { x, y, items = { {label, run, why} }, r, s }; an item with
-- `why` is shown greyed out with the reason.
local MENU_W, MENU_ROW = 190, 24

local function stillThere(m)
	local s = m.s
	return Grid.at(m.r.g, s.x, s.y) == s
end

local function menuItems(game, L, r, s, mx, my)
	local items, p = {}, game.player
	local item = itemFor(s.id)
	local docked = game.state == "docked"
	local atMarket = trading() and docked
	local own = r.side.ship == p and not r.side.trade
	local function add(label, run, why) items[#items + 1] = { label = label, run = run, why = why } end
	if own and ItemUse.usable(s.id) then
		local ok, why = ItemUse.can(game, p, s.id)
		add("Use: " .. ItemUse.label(s.id), function()
			local ok2, why2 = ItemUse.begin(game, p, s.id)
			if ok2 then changed(r.side) elseif why2 then game:toast(why2, 1.5) end
		end, not ok and why or nil)
	end
	local counter = r.side.market or r.side.trade
	if item.kind == "container" and not counter then
		add("Open", function()
			if s.inner then Cargo.inner, Cargo.half = s.inner, "inner" else game:toast("IT'S EMPTY", 1) end
		end, not s.inner and "empty" or nil)
	end
	if item.kind == "module" and not counter then
		add("Fit to ship", function() quickFit(game, L, r, s) end, not docked and "dock to refit" or nil)
	end
	local dest = destination(L, r)
	if atMarket then
		add(r.side.trade and "Take off trade grid" or r.side.market and "Put on trade grid" or "Offer for sale", function() quickMove(game, L, r, s) end)
	end
	if dest and not counter then
		local label = (r.side.entity or r.side.innerOf) and "Take" or "Move to " .. (dest.ship and "your hold"
			or dest.entity and "the " .. (dest.entity.kind == "husk" and "wreck" or "container")
			or dest.parked and "the parked ship" or dest.innerOf and "the container" or dest.title:lower())
		add(label, function() quickMove(game, L, r, s, true) end)
	end
	if s.n > 1 and not r.side.market then
		add("Split stack", function()
			Cargo.lastClick = nil
			Cargo.press(game, mx, my, 1, { shift = true })
		end)
	end
	if r.side.ship and not docked and not r.side.trade then
		local function eject(n)
			return function()
				n = min(n, s.n)
				local o = Tags.takeFrom(s, n, nil)
				s.n = s.n - n
				if s.n <= 0 then Grid.remove(r.g, s) end
				changed(r.side)
				game:eject(r.side.ship, s.id, n, s.n <= 0 and s.inner or nil, Tags.dominant(o))
			end
		end
		-- a VIP goes out only on a rough-up job (src/notables.lua)
		local held = s.id == "vip" and r.side.ship == game.player and not require("src.notables").mayAirlock(game) and "they won't go" or nil
		if s.n > 1 then add("Eject one", eject(1), held) end
		add(s.n > 1 and ("Eject all (" .. s.n .. ")") or "Eject", eject(s.n), held)
	end
	return items
end

local function menuRects(m)
	local sw, sh = lg.getDimensions()
	local h = #m.items * MENU_ROW + 8
	local x = min(m.x, sw - MENU_W - 4)
	local y = min(m.y, sh - h - 4)
	local rects = {}
	for i, it in ipairs(m.items) do
		rects[i] = { x = x + 4, y = y + 4 + (i - 1) * MENU_ROW, w = MENU_W - 8, h = MENU_ROW, it = it }
	end
	return { x = x, y = y, w = MENU_W, h = h }, rects
end

-- Returns true if the click was taken by the menu (always, while it's open).
local function menuClick(game, mx, my, button)
	local m = Cargo.menu
	Cargo.menu = nil
	local box, rects = menuRects(m)
	-- a right-click elsewhere reopens the menu there (the click goes on to
	-- the normal handler); on the menu itself it just closes it
	if button == 2 then return inRect(box, mx, my) end
	if button ~= 1 then return true end
	for _, b in ipairs(rects) do
		if inRect(b, mx, my) then
			if b.it.why then game:toast(string.upper(b.it.why), 1.2)
			elseif stillThere(m) then b.it.run() end
			return true
		end
	end
	return true
end

local function drawMenu(game)
	local m = Cargo.menu
	if not m then return end
	if not stillThere(m) then Cargo.menu = nil return end
	local mx, my = love.mouse.getPosition()
	local box, rects = menuRects(m)
	lg.setColor(0.03, 0.07, 0.1, 0.97)
	lg.rectangle("fill", box.x, box.y, box.w, box.h, 5, 5)
	lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
	lg.rectangle("line", box.x, box.y, box.w, box.h, 5, 5)
	lg.setFont(HUD.font(13))
	for _, b in ipairs(rects) do
		if not b.it.why and inRect(b, mx, my) then
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.22)
			lg.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
		end
		lg.setColor(b.it.why and HUD.DIM or HUD.INK)
		local label = b.it.label .. (b.it.why and ("  (" .. b.it.why .. ")") or "")
		local f = HUD.font(13)
		while #label > 3 and f:getWidth(label) > b.w - 16 do label = label:sub(1, -5) .. "..." end
		lg.print(label, b.x + 8, b.y + 4)
	end
end

-- The right-click menu takes any click while it's up. Returns true if it did.
function Cargo.menuPressed(game, mx, my, button)
	return Cargo.menu ~= nil and menuClick(game, mx, my, button)
end

-- An open shop list takes the click: pick a shop, or close it.
local function shopPressed(game, mx, my, button)
	Cargo.shopOpen = false
	local L = layout(game)
	for _, side in ipairs(L and L.sides or {}) do
		for _, b in ipairs(side.shops or {}) do
			if button == 1 and inRect(b, mx, my) then
				if b.i ~= game:currentShop(side.station) then Cargo.clearTrade(game); game:setShop(side.station, b.i) end
			end
		end
	end
end

-- A press inside the inventory or the market.
-- mods: { ctrl, shift } to stand in for the keyboard (tests use it).
function Cargo.press(game, mx, my, button, mods)
	if Cargo.shopOpen then shopPressed(game, mx, my, button) return true end
	local L = layout(game)
	if not L then return true end
	if Cargo.hand then return true end
	-- (a button in a window behind this one isn't under the pointer)
	local top = WM.at(mx, my)
	local function at(side, b) return b ~= nil and side.win == top and inRect(b, mx, my) end
	for _, side in ipairs(L.sides) do
		if button == 1 and at(side, side.tab) then pickHalf(side) return true end
		if button == 1 and at(side, side.complete) then
			local ok, res = game:completeTrade(side.station, side.hold)
			if ok then
    Cargo.shipOwned=nil
				game:toast("TRADE COMPLETE  " .. (res >= 0 and "+" or "") .. HUD.credits(res), 1.6, "pickup")
				for _, sd in ipairs(L.sides) do changed(sd) end
			else
				game:toast(res, 1.4)
			end
			return true
		end
		if button == 1 and at(side, side.clear) then
			Cargo.clearTrade(game)
			return true
		end
  if button==1 and at(side,side.shopMenu) and #side.shops>1 then Cargo.shopOpen=true;return true end
		for _, f in ipairs(side.filters or {}) do
			if button == 1 and at(side, f) then Cargo.filter = f.id; return true end
		end
		if button == 1 and side.gear and at(side, side.gear) then Cargo.equipment = not L.gearOn; return true end
		if button == 1 and at(side, side.sort) then
			if not Hold.sort(side.hold) then game:toast("CAN'T SORT: IT WOULDN'T ALL FIT", 1.4) end
			changed(side)
			return true
		end
		if button == 1 and at(side, side.take) then
			takeAll(game, L, side)
			return true
		end
	end
	local er = slotAt(L, mx, my)
	if er and button == 1 and er.trig and inRect(er.trig, mx, my) then
		Ship.toggleTrigger(game.player, er.i)
		return true
	end
	if er and (button == 1 or button == 2) and er.load and inRect(er.load, mx, my) and loadOptions(game.player, er.i) then
		local p, opts = game.player, loadOptions(game.player, er.i)
		local cur, n = Ship.loadFor(p, er.i), 1
		for j, id in ipairs(opts) do if id == cur then n = j end end
		n = button == 1 and n % #opts + 1 or (n - 2) % #opts + 1
		Ship.setLoad(p, er.i, opts[n])
		return true
	end
	if er and button == 1 then takeFromSlot(game, L, er) return true end
	local r, cx, cy = cellAt(L, mx, my)
	local s = r and Grid.at(r.g, cx, cy)
	if not s or r.side.market and not stockMatch(s) then return true end
	-- double-click a module to fit it
	local now = love.timer.getTime()
	-- (the first click picks the stack up and puts it back as a new one,
	-- so match by place and item, not by the stack itself)
	local c = Cargo.lastClick
	local double = c and c.g == r.g and c.x == s.x and c.y == s.y and c.id == s.id and now - c.t < 0.35
	Cargo.lastClick = { g = r.g, x = s.x, y = s.y, id = s.id, t = now }
	if button == 1 and double and trading() and game.state == "docked" then
		Cargo.lastClick = nil
		quickMove(game, L, r, s)                   -- at the market: onto the trade grid (or back)
		return true
	end
	if button == 1 and double and itemFor(s.id).kind == "container" then
		if s.inner then Cargo.inner, Cargo.half = s.inner, "inner" else game:toast("IT'S EMPTY", 1) end
		return true
	end
	if button == 1 and double and itemFor(s.id).kind == "module" then
		if game.state == "docked" then quickFit(game, L, r, s) else game:toast("DOCK AT A STATION TO REFIT", 1.4) end
		return true
	end
	-- anything else: use it if it's usable and yours, or else send it to the
	-- other panel (never ejects; that's a drag out or the right-click menu)
	if button == 1 and double then
		Cargo.lastClick = nil
		if r.side.ship == game.player and not r.side.trade and ItemUse.usable(s.id) then
			local ok, why = ItemUse.begin(game, game.player, s.id)
			if ok then changed(r.side) elseif why then game:toast(why, 1.5) end
		elseif destination(L, r) then
			quickMove(game, L, r, s)
		end
		return true
	end
	local ctrl = mods and mods.ctrl or love.keyboard.isDown("lctrl", "rctrl")
	local shift = mods and mods.shift or love.keyboard.isDown("lshift", "rshift")
	local atMarket = trading() and game.state == "docked"
	if button == 2 then
		local items = menuItems(game, L, r, s, mx, my)        -- right-click: what you can do with it
		if #items > 0 then Cargo.menu = { x = mx + 2, y = my + 2, r = r, s = s, items = items } end
	elseif button == 1 and ctrl then
		quickMove(game, L, r, s)
	elseif button == 1 then
		local take = s.n
		-- a shelf stack has no limit; you pick up one ordinary stack of it
		if r.side.market then local _, _, cap = Shapes.of(s.id); take = min(take, cap) end
		if shift and take > 1 then take = floor(take / 2) end
		local hand = {
			id = s.id, n = take, w = s.w, h = s.h, rot = s.rot, w0 = s.w, h0 = s.h, rot0 = s.rot, inner = s.inner, shipRecord=s.shipRecord,
			dx = cx - s.x, dy = cy - s.y, side = r.side,
			owner = r.side.market and "station" or s.owner or "player", home = r.side.storage and "storage" or s.home, resale = s.resale, wear = s.wear,
			origin = take < s.n and Tags.takeFrom(s, take, nil) or s.origin,
			from = { grid = r.g, hold = r.side.hold, x = s.x, y = s.y },
		}
		if take < s.n then
			s.n = s.n - take
			hand.from.stack = s
		else
			Grid.remove(r.g, s)
		end
		Cargo.hand = hand
		changed(r.side)
		did("up", hand.id, take)
	end
	return true
end

-- Where the stack in hand would land: the grid under the cursor and the
-- top-left cell, keeping the spot you grabbed it by under the cursor.
local function dropSpot(L, mx, my)
	local h = Cargo.hand
	local r, cx, cy = cellAt(L, mx, my)
	if not r then return nil end
	local x, y = cx - h.dx, cy - h.dy
	if h.inner and r.side.hold == h.inner then return r, x, y, "blocked" end   -- not into itself
	-- at the market, the station's goods stay on its shelf or the trade grid,
	-- and yours stay off its shelf
	if r.side.market and h.owner ~= "station" then return r, x, y, "blocked" end
	if h.owner == "station" and not (r.side.market or r.side.trade) then return r, x, y, "blocked" end
 if r.side.trade and r.g.tradeOwner~=h.owner then return r,x,y,'blocked' end
	if not r.side.trade and (not not ShipEntry.item(h.id))~=(not not r.side.shipEntries) then return r,x,y,'blocked' end
	-- delicate cargo only into a climate-controlled grid
	if r.side.hold and not Hold.accepts(r.side.hold, r.g, h.id) then return r, x, y, "blocked" end
 local target = Grid.at(r.g, cx, cy)
	local _, _, cap = Shapes.of(h.id)
	if target and target.id == h.id and target.n < cap and not target.inner and not h.inner
		and target.resale == h.resale and (not r.side.trade or target.owner == h.owner) then
		return r, x, y, "merge", target
	end
	return r, x, y, Grid.isFree(r.g, x, y, h.w, h.h) and "place" or "blocked"
end

-- Would letting go here throw it overboard? In flight, from your own hold,
-- over open space.
function Cargo.ejects(game, mx, my)
	local h = Cargo.hand
	return h ~= nil and game.state ~= "docked" and h.side.ship ~= nil and not h.from.bindOnly
		and not require("src.ui.desk").over(game, mx, my)
end

function Cargo.mousereleased(game, mx, my, button)
	local h = Cargo.hand
	if button ~= 1 or not h then return false end
	local L = layout(game)
	if not L then finish(game, nil) return true end
	-- onto the hotbar: bind it to that key, and the stack goes back
	local Hotbar = require("src.hotbar")
	local key = not WM.at(mx, my) and Hotbar.slotAt(mx, my)
	if key then
		if ItemUse.usable(h.id) and (h.side.ship == game.player or h.from.slot) then
			Hotbar.bind(game.player, key, h.id, true)
		else game:toast("CAN'T BE USED FROM THE HOTBAR", 1.4) end
		if h.from.bindOnly then Cargo.hand = nil else returnHand(game) end
		return true
	end
	if h.from.bindOnly then
		Cargo.hand = nil
		game:toast("DOCK AT A STATION TO REFIT", 1.4)
		return true
	end
	-- onto a tab of the other half: into that hold, wherever there's room
	for _, side in ipairs(L.sides) do
		if side.tab and WM.at(mx, my) == "hold" and inRect(side.tab, mx, my) then
			if h.owner ~= "station" and h.inner ~= side.hold and side.hold ~= h.from.hold then
				Cargo.hand = nil
				local k = moveInto(side.hold, h)
				if h.from.slot then h.from = { grid = game.player.hold.grids[1], hold = game.player.hold, x = -1, y = -1 } end
				h.n = h.n - k
				if k > 0 then did("down", h.id, k) end
				if h.n > 0 then game:toast("NO ROOM", 1); Cargo.hand = h; returnHand(game) end
				changed(side); changed(h.side)
			else finish(game, L) end
			return true
		end
	end
	local er = slotAt(L, mx, my)
	if er then
		if not fitHand(game, L, er.i) then finish(game, L) end
		return true
	end
	local r, x, y, how, target = dropSpot(L, mx, my)
	if how == "merge" then
		local _, _, cap = Shapes.of(h.id)
		local k = min(cap - target.n, h.n)
		target.origin = Tags.combine(target.origin, (Tags.takeFrom(h, k, nil)))
		target.n, h.n = target.n + k, h.n - k
		did("down", h.id, k)
		if r.side.trade then keepRefused(game, target) end
		if h.n > 0 then returnHand(game) else Cargo.hand = nil end
		changed(r.side); changed(h.side)
	elseif how == "place" then
		Cargo.hand = nil
		local placed = { id = h.id, n = h.n, x = x, y = y, w = h.w, h = h.h, rot = h.rot, inner = h.inner, shipRecord=h.shipRecord,
			owner = r.side.trade and h.owner or nil, home = r.side.trade and h.home or nil, resale = (r.side.trade or r.side.market) and h.resale or nil, wear = h.wear, origin = h.origin }
		Grid.place(r.g, placed)
		-- (a click only lifts it and lets go)
		if r.g ~= h.from.grid or x ~= h.from.x or y ~= h.from.y or h.rot ~= h.rot0 then did("down", h.id, h.n) end
		if r.side.trade then keepRefused(game, placed); if placed.n <= 0 then Grid.remove(r.g, placed) end end
		changed(r.side); changed(h.side)
	elseif Cargo.ejects(game, mx, my) then
		Cargo.hand = nil
		game:eject(h.side.ship, h.id, h.n, h.inner, Tags.dominant(h.origin))
		changed(h.side)
	else
		finish(game, L)
	end
	return true
end

function Cargo.keypressed(game, key)
	if key == "r" and Cargo.hand then
		local h = Cargo.hand
		h.w, h.h, h.rot = h.h, h.w, not h.rot
		h.dx, h.dy = min(h.dy, h.w - 1), min(h.dx, h.h - 1)
		return true
	end
	if key == "escape" and Cargo.menu then Cargo.menu = nil; return true end
	if key == "e" and Cargo.loot and game.state ~= "docked" then Cargo.closeLoot(game); game.eatTractor = true; return true end
	-- a number over something usable binds it to that hotbar key (src/hotbar.lua)
	local Hotbar = require("src.hotbar")
	local slot = Hotbar.slotFor(key)
	if slot and not Cargo.hand then
		local L = layout(game)
		local mx, my = love.mouse.getPosition()
		local id
		local r, cx, cy = L and cellAt(L, mx, my)
		local s = r and Grid.at(r.g, cx, cy)
		if s and r.side.ship == game.player and ItemUse.usable(s.id) then id = s.id end
		local eq = not id and L and L.equip and slotAt(L, mx, my)
		if eq and game.player.loadout[eq.i] and ItemUse.usable(game.player.loadout[eq.i]) then id = game.player.loadout[eq.i] end
		if id then
			local _, now = Hotbar.bind(game.player, slot, id)
			game:toast(now and ("%s ON KEY %s"):format(ItemUse.name(id):upper(), Hotbar.keyLabel(slot)) or ("KEY %s CLEARED"):format(Hotbar.keyLabel(slot)), 1.4)
			return true
		end
	end
	if key == "u" and not Cargo.hand then
		-- use the hovered stack (only from your own hold)
		local L = layout(game)
		local mx, my = love.mouse.getPosition()
		local r, cx, cy = L and cellAt(L, mx, my)
		local s = r and Grid.at(r.g, cx, cy)
		if s and r.side.ship == game.player and ItemUse.usable(s.id) then
			local ok, why = ItemUse.begin(game, game.player, s.id)
			if ok then changed(r.side) elseif why then game:toast(why, 1.5) end
			return true
		end
	end
	return false
end

local Cards = require("src.ui.cargo_cards")(Cargo, trading)
local MINE, SLOT_LABEL, THEIRS, clock, drawStack, marketTag, tooltip = Cards.MINE, Cards.SLOT_LABEL, Cards.THEIRS, Cards.clock, Cards.drawStack, Cards.marketTag, Cards.tooltip
local function slotLabel(slot)
	return SLOT_LABEL[slot.family] .. (slot.size ~= "any" and (" " .. slot.size) or "")
end

local function drawReadout(game, i, x, y)
	local p, h = game.player, Cargo.hand
	local after = {}
	for k, v in pairs(p.loadout) do after[k] = v end
	local old = after[i]
	after[i] = h.id
	if h.from.slot then after[h.from.slot] = old or false end
	local before = {}
	for k, v in pairs(p.loadout) do before[k] = v end
	if h.from.slot then before[h.from.slot] = h.id end
	-- the same numbers the ship sheet and shipyard show, so they agree
	local a = Sheet.numbers(p.hull, before)
	local b = Sheet.numbers(p.hull, after)
	local w, rh = 300, 18
	local ph = #a * rh + 16
	lg.setColor(0.02, 0.06, 0.09, 0.95)
	lg.rectangle("fill", x, y, w, ph, 6, 6)
	lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
	lg.rectangle("line", x + 0.5, y + 0.5, w - 1, ph - 1, 6, 6)
	lg.setFont(HUD.font(12))
	for k, row in ipairs(a) do
		local ny = y + 8 + (k - 1) * rh
		local before, now = row[2], b[k][2]
		lg.setColor(HUD.DIM)
		lg.print(row[1], x + 10, ny)
		lg.printf(row[3]:format(before), x, ny, 170, "right")
		local better = row.lower and now < before - 0.5 or (not row.lower and now > before + 0.5)
		local worse = row.lower and now > before + 0.5 or (not row.lower and now < before - 0.5)
		lg.setColor(better and { 0.5, 1, 0.6 } or (worse and HUD.WARN or HUD.INK))
		lg.printf("-> " .. row[3]:format(now), x, ny, w - 10, "right")
	end
end

local function drawEquipment(game, L, mx, my)
	local p, E, h = game.player, L.equip, Cargo.hand
	if E.hidden then return end
	local docked = game.state == "docked"
	Kit.clip(E.x, E.y, E.pw, E.ph)

	-- Hull outline, nose to the right, with each hardpoint numbered.
	local sc, ox, oy = E.sc, E.ox, E.oy
	local c = p.color
	lg.push()
	lg.translate(ox, oy)
	lg.scale(sc)
	HullShape.draw(p.hull, c, function(pc) return { pc[1], pc[2], pc[3], 0.12 } end,
		function(pc) return { pc[1], pc[2], pc[3], 0.8 } end, 1.5 / sc)
	lg.pop()
	lg.setLineWidth(1)

	local hm = h and data.modules[h.id]
	local hover = slotAt(L, mx, my)
	lg.setFont(HUD.font(10))
	for _, r in ipairs(E.slots) do
		-- every placed slot gets an unnumbered marker in its family's colour;
		-- hovering its row (or the marker) highlights it and draws a leader
		if r.slot.x then
			local sx, sy = r.mx, r.my
			local fits = hm and data.fits(r.slot, hm)
			local col = fits and { 0.4, 1, 0.55 } or Sheet.familyColor(r.slot)
			local big = hover == r or fits
			lg.setColor(0.02, 0.06, 0.09, 0.9)
			lg.circle("fill", sx, sy, big and 8 or 6)
			lg.setColor(col[1], col[2], col[3], big and 1 or 0.85)
			lg.setLineWidth(big and 2 or 1.5)
			lg.circle("line", sx, sy, big and 8 or 6)
			lg.setLineWidth(1)
		end
	end
	if hover and hover.mx then
		local c = Sheet.familyColor(hover.slot)
		lg.setColor(c[1], c[2], c[3], 0.6)
		lg.line(hover.x + 2, hover.y + hover.h / 2, hover.mx, hover.my)
	end

	-- One row per slot.
	for _, r in ipairs(E.slots) do
		local id = p.loadout[r.i]
		local m = id and data.modules[id]
		local fits = hm and data.fits(r.slot, hm)
		local alpha = (hm and not fits) and 0.35 or 1
		local hot = hover == r
		lg.setColor(0, 0, 0, 0.35)
		lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
		if fits then
			lg.setColor(0.3, 1, 0.5, hot and 0.35 or 0.15)
			lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
		elseif hot and not h then
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.15)
			lg.rectangle("fill", r.x, r.y, r.w, r.h, 5, 5)
		end
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.3 * alpha)
		lg.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 5, 5)
		lg.setFont(HUD.font(10))
		lg.setColor(HUD.DIM[1], HUD.DIM[2], HUD.DIM[3], alpha)
		local fc = Sheet.familyColor(r.slot)
		lg.setColor(fc[1], fc[2], fc[3], alpha)
		lg.print(slotLabel(r.slot), r.x + 6, r.y + 2)
		lg.setFont(HUD.font(12))
		if m then
			lg.setColor(HUD.INK[1], HUD.INK[2], HUD.INK[3], alpha)
			lg.print(m.name, r.x + 6, r.y + 12)
		else
			lg.setColor(HUD.WARN[1], HUD.WARN[2], HUD.WARN[3], 0.8 * alpha)
			lg.print("empty", r.x + 6, r.y + 12)
		end
		local opts = r.load and ammoList(p, r.i)
		if opts then
			local t, on = r.load, inRect(r.load, mx, my)
			local id = Ship.loadFor(p, r.i)
			local have = (p.cargo[id] or 0) > 0
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], ((on and #opts > 1) and 0.35 or 0.12) * alpha)
			lg.rectangle("fill", t.x, t.y, t.w, t.h, 4, 4)
			local col = have and HUD.INK or HUD.WARN
			lg.setColor(col[1], col[2], col[3], (#opts > 1 and 1 or 0.55) * alpha)
			local item=data.items[id];local label=item.shortName or item.name
			local font=HUD.font(10)
			if font:getWidth(label)>t.w-4 then font=HUD.font(8) end
			lg.setFont(font)
			lg.printf(label, t.x + 2, t.y + (t.h - font:getHeight()) / 2, t.w - 4, "center")
		end
		if r.trig then
			local t, on = r.trig, inRect(r.trig, mx, my)
			local trig = Ship.triggerFor(p, r.i)
			local col = trig == "secondary" and { 0.8, 0.9, 1 } or (trig == "tertiary" and { 1, 0.85, 0.7 } or HUD.INK)
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], (on and 0.35 or 0.12) * alpha)
			lg.rectangle("fill", t.x, t.y, t.w, t.h, 4, 4)
			lg.setColor(col[1], col[2], col[3], alpha)
			lg.setFont(HUD.font(11))
			lg.printf(Ship.TRIGGER_TAG[trig], t.x, t.y + (t.h - 11) / 2 - 1, t.w, "center")
		end
	end
	Kit.unclip()
	if E.over > 0 then
		local bh = max(20, E.ph * E.ph / (E.ph + E.over))
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.4)
		lg.rectangle("fill", E.x + E.pw - 4, E.y + (E.ph - bh) * (Cargo.equipScroll / E.over), 3, bh, 2, 2)
	end
end

-- The trade grid's totals and buttons, under the grid.
function drawTrade(game, L, side, mx, my)
	local get, pay = Game.tradeTotals(side.hold)
	local credits = game.universe.credits
	local x, w = side.x + PAD, side.pw - PAD * 2
	local after = credits + get - pay
	local problem = (get+pay>0) and game:tradeProblem(side.station,side.hold)
	local y=side.y+side.ph-180
	if side.compact then
		-- one line, left of the buttons
		local room = side.complete.x - x - 12
		local line = ("Sell %s   Buy %s   Balance %s"):format(HUD.credits(get), HUD.credits(pay), HUD.credits(after))
		lg.setFont(HUD.font(13)); lg.setColor((problem or after < 0) and HUD.WARN or HUD.INK)
		lg.print(Kit.fit(HUD.font(13), problem or line, room), x, side.complete.y + 6)
	end
	lg.setFont(HUD.font(13))
	local function row(label, value, color, k)
		if side.compact then return end
		lg.setColor(HUD.DIM)
		lg.print(label, x, y + k * 19)
		lg.setColor(color)
		lg.printf(value, x, y + k * 19, w, "right")
	end
	row("Sell value",HUD.credits(get),HUD.INK,0)
 row("Buy cost",HUD.credits(pay),HUD.INK,1)
 row(pay>=get and "You pay" or "You receive",HUD.credits(math.abs(pay-get)),pay>=get and THEIRS or MINE,2)
	row("Balance", HUD.credits(credits) .. "  ->  " .. HUD.credits(after), after < 0 and HUD.WARN or HUD.INK, 3)
	if problem and not side.compact then
		lg.setColor(HUD.WARN)
		lg.printf(problem, x, y + 4 * 19, w, "right")
	end
	local c, cl = side.complete, side.clear
	local empty=true;for _,g in ipairs(side.hold.grids) do if #g.stacks>0 then empty=false end end
	local ok = not empty and not problem
 Station.button(c,'Complete trade',ok,ok)
 Station.button(cl,'Clear',false,not empty)
end

-- Draw a grid and what's in it.
local function drawGrid(game, L, r)
	local cs = L.cs
	local market = trading() and game.state == "docked"
	if not r.rows and (r.x > r.vx + r.vw or r.y > r.vy + r.vh + 17 or r.y + r.g.h * cs < r.vy) then return end
	local docked = game.state == "docked"
	lg.setFont(HUD.font(12))
	lg.setColor(HUD.DIM)
	if not r.side.market then
   local label=("%s  %d x %d"):format(r.label,r.g.w,r.g.h)
   if r.g.climate then lg.setColor(0.55,0.8,1) end
   do
    local width=r.g.w*cs
    if lg.getFont():getWidth(label)>width then label=r.label end
    if lg.getFont():getWidth(label)>width then
     while #label>0 and lg.getFont():getWidth(label..'...')>width do label=label:sub(1,-2) end
     label=label..'...'
    end
   end
   -- (in a window the label scrolls with its grid)
   if not r.rows then Kit.clip(r.vx,r.vy,r.vw,r.vh) end
   lg.print(label,r.x,(r.rows and r.vy or r.y)-17)
   if not r.rows then Kit.unclip() end
  end
  Kit.clip(r.vx,r.vy,r.vw,r.vh)
	lg.setColor(0, 0, 0, 0.35)
	lg.rectangle("fill", r.x, r.y, r.g.w * cs, r.g.h * cs)
	if r.g.climate then   -- climate-controlled: a cool blue wash
		lg.setColor(0.25, 0.55, 0.85, 0.14)
		lg.rectangle("fill", r.x, r.y, r.g.w * cs, r.g.h * cs)
	end
  if r.side.market and r.side.shipEntries and #r.g.stacks==0 then
   lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
   local st=r.side.station
   local message=#game:shipyard(st)==0 and 'This station has no ships for sale.\nStored ships can still be sold here.' or 'Ships for sale are in your trade offer.'
   lg.printf(message,r.x+8,r.y+12,r.g.w*cs-16,'left')
  end
	lg.setColor(.18,.22,.25,.45)
	lg.setLineWidth(1)
	-- (only the rows and columns in view: a station's storage is a big grid)
	for cy = max(0, floor((r.vy - r.y) / cs)), min(r.g.h - 1, floor((r.vy + r.vh - r.y) / cs)) do
		for cx = max(0, floor((r.vx - r.x) / cs)), min(r.g.w - 1, floor((r.vx + r.vw - r.x) / cs)) do lg.rectangle("line", r.x + cx * cs + 0.5, r.y + cy * cs + 0.5, cs - 1, cs - 1) end
	end
	for _, s in ipairs(r.g.stacks) do
		local sy = r.y + s.y * cs
		if sy < r.vy + r.vh and sy + s.h * cs > r.vy then
		local tag = market and marketTag(r.side, s)
		local alpha = (r.side.market and Cargo.filter ~= "all" and filterOf(s.id) ~= Cargo.filter) and 0.25 or 1
   if r.side.market and not stockMatch(s) then alpha=0 end
		drawStack(itemFor(s.id), s.n, r.x + s.x * cs, r.y + s.y * cs, s.w * cs, s.h * cs, cs, alpha, tag,s)
		end
	end
	Kit.unclip()
	if not r.rows then return end
	-- scrollbar when rows are hidden
	local total = r.g.h * cs
	if total > r.vh + 0.5 then
		local bx = r.x + r.g.w * cs + 3
		local bh = r.vh * r.vh / total
		local by = r.vy + (r.vy - r.y) / (total - r.vh) * (r.vh - bh)
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.12)
		lg.rectangle("fill", bx, r.vy, 4, r.vh, 2, 2)
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
		lg.rectangle("fill", bx, by, 4, bh, 2, 2)
	end
end

local function smallButton(b, hot, color)
	local c = color or HUD.AQUA
	lg.setColor(c[1], c[2], c[3], hot and 0.35 or 0.15)
	lg.rectangle("fill", b.x, b.y, b.w, b.h, 5, 5)
	lg.setFont(HUD.font(12)); lg.setColor(HUD.INK)
	lg.printf(b.label or "", b.x, b.y + 4, b.w, "center")
end

local function bars(v, pan, overX, overY)
	lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
	if overY > 0 then
		local bh = max(20, v.h * v.h / (v.h + overY))
		lg.rectangle("fill", v.x + v.w + 3, v.y + (v.h - bh) * pan.y / overY, 4, bh, 2, 2)
	end
	if overX > 0 then
		local bw = max(20, v.w * v.w / (v.w + overX))
		lg.rectangle("fill", v.x + (v.w - bw) * pan.x / overX, v.y + v.h + 3, bw, 4, 2, 2)
	end
end

-- What's inside the inventory's frame.
function Cargo.drawInventory(game)
	local L = layout(game)
	if not L then return end
	local mx, my = Kit.mouse()
	if not L.equip.hidden then drawEquipment(game, L, mx, my) end
	if L.divider then
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.25)
		lg.rectangle("fill", L.divider.x, L.divider.y, L.divider.w, 1)
	end
	for _, side in ipairs(L.sides) do
		if side.tab then
			lg.setFont(HUD.font(13))
			Station.button(side.tab, side.tab.label, side.on or inRect(side.tab, mx, my))
		end
		if side.on and side.view then
			local used, total = Hold.cells(side.hold)
			local s = ("%d / %d m3"):format(used, total)
			if side.ship then s = ("Ship hold  \194\183  %s  \194\183  %.0f t"):format(s, side.ship.body:getMass()) end
			lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
			lg.print(Kit.fit(HUD.font(12), s, side.textW), side.x, side.sort.y + 4)
			smallButton(side.sort, not Cargo.hand and inRect(side.sort, mx, my))
			if side.take then smallButton(side.take, not Cargo.hand and inRect(side.take, mx, my), { 0.3, 1, 0.5 }) end
			if side.gear then smallButton(side.gear, L.gearOn or inRect(side.gear, mx, my)) end
			for _, r in ipairs(L.grids) do if r.side == side then drawGrid(game, L, r) end end
			bars(side.view, side.pan, side.overX, side.overY)
		end
	end
end

-- What's inside the market's frame. Returns the height it takes.
function Cargo.drawMarket(game)
	local L = layout(game)
	if not L then return end
	local mx, my = Kit.mouse()
	for _, side in ipairs(L.sides) do if side.win == "market" then
		Station.panel(side.x, side.y, side.pw, side.ph)
		lg.setFont(HUD.font(16)); lg.setColor(HUD.INK)
		local shops = Game.marketShops(side.station)
		lg.print(not side.titled and "" or side.trade and "Trade offer" or #shops > 1 and "Shops" or "Shop", side.x + PAD, side.y + 10)
		if side.trade then drawTrade(game, L, side, mx, my) end
  if side.shopMenu then
   local cur=game:currentShop(side.station);local shops=Game.marketShops(side.station)
   local m=side.shopMenu
   lg.setFont(HUD.font(14));Station.button(m,'',Cargo.shopOpen or inRect(m,mx,my))
   lg.setColor(HUD.INK);lg.print(shops[cur].name,m.x+10,m.y+6)
   if #shops>1 then
    lg.setColor(HUD.DIM);lg.printf(('%d shops'):format(#shops),m.x,m.y+6,m.w-30,'right')
    local ax,ay=m.x+m.w-18,m.y+m.h/2
    lg.polygon('fill',ax-5,ay-3,ax+5,ay-3,ax,ay+3)
   end
   local desc=shops[cur] and shops[cur].description or ''
   if desc~='' then lg.setFont(HUD.font(12));lg.setColor(HUD.DIM);lg.printf(desc,side.x+PAD,side.shopMenu.y+33,side.pw-PAD*2) end
  end
		for _, f in ipairs(side.filters or {}) do
			local on = Cargo.filter == f.id
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], on and 0.4 or (inRect(f, mx, my) and 0.25 or 0.1))
			lg.rectangle("fill", f.x, f.y, f.w, f.h, 4, 4)
			lg.setFont(HUD.font(11))
			lg.setColor(on and HUD.INK or HUD.DIM)
			lg.printf(f.label, f.x, f.y + 2, f.w, "center")
		end
	end end
	for _, r in ipairs(L.grids) do if r.win == "market" then drawGrid(game, L, r) end end
	if L.overflowX > 0 then
		local x, _, w = marketArea()
		local c = WM.content("market")
		bars({ x = x, y = c.y, w = w, h = c.h - 5 }, { x = Cargo.panX, y = 0 }, L.overflowX, 0)
	end
	-- what's under the pointer, or what you can do here, along the top
	local p, market, docked = game.player, true, true
	local hint = "Drag goods in from your inventory, or Ctrl-click them"
	if L.overflowX > 0 then hint = "Shift-wheel pans sideways" end
	do
  local r,cx,cy=cellAt(L,mx,my);local selected=Cargo.hand or r and Grid.at(r.g,cx,cy)
  if selected and not Cargo.hand and r.side.market and not stockMatch(selected) then selected=nil end
  local problem=docked and Ship.launchProblem(p)
  local title=problem and ("Can't launch: "..problem) or ('Mass %.0f t'):format(p.body:getMass())
  local details=Station.funds(game)..'  \194\183  '..hint
  if selected then
   local item=itemFor(selected.id);title=item.name
   details=('%d units • %d × %d cells'):format(selected.n,selected.w,selected.h)
   if market then local tag=marketTag(Cargo.hand and Cargo.hand.side or r.side,selected);details=details..' • '..(tag.station and 'Buy ' or 'Sell ')..HUD.credits(tag.value) end
  end
  Station.footer(title,details,problem and not selected)

 end
 return L.marketH
end

-- Over every window: the stack in hand and where it would land, or the card
-- of what's under the pointer; then the open menu.
function Cargo.drawTop(game)
	local L = (Cargo.hand or Cargo.isOpen(game)) and layout(game)
	if not L then return end
	local cs, p = L.cs, game.player
	local mx, my = love.mouse.getPosition()
	local docked = game.state == "docked"
	local market = docked and trading()
	local h = Cargo.hand
	if h then
		-- Footprint preview: green where it fits, red where it doesn't.
		local r, x, y, how = dropSpot(L, mx, my)
		if r then Kit.clip(r.vx, r.vy, r.vw, r.vh) end
		if r then
			local ok = how ~= "blocked"
			lg.setColor(ok and 0.3 or 1, ok and 1 or 0.35, ok and 0.5 or 0.3, 0.28)
			if how == "merge" then
				local _, cx, cy = cellAt(L, mx, my)
				local t = Grid.at(r.g, cx, cy)
				lg.rectangle("fill", r.x + t.x * cs, r.y + t.y * cs, t.w * cs, t.h * cs)
			else
				for cy = y, y + h.h - 1 do
					for cx = x, x + h.w - 1 do
						if cx >= 0 and cy >= 0 and cx < r.g.w and cy < r.g.h then
							lg.rectangle("fill", r.x + cx * cs + 1, r.y + cy * cs + 1, cs - 2, cs - 2)
						end
					end
				end
			end
			Kit.unclip()
		elseif Cargo.ejects(game, mx, my) then
			lg.setFont(HUD.font(16))
			lg.setColor(0, 0, 0, 0.6)
			lg.rectangle("fill", mx + 14, my - 30, HUD.font(16):getWidth("EJECT") + 16, 24, 4, 4)
			lg.setColor(HUD.WARN)
			lg.print("EJECT", mx + 22, my - 28)
		end
		for _, side in ipairs(L.sides) do
			if side.tab and WM.at(mx, my) == "hold" and inRect(side.tab, mx, my) and h.owner ~= "station" then
				lg.setColor(0.3, 1, 0.5, 0.8); lg.rectangle("line", side.tab.x + 0.5, side.tab.y + 0.5, side.tab.w - 1, side.tab.h - 1, 5, 5)
			end
		end
		local er = slotAt(L, mx, my)
		local hm = data.modules[h.id]
		if er and hm and data.fits(er.slot, hm) and docked then
			drawReadout(game, er.i, L.equip.x + L.equip.pw + 8, er.y)
		end
		drawStack(itemFor(h.id), h.n, mx - h.dx * cs - cs / 2, my - h.dy * cs - cs / 2, h.w * cs, h.h * cs, cs, 0.85,
			market and marketTag(h.side, h, h.owner),h)
	else
		local er = slotAt(L, mx, my)
		local fitted = er and p.loadout[er.i]
		if er and er.trig and inRect(er.trig, mx, my) then
			fitted = nil
			HUD.tip = nil
			lg.setFont(HUD.font(11))
			lg.setColor(HUD.DIM)
			lg.print("click: change which fire group this slot is in", mx + 14, my + 14)
		end
		if er and er.load and inRect(er.load, mx, my) and ammoList(p, er.i) then
			fitted = nil
			HUD.tip = nil
			lg.setFont(HUD.font(11))
			lg.setColor(HUD.DIM)
			lg.print(loadOptions(p, er.i) and "click: change which ammo this weapon loads (right-click: back)"
				or "this weapon chambers only this ammo", mx + 14, my + 14)
		end
		if fitted then
			tooltip(data.items[fitted], 1, mx, my, docked and "Drag to the hold to unfit" or (ItemUse.usable(fitted) and "Drag to the hotbar to bind" or nil))
		end
		local r, cx, cy = cellAt(L, mx, my)
		local s = r and Grid.at(r.g, cx, cy)
		if s and not Cargo.menu and (not r.side.market or stockMatch(s)) then
			local item = itemFor(s.id)
			local hint2, price
			if market then
				local tg = marketTag(r.side, s)
				price = (tg.station and "Buy for " or "Sells for ") .. HUD.credits(tg.value) .. (s.inner and " (with its contents)" or "")
					.. (function()
						local share = not tg.station and Game.sellShare(s)
						return share and share < 0.995 and (" (%d%%)"):format(math.floor(share * 100 + 0.5)) or ""
					end)()
				if s.resale then
					hint2 = ("Resale: sold on in %s"):format(clock(s.resale - game.universe.clock))
				elseif tg.station and r.side.market then
					local t = game:restockIn(r.side.station, s.id)
					if t then hint2 = ("More in %s"):format(clock(t)) end
				end
			elseif docked and item.kind == "module" then hint2 = "Drag onto a slot or double-click to fit"
			elseif item.kind == "container" and s.inner then
				local k, m = 0, 0
				for id, n in pairs(Hold.totals(s.inner)) do k, m = k + n, m + data.items[id].mass * n end
				hint2 = ("Loaded: %d items, %.1f t   Double-click to open"):format(k, m)
			else hint2 = "Right-click: actions" end
			-- every origin in the stack, with counts (src/cargo_tags.lua)
			local origin
			local lines = Tags.describe(game.universe, s, market and r.side.station and require('src.stockpile').key(r.side.station) or nil)
			local made = Tags.makerLabel(s.origin)
			if #lines > 0 or made then
				origin = { lines = {}, maker = made }
				for _, l in ipairs(lines) do
					origin.lines[#origin.lines + 1] = { label = l.refused and (l.label .. ": " .. l.refused) or l.label,
						color = l.symbol and l.symbol.color or HUD.DIM, refused = l.refused ~= nil }
				end
			end
			if r.side.ship == game.player and ItemUse.usable(s.id) then
				local ok, why = ItemUse.can(game, game.player, s.id)
				local use = "U: " .. ItemUse.label(s.id) .. (ok and "" or " (" .. why .. ")")
				hint2 = hint2 and (use .. "   " .. hint2) or use
			end
			-- a module is compared with what's fitted where it would go
			local against
			local im = data.modules[s.id]
			if im and game.player then
				local pl = game.player
				for k, slot in ipairs(pl.hull.slots) do
					if data.fits(slot, im) then against = pl.loadout[k] or nil; if against then break end end
				end
			end
			tooltip(item, s.n, mx, my, hint2, price, against, origin)
		end
		end
	-- the open shop list, over everything else
	if Cargo.shopOpen then
		for _, side in ipairs(L.sides) do
			if side.shops then
				local cur = game:currentShop(side.station)
				local last = side.shops[#side.shops]
				lg.setColor(0.03, 0.07, 0.1, 0.97)
				lg.rectangle("fill", side.shopMenu.x - 2, side.shops[1].y - 2, side.shopMenu.w + 4, last.y + last.h - side.shops[1].y + 4, 5, 5)
				for _, b in ipairs(side.shops) do
					local hot = inRect(b, mx, my)
					lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], b.i == cur and 0.3 or (hot and 0.2 or 0.06))
					lg.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
					lg.setFont(HUD.font(14)); lg.setColor(HUD.INK)
					lg.print(b.label, b.x + 10, b.y + 4)
					lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
					local d = b.desc or ""
					local f = HUD.font(12)
					while #d > 3 and f:getWidth(d) > b.w - 20 do d = d:sub(1, -5) .. "..." end
					lg.print(d, b.x + 10, b.y + 23)
				end
			end
		end
	end
	drawMenu(game)
end

-- The wheel over the inventory: up and down, or sideways with Shift, in
-- the half under the pointer.
function Cargo.wheel(game, dy, dx)
	local L = layout(game)
	local mx, my = love.mouse.getPosition()
	local E = L and L.equip
	if E and not E.hidden and mx < E.x + E.pw then
		Cargo.equipScroll = Kit.scroll(Cargo.equipScroll, dy, ROW, E.over)
		return true
	end
	for _, side in ipairs(L and L.sides or {}) do
		if side.view and inRect({ x = side.x, y = side.y, w = side.pw, h = side.ph }, mx, my) then
			-- (clamped by the next layout)
			local sideways = (dx or 0) ~= 0 or love.keyboard.isDown("lshift", "rshift") or side.overY == 0
			if sideways then side.pan.x = side.pan.x - ((dx or 0) ~= 0 and dx or dy) * Station.CELL
			else side.pan.y = side.pan.y - dy * Station.CELL end
		end
	end
	return true
end

-- Over the market: the grid's rows, sideways with Shift, or else (false) the
-- window itself.
function Cargo.marketWheel(game, dy, dx)
	local L = layout(game)
	if not L then return false end
	local mx, my = love.mouse.getPosition()
	if (dx or 0) ~= 0 or love.keyboard.isDown("lshift", "rshift") then
		Cargo.panX = (Cargo.panX or 0) - ((dx or 0) ~= 0 and dx or dy) * Station.CELL
		return true
	end
	for _, r in ipairs(L.grids) do
		if r.rows and mx >= r.x and mx < r.x + r.vw + 8 and my >= r.vy and my < r.vy + r.vh and r.g.h * L.cs > r.vh + 0.5 then
			Cargo.scroll[r.g] = (Cargo.scroll[r.g] or 0) - dy * 2   -- clamped by the next layout
			return true
		end
	end
	return false
end

Cargo.layout, Cargo.sides = layout, sides

return Cargo
