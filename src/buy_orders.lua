--[[
	Buy orders: the player asks for goods delivered to a station, into their
	storage there or onto their stall (src/stalls.lua). The order goes on
	the freight board as an ordinary stocked transport job
	(src/transport.lua) from whichever station has the goods to spare, so
	NPC haulers take it with the rest of their work and settle it the
	usual way; only the delivery lands in the player's storage or stall
	instead of the station's shelves.

	The player pays up front, per unit: the goods at list price plus the
	hauler's freight quote (escrow). A delivery uses that up; cancelling an
	order nobody has loaded yet refunds the rest. A hauler that can carry
	only part of it delivers that part, and the rest goes back on the
	board.

	NPC captains use the same orders (B-086): a captain's forward base
	orders the munitions it keeps for its ships (src/npc_assets.lua), paid
	from the captain's credits and delivered into the base's locker.

	State: u.buyOrders = { list = { order, ... }, next = n }, newest first,
	one list for every buyer.
	  order = { id, buyer ("player" or an NPC record id), item, amount,
	            delivered, target, deliver ("storage" | "stall"), source,
	            unit (credits per unit held), taskId, placed, done, fob }
]]
local data = require("src.data")
local L = require("src.locations")
local Tasks = require("src.tasks")
local B = {}
local post
B.max = 8           -- open orders at once
B.scope = "player_buy"

