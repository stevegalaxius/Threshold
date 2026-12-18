-- The Manage tab: your business at this station on one screen.
--   panes   Market stall, Buy orders, Industry (production lines, where
--           the station has any: src/ui/industry.lua) and Services (food,
--           water and shore leave: src/ui/services.lua) and Ownership
--           (your stake in the station and any stake it's selling:
--           src/stakes.lua)
--   left    This station (its standing toward you, what that unlocks,
--           whether it's home), your ships and storage here, and your
--           satellites wherever they are
--   right   your market stall (src/stalls.lua): rent it, pick a price
--           tag, click goods on and off it, and read what sold. NPCs shop
--           it on their visits (src/npc_shopping.lua).
-- Drawn as tiles and cards in the property gold, not the Jobs board's rows.
local data = require("src.data")
local L = require("src.locations")
local HUD, Station = require("src.hud"), require("src.ui.station")
local Stall = require("src.stalls")
local Hold = require("src.inventory.hold")
local Icons = require("src.icons")
local Sheet = require("src.ui.shipsheet")
local Paint = require("src.paint")
local Dealers = require("src.dealers")
local View = { pane = "stall", pick = nil, qty = 10, deliver = "storage", catScroll = 0 }
local lg = love.graphics

local GOLD = { 1, 0.82, 0.45 }
local GOOD = { 0.5, 0.95, 0.6 }
local TILE, GAP = 74, 8

local text = require("src.ui.kit").text
local inside = require("src.ui.kit").inside
local function itemName(id) return data.items[id] and data.items[id].name or id end
-- The docked station and its node. At one of your forward bases (kind
-- "fob", src/satellites.lua) the node is the one deliveries to it are
-- routed to (src/ship_delivery.lua SD.fobTarget), nil when none reaches it.
local function here(game)
	local st = game.player and game.player.dockState and game.player.dockState.station
	if st and st.fob then return st, require("src.ship_delivery").fobTarget(game.universe, st.sat) end
	return st, st and L.canonical(st.key or st.locationId)
end
local function ago(u, at)
	local m = math.max(0, math.floor(((u.clock or 0) - at) / 60))
	if m < 60 then return m .. " min ago" end
	return math.floor(m / 60) .. " h ago"
end
local function sorted(t)
	local out = {}
	for id, n in pairs(t) do if n > 0 then out[#out + 1] = id end end
	table.sort(out, function(a, b) return itemName(a) < itemName(b) end)
	return out
end
-- A card: a panel with a gold title strip.
local function card(x, y, w, h, title)
	Station.panel(x, y, w, h)
	lg.setColor(GOLD[1], GOLD[2], GOLD[3], 0.12); lg.rectangle("fill", x + 1, y + 1, w - 2, 28, 5, 5)
	lg.setColor(GOLD[1], GOLD[2], GOLD[3], 0.6); lg.rectangle("fill", x + 1, y + 1, 4, 28)
	text(x + 14, y + 6, w - 28, title, 13, GOLD)
end
local function bar(x, y, w, h, frac, col)
	lg.setColor(1, 1, 1, 0.08); lg.rectangle("fill", x, y, w, h, 3, 3)
	lg.setColor(col[1], col[2], col[3], 0.85); lg.rectangle("fill", x, y, math.max(0, math.min(1, frac)) * w, h, 3, 3)
end

function View.layout(game)
	local x, y, w, h = Station.body()
	local u = game.universe
	local st, k = here(game)
	local f = { x = x, y = y, w = w, h = h, st = st, k = k, tiles = {}, tags = {} }
	f.side = { x = x, y = y, w = 340 }
	-- each satellite's refuel order button (drawSide's rows)
	f.sats = {}
	local Sat = require("src.satellites")
	local satTop = y + 144 + 104 + 36
	for i, r in ipairs(Sat.mine(u)) do
		f.sats[i] = { r = r, x = x + 340 - 14 - 112, y = satTop + (i - 1) * 46 - 3, w = 112, h = 22 }
	end
	-- the main column's panes: the stall, buy orders, the station's
	-- industry (where it has any) and its services
	local ids = { { "stall", "Market stall" }, { "orders", "Buy orders" }, { "deliveries", "Ship deliveries" } }
	if require("src.ui.industry").has(st) then ids[#ids + 1] = { "industry", "Industry" } end
	if require("src.ui.services").has(st) then ids[#ids + 1] = { "services", "Services" } end
	ids[#ids + 1] = { "stake", "Ownership" }
	-- (a forward base of yours: only what can be sent out to it)
	if st and st.fob then ids = { { "orders", "Buy orders" }, { "deliveries", "Ship deliveries" } }; f.fob = st.sat end
	f.panes = {}
	local step=math.min(140,math.floor((w-352)/#ids))
 for i,p in ipairs(ids) do
  f.panes[i]={id=p[1],label=p[2],x=x+352+(i-1)*step,y=y,w=step-6,h=32}
 end
	local offered = false
	for _, p in ipairs(f.panes) do if p.id == View.pane then offered = true end end
	if not offered then View.pane = f.panes[1].id end
	f.main = { x = x + 352, y = y + 40, w = w - 352, h = h - 40 }
	if View.pane == "industry" or View.pane == "services" then f.view = View.pane; return f end
	if View.pane == "stake" then
		f.stake = true
		f.buyStake = { x = f.main.x + 24, y = f.main.y + 284, w = 220, h = 40 }
		return f
	end
	f.stall = k and Stall.get(u, k)
	local m = f.main
	if View.pane=='orders' or View.pane=='deliveries' then
  f.main.x,f.main.w=x,w
  if View.pane=='deliveries' then return View.deliveryLayout(game,f) end
  return View.ordersLayout(game,f)
 end
	if not f.stall then
		f.can, f.why = Stall.canRent(u, k)
		f.rent = { x = m.x + 24, y = m.y + 200, w = 220, h = 40 }
		return f
	end
	for i, t in ipairs(Stall.TAGS) do
		f.tags[i] = { tag = t.id, label = t.name, note = t.note, x = m.x + 16 + (i - 1) * 124, y = m.y + 100, w = 118, h = 34 }
	end
	f.close = { x = m.x + m.w - 150, y = m.y + 40, w = 134, h = 30 }
	-- stall tiles, then hold tiles
	local cols = math.max(1, math.floor((m.w - 32 + GAP) / (TILE + GAP)))
	local function grid(list, counts, top, side, rows)
		for i, id in ipairs(list) do
			if i > cols * rows then break end
			local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
			f.tiles[#f.tiles + 1] = { side = side, id = id, n = counts[id], x = m.x + 16 + c * (TILE + GAP), y = top + r * (TILE + GAP), w = TILE, h = TILE }
		end
	end
	-- as many tile rows as fit above a few lines of sales
	local rows = math.max(1, math.min(3, math.floor((m.h - 172 - 120 - 76) / (2 * (TILE + GAP)))))
	f.stockTop = m.y + 172
	grid(sorted(f.stall.stock), f.stall.stock, f.stockTop + 24, "stall", rows)
	f.holdTop = f.stockTop + 24 + rows * (TILE + GAP) + 14
	local hold = game.player.hold and Hold.totals(game.player.hold) or {}
	grid(sorted(hold), hold, f.holdTop + 24, "hold", rows)
	f.ledgerTop = f.holdTop + 24 + rows * (TILE + GAP) + 14
	return f
end

local function drawSide(game, f)
	local u, s = game.universe, f.side
	local Rep = require("src.reputation")
	local cy = s.y
	-- this station
	local att = f.k and Rep.stationAttitude(u, f.k) or 0
	card(s.x, cy, s.w, 132, "THIS STATION")
	local home = u.home and L.canonical(u.home.key or "") == f.k
	text(s.x + 14, cy + 36, s.w - 28, (f.st and f.st.name or "?") .. (home and "  ·  home" or ""), 15)
	text(s.x + 14, cy + 58, s.w - 28, ("Standing: %s (%d)"):format(Rep.tierName(att), math.floor(att)), 13, HUD.DIM)
	-- standing bar, -100..100, with the stall's line marked
	local bx, by, bw = s.x + 14, cy + 82, s.w - 28
	bar(bx, by, bw, 10, (att + 100) / 200, att >= Stall.minRep and GOOD or HUD.WARN)
	local mx = bx + (Stall.minRep + 100) / 200 * bw
	lg.setColor(GOLD); lg.rectangle("fill", mx - 1, by - 3, 2, 16)
	text(s.x + 14, cy + 100, s.w - 28, att >= Stall.minRep and "Friendly enough to rent here" or "Stalls open at Friendly", 12, att >= Stall.minRep and GOOD or HUD.DIM)
	cy = cy + 144
	-- your ships and storage here
	local ships = f.st and game:hangar(f.st) or {}
	local storage = f.st and game:stationStorage(f.st)
	local held, kinds = 0, 0
	for _, n in pairs(storage and Hold.totals(storage) or {}) do held = held + n; kinds = kinds + 1 end
	card(s.x, cy, s.w, 92, "YOURS HERE")
	text(s.x + 14, cy + 36, s.w - 28, ("%d ship%s in the hangar"):format(#ships, #ships == 1 and "" or "s"), 13)
	text(s.x + 14, cy + 58, s.w - 28, ("%d item%s in storage (%d kinds)"):format(held, held == 1 and "" or "s", kinds), 13)
	cy = cy + 104
	-- your satellites
	local Sat = require("src.satellites")
	local mine = Sat.mine(u)
	local hh = 40 + math.max(1, #mine) * 46
	card(s.x, cy, s.w, hh, ("YOUR SATELLITES · %d of %d"):format(#mine, Sat.playerCap))
	if #mine == 0 then text(s.x + 14, cy + 38, s.w - 28, "None up. Buy a satellite package at a logistics station and use it in orbit.", 12, HUD.DIM) end
	local J = require("src.sat_jobs")
	for i, r in ipairs(mine) do
		local ry = cy + 36 + (i - 1) * 46
		local fuel = Sat.fuel(u, r)
		local F = require("src.fields")[r.field]
		text(s.x + 14, ry, s.w - 140, (F and F.name or r.field) .. " · " .. HUD.credits(r.earned or 0), 13)
		bar(s.x + 14, ry + 22, s.w - 28, 8, fuel, fuel <= 0 and HUD.WARN or fuel < Sat.refuelAt and GOLD or HUD.AQUA)
		-- refuel: send a hauler (a board job), or how that's going
		local b = f.sats[i]
		local o = J.offer(u, "satrefuel", r.id)
		if o and o.owner then text(b.x - 20, b.y + 3, b.w + 20, "Hauler on the way", 11, GOOD, "right")
		elseif o and (o.npcClaimAt or 0) <= (u.clock or 0) then text(b.x - 20, b.y + 3, b.w + 20, "Job posted", 11, GOLD, "right")
		elseif fuel < 0.95 then
			Station.button(b, "Send hauler", false, (u.credits or 0) >= J.pay)
		else text(b.x - 20, b.y + 3, b.w + 20, "Full", 11, HUD.DIM, "right") end
	end
end

local function drawTile(t, s, mx, my)
	local hot = inside(t, mx, my)
	lg.setColor(1, 1, 1, hot and 0.14 or 0.06); lg.rectangle("fill", t.x, t.y, t.w, t.h, 6, 6)
	lg.setColor(t.side == "stall" and GOLD or HUD.DIM); lg.setLineWidth(1); lg.rectangle("line", t.x + 0.5, t.y + 0.5, t.w - 1, t.h - 1, 6, 6)
	if not Icons.drawInRect(t.id, t.x + 6, t.y + 4, t.w - 12, t.h - 26, nil, 1, 4) then
		text(t.x + 4, t.y + 18, t.w - 8, itemName(t.id), 10, HUD.DIM, "center")
	end
	text(t.x, t.y + 4, t.w - 6, "×" .. t.n, 12, HUD.INK, "right")
	if t.side == "stall" then text(t.x, t.y + t.h - 19, t.w, HUD.credits(Stall.price(s, t.id)), 11, GOLD, "center") end
end


-- Buy orders ---------------------------------------------------------------
local Orders = require("src.buy_orders")
local cache = {}
-- (the catalogue and quotes look across every station: worked out every
-- few seconds of game time, not every frame)
local function cached(key, clock, fn)
	local c = cache[key]
	local bucket = math.floor((clock or 0) / 5)
	if c and c.at == bucket then return c.v end
	local v = fn()
	cache[key] = { at = bucket, v = v }
	return v
end
local STATUS = { open = { "On the board", GOLD }, hauling = { "Hauler carrying it", GOOD },
	delivered = { "Delivered", HUD.DIM }, cancelled = { "Cancelled", HUD.DIM } }

local ShipDelivery=require('src.ship_delivery')
local Tasks=require('src.tasks')

local function reservedParking(u,order)
 local offer=Tasks.state(u).offers[order.id]
 local parking=offer and offer.parking
 if order.fob then return 'Goes on a free mooring' end
 if not parking then return end
 return parking.mooring and ('Berth %d reserved'):format(parking.mooring) or 'Hangar bay reserved'
end

function View.deliveryLayout(game,f)
 local m,u=f.main,game.universe
 f.deliveries=true
 local orders,options
 if f.fob then
  -- (to a forward base: the orders for it, and every offer marked for it,
  -- so the hauler goes on out to its mooring; none when no route reaches it)
  orders=ShipDelivery.fobOrders(u,f.fob)
  options={}
  if f.k then
   for _,o in ipairs(cached('ships|'..f.k,u.clock,function() return ShipDelivery.catalogue(u,f.k,u.clock) end)) do
    local q={};for k,v in pairs(o) do q[k]=v end;q.fob=f.fob;options[#options+1]=q
   end
  end
 else
  orders=ShipDelivery.playerOrders(u,f.k)
  options=cached('ships|'..f.k,u.clock,function() return ShipDelivery.catalogue(u,f.k,u.clock) end)
 end
 local listW=math.min(300,math.floor(m.w*.26))
 local ordersW=math.min(274,math.floor(m.w*.25))
 f.shipList={x=m.x,y=m.y,w=listW,h=m.h}
 f.shipDetail={x=m.x+listW+12,y=m.y,w=m.w-listW-ordersW-24,h=m.h}
 f.shipOrders={x=m.x+m.w-ordersW,y=m.y,w=ordersW,h=m.h}
 local rowH=48
 local visible=math.floor((m.h-40)/rowH)
 View.shipScroll=math.max(0,math.min(View.shipScroll or 0,#options-visible))
 f.shipRows={}
 f.deliveryRows={}
 local orderVisible=math.floor((m.h-40)/66)
 View.deliveryScroll=math.max(0,math.min(View.deliveryScroll or 0,#orders-orderVisible))
 for i=1,orderVisible do
  local order=orders[i+View.deliveryScroll]
  if not order then break end
  local panel=f.shipOrders
  local y=panel.y+34+(i-1)*66
  f.deliveryRows[i]={order=order,y=y,cancel={x=panel.x+10,y=y+34,w=76,h=24}}
 end
 for i,offer in ipairs(options) do
  if offer.hull==View.shipPick then f.shipQuote=offer end
  local index=i-View.shipScroll
  if index>=1 and index<=visible then
   f.shipRows[#f.shipRows+1]={offer=offer,x=m.x+8,y=m.y+34+(index-1)*rowH,w=listW-16,h=rowH-4}
  end
 end
 if not f.shipQuote then f.shipQuote=f.shipRows[1] and f.shipRows[1].offer end
 local quote=f.shipQuote
 if quote then
  local key='ship-carrier|'..quote.source..'|'..quote.target..'|'..quote.hull
  f.hasShipCarrier=cached(key,u.clock,function() return ShipDelivery.hasCarrier(u,quote) end)
 end
 local detail=f.shipDetail
 f.shipAction={x=detail.x+14,y=detail.y+detail.h-45,w=detail.w-28,h=31}
 return f
end

function View.ordersLayout(game, f)
	local u, m = game.universe, f.main
	local clock = u.clock or 0
 f.orders=true
	f.cat = f.k and cached("cat|" .. tostring(f.k), clock, function() return Orders.catalogue(u, f.k, clock) end) or {}
	local half = math.floor((m.w - 48) / 2)
	f.left, f.right = { x = m.x + 16, y = m.y + 36, w = half }, { x = m.x + 32 + half, y = m.y + 36, w = half }
	-- item tiles
	local T2, G2 = 48, 6
	local cols = math.max(1, math.floor((half + G2) / (T2 + G2)))
	local rows = math.max(1, math.floor((m.h - 248)/(T2+G2)))
	local maxScroll = math.max(0, math.ceil(#f.cat / cols) - rows)
	View.catScroll = math.max(0, math.min(View.catScroll, maxScroll))
	f.picks = {}
	for i = 1, cols * rows do
		local id = f.cat[i + View.catScroll * cols]
		if not id then break end
		local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
		f.picks[#f.picks + 1] = { id = id, x = f.left.x + c * (T2 + G2), y = f.left.y + 24 + r * (T2 + G2), w = T2, h = T2 }
	end
	local by = m.y+m.h-162
	f.formY = by
	f.steps = {}
	for i, d in ipairs({ -10, -1, 1, 10 }) do
		local bx = f.left.x + (i <= 2 and (i - 1) * 46 or 150 + (i - 3) * 46)
		f.steps[i] = { d = d, label = (d > 0 and "+" or "") .. d, x = bx, y = by, w = 40, h = 28 }
	end
	f.dest = { { id = "storage", label = f.fob and "To the locker" or "To storage", x = f.left.x, y = by + 38, w = 120, h = 28 } }
	-- (a forward base has no stall)
	if not f.fob then f.dest[2] = { id = "stall", label = "To my stall", x = f.left.x + 126, y = by + 38, w = 120, h = 28 } end
	f.post = { x = f.left.x, y = by + 118, w = 180, h = 34 }
	-- the quote for what's picked
	if View.pick and f.k then
		f.quote = cached(("q|%s|%s|%d"):format(tostring(f.k), View.pick, View.qty), clock, function()
			local src = Orders.source(u, View.pick, View.qty, f.k, clock)
			if not src then return false end
			local n = math.min(View.qty, src.have)
			local unit, goods, freight = Orders.quote(u, View.pick, n, src.id, f.k, clock)
			return { src = src.id, n = n, unit = unit, goods = goods, freight = freight,
				eta = require("src.transport").eta(src.id, f.k, clock) }
		end)
	end
	-- your orders
	f.rows = {}
	for i, o in ipairs(Orders.list(u)) do
		local ry = f.right.y + 24 + (i - 1) * 52
		if ry + 48 > m.y + m.h then break end
		f.rows[#f.rows + 1] = { o = o, y = ry, cancel = { x = f.right.x + f.right.w - 90, y = ry + 10, w = 84, h = 26 } }
	end
	return f
end

local function drawOrders(game, f, mx, my)
	local u, m = game.universe, f.main
	card(m.x, m.y, m.w, m.h, ("BUY ORDERS · %d of %d open · NPC haulers bring the goods here from wherever they're spare"):format(#Orders.open(u), Orders.max))
	text(f.left.x, f.left.y, f.left.w, "NEW ORDER · pick a good", 12, GOLD)
	for _, t in ipairs(f.picks) do
		local hot, sel = inside(t, mx, my), View.pick == t.id
		lg.setColor(1, 1, 1, (hot or sel) and 0.14 or 0.05); lg.rectangle("fill", t.x, t.y, t.w, t.h, 5, 5)
		lg.setColor(sel and GOLD or HUD.DIM); lg.rectangle("line", t.x + 0.5, t.y + 0.5, t.w - 1, t.h - 1, 5, 5)
		if not Icons.drawInRect(t.id, t.x + 4, t.y + 4, t.w - 8, t.h - 8, nil, 1, 3) then
			text(t.x + 2, t.y + 16, t.w - 4, itemName(t.id), 9, HUD.DIM, "center")
		end
	end
	if #f.picks == 0 then text(f.left.x, f.left.y + 30, f.left.w, "Nothing to spare anywhere right now.", 13, HUD.DIM) end
	local hover
	for _, t in ipairs(f.picks) do if inside(t, mx, my) then hover = t.id end end
	local name = hover or View.pick
	text(f.left.x, f.formY - 24, f.left.w, name and (itemName(name) .. " · list " .. HUD.credits(Stall.list(name))) or "Mouse wheel scrolls the goods.", 13, name and HUD.INK or HUD.DIM)
	for _, b in ipairs(f.steps) do Station.button(b, b.label, false, View.pick ~= nil) end
	text(f.left.x + 92, f.formY + 5, 58, tostring(View.qty), 16, HUD.INK, "center")
	local hasStall = Stall.get(u, f.k) ~= nil
	if View.deliver == "stall" and not hasStall then View.deliver = "storage" end
	for _, b in ipairs(f.dest) do Station.button(b, b.label, View.deliver == b.id, b.id == "storage" or hasStall) end
	local q = f.quote
	if View.pick and q then
		local place = L.byId[q.src]
		text(f.left.x, f.formY + 74, f.left.w, ("%d from %s%s · delivery %s"):format(q.n, place and place.name or q.src, q.n < View.qty and " (all it has spare)" or "",
			require("src.transport").etaText(q.eta)), 12, HUD.DIM)
		text(f.left.x, f.formY + 94, f.left.w, ("%s each (goods %s + freight %s) · paid now %s"):format(HUD.credits(q.unit),
			HUD.credits(math.floor(q.goods / q.n)), HUD.credits(math.ceil(q.freight / q.n)), HUD.credits(q.unit * q.n)), 12, (u.credits or 0) >= q.unit * q.n and HUD.INK or HUD.WARN)
	elseif View.pick then
		text(f.left.x, f.formY + 74, f.left.w, f.k and "No station can send any right now." or "No route out to this base.", 12, HUD.WARN)
	end
	Station.button(f.post, "Post order", false, View.pick ~= nil and q and (u.credits or 0) >= q.unit * q.n)
	-- your orders
	text(f.right.x, f.right.y, f.right.w, "YOUR ORDERS", 12, GOLD)
	if #f.rows == 0 then text(f.right.x, f.right.y + 30, f.right.w, "None yet. Pick a good, set how many and post it: NPC haulers deliver it.", 12, HUD.DIM) end
	for _, row in ipairs(f.rows) do
		local o = row.o
		local st = Orders.status(u, o)
		lg.setColor(1, 1, 1, 0.05); lg.rectangle("fill", f.right.x, row.y, f.right.w, 46, 5, 5)
		Icons.drawInRect(o.item, f.right.x + 4, row.y + 4, 38, 38, nil, 1, 3)
		local to = L.byId[o.target]
		local Sat = require("src.satellites")
		local base = o.fob and Sat.get(u, o.fob)
		text(f.right.x + 50, row.y + 4, f.right.w - 150, ("%s ×%d%s"):format(itemName(o.item), o.amount, o.delivered > 0 and o.delivered < o.amount and (" (" .. o.delivered .. " in)") or ""), 13)
		text(f.right.x + 50, row.y + 24, f.right.w - 150, ((STATUS[st] or { st })[1]) .. " · to " .. (o.deliver == "stall" and "stall" or "storage") .. " at " .. (base and base.name or to and to.name or o.target), 11, (STATUS[st] or {})[2] or HUD.DIM)
		if st == "open" then Station.button(row.cancel, "Cancel", false, true) end
	end
end

local function drawShipOrders(game,f,mx,my)
 local list,detail=f.shipList,f.shipDetail
 card(list.x,list.y,list.w,list.h,'Ships available for delivery')
 local dest=f.fob and f.st.name or (L.byId[f.k] and L.byId[f.k].name or f.k)
 card(detail.x,detail.y,detail.w,detail.h,'Delivery to '..tostring(dest))
 for _,row in ipairs(f.shipRows) do
  local o=row.offer
  local selected=f.shipQuote==o
  local hull=data.hulls[o.hull]
  lg.setColor(1,1,1,selected and .16 or inside(row,mx,my) and .1 or .05)
  lg.rectangle('fill',row.x,row.y,row.w,row.h,4,4)
  local lot=Dealers.find(game.universe,o.source,o.lot)
  local paint=lot and (lot.color or Paint.preset(lot.paint)) or Paint.preset()
  require('src.ui.hangar').drawHull(hull,row.x+5,row.y+4,48,row.h-8,false,paint,1)
  text(row.x+59,row.y+5,row.w-67,hull.name,14,selected and GOLD or HUD.INK)
  text(row.x+59,row.y+23,row.w-67,HUD.credits(o.price+o.fee),12,HUD.DIM)
 end
 if #f.shipRows==0 then text(list.x+14,list.y+43,list.w-28,f.fob and not f.k and 'No route out to this base: no deliveries.' or 'No reachable ships available for delivery.',14,HUD.DIM) end
 local x,y,w=detail.x+14,detail.y+40,detail.w-28
 local orders=f.shipOrders
 card(orders.x,orders.y,orders.w,orders.h,'Your deliveries')
 local statuses={listed='Waiting for pickup',['in transit']='In transit',delivered='Delivered',
  cancelled='Canceled and refunded',expired='Pickup expired · refunded',lost='Lost · refunded'}
 if #f.deliveryRows==0 then text(orders.x+10,orders.y+42,orders.w-20,'No deliveries here.',13,HUD.DIM) end
 for _,row in ipairs(f.deliveryRows) do
  local order=row.order
  lg.setColor(1,1,1,.06)
  lg.rectangle('fill',orders.x+6,row.y,orders.w-12,62,4,4)
  text(orders.x+10,row.y+3,orders.w-20,data.hulls[order.hull].name,14,HUD.INK)
  text(orders.x+10,row.y+19,orders.w-20,order.waitingParking and "Waiting for parking" or statuses[order.status] or order.status,12,HUD.DIM)
  local parking=reservedParking(game.universe,order)
  if order.status=='listed' then
   Station.button(row.cancel,'Cancel',inside(row.cancel,mx,my),true)
   local remaining=math.max(0,math.ceil((order.pickupBy-game.universe.clock)/60))
   text(row.cancel.x+82,row.cancel.y+1,orders.w-101,remaining..' min left',11,HUD.DIM)
   if parking then text(row.cancel.x+82,row.cancel.y+13,orders.w-101,parking,11,HUD.AQUA) end
  elseif order.status=='in transit' and parking then
   text(orders.x+10,row.y+36,orders.w-20,parking,12,HUD.AQUA)
  end
 end
 local o=f.shipQuote
 if not o then return end
 local hull=data.hulls[o.hull]
 local lot=Dealers.find(game.universe,o.source,o.lot)
 if not lot then text(x,y,w,'This lot is no longer available.',14,HUD.WARN);return end
 local paint=lot.color or Paint.preset(lot.paint)
 text(x,y,w,hull.name,20,HUD.INK)
 text(x,y+28,w,(lot.trimName or 'Stock')..' · '..(paint.name or '')..' · '..hull.class,13,HUD.DIM)
 local previewW=math.floor(w*.46)
 Sheet.outline(hull,paint,x,y+49,previewW,79)
 local fitX,fitW=x+previewW+16,w-previewW-16
 text(fitX,y+49,fitW,'Equipment',13,GOLD)
 Sheet.slots(hull,lot.loadout,fitX,y+68,fitW,f.shipAction.y-10)
 local source=L.byId[o.source]
 text(x,f.shipAction.y-57,previewW,source.name or o.source,12,HUD.DIM)
 text(x,f.shipAction.y-29,w,'Hull '..HUD.credits(o.price)..'   +   delivery '..HUD.credits(o.fee)..'   ·   '..require('src.transport').etaText(o.eta),13,HUD.INK)
 -- (with no NPC carrier near, it waits on the board for one, or for you)
 local label=(f.hasShipCarrier and 'Order delivery · ' or 'Order (no NPC carrier near) · ')..HUD.credits(o.price+o.fee)
 Station.button(f.shipAction,label,inside(f.shipAction,mx,my),game.universe.credits>=o.price+o.fee)
end

local function deliveryClick(game,f,mx,my)
 local u=game.universe
 for _,row in ipairs(f.deliveryRows) do
  if row.order.status=='listed' and inside(row.cancel,mx,my) then
   local ok,why=ShipDelivery.cancelPlayer(u,row.order.id)
   cache={}
   game:toast(ok and 'SHIP ORDER CANCELED. FUNDS RETURNED' or why,2)
   return true
  end
 end
 if inside(f.shipAction,mx,my) and f.shipQuote and u.credits>=f.shipQuote.price+f.shipQuote.fee then
  local order,why=ShipDelivery.orderPlayer(u,f.shipQuote)
  cache={}
  game:toast(order and ('Ship delivery posted · '..reservedParking(u,order)) or why,2)
  return true
 end
 for _,row in ipairs(f.shipRows) do
  if inside(row,mx,my) then View.shipPick=row.offer.hull;break end
 end
 return true
end

function View.ordersClick(game, f, mx, my, button)
	local u = game.universe
	if button ~= 1 then return true end
	for _, t in ipairs(f.picks) do if inside(t, mx, my) then View.pick = t.id end end
	for _, b in ipairs(f.steps) do if inside(b, mx, my) then View.qty = math.max(1, math.min(500, View.qty + b.d)) end end
	for _, b in ipairs(f.dest) do if inside(b, mx, my) then View.deliver = b.id end end
	if inside(f.post, mx, my) and View.pick then
		local o, why = Orders.place(u, View.pick, View.qty, f.k, View.deliver, u.clock, f.fob)
		cache = {}
		game:toast(o and ("ORDER POSTED: %d %s"):format(o.amount, itemName(o.item):upper()) or (why or ""):upper(), 2.5)
	end
	for _, row in ipairs(f.rows) do
		if inside(row.cancel, mx, my) and Orders.status(u, row.o) == "open" then
			local ok, why = Orders.cancel(u, row.o)
			cache = {}
			game:toast(ok and "ORDER CANCELLED: REFUNDED" or (why or ""):upper(), 2)
		end
	end
	return true
end

function View.draw(game)
	local f = View.layout(game)
	local u = game.universe
	local mx, my = love.mouse.getPosition()
 if not f.orders and not f.deliveries then drawSide(game,f) end
	for _, p in ipairs(f.panes) do Station.button(p, p.label, View.pane == p.id, true) end
 if f.deliveries then drawShipOrders(game,f,mx,my);return end
 if f.orders then drawOrders(game,f,mx,my);return end
	local m = f.main
	if f.stake then View.drawStake(game, f, mx, my); return end
	if f.view then
		require(f.view == "industry" and "src.ui.industry" or "src.ui.services").draw(game, mx, my, m.x, m.y, m.w, m.h)
		return
	end
	if not f.stall then
		card(m.x, m.y, m.w, 270, "MARKET STALL")
		text(m.x + 24, m.y + 44, m.w - 48, "Rent a stall in this market", 20, HUD.INK)
		text(m.x + 24, m.y + 76, m.w - 48, ("Stock it with anything from your hold and pick one price tag. NPCs who dock here shop it alongside the house shelves, and every sale pays you. %s an hour."):format(HUD.credits(Stall.rent)), 13, HUD.DIM)
		local Rep = require("src.reputation")
		local okRep = f.k and Rep.stationAttitude(u, f.k) >= Stall.minRep
		local okCr = (u.credits or 0) >= Stall.rent
		for i, req in ipairs({ { okRep, "Friendly standing with this station" }, { okCr, "The first hour's rent" } }) do
			local ry = m.y + 130 + (i - 1) * 22
			lg.setColor(req[1] and GOOD or HUD.WARN); lg.circle("fill", m.x + 30, ry + 9, 4)
			text(m.x + 42, ry, m.w - 66, req[2], 13, req[1] and GOOD or HUD.WARN)
		end
		Station.button(f.rent, "Rent stall", false, f.can)
		if not f.can and f.why then text(f.rent.x + f.rent.w + 16, f.rent.y + 12, m.w - 300, f.why, 12, HUD.WARN) end
		return
	end
	local s = f.stall
	local n, cr = Stall.recent(u, s)
	card(m.x, m.y, m.w, m.h, "YOUR MARKET STALL")
	-- headline numbers
	local stats = { { HUD.credits(cr), "taken today" }, { tostring(n), n == 1 and "sale today" or "sales today" },
		{ HUD.credits(s.earned or 0), "earned in all" }, { HUD.credits(Stall.rent) .. "/h", "rent" } }
	for i, v in ipairs(stats) do
		local sx = m.x + 16 + (i - 1) * 150
		text(sx, m.y + 36, 140, v[1], 18, i == 1 and GOLD or HUD.INK)
		text(sx, m.y + 62, 140, v[2], 11, HUD.DIM)
	end
	Station.button(f.close, "Close stall", false, true)
	for _, t in ipairs(f.tags) do Station.button(t, t.label, s.tag == t.tag, true) end
	local tag = Stall.byTag[s.tag]
	text(m.x + 16 + 3 * 124 + 8, m.y + 110, m.w - 420, tag and tag.note or "", 12, HUD.DIM)
	local hover
	for _, t in ipairs(f.tiles) do if inside(t, mx, my) then hover = t end end
	text(m.x + 16, m.y + 146, m.w - 32, hover and (itemName(hover.id) .. " · list " .. HUD.credits(Stall.list(hover.id)) .. (hover.side == "hold" and " · click to put one out" or " · click to take one back"))
		or "Click a tile to move one; right-click moves the whole stack.", 12, hover and HUD.INK or HUD.DIM)
	text(m.x + 16, f.stockTop, m.w - 32, "ON YOUR STALL", 12, GOLD)
	text(m.x + 16, f.holdTop, m.w - 32, "YOUR HOLD", 12, HUD.DIM)
	local any = { stall = false, hold = false }
	for _, t in ipairs(f.tiles) do any[t.side] = true; drawTile(t, s, mx, my) end
	if not any.stall then text(m.x + 16, f.stockTop + 50, m.w - 32, "Empty. Click goods in your hold to put them out.", 13, HUD.DIM) end
	if not any.hold then text(m.x + 16, f.holdTop + 50, m.w - 32, "Nothing in your hold.", 13, HUD.DIM) end
	text(m.x + 16, f.ledgerTop, m.w - 32, "RECENT SALES", 12, GOLD)
	local room = math.max(1, math.floor((m.y + m.h - f.ledgerTop - 30) / 20))
	for i, e in ipairs(s.ledger) do
		if i > room then break end
		local ly = f.ledgerTop + 4 + i * 20
		text(m.x + 16, ly, m.w - 200, ("%s ×%d to %s"):format(itemName(e.item), e.n, e.buyer), 12)
		text(m.x + 16, ly, m.w - 32, HUD.credits(e.price) .. "  ·  " .. ago(u, e.at), 12, HUD.DIM, "right")
	end
	if #s.ledger == 0 then text(m.x + 16, f.ledgerTop + 24, m.w - 32, "Nothing sold yet. NPCs browse when they dock here.", 12, HUD.DIM) end
end

-- The Ownership pane: what you hold here and what the station is selling.
function View.drawStake(game, f, mx, my)
	local Stakes, Rent, T, Rep = require("src.stakes"), require("src.berth_rent"), require("src.tuning"), require("src.reputation")
	local u, m, k = game.universe, f.main, f.k
	local pct = function(x) return ("%d%%"):format(math.floor(x * 100 + 0.5)) end
	card(m.x, m.y, m.w, 230, "YOUR STAKE IN " .. ((f.st and f.st.name or "THIS STATION"):upper()))
	if not k or not Stakes.forSale(k) then
		text(m.x + 24, m.y + 44, m.w - 48, "This station is run straight off its faction's books. It doesn't sell stakes.", 14, HUD.DIM)
		return
	end
	local held, h = Stakes.held(u, k), Stakes.get(u, k)
	local usedCells, usedBerths = 0, 0
	local rec = u.stations and u.stations[k]
	for _, r in ipairs(rec and rec.hangar or {}) do
		if r.bay ~= nil then usedCells = usedCells + Rent.footprint(r.hull) else usedBerths = usedBerths + 1 end
	end
	local cells, berths, allCells, allBerths = Stakes.allowance(u, k)
	local stats = { { pct(held), "you own" }, { pct(Stakes.cap(k)), Stakes.strategic(k) and "most for sale (strategic)" or "most for sale (whole)" },
		{ ("%d/%d"):format(math.min(usedCells, cells), cells), ("free hangar cells (of %d)"):format(allCells) },
		{ ("%d/%d"):format(math.min(usedBerths, berths), berths), ("free outside berths (of %d)"):format(allBerths) },
		{ HUD.credits(h and h.paid or 0), "dividends paid" } }
	for i, v in ipairs(stats) do
		local sx = m.x + 16 + (i - 1) * 172
		text(sx, m.y + 40, 166, v[1], 18, i == 1 and GOLD or HUD.INK)
		text(sx, m.y + 66, 166, v[2], 11, HUD.DIM)
	end
	text(m.x + 16, m.y + 100, m.w - 32, ("Your share of the station's hangar and outside berths is yours rent-free, and your share comes off your market stall's rent. Once a game day the station pays out %s of what its account gained, split by share; a station losing money pays nothing.")
		:format(pct(T.stakePayout)), 13, HUD.DIM)
	text(m.x + 16, m.y + 160, m.w - 32, Stakes.ownsAll(u, k)
		and ("You own the whole station. It still flies the %s flag."):format(Rep.FACTIONS[Rep.ofNode(k, u)] and Rep.FACTIONS[Rep.ofNode(k, u)].name or "independent")
		or Stakes.strategic(k)
		and "Its industry or homes make it strategic: its faction never sells a controlling share."
		or "No industry and no homes: it can be bought outright.", 12, HUD.DIM)
	local o = Stakes.offerAt(u, k)
	card(m.x, m.y + 244, m.w, 120, "FOR SALE")
	if not o then
		text(m.x + 24, m.y + 284, m.w - 48, "Nothing for sale right now. A station sells a stake when its account runs low, or as part of an event.", 13, HUD.DIM)
		return
	end
	local hours = math.max(0, math.floor((o.expires - (u.clock or 0)) / 3600))
	text(m.x + 260, m.y + 290, m.w - 280, ("%s of the station for %s (%s). Offer ends in %d h."):format(pct(o.share), HUD.credits(o.price), o.reason, hours), 14, HUD.INK)
	Station.button(f.buyStake, "Buy " .. pct(o.share), inside(f.buyStake, mx, my), Stakes.canBuy(u, k))
end

function View.mousepressed(game, mx, my, button)
	local f = View.layout(game)
	local u = game.universe
	-- satellites: send a hauler to refuel one
	if button == 1 then
		for _, b in ipairs((f.orders or f.deliveries) and {} or f.sats) do
			if inside(b, mx, my) then
				local J = require("src.sat_jobs")
				if not J.offer(u, "satrefuel", b.r.id) or (J.offer(u, "satrefuel", b.r.id).npcClaimAt or 0) > (u.clock or 0) then
					local ok, why = require("src.satellites").orderRefuel(u, b.r.id)
					game:toast(ok and ("REFUEL JOB POSTED: " .. HUD.credits(J.pay) .. " WHEN IT'S DONE") or (why or ""):upper(), 2.5)
				end
				return true
			end
		end
		for _, p in ipairs(f.panes) do if inside(p, mx, my) then View.pane = p.id; return true end end
	end
	if f.deliveries then return button~=1 or deliveryClick(game,f,mx,my) end
 if f.orders then return View.ordersClick(game, f, mx, my, button) end
	if f.stake then
		if button == 1 and f.k and inside(f.buyStake, mx, my) then
			local ok, o = require("src.stakes").buy(u, f.k)
			game:toast(ok and ("BOUGHT %d%% OF THIS STATION"):format(math.floor(o.share * 100 + 0.5)) or (o or ""):upper(), 2.5)
		end
		return true
	end
	if f.view then
		if f.view == "industry" and button == 1 then require("src.ui.industry").mousepressed(game, mx, my) end
		return true
	end
	if not f.stall then
		if button == 1 and inside(f.rent, mx, my) then
			local s, why = Stall.open(u, f.k)
			game:toast(s and "STALL RENTED" or (why or ""):upper(), 2)
		end
		return true
	end
	if button == 1 then
		for _, t in ipairs(f.tags) do if inside(t, mx, my) then Stall.setTag(f.stall, t.tag) end end
		if inside(f.close, mx, my) then
			Stall.close(u, f.k, game); game:toast("STALL CLOSED: STOCK MOVED TO STORAGE", 2.5)
			return true
		end
	end
	local hold = game.player.hold
	for _, t in ipairs(f.tiles) do
		if inside(t, mx, my) and hold then
			local n = button == 2 and t.n or 1
			if t.side == "hold" then Stall.stock(f.stall, hold, t.id, n)
			elseif Stall.unstock(f.stall, hold, t.id, n) < n then game:toast("NO ROOM IN YOUR HOLD", 1.5) end
			game.player.cargo = Hold.totals(hold); game.player.massDirty = true
		end
	end
	return true
end
function View.wheelmoved(game, y)
 if View.pane=='orders' then View.catScroll=View.catScroll-y end
 if View.pane=='deliveries' then
  local f=View.layout(game)
  local mx,my=love.mouse.getPosition()
  if inside(f.shipOrders,mx,my) then View.deliveryScroll=(View.deliveryScroll or 0)-y
  else View.shipScroll=(View.shipScroll or 0)-y end
 end
	if View.pane == "industry" then require("src.ui.industry").wheelmoved(game, y) end
end
return View
