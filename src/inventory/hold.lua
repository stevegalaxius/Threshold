--[[
	A hold: a set of grids that act as one. A ship's hold is its main grid
	plus one small grid per fitted Cargo Pod; a husk's is a single grid.

	Layouts are lists of { key, name, w, h }. The key ties a grid to where
	it comes from ("hull", "slot7"), so a refit keeps the grids that didn't
	change exactly as they were.

	Items go in as stacks with the shapes from shapes.lua. Adding tops up
	partial stacks of the same item first, then places new stacks in the
	first space that fits, trying each grid unrotated before rotated.
	Taking empties the smallest stacks first, so firing frees whole cells
	instead of thinning every stack.

	A stack can carry wear (0..1): the share of armour a docked drone had
	lost. Taking prefers unworn stacks.

	A grid can be climate controlled (g.climate). In a hold with climate
	rules (h.climateRules: ship holds), delicate items (item.delicate:
	medical supplies, passengers) only go into climate grids, and
	everything else tries the ordinary grids first. Holds without the
	rules (husks, storage, shelves) take anything anywhere.

	A stack keeps its origin as counts (stack.origin, src/cargo_tags.lua):
	how many of its units are stolen, Brand or contracted, and who made
	them. Stacks of one item merge whatever their origin, and taking spends
	clean units first, so an ordinary sale never spends tagged goods.

	A stack can carry a hold of its own (stack.inner): a loaded cargo
	container. Those are never split up or rebuilt from counts; sorting and
	relayouts move the stack itself (placeStack), so what's inside stays.
]]

local Grid = require("src.inventory.grid")
local Shapes = require("src.inventory.shapes")

local Hold = {}

local min = math.min
local Tags = require("src.cargo_tags")

function Hold.new(layout, climateRules)
	local h = { grids = {}, climateRules = climateRules or nil }
	for _, l in ipairs(layout) do
		local g = Grid.new(l.w, l.h, l.name)
		g.key, g.climate = l.key, l.climate or nil
		table.insert(h.grids, g)
	end
	return h
end

local function delicate(id)
	local item = require("src.data").items[id]
	return item and item.delicate or false
end
Hold.delicate = delicate

-- Can this item go into grid g of hold h at all?
function Hold.accepts(h, g, id)
	if not (h and h.climateRules) or g.climate then return true end
	return not delicate(id)
end

