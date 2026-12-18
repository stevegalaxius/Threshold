-- Retooling (B-065, src/retool.lua): the owner of a whole freeport puts a
-- plant in an empty slot. It costs credits, waits out the downtime and the
-- tools the station orders, then makes its goods; a save keeps it, a new
-- game doesn't. Stakes, stalls and buy orders survive a save too.
return function()
	local Game = require("src.game")
	local Retool, T, C = require("src.retool"), require("src.tuning"), require("src.commodities")
	local Stock, E = require("src.stockpile"), require("src.economy")
	local k = "station:shoals_3"
	local g = Game.new({ preview = true }); g.autosaveOff = true
	local u = g.universe
	u.stakes = { [k] = { held = 1, paid = 0 } }
	u.credits = T.retoolCost + 1000
	local slot
	for _, sl in ipairs(Retool.slots(u, k)) do if sl.kind == "chem" and not sl.id then slot = sl end end
	assert(slot, "no empty chem slot at the freeport")
	assert(not C.makes(k, "industrial_plastics"), "the freeport makes plastics already")
	local ok, why = Retool.start(u, k, slot, "plastic_works")
	assert(ok, "retool refused: " .. tostring(why))
	assert(u.credits == 1000, "the retool wasn't paid for")
	assert(not Retool.canStart(u, k, slot, "plastic_works"), "a second retool started on top of the first")
	assert(E.target(u, k, Retool.TOOLS) >= T.retoolTools, "the station doesn't want its tools")
	-- time alone isn't enough: the tools have to be there (a full market
	-- may open with some on its shelf: clear them)
	local have = Stock.count(u, k, Retool.TOOLS)
	if have > 0 then assert(Stock.take(u, k, Retool.TOOLS, have)) end
	u.clock = u.clock + T.retoolHours * 3600 + 1
	Retool.update(u, u.clock)
	assert(u.retool.jobs[k], "the retool finished without its tools")
	Stock.add(u, k, Retool.TOOLS, T.retoolTools)
	Retool.update(u, u.clock)
	assert(not u.retool.jobs[k] and C.makes(k, "industrial_plastics"), "the new plant isn't running")
	assert(Stock.count(u, k, Retool.TOOLS) == 0, "the tools weren't used up")
	-- a save keeps it, with the stake; a new game starts from the layout
	u.buyOrders = { list = { { id = 1, item = "silicon", amount = 4 } }, next = 1 }
	local state = g:saveState()
	local g2 = Game.new({ preview = true }); g2.autosaveOff = true
	assert(not C.makes(k, "industrial_plastics"), "a new game kept another game's retool")
	g2:loadState(state)
	assert(C.makes(k, "industrial_plastics"), "the retool was lost on load")
	assert(require("src.stakes").ownsAll(g2.universe, k), "the stake was lost on load")
	assert(#g2.universe.buyOrders.list == 1, "buy orders were lost on load")
	Game.new({ preview = true })
	assert(not C.makes(k, "industrial_plastics"), "a new game kept the loaded retool")
	print("ok  retool: a freeport's empty chem slot takes plastic works after the downtime and tools; save keeps it and the stake")
end