-- Older saves kept the player's orders with no buyer and the captains' in
-- a list of their own (u.buyOrders.npc): folded into the one list here.
local function state(u)
	local s = u.buyOrders
	if not s then s = { list = {}, next = 0, oneList = true }; u.buyOrders = s end
	if not s.oneList then
		for _, o in ipairs(s.npc or {}) do s.list[#s.list + 1] = o end
		s.npc = nil
		for _, o in ipairs(s.list) do o.buyer = o.buyer or "player" end
		table.sort(s.list, function(a, b) return (a.placed or 0) > (b.placed or 0) end)
		s.oneList = true
	end
	return s
end
-- A buyer's orders, newest first (the player's when buyer is left out).
function B.list(u, buyer)
	buyer = buyer or "player"
	local out = {}
	for _, o in ipairs(state(u).list) do if o.buyer == buyer then out[#out + 1] = o end end
	return out
end
function B.open(u, buyer)
	local out = {}
	for _, o in ipairs(B.list(u, buyer)) do if not o.done then out[#out + 1] = o end end
	return out
end
-- Every order out to a forward base's locker, any buyer's.
function B.toBase(u, fobId)
	local out = {}
	for _, o in ipairs(state(u).list) do if o.fob == fobId then out[#out + 1] = o end end
	return out
end

local function allStations()
	local out = {}
	for _, area in ipairs(require("src.fields").list) do
		for _, id in ipairs(L.stations(area)) do out[#out + 1] = id end
	end
	return out
end

-- Where n of item could come from for delivery to target: the station with
-- the most to spare, nearest first (same system, then fewest AU).
function B.source(u, item, n, target, clock)
	local Transport = require("src.transport")
	local here = L.byId[target] and L.byId[target].area
	local best, bestKey
	for _, id in ipairs(allStations()) do
		if id ~= target then
			local ok, have = pcall(Transport.available, u, id, item)
			have = ok and have or 0
			if have > 0 then
				local route = Transport.route(id, target, clock)
				if route then
					local enough = have >= n and 0 or 1
					local away = L.byId[id].area == here and 0 or 1
					local key = enough * 1e6 + away * 1e5 + #route * 100 - math.min(99, have)
					if not bestKey or key < bestKey then best, bestKey = { id = id, have = have }, key end
				end
			end
		end
	end
	return best
end

-- What's on offer for an order to target: { item, have, source } for every
-- good some station has to spare, by name.
function B.catalogue(u, target, clock)
	local Transport = require("src.transport")
	local seen = {}
	for _, id in ipairs(allStations()) do
		if id ~= target then
			local ok, shops = pcall(require("src.stockpile").shops, id)
			for _, shop in ipairs(ok and shops or {}) do
				for _, e in ipairs(shop.sells or {}) do
					local item = e[1]
					if data.items[item] and not seen[item] then
						local okA, have = pcall(Transport.available, u, id, item)
						if okA and have and have > 0 then seen[item] = true end
					end
				end
			end
		end
	end
	local out = {}
	for item in pairs(seen) do out[#out + 1] = item end
	table.sort(out, function(a, b) return data.items[a].name < data.items[b].name end)
	return out
end

local function offer(u, o, n, source, clock)
	local Transport = require("src.transport")
	return Tasks.post(u, Transport.quote({ kind = "transport", source = source, target = o.target, item = o.item, amount = n,
		stocked = true, order = true, layoutScope = B.scope, priority = 1, urgency = 1, cooldown = 30, placed = clock,
		npcClaimAt = clock, playerOrder = o.id, fob = o.fob }, clock, u))
end

-- The price of n of item to target from source, per unit: list price plus
-- the freight quote. Returns unit, goods, freight (totals for n).
function B.quote(u, item, n, source, target, clock)
	local Transport = require("src.transport")
	local t = Transport.quote({ kind = "transport", source = source, target = target, item = item, amount = n, placed = clock }, clock, u)
	local freight = Transport.payment(t)
	local goods = (data.items[item].price or 0) * n
	return math.ceil((goods + freight) / n), goods, freight
end
-- What's still on its way to an NPC's forward base: { [item] = n } over
-- the captains' open orders out to it.
function B.inbound(u, fobId)
	local out = {}
	for _, o in ipairs(B.toBase(u, fobId)) do
		if not o.done and o.buyer ~= "player" then out[o.item] = (out[o.item] or 0) + o.amount - o.delivered end
	end
	return out
end

-- Settled orders kept for the record: the player's last few for their
-- order screen, and a short tail of the captains'.
local KEEP = { player = 20, npc = 100 }
local function trim(s)
	local keep, settled = {}, { player = 0, npc = 0 }
	for _, o in ipairs(s.list) do
		local who = o.buyer == "player" and "player" or "npc"
		if not o.done then keep[#keep + 1] = o
		elseif settled[who] < KEEP[who] then settled[who] = settled[who] + 1; keep[#keep + 1] = o end
	end
	s.list = keep
end
-- An order already paid for (unit a unit, by its buyer): the goods are
-- bought from the source station; the freight goes to the target station,
-- which pays the hauler on delivery (src/transport.lua).
post = function(u, o, source, unit, clock)
	local s = state(u)
	s.next = s.next + 1
	o.id = "buy/" .. s.next
	o.delivered, o.source, o.unit, o.placed = 0, source, unit, clock
	local _, goods = B.quote(u, o.item, o.amount, source, o.target, clock)
	local Accounts = require("src.accounts")
	Accounts.receive(u, source, goods, "sold", o.item)
	Accounts.receive(u, o.target, math.max(0, unit * o.amount - goods), "freight prepaid", o.item)
	o.taskId = offer(u, o, o.amount, source, clock).id
	table.insert(s.list, 1, o)
	trim(s)
	return o
end

-- Place an order. Returns the order, or nil and why. fob: one of the
-- player's forward bases (src/satellites.lua) to deliver into instead, its
-- locker; target is then the node deliveries to it are routed to.
function B.place(u, item, n, target, deliver, clock, fob)
	clock = clock or u.clock or 0
	if fob then
		target = require("src.ship_delivery").fobTarget(u, fob)
		if not target then return nil, "No route out to this base" end
		deliver = "storage"
	end
	if #B.open(u) >= B.max then return nil, ("You have %d orders open already"):format(B.max) end
	if not data.items[item] or n <= 0 then return nil, "Nothing to order" end
	if deliver == "stall" and not require("src.stalls").get(u, target) then return nil, "You have no stall here" end
	local src = B.source(u, item, n, target, clock)
	if not src then return nil, "No station has any to spare" end
	n = math.min(n, src.have)
	local unit = B.quote(u, item, n, src.id, target, clock)
	if (u.credits or 0) < unit * n then return nil, "Not enough credits" end
	u.credits = u.credits - unit * n
	return post(u, { buyer = "player", item = item, amount = n, target = target, deliver = deliver or "storage", fob = fob }, src.id, unit, clock)
end

function B.get(u, id)
	for _, o in ipairs(state(u).list) do if o.id == id then return o end end
end

-- A captain's order (B-086), out to its forward base's locker: paid from
-- its credits down to T.npcBaseOrderReserve. It doesn't count against the
-- player's B.max or show on their order screen (B.list filters by buyer).
-- Returns the order or nil and why.
function B.placeNpc(u, r, item, n, fobId, clock)
	clock = clock or u.clock or 0
	local target = require("src.ship_delivery").fobTarget(u, fobId)
	if not target or not data.items[item] or n <= 0 then return nil, "no route out to the base" end
	local src = B.source(u, item, n, target, clock)
	if not src then return nil, "no station has any to spare" end
	n = math.min(n, src.have)
	local unit = B.quote(u, item, n, src.id, target, clock)
	n = math.min(n, math.floor(math.max(0, (r.credits or 0) - require("src.tuning").npcBaseOrderReserve) / unit))
	if n <= 0 then return nil, "can't pay" end
	r.credits = r.credits - unit * n; r.ordersSpent = (r.ordersSpent or 0) + unit * n
	return post(u, { buyer = r.id, item = item, amount = n, target = target, deliver = "storage", fob = fobId }, src.id, unit, clock)
end

-- Credits back to whoever paid.
local function refund(u, o, credits)
	local npc = o.buyer ~= "player" and u.npcs and u.npcs[o.buyer]
	if npc then npc.credits = (npc.credits or 0) + credits
	elseif o.buyer == "player" then u.credits = (u.credits or 0) + credits end
end

-- Where it is: "open" (on the board), "hauling" (a hauler has it),
-- "delivered", "cancelled".
function B.status(u, o)
	if o.done then return o.done end
	local t = o.taskId and Tasks.state(u).offers[o.taskId]
	if t and t.owner then return "hauling" end
	return "open"
end

-- Cancel: only while nobody has taken it. Refunds what's left.
function B.cancel(u, o)
	if o.done then return false end
	local offers = Tasks.state(u).offers
	local t = o.taskId and offers[o.taskId]
	if t and t.owner then return false, "A hauler is already carrying it" end
	if t then offers[o.taskId] = nil end
	refund(u, o, (o.amount - o.delivered) * o.unit)
	o.done = "cancelled"
	return true
end

-- A hauler delivered n of it (src/transport.lua's settlement). Into the
-- player's storage or stall at the station; the rest goes back on the
-- board if it carried only part.
function B.delivered(u, id, station, item, n, clock)
	local o = B.get(u, id)
	-- (out to a forward base: into its locker, the storage you see docked there)
	local key = o and o.fob and ("sat:" .. o.fob) or L.canonical(station)
	if o and o.deliver == "stall" and require("src.stalls").get(u, key) then
		local s = require("src.stalls").get(u, key)
		s.stock[item] = (s.stock[item] or 0) + n
	else
		local storage = require("src.stalls").storage(u, key)
		local put = require("src.inventory.hold").add(storage, item, n) or 0
		-- storage full: what didn't fit is sold back at the station, and the
		-- buyer gets what they paid for it
		if put < n and o then
			refund(u, o, (n - put) * o.unit)
			o.overflow = (o.overflow or 0) + (n - put)
			require("src.stockpile").add(u, key, item, n - put)
		end
	end
	if not o then return end
	o.delivered = o.delivered + n
	if o.delivered >= o.amount then
		o.done = "delivered"
	else
		local t = offer(u, o, o.amount - o.delivered, o.source, clock or u.clock or 0)
		o.taskId = t.id
	end
end

return B
