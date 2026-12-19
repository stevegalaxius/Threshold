-- NPC munition orders to a forward base (B-086): a base keeps stock for
-- its owner's ships and orders the shortfall into its locker, paid by the
-- captain, counting what's already coming; the captain rearms from the
-- locker. One with only a home station records demand there instead.
return function()
	local Game = require("src.game")
	local A, S, B = require("src.npc_assets"), require("src.supplies"), require("src.buy_orders")
	local Hold, E = require("src.inventory.hold"), require("src.economy")
	local g = Game.new({ preview = true }); g.autosaveOff = true
	local u = g.universe
	u.clock = u.clock + 600
	A.seedBases(u)
	-- every base orders at once; which ones get an order depends on who has
	-- rounds to spare in this world, so check whichever bases did
	local credits = {}
	for id, x in pairs(u.npcs) do x.credits = math.max(x.credits or 0, 1e6); credits[id] = x.credits end
	u.npcBaseStockAt = nil
	A.stockBases(u)
	local o
	for _, x in ipairs(u.buyOrders and u.buyOrders.list or {}) do
		local b = x.buyer and u.npcs[x.buyer]
		if not o and x.fob and not x.done and b and b.ship and S.targets(b)[x.item] then o = x end
	end
	assert(o, "no forward base ordered rounds for its owner in a new world")
	local r, item = u.npcs[o.buyer], o.item
	local base = A.base(u, r)
	assert(base, "the order's buyer has no base")
	local before = credits[r.id]
	local n = 0
	for _, x in ipairs(B.list(u, r.id)) do
		if x.buyer == r.id and x.item == item and not x.done then n = n + 1 end
	end
	assert(o.fob == base.id and o.taskId, "the base's order isn't out to it")
	assert(r.credits < before, "the captain didn't pay for the order")
	assert(#B.open(u) == 0, "a captain's order shows in the player's list")
	-- what's on its way counts: asked again, the base never orders past its stock
	-- (a second order only covers what the first source couldn't spare)
	u.npcBaseStockAt = nil
	A.stockBases(u)
	local _, want = A.baseStock(u, base)
	assert((B.inbound(u, base.id)[item] or 0) <= want[item], "the base ordered again for rounds already on their way")
	-- what it still lacks bids to the makers, but only what the captain can pay for
	local fobNode = require("src.ship_delivery").fobTarget(u, base.id)
	local function bid() local n = 0; for _, b in ipairs(A.baseBids(u)) do if b.target == fobNode then n = n + b.amount end end; return n end
	-- (every captain broke: another captain's base can share this one's node)
	local had = {}
	for id, x in pairs(u.npcs) do had[id] = x.credits; x.credits = 0 end
	assert(bid() == 0, "a broke captain's base bids for rounds it can't pay for")
	for id, x in pairs(u.npcs) do x.credits = had[id] end
	-- the hauler delivers into the locker; the captain takes it aboard
	local key = "sat:" .. base.id
	B.delivered(u, o.id, o.target, item, o.amount, u.clock)
	assert(Hold.count(require("src.stalls").storage(u, key), item) == o.amount, "the delivery isn't in the locker")
	r.ship.cargo = r.ship.cargo or {}
	if r.ship.hold then
		local h = Hold.deserialize(r.ship.hold); Hold.take(h, item, Hold.count(h, item)); r.ship.hold = Hold.serialize(h)
	end
	r.ship.cargo[item] = 0
	local moved = S.fromLocker(r, u, key)
	assert(moved > 0 and (r.ship.cargo[item] or 0) == moved, "nothing taken aboard from the locker")
	-- a captain with only a home station records demand there
	local h
	for _, x in pairs(u.npcs) do
		if not h and x.state ~= "dead" and x.ship and x.homeStation and not A.base(u, x) then h = x end
	end
	local rate = E.rate(u, h.homeStation, "missile_s")
	S.order(u, h, "missile_s", 20)
	assert(E.rate(u, h.homeStation, "missile_s") > rate, "a home captain's order didn't reach its home station")
	-- an older save's two lists fold into one, each order naming its buyer
	u.buyOrders = { list = { { id = "buy/1", item = "flare", amount = 1, delivered = 0, placed = 1 } },
		npc = { { id = "npcbuy/2", buyer = "npc/1", item = "flare", amount = 1, delivered = 0, placed = 2 } }, next = 2 }
	assert(#B.list(u) == 1 and B.list(u)[1].buyer == "player" and #B.list(u, "npc/1") == 1 and not u.buyOrders.npc,
		"an older save's orders didn't fold into one list")
	print(("ok  npc base orders: %s's base orders %d %s, paid, never past its stock; %d taken aboard from the locker; home captains order at home; one list for every buyer")
		:format(r.id, o.amount, item, moved))
end
