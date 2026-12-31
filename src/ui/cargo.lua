--[[
	Goods, laid out in grids you move things between by hand. Each hold is a
	window of its own (src/ui/windows.lua), and you drag between any two:

	  hold      your ship's hold and what's fitted to it (Tab, anywhere). The
	            game keeps running: you fly, aim and shoot with it open.
	  storage   this station's storage, or a forward base's locker (docked)
	  parked    the hold of a ship you have parked here (docked): Ships on
	            the storage window, or Cargo on the hangar's card
	  loot      a wreck or container you opened with a tap of E, beside your
	            hold. Your tractor beam tries to keep it in reach, and the
	            window closes if it slips out of range anyway.
	  inner     a loaded cargo container opened with a double-click (a
	            Hauler's wreck packs its cargo in them). A ship with room can
	            move the whole container across instead.

	The market is the exception: a full screen (src/ui/desk.lua), your hold
	or storage, one shared trade grid and the station's shelf side by side.
	Both sides put goods on the trade grid (each stack keeps owner =
	"player" or "station"), and Complete trade settles it (src/market.lua).
	The offer stays there while you look at something else; everything on it
	goes home when you undock.

	Mouse:
	  drag            pick up a stack and drop it somewhere else; dropping
	                  on a part-full stack of the same item tops it up
	  R (dragging)    rotate
	  Shift-drag      take half the stack
	  Ctrl-click      quick move: from your hold to the front goods window
	                  open beside it, from anywhere else to your hold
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

-- market: the market screen is up (src/ui/desk.lua sets it). loot, other
-- and inner are what the loot, parked and container windows show, and are
-- open while they're set. equipment: the fitted modules beside your hold.
local Cargo = { scroll = setmetatable({}, { __mode = "k" }), pan = {}, loot = nil, other = nil, inner = nil,
	market = false, filter = "all", marketLeft = "hold", equipment = true, equipScroll = 0 }
local function trading() return Cargo.market end

local lg = love.graphics
local floor, max, min = math.floor, math.max, math.min
local Icons = require("src.icons")

local GAP, PAD, HEAD = 16, 14, 40
local sendHome, drawTrade

-- Is your hold (or the market) up?
function Cargo.isOpen(game)
	if trading() and game.state == "docked" then return true end
	return WM.isOpen("hold") and game.player ~= nil and not game.player.dead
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

-- The holds on show: { title, hold, ship (if it's a ship's hold), win (its
-- window) }. Your own is always listed, open or not, so things can go to it.
local function sides(game)
	local p = game.player
	if not p or p.dead or not p.hold then return {} end
	local list = { { title = "Your hold \194\183 " .. p.hull.name, hold = p.hold, ship = p, win = "hold" } }
	if game.state == "docked" and p.dockState then
		-- station storage, then a parked ship's hold if one is open (Cargo.other)
		local st = p.dockState.station
		-- (a satellite has no storage, but a forward base has its locker:
		-- src/satellites.lua)
		if (not st.sat or st.fob) and (trading() or WM.isOpen("storage")) then
			table.insert(list, { title = Cargo.storageName(st), hold = game:stationStorage(st), storage = true, station = st, win = "storage" })
		end
		if trading() then
			-- the market: your hold or storage (one at a time, picked with the
			-- panel's own tabs), the trade grid, then the station's shelf
			if st.sat then Cargo.marketLeft = "hold" elseif Cargo.marketLeft == "storage" then table.remove(list, 1) else table.remove(list, 2) end
   list[1].pick = true
			Cargo.tradeStation = st
			table.insert(list, { title = "Trade", hold = tradeHold(), trade = true, station = st })
			table.insert(list, { title = st.name, hold = game:stationMarket(st).hold, market = true, station = st })
			return list
		end
		local rec = Cargo.other
		local parked = false
		for _, r in ipairs(game:hangar(st)) do if r == rec and r.hold then parked = true end end
		if parked then
			table.insert(list, { title = "Parked " .. data.hulls[rec.hull].name, hold = rec.hold, parked = rec, station = st, win = "parked" })
		else
			Cargo.other = nil
		end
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
		table.insert(list, { title = title, hold = e.hold, entity = e, win = "loot" })
	end
	-- an opened container, if it's still in one of the holds on show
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
		-- Picking up the open container must not remove its panel and resize
  -- every grid beneath the cursor. Keep the same parent while it is held.
  if not parent and Cargo.hand and Cargo.hand.inner==c then
   for _,side in ipairs(list) do
    if side.hold==Cargo.hand.side.hold then parent=side;break end
   end
  end
		if parent then
			table.insert(list, { title = "Container", hold = c, innerOf = c, parent = parent, win = "inner" })
		elseif not (Cargo.hand and Cargo.hand.inner == c) then
			Cargo.inner = nil
		end
	end
	return list
end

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

-- Rows of a side's i-th grid on screen (side.rows, set by layout's fitRows);
-- the rest scroll.
local function shown(side, i)
	local g = side.hold.grids[i]
	return min(g.h, side.rows and side.rows[i] or g.h)
end

-- The market: each side a panel, next to each other. A side's main grid is on
-- top, any further grids (Cargo Pods) in a row underneath.
local function marketLayout(game)
	local sw, sh = lg.getDimensions()
	local list = sides(game)
	if #list == 0 then return nil end
	local _, bodyY, _, bodyRoom = Station.body()
	local function size(side, cs)
		local g1 = side.hold.grids[1]
		local g1h = shown(side, 1)      -- rows shown; the rest scroll
		local w, rowW, rowH = g1.w * cs, 0, 0
		for i = 2, #side.hold.grids do
			local g = side.hold.grids[i]
			if side.trade then rowW=max(rowW,g.w*cs);rowH=rowH+shown(side,i)*cs+(i>2 and 24 or 0)
   else rowW = rowW + (i > 2 and GAP or 0) + g.w * cs;rowH = max(rowH, g.h * cs) end
		end
		local h
  do
   local header=(side.pick or side.market) and (side.market and 142 or 98) or side.trade and 70 or 58
   h=g1h*cs+(rowH>0 and (24+rowH) or 0)+header+(side.trade and 194 or 14)-HEAD-PAD*2
  end
		return max(w, rowW, (side.innerOf or side.parked) and 380 or side.market and 360 or (side.entity or side.station) and 340 or 300), h
	end
	local cols = {}
	for _, side in ipairs(list) do cols[#cols + 1] = { side } end
	local STACKED = HEAD + PAD * 2 + GAP          -- what a panel under another adds besides its own height
	local function column(col, cs)
		local cw, ch = 0, 0
		for k, side in ipairs(col) do
			local w, h = size(side, cs)
			cw, ch = max(cw, w), ch + h + (k > 1 and STACKED or 0)
		end
		return cw, ch
	end
	local function measure(cs)
		local tw, th = 0, 0
		for i, col in ipairs(cols) do
			local w, h = column(col, cs)
			tw, th = tw + w + PAD * 2 + (i > 1 and GAP or 0), max(th, h)
		end
		return tw, th + HEAD + PAD * 2
	end
	-- Cells stay full size where they can: a grid too tall for the screen
	-- shows fewer rows and scrolls. Wide layouts pan at the same fixed size.
	-- (the hotbar keeps the bottom of the screen: src/hotbar.lua)
	local bodyH = max(200, bodyRoom - require("src.hotbar").RESERVE)
	local function fitRows(cs)
		for _, col in ipairs(cols) do
			for _, side in ipairs(col) do side.rows = nil end
			while true do
				local _, ch = column(col, cs)
				if ch + HEAD + PAD * 2 <= bodyH then break end
				-- take a row from the grid showing the most (a side's main
				-- grid; at the market every trade grid, so its totals stay on screen)
				local big, bi, br
				for _, side in ipairs(col) do
					for i = 1, side.trade and #side.hold.grids or 1 do
						local r = shown(side, i)
						if r > 1 and (not br or r > br) then big, bi, br = side, i, r end
					end
				end
				if not big then break end
				big.rows = big.rows or {}
				big.rows[bi] = br - 1
			end
		end
	end
 local cs = Station.CELL
 fitRows(cs)

	local L = { cs = cs, sides = list, grids = {} }
	local tw, ph = measure(cs)
	ph = max(ph, bodyH)   -- panels reach the footer, like every tab
	for _, side in ipairs(list) do side.w, side.h = size(side, cs) end
 L.overflowX=max(0,tw-sw+32);L.overflowY=max(0,ph-bodyH)
 Cargo.panX=max(0,min(Cargo.panX or 0,L.overflowX));Cargo.panY=max(0,min(Cargo.panY or 0,L.overflowY))
 local x=L.overflowX>0 and 16-Cargo.panX or floor((sw-tw)/2)
 local y=bodyY-Cargo.panY

	L.equip = { slots = {}, hidden = true }
	for _,col in ipairs(cols) do
		local cw=column(col,cs)
		local cy = y
		for k, side in ipairs(col) do
			side.x, side.y, side.pw = x, cy, cw + PAD * 2
			side.ph = k < #col and (side.h + HEAD + PAD * 2) or (y + ph - cy)
			cy = cy + side.ph + GAP
		end
		x = x + cw + PAD * 2 + GAP
	end
	for _, side in ipairs(list) do
		local x, y = side.x, side.y
		side.sort = { x = x + side.pw - PAD - 56, y = y + 12, w = 56, h = 22 }
		if side.trade or side.market or side.shipEntries then side.sort = nil end
		if side.trade then
			local by=y+side.ph
   side.complete={x=x+PAD,y=by-54,w=side.pw-PAD*2-108,h=32}
   side.clear={x=x+side.pw-PAD-100,y=by-54,w=100,h=32}
		end
		if side.pick then
			-- the market's left panel: Hold / Storage tabs in place of the title
			side.picks = {
				{ id = "hold", label = "Ship hold", x = x + PAD, y = y + 48, w = 96, h = 24 },
				{ id = "storage", label = "Station storage", x = x + PAD + 100, y = y + 48, w = 124, h = 24 },
			}
			if side.station and side.station.sat then side.picks[2] = nil end
		end
		if side.market then
			-- filter buttons along the grid's label row
			side.filters = {}
			-- the station's shops: a dropdown (the menu opens below it)
			local shops = Game.marketShops(side.station)
			side.shopMenu = { x = x + PAD, y = y + 44, w = side.pw - PAD * 2, h = 28 }
			side.shops = {}
			for i, shop in ipairs(shops) do
				table.insert(side.shops, { i = i, label = shop.name, desc = shop.description,
					x = side.shopMenu.x, y = side.shopMenu.y + side.shopMenu.h + 2 + (i - 1) * 44, w = side.shopMenu.w, h = 42 })
			end
			local fx = x + PAD
			for _, f in ipairs(FILTERS) do
				local fw = HUD.font(11):getWidth(f.label) + 12
				table.insert(side.filters, { id = f.id, label = f.label, x = fx, y = y + 100, w = fw, h = 20 })
				fx = fx + fw + 4
			end
		end
		if side.entity or side.innerOf then side.take = { x = side.sort.x - 82, y = y + 12, w = 76, h = 22 } end
		if side.innerOf then side.close = { x = side.take.x - 28, y = y + 12, w = 22, h = 22 } end
		local gx, gy = x+PAD,y+((side.pick or side.market) and (side.market and 142 or 98) or side.trade and 70 or 58)
		local g1 = side.hold.grids[1]
		local rows = shown(side, 1)
		local off = max(0, min(Cargo.scroll[g1] or 0, g1.h - rows))
		Cargo.scroll[g1] = off
		table.insert(L.grids, { side = side, g = g1, x = gx, y = gy - off * cs, vx = gx, vw = g1.w * cs, vy = gy, vh = rows * cs, label = g1.name })
		local rx, ry = gx, gy + rows * cs + 24
		for i = 2, #side.hold.grids do
			local g = side.hold.grids[i]
			local n = shown(side, i)
			local o = max(0, min(Cargo.scroll[g] or 0, g.h - n))
			Cargo.scroll[g] = o
			table.insert(L.grids, { side = side, g = g, x = rx, y = ry - o * cs, vx = rx, vw = g.w * cs, vy = ry, vh = n * cs, label = g.name })
			if side.trade then ry=ry+n*cs+24 else rx = rx + g.w * cs + GAP end
		end
	end
	L.bottom = y + ph
	return L
end

-- Every goods window that's open: its buttons in a row along the top, your
-- fitted modules on the left of your own hold, and the rest a view onto its
-- grids at full size, which scrolls when the window is too small for them.
local function windowLayout(game)
	local list = sides(game)
	if #list == 0 then return nil end
	local p, cs = game.player, Station.CELL
	local L = { cs = cs, sides = list, grids = {}, windowed = true, equip = { slots = {}, hidden = true } }
	for _, side in ipairs(list) do
		local id = side.win
		if WM.isOpen(id) then
			local c = WM.content(id)
			side.x, side.y, side.pw, side.ph, side.shown = c.x, c.y, c.w, c.h, true
			local bx = c.x + c.w
			local function button(w, label)
				bx = bx - w
				local r = { x = bx, y = c.y, w = w, h = 22, label = label }
				bx = bx - 6
				return r
			end
			side.sort = button(50, "Sort")
			if side.entity or side.innerOf then side.take = button(74, "Take All") end
			if side.ship then side.gear = button(84, "Equipment") end
			-- storage: open a parked ship's hold; a parked ship: the next one
			local hangar = (side.storage or side.parked) and #game:hangar(side.station) or 0
			if side.storage and hangar > 0 and not Cargo.other then side.switch = button(56, "Ships")
			elseif side.parked and hangar > 1 then side.switch = button(56, "Next") end
			side.textW = bx - c.x
			local vx, vy, vw, vh = c.x, c.y + TOOLS, c.w, max(0, c.h - TOOLS)
			if side.ship and Cargo.equipment then
				local w = min(EW, floor(vw * 0.6))
				local E = { x = vx, y = vy, pw = w, ph = vh, slots = {}, win = id }
				local full = HULL_H + #p.hull.slots * ROW
				E.over = max(0, full - vh)
				Cargo.equipScroll = max(0, min(Cargo.equipScroll, E.over))
				local ey = vy - Cargo.equipScroll
				E.hull = { x = vx, y = ey, w = w - 8, h = HULL_H - 12 }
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
					local r = { i = i, slot = slot, x = vx, y = ey + HULL_H + (i - 1) * ROW, w = w - 8, h = ROW - 4 }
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
				vx, vw = vx + w + 8, max(0, vw - w - 8)
			end
			-- the grids, left to right, a new line when the next won't fit
			local spots, x, y, rowH, right = {}, 0, 17, 0, 0
			vw = vw - 8                               -- (room for the scroll bar)
			for i, g in ipairs(side.hold.grids) do
				local gw, gh = g.w * cs, g.h * cs
				if x > 0 and x + gw > vw then x, y, rowH = 0, y + rowH + 24, 0 end
				spots[i] = { x, y }
				right, rowH = max(right, x + gw), max(rowH, gh)
				x = x + gw + GAP
			end
			local pan = Cargo.pan[id] or { x = 0, y = 0 }
			Cargo.pan[id] = pan
			side.overX, side.overY = max(0, right + 1 - vw), max(0, y + rowH + 2 - vh)
			pan.x, pan.y = max(0, min(pan.x, side.overX)), max(0, min(pan.y, side.overY))
			side.view = { x = vx, y = vy, w = vw, h = vh }
			for i, g in ipairs(side.hold.grids) do
				L.grids[#L.grids + 1] = { side = side, g = g, win = id, label = g.name,
					x = vx + spots[i][1] - pan.x, y = vy + spots[i][2] - pan.y, vx = vx, vy = vy, vw = vw, vh = vh }
			end
		end
	end
	return L
end

local function layout(game)
	if trading() and game.state == "docked" then return marketLayout(game) end
	return windowLayout(game)
end

-- Which grid cell is under a screen point.
local function cellAt(L, mx, my)
	local top = L.windowed and WM.at(mx, my)
	if not L.windowed and (my < select(2, Station.body()) or my >= lg.getHeight() - 28) then return end
	for _, r in ipairs(L.grids) do
		local cx, cy = floor((mx - r.x) / L.cs), floor((my - r.y) / L.cs)
		if r.win == (top or nil) and cx >= 0 and cy >= 0 and cx < r.g.w and cy < r.g.h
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
		local back = { id = c.id, n = c.n, inner = c.inner, origin = c.origin, wear = c.wear, owner = "player" }
		c.n = 0
		sendHome(game, back)
		game:toast("NO MARKET HERE: THE QUARTERMASTER WON'T BUY THAT", 1.6)
		return
	end
	if not c.origin then return end
	local sellable, refused = Tags.sellable(game.universe, require('src.stockpile').key(st), c)
	if not next(refused) then return end
	local back = { id = c.id, n = 0, owner = "player" }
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
	if p and not p.dead and p.hold then left = left - moveInto(p.hold, s) end
	local storage = game:stationStorage(st)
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
	local c = { id = s.id, n = n, inner = s.inner, shipRecord=s.shipRecord, resale = s.resale, wear = s.wear, origin = origin, owner = r.side.market and "station" or "player" }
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
			owner = h.side.trade and h.owner or nil, resale = h.resale, wear = h.wear, origin = h.origin })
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
-- the wreck, container and parked ship. (Before loading, teleporting and the
-- like: your own windows stay where they are.)
-- quick: only leaving the market, so the parked ship and the rest stay.
function Cargo.close(game, quick)
	Cargo.menu, Cargo.shopOpen = nil, false
	finish(game, layout(game))
	if quick then return end
	if Cargo.loot and Cargo.holdForLoot and not WM.pinned.hold then WM.close(game, "hold", true) end
	Cargo.loot, Cargo.holdForLoot, Cargo.inner, Cargo.other = nil, nil, nil, nil
end

-- A goods window is closing: nothing may be left in hand from it.
function Cargo.windowClosed(game, id)
	if Cargo.hand then finish(game, nil) end
	Cargo.menu = nil
	if id == "loot" then
		if Cargo.holdForLoot and not WM.pinned.hold then WM.close(game, "hold", true) end
		Cargo.loot, Cargo.holdForLoot = nil, nil
	elseif id == "inner" then Cargo.inner = nil
	elseif id == "parked" then Cargo.other = nil end
end

-- Open a wreck or container next to your hold.
function Cargo.openLoot(game, e)
	if Cargo.hand then finish(game, layout(game)) end
	Cargo.loot = e
	-- (the hold it opened closes with it)
	if not WM.isOpen("hold") then Cargo.holdForLoot = true; WM.show(game, "hold") end
	WM.show(game, "loot")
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
		Cargo.windowClosed(game, "loot")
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

-- Where a quick move sends a stack: from your hold to the goods window
-- nearest the front, from anywhere else to your hold.
local function destination(L, r)
	if not r.side.ship then return playerSideOf(L) end
	if not L.windowed then return L.sides[#L.sides] ~= r.side and L.sides[#L.sides] or nil end
	for i = #WM.open, 1, -1 do
		for _, sd in ipairs(L.sides) do
			if sd.shown and sd.win == WM.open[i] and sd ~= r.side then return sd end
		end
	end
end

-- Ctrl-click: send a stack to the other side.
local function quickMove(game, L, r, s)
	if trading() and game.state == "docked" then
		if r.side.trade then
			Grid.remove(r.g, s)
			sendHome(game, s)
		elseif not toTrade(L, r, s) then
			game:toast("THE TRADE GRID IS FULL", 1.2)
		end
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
end

-- Take All: everything that fits goes into your hold.
local function takeAll(game, L, side)
	local mine = playerSideOf(L)
	if not mine then return end
	local full = false
	for _, g in ipairs(side.hold.grids) do
		for i = #g.stacks, 1, -1 do
			local s = g.stacks[i]
			local k = moveInto(mine.hold, s)
			s.n = s.n - k
			if s.n <= 0 then Grid.remove(g, s) else full = true end
		end
	end
	if full then game:toast("HOLD FULL", 1.2) end
	changed(side); changed(mine)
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
	if item.kind == "container" and not atMarket then
		add("Open", function()
			if s.inner then Cargo.inner = s.inner else game:toast("IT'S EMPTY", 1) end
		end, not s.inner and "empty" or nil)
	end
	if item.kind == "module" and not atMarket then
		add("Fit to ship", function() quickFit(game, L, r, s) end, not docked and "dock to refit" or nil)
	end
	local dest = destination(L, r)
	if dest or atMarket then
		local label = (r.side.entity or r.side.innerOf) and "Take"
			or r.side.market and "Put on trade grid"
			or atMarket and "Move to trade grid"
			or "Move to " .. (dest.ship and "your hold" or dest.entity and "the " .. (dest.entity.kind == "husk" and "wreck" or "container")
				or dest.parked and "the parked ship" or dest.innerOf and "the container" or dest.title:lower())
		add(label, function() quickMove(game, L, r, s) end)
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

-- A press on a goods window or the market.
-- mods: { ctrl, shift } to stand in for the keyboard (tests use it).
function Cargo.press(game, mx, my, button, mods)
	if Cargo.shopOpen then shopPressed(game, mx, my, button) return true end
	local L = layout(game)
	if not L then return true end
	if Cargo.hand then return true end
	-- (a button in a window behind this one isn't under the pointer)
	local top = L.windowed and WM.at(mx, my)
	local function at(side, b) return b ~= nil and (not L.windowed or side.win == top) and inRect(b, mx, my) end
	for _, side in ipairs(L.sides) do
		if button == 1 and at(side, side.switch) then
			-- each parked ship in turn
			local list = game:hangar(side.station)
			local nextRec = list[1]
			for i, r in ipairs(list) do if r == Cargo.other then nextRec = list[i + 1] or list[1] end end
			Cargo.other = nextRec
			return true
		end
		if button == 1 and side.complete and inRect(side.complete, mx, my) then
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
		if button == 1 and side.clear and inRect(side.clear, mx, my) then
			Cargo.clearTrade(game)
			return true
		end
  if button==1 and side.shopMenu and inRect(side.shopMenu,mx,my) and #side.shops>1 then Cargo.shopOpen=true;return true end
		for _, f in ipairs(side.filters or {}) do
			if button == 1 and inRect(f, mx, my) then Cargo.filter = f.id; return true end
		end
		for _, pk in ipairs(side.picks or {}) do
			if button == 1 and inRect(pk, mx, my) then Cargo.marketLeft = pk.id return true end
		end
		if button == 1 and side.gear and at(side, side.gear) then Cargo.equipment = not Cargo.equipment; return true end
		if button == 1 and at(side, side.sort) then
			if not Hold.sort(side.hold) then game:toast("CAN'T SORT: IT WOULDN'T ALL FIT", 1.4) end
			changed(side)
			return true
		end
		if button == 1 and at(side, side.close) then
			Cargo.inner = nil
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
 Cargo.searchFocus=false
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
		if s.inner then Cargo.inner = s.inner else game:toast("IT'S EMPTY", 1) end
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
			owner = r.side.market and "station" or s.owner or "player", resale = s.resale, wear = s.wear,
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
		if r.side.trade then keepRefused(game, target) end
		if h.n > 0 then returnHand(game) else Cargo.hand = nil end
		changed(r.side); changed(h.side)
	elseif how == "place" then
		Cargo.hand = nil
		local placed = { id = h.id, n = h.n, x = x, y = y, w = h.w, h = h.h, rot = h.rot, inner = h.inner, shipRecord=h.shipRecord,
			owner = r.side.trade and h.owner or nil, resale = (r.side.trade or r.side.market) and h.resale or nil, wear = h.wear, origin = h.origin }
		Grid.place(r.g, placed)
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
	if key == "e" and Cargo.loot and game.state ~= "docked" then Cargo.windowClosed(game, "loot"); game.eatTractor = true; return true end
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
	local y=side.y+side.ph-190
	lg.setFont(HUD.font(13))
	local function row(label, value, color, k)
		lg.setColor(HUD.DIM)
		lg.print(label, x, y + k * 19)
		lg.setColor(color)
		lg.printf(value, x, y + k * 19, w, "right")
	end
	row("Sell value",HUD.credits(get),HUD.INK,0)
 row("Buy cost",HUD.credits(pay),HUD.INK,1)
 row(pay>=get and "You pay" or "You receive",HUD.credits(math.abs(pay-get)),pay>=get and THEIRS or MINE,2)
	local after = credits + get - pay
	row("Balance", HUD.credits(credits) .. "  ->  " .. HUD.credits(after), after < 0 and HUD.WARN or HUD.INK, 3)
	local problem = (get+pay>0) and game:tradeProblem(side.station,side.hold)
	if problem then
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
local function drawGrid(game, L, r, market)
	local cs, sh = L.cs, lg.getHeight()
	if r.win and (r.x > r.vx + r.vw or r.y > r.vy + r.vh + 17 or r.y + r.g.h * cs < r.vy) then return end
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
   if r.win then Kit.clip(r.vx,r.vy,r.vw,r.vh) end
   lg.print(label,r.x,(r.win and r.y or r.vy)-17)
   if r.win then Kit.unclip() end
  end
  local clipTop=max(select(2,Station.body()),r.vy)
  if r.win then clipTop=r.vy end
  local clipBottom=min(sh-28,r.vy+r.vh)
  if r.win then clipBottom=r.vy+r.vh end
  Kit.clip(r.vx,clipTop,r.vw,max(0,clipBottom-clipTop))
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
	if r.win then return end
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

-- What's inside a goods window (its frame is src/ui/windows.lua's).
function Cargo.drawWindow(game, id)
	local L = layout(game)
	if not L then return end
	local mx, my = Kit.mouse()
	for _, side in ipairs(L.sides) do
		if side.shown and side.win == id then
			local used, total = Hold.cells(side.hold)
			lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
			local s = ("%d / %d m3"):format(used, total)
			if side.ship then s = s .. ("  \194\183  %.0f t"):format(side.ship.body:getMass()) end
			lg.print(Kit.fit(HUD.font(12), s, side.textW), side.x, side.y + 4)
			for _, b in ipairs({ side.sort or false, side.switch or false }) do
				if b then smallButton(b, not Cargo.hand and inRect(b, mx, my)) end
			end
			if side.take then smallButton(side.take, not Cargo.hand and inRect(side.take, mx, my), { 0.3, 1, 0.5 }) end
			if side.gear then smallButton(side.gear, Cargo.equipment or inRect(side.gear, mx, my)) end
			if side.ship then drawEquipment(game, L, mx, my) end
			for _, r in ipairs(L.grids) do if r.side == side then drawGrid(game, L, r) end end
			-- scroll bars, for a window its grids don't fit
			local v, pan = side.view, Cargo.pan[id]
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
			if side.overY > 0 then
				local bh = max(20, v.h * v.h / (v.h + side.overY))
				lg.rectangle("fill", v.x + v.w + 3, v.y + (v.h - bh) * pan.y / side.overY, 4, bh, 2, 2)
			end
			if side.overX > 0 then
				local bw = max(20, v.w * v.w / (v.w + side.overX))
				lg.rectangle("fill", v.x + (v.w - bw) * pan.x / side.overX, v.y + v.h - 4, bw, 4, 2, 2)
			end
		end
	end
end

-- The market screen, under the station's header (src/ui/desk.lua).
function Cargo.drawMarket(game)
	local L = layout(game)
	if not L then return end
	local mx, my = Kit.mouse()
	for _, side in ipairs(L.sides) do
		Station.panel(side.x, side.y, side.pw, side.ph)
		lg.setFont(HUD.font(16)); lg.setColor(HUD.INK)
		if side.picks then
			lg.print("Your inventory", side.x + PAD, side.y + 12)
			for _, pk in ipairs(side.picks) do
				lg.setFont(HUD.font(13)); Station.button(pk, pk.label, Cargo.marketLeft == pk.id)
			end
		else
			lg.print(side.trade and "Trade offer" or side.market and ("Shops \194\183 " .. side.station.name) or side.title, side.x + PAD, side.y + 12)
		end
		local used, total = Hold.cells(side.hold)
		lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
		-- (the tabs take the title's place: the fill goes on the grid's label row)
		if side.picks then lg.printf(("%d / %d m3"):format(used, total), side.x, side.y + 80, side.pw - PAD, "right")
		elseif not side.trade and not side.market then lg.printf(("%d / %d m3"):format(used, total), side.x + PAD, side.y + 41, side.pw - PAD * 2, "right") end
		if side.sort then side.sort.label = "Sort"; smallButton(side.sort, not Cargo.hand and inRect(side.sort, mx, my)) end
		if side.take then side.take.label = "Take All"; smallButton(side.take, not Cargo.hand and inRect(side.take, mx, my), { 0.3, 1, 0.5 }) end
		if side.close then side.close.label = "x"; smallButton(side.close, not Cargo.hand and inRect(side.close, mx, my)) end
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
   if desc~='' then lg.setFont(HUD.font(12));lg.setColor(HUD.DIM);lg.printf(desc,side.x+PAD,side.y+76,side.pw-PAD*2) end
  end
		for _, f in ipairs(side.filters or {}) do
			local on = Cargo.filter == f.id
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], on and 0.4 or (inRect(f, mx, my) and 0.25 or 0.1))
			lg.rectangle("fill", f.x, f.y, f.w, f.h, 4, 4)
			lg.setFont(HUD.font(11))
			lg.setColor(on and HUD.INK or HUD.DIM)
			lg.printf(f.label, f.x, f.y + 2, f.w, "center")
		end
	end
	for _, r in ipairs(L.grids) do drawGrid(game, L, r, true) end
	-- what's under the pointer, or what you can do here, along the top
	local p, market, docked = game.player, true, true
	local hint = "Drag goods onto the trade grid   Ctrl-click or double-click move across   Right-click actions   Shift-drag split   Complete trade to settle   Tab or Esc leaves"
	do
  local r,cx,cy=cellAt(L,mx,my);local selected=Cargo.hand or r and Grid.at(r.g,cx,cy)
  if selected and not Cargo.hand and r.side.market and not stockMatch(selected) then selected=nil end
  local problem=docked and Ship.launchProblem(p)
  local title=problem and ("Can't launch: "..problem) or ('Mass %.0f t'):format(p.body:getMass())
  local details=market and ((hint and hint~='' and hint..'  \194\183  ' or '')..Station.funds(game)) or hint
  if selected then
   local item=itemFor(selected.id);title=item.name
   details=('%d units • %d × %d cells'):format(selected.n,selected.w,selected.h)
   if market then local tag=marketTag(Cargo.hand and Cargo.hand.side or r.side,selected);details=details..' • '..(tag.station and 'Buy ' or 'Sell ')..HUD.credits(tag.value) end
  end
  Station.footer(title,details,problem and not selected)

 end
 if L.overflowX>0 or L.overflowY>0 then
  local sw,sh=lg.getDimensions()
  lg.setColor(.02,.03,.04,.96);lg.rectangle('fill',16,sh-28,sw-32,24)
  lg.setFont(HUD.font(12));lg.setColor(HUD.INK)
  lg.print(('Shift-wheel: pan sideways   /   Alt-wheel: pan vertically   /   Wheel over grid: scroll rows'),24,sh-24)
 end
end

-- Over every window: the stack in hand and where it would land, or the card
-- of what's under the pointer; then the open menu.
function Cargo.drawTop(game)
	local L = Cargo.isOpen(game) and layout(game) or (Cargo.hand or WM.isOpen("storage") or WM.isOpen("loot") or WM.isOpen("parked")) and layout(game)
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

-- The wheel over a goods window: up and down, or sideways with Shift.
function Cargo.windowWheel(game, id, dy, dx)
	local L = layout(game)
	local mx, my = love.mouse.getPosition()
	local E = L and L.equip
	if E and not E.hidden and E.win == id and mx < E.x + E.pw then
		Cargo.equipScroll = Kit.scroll(Cargo.equipScroll, dy, ROW, E.over)
		return true
	end
	local pan = Cargo.pan[id]
	if not pan then return true end
	-- (clamped by the next layout)
	if (dx or 0) ~= 0 or love.keyboard.isDown("lshift", "rshift") then
		pan.x = pan.x - ((dx or 0) ~= 0 and dx or dy) * Station.CELL
	else pan.y = pan.y - dy * Station.CELL end
	return true
end

function Cargo.marketWheel(game, y, horizontal)
	local L = layout(game)
	if not L then return end
	local mx, my = love.mouse.getPosition()
	if (horizontal or 0) ~= 0 or love.keyboard.isDown("lshift", "rshift") then
		Cargo.panX = max(0, min(L.overflowX, (Cargo.panX or 0) - ((horizontal or 0) ~= 0 and horizontal or y) * Station.CELL))
	elseif love.keyboard.isDown("lalt", "ralt") then
		Cargo.panY = max(0, min(L.overflowY, (Cargo.panY or 0) - y * Station.CELL))
	else
		for _, r in ipairs(L.grids) do
			if mx >= r.x and mx < r.x + r.g.w * L.cs + 8 and my >= r.vy and my < r.vy + r.vh and r.g.h * L.cs > r.vh + 0.5 then
				Cargo.scroll[r.g] = (Cargo.scroll[r.g] or 0) - y * 2   -- clamped by the next layout
				return
			end
		end
	end
end

Cargo.layout, Cargo.sides = layout, sides

return Cargo