-- The grids an item may use, in the order to try them: for a hold with
-- climate rules, delicate items get only the climate grids, and other
-- items the ordinary grids before the climate ones.
local function gridsFor(h, id)
	if not h.climateRules then return h.grids end
	local d, plain, warm = delicate(id), {}, {}
	for _, g in ipairs(h.grids) do
		if g.climate then warm[#warm + 1] = g elseif not d then plain[#plain + 1] = g end
	end
	for _, g in ipairs(warm) do plain[#plain + 1] = g end
	return plain
end

-- untagged: count only clean units (no origin tag)
function Hold.count(h, id, untagged)
	local n = 0
	for _, g in ipairs(h.grids) do
		for _, s in ipairs(g.stacks) do
			if s.id == id then n = n + (untagged and Tags.clean(s) or s.n) end
		end
	end
	return n
end

-- { itemId = count } for everything aboard.
function Hold.totals(h, out)
	out = out or {}
	for _, g in ipairs(h.grids) do
		for _, s in ipairs(g.stacks) do out[s.id] = (out[s.id] or 0) + s.n end
	end
	return out
end

-- Cells used and cells in all, which is cubic metres.
function Hold.cells(h)
	local used, total = 0, 0
	for _, g in ipairs(h.grids) do
		used = used + Grid.cellsUsed(g)
		total = total + g.w * g.h
	end
	return used, total
end

-- Where a new w x h stack can go: the first grid with room, unrotated
-- first. With rand (a random(a, b) function) it tries a few random spots
-- before that, for loosely packed holds.
local function findSpot(h, w, ht, rand, id)
	local grids = id and gridsFor(h, id) or h.grids
	if #grids == 0 then return nil end
	if rand then
		for _ = 1, 12 do
			local g = grids[rand(1, #grids)]
			local rot = w ~= ht and rand(0, 1) == 1
			local fw, fh = w, ht
			if rot then fw, fh = ht, w end
			if fw <= g.w and fh <= g.h then
				local x, y = rand(0, g.w - fw), rand(0, g.h - fh)
				if Grid.isFree(g, x, y, fw, fh) then return g, x, y, fw, fh, rot end
			end
		end
	end
	for _, g in ipairs(grids) do
		local x, y = Grid.firstFit(g, w, ht)
		if x then return g, x, y, w, ht, false end
	end
	if w ~= ht then
		for _, g in ipairs(grids) do
			local x, y = Grid.firstFit(g, ht, w)
			if x then return g, x, y, ht, w, true end
		end
	end
	return nil
end

-- Put an existing stack (one that carries something, like a loaded
-- container) in the first space that fits, keeping the stack table.
-- Returns true if it went in.
function Hold.placeStack(h, s, rand)
	local w, ht = Shapes.of(s.id)
	local g, x, y, fw, fh, rot = findSpot(h, w, ht, rand, s.id)
	if not g then return false end
	s.x, s.y, s.w, s.h, s.rot = x, y, fw, fh, rot
	Grid.place(g, s)
	return true
end

-- Mass of whatever loaded containers in the hold carry.
function Hold.innerMass(h, items)
	local m = 0
	for _, g in ipairs(h.grids) do
		for _, s in ipairs(g.stacks) do
			if s.inner then
				for id, n in pairs(Hold.totals(s.inner)) do m = m + items[id].mass * n end
    m=m+Hold.innerMass(s.inner,items)
			end
		end
	end
	return m
end

-- Stacks that carry something, and the counts of everything else.
local function split(h)
	local carried, counts = {}, {}
	for _, g in ipairs(h.grids) do
		for _, s in ipairs(g.stacks) do
			-- (stacks with an origin move whole, like loaded containers, so it stays)
			if s.inner or s.origin then table.insert(carried, s) else counts[s.id] = (counts[s.id] or 0) + s.n end
		end
	end
	return carried, counts
end

-- Add up to n of an item; returns how many went in.
-- opts.random: scatter stacks; opts.pristine: merge only into unmarked stacks;
-- opts.tag: the origin tag the goods carry (src/cargo_tags.lua). They merge
-- into any stack of the item, which counts them as that origin.
-- opts.origin: an origin for all n at once, as counts (a moved stack).
local function originPart(opts, k, n)
	if opts and opts.origin then
		-- (a share of a counted origin: clean units go in first)
		local tmp = { n = n, origin = Tags.copyOrigin(opts.origin) }
		local o = Tags.takeFrom(tmp, k, nil)
		opts.origin = tmp.origin
		return o
	end
	return Tags.originOf(opts and opts.tag, k)
end
function Hold.add(h, id, n, opts)
	if n <= 0 then return 0 end
	local w, ht, cap = Shapes.of(id)
	local left = n
	for _, g in ipairs(gridsFor(h, id)) do
		for _, s in ipairs(g.stacks) do
			if s.id == id and s.n < cap and not s.inner and (not (opts and opts.pristine) or not (s.stolen or s.resale or s.wear or s.inner)) then
				local k = min(cap - s.n, left)
				s.origin = Tags.combine(s.origin, originPart(opts, k, left))
				s.n, left = s.n + k, left - k
				if left == 0 then return n end
			end
		end
	end
	local rand = opts and opts.random
	while left > 0 do
		local g, x, y, fw, fh, rot = findSpot(h, w, ht, rand, id)
		if not g then break end
		local k = min(cap, left)
		Grid.place(g, { id = id, n = k, x = x, y = y, w = fw, h = fh, rot = rot, origin = originPart(opts, k, left) })
		left = left - k
	end
	return n - left
end

-- Take up to n of an item, smallest stacks first; returns how many, and
-- the origin of what was taken (src/cargo_tags.lua).
-- tag: take only units with this origin tag (false: only clean ones);
-- nil takes clean units before tagged ones.
function Hold.take(h, id, n, tag)
	local list = {}
	for _, g in ipairs(h.grids) do
		for _, s in ipairs(g.stacks) do
			if s.id == id and (tag == nil or Tags.count(s, tag) > 0) then table.insert(list, { g = g, s = s }) end
		end
	end
	-- smallest first, loaded containers last of all
	table.sort(list, function(a, b)
		if (a.s.inner ~= nil) ~= (b.s.inner ~= nil) then return b.s.inner ~= nil end
		if (a.s.wear or 0) ~= (b.s.wear or 0) then return (a.s.wear or 0) < (b.s.wear or 0) end
		return a.s.n < b.s.n
	end)
	local left, taken = n, nil
	-- (with no tag asked for, every clean unit goes before any tagged one)
	for pass = 1, tag == nil and 2 or 1 do
		local only = tag
		if tag == nil and pass == 1 then only = false end
		for _, e in ipairs(list) do
			if left <= 0 then break end
			if e.s.n > 0 then
				local o, k = Tags.takeFrom(e.s, min(left, Tags.count(e.s, only) + ((tag == nil and pass == 2) and Tags.tagged(e.s) or 0)), only)
				taken = Tags.combine(taken, o)
				e.s.n, left = e.s.n - k, left - k
				if e.s.n <= 0 then Grid.remove(e.g, e.s) end
			end
		end
	end
	return n - left, taken
end

-- Change the origin tag on up to n of an item in place (from: tag to
-- match, false for clean units; to: the new tag, or nil to clear it).
-- Returns how many.
function Hold.retag(h, id, n, from, to)
	local done = 0
	for _, g in ipairs(h.grids) do for _, s in ipairs(g.stacks) do
		if s.id == id and not s.inner and done < n then
			local _, k = Tags.takeFrom(s, min(n - done, Tags.count(s, from or false)), from or false)
			s.origin = Tags.combine(s.origin, Tags.originOf(to, k))
			done = done + k
		end
	end end
	return done
end

-- Packing order for filling a hold from counts: biggest footprints first
-- (they're the hardest to fit), then by id so it's the same every time.
local function packingOrder(counts)
	local ids = {}
	for id, n in pairs(counts) do
		if n > 0 then table.insert(ids, id) end
	end
	table.sort(ids, function(a, b)
		local aw, ah = Shapes.of(a)
		local bw, bh = Shapes.of(b)
		if aw * ah ~= bw * bh then return aw * ah > bw * bh end
		return a < b
	end)
	return ids
end

-- Add a whole { id = count } table; returns what didn't fit.
function Hold.fill(h, counts, opts)
	local left = {}
	for _, id in ipairs(packingOrder(counts)) do
		local got = Hold.add(h, id, counts[id], opts)
		if got < counts[id] then left[id] = counts[id] - got end
	end
	return left
end

-- Make the hold hold exactly `counts`, as near as it can: take what's gone,
-- add what's new. Then rewrite counts to what the hold really has. This is
-- how the rest of the game talks to a grid hold: weapons and the debug
-- panel change ship.cargo, and the grid catches up here.
function Hold.sync(h, counts)
	local have = Hold.totals(h)
	local add = {}
	for id, n in pairs(have) do
		local want = counts[id] or 0
		if want < n then Hold.take(h, id, n - want) end
	end
	for id, want in pairs(counts) do
		local n = have[id] or 0
		if want > n then add[id] = want - n end
	end
	Hold.fill(h, add)
	for id in pairs(counts) do counts[id] = nil end
	Hold.totals(h, counts)
	return counts
end

-- A copy to try things on without touching the real one.
function Hold.clone(h)
	local c = { grids = {}, climateRules = h.climateRules }
	for _, g in ipairs(h.grids) do
		local cg = Grid.new(g.w, g.h, g.name)
		cg.key, cg.climate = g.key, g.climate
		for _, s in ipairs(g.stacks) do
			Grid.place(cg, { id = s.id, n = s.n, x = s.x, y = s.y, w = s.w, h = s.h, rot = s.rot, inner = s.inner, resale = s.resale, wear = s.wear, stolen = s.stolen, origin = Tags.copyOrigin(s.origin) })
		end
		table.insert(c.grids, cg)
	end
	return c
end

-- How many of an item would go in right now.
function Hold.room(h, id, n, opts)
	return Hold.add(Hold.clone(h), id, n, opts)
end

-- Repack the hold neatly (biggest items first, grouped by type). If the
-- tidy version wouldn't fit everything it leaves the hold as it was and
-- returns false.
function Hold.sort(h)
	local layout = {}
	for _, g in ipairs(h.grids) do table.insert(layout, { key = g.key, name = g.name, w = g.w, h = g.h, climate = g.climate }) end
	local n = Hold.new(layout, h.climateRules)
	local carried, counts = split(h)
	local saved = {}
	for _, s in ipairs(carried) do saved[s] = { s.x, s.y, s.w, s.h, s.rot } end
	local ok = true
	for _, s in ipairs(carried) do
		if not Hold.placeStack(n, s) then ok = false end
	end
	if ok and next(Hold.fill(n, counts)) then ok = false end
	if not ok then
		for s, v in pairs(saved) do s.x, s.y, s.w, s.h, s.rot = v[1], v[2], v[3], v[4], v[5] end
		return false
	end
	h.grids = n.grids
	return true
end

-- A new hold for a changed layout. Grids whose key and size didn't change
-- come across untouched; the stacks from the rest are packed back in.
-- Returns the new hold and a { id = count } of whatever didn't fit.
function Hold.relayout(h, layout)
	local nh = Hold.new(layout, h.climateRules)
	local old = {}
	for _, g in ipairs(h.grids) do old[g.key] = g end
	local moved = {}
	for i, g in ipairs(nh.grids) do
		local o = old[g.key]
		if o and o.w == g.w and o.h == g.h and (o.climate or false) == (g.climate or false) then
			nh.grids[i] = o
			old[g.key] = nil
		end
	end
	for _, o in pairs(old) do
		for _, s in ipairs(o.stacks) do
			-- (a loaded container that no longer fits anywhere is counted as
			-- an empty one in the overflow)
			if not ((s.inner or s.origin) and Hold.placeStack(nh, s)) then moved[s.id] = (moved[s.id] or 0) + s.n end
		end
	end
	return nh, Hold.fill(nh, moved)
end

-- A single loosely packed grid for counts (a husk's wreckage). It starts
-- w x h and grows downward until everything is in, so nothing is lost.
-- stacks: ready-made stacks (loaded containers) to put in first.
function Hold.pack(counts, w, h, name, random, stacks)
	local ids = packingOrder(counts)
	for _, id in ipairs(ids) do
		local sw, sh = Shapes.of(id)
		w = math.max(w, min(sw, sh))         -- wide enough for everything, rotated if need be
	end
	for _, s in ipairs(stacks or {}) do
		local sw, sh = Shapes.of(s.id)
		w = math.max(w, min(sw, sh))
	end
	local hold = Hold.new({ { key = "main", name = name, w = w, h = h } })
	local g = hold.grids[1]
	for _, s in ipairs(stacks or {}) do
		local sw, sh = Shapes.of(s.id)
		while not Hold.placeStack(hold, s, random) do Grid.addRows(g, math.max(sw, sh)) end
	end
	for _, id in ipairs(ids) do
		local sw, sh = Shapes.of(id)
		local left = counts[id] - Hold.add(hold, id, counts[id], { random = random })
		while left > 0 do
			Grid.addRows(g, math.max(sw, sh))
			left = left - Hold.add(hold, id, left)
		end
	end
	return hold
end

-- Plain tables for a save file, and back. Stacks keep their places, and a
-- loaded container's own hold comes along, and so does a market shelf's
-- resale time (src/market.lua). On loading, stacks of items
-- that no longer exist (a mod was removed) are dropped; known tells
-- whether an id exists.
function Hold.serialize(h)
	local out = { grids = {}, climateRules = h.climateRules }
	for _, g in ipairs(h.grids) do
		local sg = { key = g.key, name = g.name, w = g.w, h = g.h, climate = g.climate, stacks = {} }
		for _, s in ipairs(g.stacks) do
			table.insert(sg.stacks, { id = s.id, n = s.n, x = s.x, y = s.y, w = s.w, h = s.h, rot = s.rot or nil,
				inner = s.inner and Hold.serialize(s.inner) or nil, resale = s.resale, wear = s.wear, stolen = s.stolen, origin = Tags.copyOrigin(s.origin) })
		end
		table.insert(out.grids, sg)
	end
	return out
end

function Hold.deserialize(t, known)
	local h = { grids = {}, climateRules = t.climateRules }
	local reshaped = {}
	for _, sg in ipairs(t.grids or {}) do
		local g = Grid.new(sg.w, sg.h, sg.name)
		g.key, g.climate = sg.key, sg.climate
		for _, s in ipairs(sg.stacks or {}) do
			if not known or known(s.id) then
				local st = { id = s.id, n = s.n, x = s.x, y = s.y, w = s.w, h = s.h, rot = s.rot or false,
					inner = s.inner and Hold.deserialize(s.inner, known) or nil, resale = s.resale, wear = s.wear, stolen = s.stolen,
					-- (a stack saved with one tag counts all its units as that origin)
					origin = s.origin and Tags.copyOrigin(s.origin) or Tags.originOf(s.tag, s.n) }
				-- an item whose shape changed since the save (bigger modules)
				-- is packed again once everything else is in
				local w, ht = Shapes.of(s.id)
				if not ((s.w == w and s.h == ht) or (s.w == ht and s.h == w)) then
					table.insert(reshaped, { st, g })
				elseif Grid.isFree(g, s.x, s.y, s.w, s.h) then
					Grid.place(g, st)
				end
			end
		end
		table.insert(h.grids, g)
	end
	for _, r in ipairs(reshaped) do
		local st, g = r[1], r[2]
		-- no room in its new shape: keep the old footprint rather than lose it
		if not Hold.placeStack(h, st) and Grid.isFree(g, st.x, st.y, st.w, st.h) then Grid.place(g, st) end
	end
	return h
end

-- Fit a saved grid to w wide and at least ht tall (grid sizes changed with
-- bigger modules). Same width: stacks stay put and rows are added. Other
-- width: everything is packed again, adding rows until it all fits.
function Hold.atLeast(h, w, ht)
	for i, g in ipairs(h.grids) do
		if g.w ~= w then
			local gw = w
			for _, s in ipairs(g.stacks) do
				local sw, sh = Shapes.of(s.id)
				gw = math.max(gw, math.min(sw, sh))   -- wide enough for everything, rotated if need be
			end
			local ng = Grid.new(gw, ht, g.name)
			for k, v in pairs(g) do if k ~= "w" and k ~= "h" and k ~= "cells" and k ~= "stacks" then ng[k] = v end end
			local tmp = { grids = { ng } }
			for _, s in ipairs(g.stacks) do
				while not Hold.placeStack(tmp, s) do Grid.addRows(ng, 4) end
			end
			h.grids[i] = ng
		elseif g.h < ht then
			local ng = Grid.new(math.max(g.w, w), math.max(g.h, ht), g.name)
			for k, v in pairs(g) do if k ~= "w" and k ~= "h" and k ~= "cells" and k ~= "stacks" then ng[k] = v end end
			for _, s in ipairs(g.stacks) do Grid.place(ng, s) end
			h.grids[i] = ng
		end
	end
	return h
end

return Hold
