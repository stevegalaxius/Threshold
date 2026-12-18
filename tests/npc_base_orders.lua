-- NPC munition orders to a forward base (B-086): a captain with a base of
-- its own that runs short orders into the base's locker, pays for it,
-- and takes the delivery aboard from the locker; one with only a home
-- station records demand there instead.
return function()
	local Game = require("src.game")
	local A, S, B = require("src.npc_assets"), require("src.supplies"), require("src.buy_orders")
	local Hold, E = require("src.inventory.hold"), require("src.economy")
	local g = Game.new({ preview = true }); g.autosaveOff = true
	local u = g.universe
	u.clock = u.clock + 600
	A.seedBases(u)
	local Ammo = require("src.ammunition")
	local r, base, item
	for _, x in pairs(u.npcs) do
		if not r and x.state ~= "dead" and x.ship then
			local s = A.base(u, x)
			if s and require("src.ship_delivery").fobTarget(u, s.id) then
				for id in pairs(S.targets(x)) do if Ammo.byItem[id] and not item then item = id end end
				if item then r, base = x, s else item = nil end
			end
		end
	end
	assert(r, "no armed captain with a forward base in a new world")
	r.credits = 1e6
	local before = r.credits
	S.order(u, r, item, 40)
	local o
	for _, x in ipairs(u.buyOrders and u.buyOrders.npc or {}) do if x.buyer == r.id and x.item == item then o = x end end
	assert(o and o.fob == base.id and o.taskId, "the captain didn't order to its base")
	assert(r.credits < before, "the captain didn't pay for its order")
	assert(#B.open(u) == 0, "a captain's order shows in the player's list")
	S.order(u, r, item, 40)
	local n = 0
	for _, x in ipairs(u.buyOrders.npc) do if x.buyer == r.id and x.item == item and not x.done then n = n + 1 end end
	assert(n == 1, "a second order for the same good")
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
	print(("ok  npc base orders: %s orders %d %s to its base, paid; %d taken aboard from the locker; home captains order at home")
		:format(r.id, o.amount, item, moved))
end
