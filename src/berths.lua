--[[
	Berths: clamps on the outside of a hull that carry whole ships, like an
	auto-transport trailer. A hull lists them in hull.berths:

	  berths = { { x, y, heading = deg, maxLength = px, maxWidth = px }, ... }

	The Shipyard edits them with the Ship berths tool.

	x, y and heading are in the carrier's own frame (+x the nose). A ship
	fits a berth when its hull is no longer and no wider than the berth,
	and it can't carry berths of its own (no nesting).

	Berths may overlap (a big pad over two small ones): a ship only goes on
	a berth when its real footprint there clears every ship already aboard,
	and the tightest fitting pad is picked first (B.free, B.clear).

	A carried ship is a plain ship record (Ship.record) in e.carried[i],
	the same thing a station hangar keeps, so it keeps its fit, hold and
	damage. Loading and unloading happen docked, from the hangar screen:
	a parked ship of yours goes onto a free berth, and a carried one goes
	back into the station's parking. Carried ships add their mass and are
	drawn on the hull.
]]
local data = require("src.data")
local stats = require("src.stats")
local Hold = require("src.inventory.hold")

local B = {}

local function extents(hull)
	local x1, y1, x2, y2 = 0, 0, 0, 0
	for i = 1, #hull.shape, 2 do
		x1, y1 = math.min(x1, hull.shape[i]), math.min(y1, hull.shape[i + 1])
		x2, y2 = math.max(x2, hull.shape[i]), math.max(y2, hull.shape[i + 1])
	end
	return x2 - x1, y2 - y1
end

function B.list(hull) return hull and hull.berths or {} end
function B.count(hull) return #B.list(hull) end

-- A berth's length and width in px: maxLength / maxWidth, or from its
-- size the way the Shipyard draws a new pad (2 x size by 1.1 x size).
function B.size(b)
	local s = b.size or 40
	return b.maxLength or b.length or s * 2, b.maxWidth or b.width or s * 1.1
end

-- Does a ship of hullId fit berth b (a table)?
function B.fitsSize(b, hullId)
	local h = data.hulls[hullId]
	if not b or not h or not h.shape or (h.berths and #h.berths > 0) then return false end
	local len, wid = extents(h)
	local bl, bw = B.size(b)
	return len <= bl and wid <= bw
end

-- Can a ship of hullId ride on berth i of carrier hull?
function B.fits(hull, i, hullId)
	return B.fitsSize(B.list(hull)[i], hullId)
end

-- Footprints: berths may overlap (one big pad drawn over two small ones),
-- so "free" means more than an empty slot. Each carried ship covers the
-- box of its real hull at its berth's pose, in the carrier's frame, and a
-- berth is open to a ship only when that ship's own box there would clear
-- every ship already aboard. A pad nothing overlaps behaves as before.
local GAP = 2   -- px of clearance allowed to touch

-- Corners of hullId's bounding box laid on berth b, in the carrier frame.
function B.footprint(b, hullId)
	local h = data.hulls[hullId]
	if not (b and h and h.shape) then return nil end
	local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
	for k = 1, #h.shape, 2 do
		x1, y1 = math.min(x1, h.shape[k]), math.min(y1, h.shape[k + 1])
		x2, y2 = math.max(x2, h.shape[k]), math.max(y2, h.shape[k + 1])
	end
	x1, y1, x2, y2 = x1 + GAP, y1 + GAP, x2 - GAP, y2 - GAP
	local a = math.rad(b.heading or 0)
	local c, s = math.cos(a), math.sin(a)
	local bx, by = b[1] or b.x or 0, b[2] or b.y or 0
	local out = {}
	for _, q in ipairs({ { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } }) do
		out[#out + 1] = { bx + q[1] * c - q[2] * s, by + q[1] * s + q[2] * c }
	end
	return out
end

-- Do two convex quads overlap? (separating axis test)
local function overlap(p, q)
	for _, poly in ipairs({ p, q }) do
		for i = 1, #poly do
			local a, b = poly[i], poly[i % #poly + 1]
			local nx, ny = a[2] - b[2], b[1] - a[1]
			local pmin, pmax, qmin, qmax = math.huge, -math.huge, math.huge, -math.huge
			for _, v in ipairs(p) do local d = v[1] * nx + v[2] * ny; pmin, pmax = math.min(pmin, d), math.max(pmax, d) end
			for _, v in ipairs(q) do local d = v[1] * nx + v[2] * ny; qmin, qmax = math.min(qmin, d), math.max(qmax, d) end
			if pmax <= qmin or qmax <= pmin then return false end
		end
	end
	return true
end
B.overlap = overlap

-- Would a ship of hullId on berth i of e clear everything aboard (bar
-- berth `except`)? Slot i itself must be empty.
function B.clear(e, i, hullId, except)
	local list = B.list(e.hull)
	local carried = e.carried or {}
	if carried[i] and i ~= except then return false end
	local mine = B.footprint(list[i], hullId)
	if not mine then return false end
	for j, rec in pairs(carried) do
		if j ~= i and j ~= except then
			local theirs = B.footprint(list[j], rec.hull)
			if theirs and overlap(mine, theirs) then return false end
		end
	end
	return true
end

-- The free berth on carrier e that takes hullId, or nil. Of the berths
-- that fit and clear what's aboard, the tightest (smallest area) wins, so
-- a small ship takes a small pad and leaves the big one's space for
-- others, and a big ship only goes on when its whole pad is empty.
function B.free(e, hullId)
	e.carried = e.carried or {}
	local best, bestArea
	for i, b in ipairs(B.list(e.hull)) do
		if B.fits(e.hull, i, hullId) and B.clear(e, i, hullId) then
			local l, w = B.size(b)
			if not best or l * w < bestArea then best, bestArea = i, l * w end
		end
	end
	return best
end

-- How many ships e carries.
function B.aboard(e)
	local n = 0
	for _ in pairs(e.carried or {}) do n = n + 1 end
	return n
end

-- Mass of one ship record: dry mass plus its cargo.
function B.recordMass(rec)
	local hull = data.hulls[rec.hull]
	if not hull then return 0 end
	local m = stats.compute(hull, rec.loadout or hull.loadout).mass
	local counts = rec.hold and Hold.totals(rec.hold) or rec.cargo or {}
	local _, cm = stats.cargo(counts)
	return m + cm
end

-- Tonnes riding on e's berths.
function B.mass(e)
	local m = 0
	for _, rec in pairs(e.carried or {}) do m = m + B.recordMass(rec) end
	return m
end

-- Put parked ship i of this station's hangar onto a free berth of the
-- ship you're flying. Returns true, or false and why.
function B.load(game, st, i)
	local p = game.player
	local list = game:hangar(st)
	local rec = list[i]
	if not rec then return false, "NO SUCH SHIP" end
	if not require("src.berth_rent").settle(game.universe, rec) then return false, "SETTLE BERTH RENT FIRST" end
	if B.count(p.hull) == 0 then return false, "YOUR SHIP HAS NO BERTHS" end
	local slot = B.free(p, rec.hull)
	if not slot then return false, "NO BERTH FITS THAT SHIP" end
	table.remove(list, i)
	rec.bay, rec.mooring = nil, nil
	p.carried[slot] = rec
	require("src.ship").updateMass(p)
	return true
end

-- Put the ship on berth `slot` (the last one carried, if nil) back into
-- this station's parking.
function B.unload(game, st, slot)
	local p = game.player
	local carried = p.carried or {}
	if not slot then
		for i in pairs(carried) do slot = math.max(slot or 0, i) end
	end
	-- at a salvage yard, a wreck aboard is sold first (src/wreck_haul.lua)
	local WH = require("src.wreck_haul")
	local yard = WH.isYard(require("src.stockpile").key(st))
	if yard then
		for i, r in pairs(carried) do if r.wreck and (not slot or i == slot) then
			local paid, why = WH.sellPlayer(game, st, i)
			if not paid then return false, why end
			return true, ("WRECK SOLD FOR %d CR"):format(paid)
		end end
	end
	local rec = slot and carried[slot]
	if not rec then return false, "NOTHING ON YOUR BERTHS" end
	if rec.wreck then return false, "ONLY A SALVAGE YARD BUYS WRECKS" end
	-- a dealer's ship under contract goes to its lot (src/player_contracts.lua)
	if rec.delivery then return false, "THAT SHIP IS UNDER CONTRACT" end
	local parking = game:shipParkingFit(st, rec.hull, rec)
	if not parking then return false, "NO SUITABLE FREE PARKING" end
	carried[slot] = nil
	game:applyParking(rec, parking)
	table.insert(game:hangar(st), rec)
	require("src.ship").updateMass(p)
	return true
end

-- Draw what e carries, in e's own frame (called from Render's ship draw).
function B.draw(e, outline)
	if not e.carried or not next(e.carried) then return end
	local HullShape = require("src.hullshape")
	local weapons = require("src.weapon_visual")
	local lg = love.graphics
	for i, rec in pairs(e.carried) do
		local b = B.list(e.hull)[i]
		local hull = b and data.hulls[rec.hull]
		if hull then
			lg.push()
			lg.translate(b[1] or b.x or 0, b[2] or b.y or 0)
			lg.rotate(math.rad(b.heading or 0))
			local tint = rec.color or { 0.55, 0.8, 0.85 }
			local dark = { tint[1] * 0.22, tint[2] * 0.22, tint[3] * 0.22 }
			local loadout = rec.loadout or hull.loadout
			weapons.drawLoadout(hull, loadout, tint, dark, outline(1.5), false)
			require("src.render_light").drawHull(hull, tint, 0.22, outline(1.5), require("src.render_common").screenPx)
			weapons.drawLoadout(hull, loadout, tint, dark, outline(1.5), true)
			lg.pop()
		end
	end
end

-- Physics: each carried ship collides as part of its carrier. Its hull's
-- triangles go on the carrier's body at the berth's pose, tagged with the
-- berth (fixture user data is still the carrier, so every weapon and ram
-- finds it). Rebuilt only when what's aboard changes, and never while
-- the world is mid-step.
local function pose(b)
	local a = math.rad(b.heading or 0)
	return b[1] or b.x or 0, b[2] or b.y or 0, math.cos(a), math.sin(a)
end

function B.syncFixtures(e)
	local body = e.body
	if not body or body:isDestroyed() then return end
	local sig = {}
	for i, rec in pairs(e.carried or {}) do sig[#sig + 1] = i .. "=" .. tostring(rec) end
	table.sort(sig)
	sig = table.concat(sig, ",")
	if body:getWorld():isLocked() then
		if sig ~= (e.berthSig or "") or e.berthLost then e.massDirty = true end
		return
	end
	-- ships torn off their berths: each leaves a husk where it rode
	for _, lost in ipairs(e.berthLost or {}) do B.spawnHusk(lost.game, e, lost.rec, lost.berth, lost) end
	e.berthLost = nil
	if sig == (e.berthSig or "") then return end
	for _, f in ipairs(e.berthFixtures or {}) do if not f:isDestroyed() then f:destroy() end end
	e.berthFixtures, e.berthSig = {}, sig
	local T = require("src.tuning")
	for i, rec in pairs(e.carried or {}) do
		local b, hull = B.list(e.hull)[i], data.hulls[rec.hull]
		if b and hull then
			local bx, by, c, s = pose(b)
			for _, part in ipairs(hull.parts or {}) do
				if part.collide ~= false then
					for _, t in ipairs(part.tris or {}) do
						local p = {}
						for k = 1, 6, 2 do
							p[k], p[k + 1] = bx + t[k] * c - t[k + 1] * s, by + t[k] * s + t[k + 1] * c
						end
						local a2 = math.abs((p[3] - p[1]) * (p[6] - p[2]) - (p[5] - p[1]) * (p[4] - p[2]))
						if a2 > 4 then
							local f = love.physics.newFixture(body, love.physics.newPolygonShape(p), 0)
							f:setRestitution(0.35); f:setFriction(0.3)
							f:setUserData(e); f:setCategory(T.collideShip)
							e.berthFixtures[#e.berthFixtures + 1] = f
						end
					end
				end
			end
		end
	end
end

-- The husk of carried ship rec, torn off berth b of carrier e: a dead
-- ship of that hull and fit where it rode, drifting with the carrier,
-- with its hold to loot.
-- Carried ship rec thrown off berth b of carrier e as a ship of its own:
-- moving with the carrier and pushed out from its centre through the
-- berth (sideways for a berth on the spine), so it doesn't sit in the
-- cradle or get run down. dead: it dies the way any ship does (the
-- explosion, then a husk with its whole hold and surviving modules);
-- otherwise it's an unpiloted ship, drifting, that a carrier with a free
-- berth can tractor back aboard.
local PUSH = 90
function B.throwOff(game, e, rec, b, dead, source)
	if not (game and data.hulls[rec.hull]) then return end
	local bx, by = pose(b)
	local x, y = e.body:getWorldPoint(bx, by)
	local vx, vy = e.body:getLinearVelocityFromWorldPoint(x, y)
	local a = e.body:getAngle() + math.rad(b.heading or 0)
	local Ship = require("src.ship")
	local ship = Ship.new(game, { hull = rec.hull, loadout = rec.loadout, triggers = rec.triggers, hotbar = rec.hotbar, loads = rec.loads,
		cargo = rec.cargo, hold = rec.hold, armor = dead and 0 or rec.armor, color = rec.color, fuelCharge = rec.fuelCharge,
		fuelInitialized = rec.fuelInitialized, power = rec.power, x = x, y = y, angle = a, grid = rec.hold ~= nil })
	local cx, cy = e.body:getPosition()
	local ox, oy = x - cx, y - cy
	local d = math.sqrt(ox * ox + oy * oy)
	if d < 1 then ox, oy, d = math.cos(a + math.pi / 2), math.sin(a + math.pi / 2), 1 end
	-- (the death path keeps 60% of a dead ship's velocity: scaled up so
	-- the husk leaves at the carrier's speed plus the push)
	local k = dead and 1 / 0.6 or 1
	ship.body:setLinearVelocity((vx + ox / d * PUSH) * k, (vy + oy / d * PUSH) * k)
	ship.body:setAngularVelocity(e.body:getAngularVelocity())
	ship.repairOrder = rec.repairOrder
	if dead then ship.armor, ship.dead, ship.lastHitBy = 0, true, source
	else ship.unpiloted = true end
	table.insert(game.entities, ship)
	return ship
end

function B.spawnHusk(game, e, rec, b, lost)
	return B.throwOff(game, e, rec, b, true, lost and lost.source)
end

-- Carrier e is dying: every ship on its berths flies off unpiloted.
function B.release(game, e)
	for i, rec in pairs(e.carried or {}) do
		local b = B.list(e.hull)[i]
		-- (a wreck on its way to the breakers stays a wreck: src/wreck_haul.lua)
		-- (an owned ship on its way to a new station is paid for instead,
		-- src/ship_delivery.lua: thrown off too, it could be had twice)
		if b and not rec.ownedDelivery then B.throwOff(game, e, rec, b, rec.wreck ~= nil) end
	end
	e.carried = nil
end

-- Tractoring an unpiloted ship aboard: the player holds the beam on it
-- (game.lua's updatePickups starts this, updateTow steps it). It's pulled
-- slowly to the berth it fits, ignoring collisions with ships on the way
-- in, turned to the berth's heading, and clamped on when it gets there.
B.TOW_SPEED, B.CATCH = 45, 10

-- (or a whole wreck, for a salvage yard: src/wreck_haul.lua)
function B.towable(p, o, game)
	if not o or o.dead or o.removed then return nil end
	if o.kind == "husk" then
		return game and require("src.wreck_haul").whole(game, o) and B.free(p, o.hull.id) or nil
	end
	return o.unpiloted and B.free(p, o.hull.id)
end

function B.startTow(p, o, game)
	local slot = B.towable(p, o, game)
	if not slot then return false end
	o.berthTow = slot
	for _, f in ipairs(o.body:getFixtures()) do f:setMask(require("src.tuning").collideShip) end
	return true
end

function B.stopTow(o)
	if not o or o.removed or not o.body or o.body:isDestroyed() then return end
	o.berthTow = nil
	for _, f in ipairs(o.body:getFixtures()) do f:setMask() end
end

-- One step of the tow. Returns "done" once it's aboard, "lost" if the
-- berth was taken or it got away, or nil while it's still coming.
function B.stepTow(game, p, o, dt)
	local slot = o.berthTow
	local b = slot and B.list(p.hull)[slot]
	p.carried = p.carried or {}
	if not b or not B.fits(p.hull, slot, o.hull.id) or not B.clear(p, slot, o.hull.id) then B.stopTow(o) return "lost" end
	local bx, by = pose(b)
	local tx, ty = p.body:getWorldPoint(bx, by)
	local ox, oy = o.body:getPosition()
	local dx, dy = tx - ox, ty - oy
	local d = math.sqrt(dx * dx + dy * dy)
	if d > require("src.ship").tractorRange(p) * 1.3 + (p.halfLength or 0) then B.stopTow(o) return "lost" end
	local pvx, pvy = p.body:getLinearVelocityFromWorldPoint(tx, ty)
	local want = math.min(B.TOW_SPEED * require("src.ship").tractorPower(p), d * 2)
	local nx, ny = d > 0 and dx / d or 0, d > 0 and dy / d or 0
	local vx, vy = o.body:getLinearVelocity()
	local blend = math.min(1, dt * 3)
	o.body:setLinearVelocity(vx + (pvx + nx * want - vx) * blend, vy + (pvy + ny * want - vy) * blend)
	-- turn to lie along the berth
	local ta = p.body:getAngle() + math.rad(b.heading or 0)
	local da = (ta - o.body:getAngle() + math.pi) % (2 * math.pi) - math.pi
	o.body:setAngularVelocity(p.body:getAngularVelocity() + da * 2)
	if d < B.CATCH and math.abs(da) < 0.15 then
		local Ship = require("src.ship")
		local rec
		if o.kind == "husk" then
			-- a whole wreck, to sell at a salvage yard (src/wreck_haul.lua)
			local WH = require("src.wreck_haul")
			local w = WH.whole(game, o)
			if not w then B.stopTow(o) return "lost" end
			rec = WH.takeOff(game, game.universe, w)
			-- (the player's berths keep live holds, like any carried ship)
			if rec.hold then rec.hold = Hold.deserialize(rec.hold) end
			require("src.wreck_bounty").cleared(game, p, o, game:areaAt(p.body:getPosition()))
		else
			rec = Ship.record(o)
			rec.bay, rec.mooring = nil, nil
			game:remove(o)
		end
		p.carried[slot] = rec
		Ship.updateMass(p)
		return "done"
	end
end

-- A hit on carrier e at world point hx, hy: if it lands on a carried
-- ship, that ship takes it (its own armor) and the carrier doesn't.
-- A carried ship whose armor runs out is torn off its berth and lost.
-- Returns true when a carried ship took the hit.
function B.hit(game, e, amount, hx, hy, source)
	if not (e.carried and next(e.carried) and hx and e.body) then return false end
	local lx, ly = e.body:getLocalPoint(hx, hy)
	for i, rec in pairs(e.carried) do
		local b, hull = B.list(e.hull)[i], data.hulls[rec.hull]
		if b and hull and hull.shape then
			local bx, by, c, s = pose(b)
			local dx, dy = lx - bx, ly - by
			local u, v = dx * c + dy * s, -dx * s + dy * c   -- into the carried ship's frame
			local x1, y1, x2, y2 = 0, 0, 0, 0
			for k = 1, #hull.shape, 2 do
				x1, y1 = math.min(x1, hull.shape[k]), math.min(y1, hull.shape[k + 1])
				x2, y2 = math.max(x2, hull.shape[k]), math.max(y2, hull.shape[k + 1])
			end
			if u >= x1 - 3 and u <= x2 + 3 and v >= y1 - 3 and v <= y2 + 3 then
				local full = stats.compute(hull, rec.loadout or hull.loadout).armor
				rec.armor = (rec.armor or full) - amount
				if rec.armor <= 0 then
					e.carried[i] = nil
					-- its husk is spawned next step, outside the physics step
					e.berthLost = e.berthLost or {}
					table.insert(e.berthLost, { game = game, rec = rec, berth = b, source = source })
					e.massDirty = true   -- next step drops its mass and fixtures
					if game.spark then game:spark(hx, hy, 24) end
					if e.isPlayer and game.toast then game:toast(("%s ON BERTH %d DESTROYED"):format(hull.name:upper(), i), 1.6) end
				elseif game.spark then game:spark(hx, hy, 4) end
				return true
			end
		end
	end
	return false
end

-- Save and load: carried records go through the caller's ship saver.
function B.save(carried, saveShip)
	if not carried or not next(carried) then return nil end
	local out = {}
	for i, rec in pairs(carried) do out[tostring(i)] = saveShip(rec) end
	return out
end

function B.load_saved(t, loadShip)
	if not t then return nil end
	local out = {}
	for k, rec in pairs(t) do
		local r = loadShip(rec)
		if r then out[tonumber(k)] = r end
	end
	return out
end

return B
