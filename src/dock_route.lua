-- The way in to a station's door or berth, planned against the station's
-- real shape.
--
-- The old planner treated every station as a circle: go round it at hull
-- radius + a margin, then straight in along the door's axis or the berth's
-- heading. That only holds for a convex hull with everything on the
-- outside. Providence (Providence) is a horseshoe with its berths round the
-- inside of the bay: the circle put the approach point out past the far
-- wall, the straight in ran through the hull, the beam's own path check
-- refused it every time, and local avoidance pushed the ship back off the
-- wall it was told to fly through. Ships sat a few hundred px off the pad
-- jiggling for ever, and the queue held everyone else behind them.
--
-- Here a station gets an occupancy grid in its own frame (built once per
-- station and ship size from its fixtures), a path is found over it with
-- A*, pulled taut, and ends with the last straight onto the pad or the
-- door, which must itself be clear. A berth with no clear straight has no
-- way in and is not offered to NPCs (tests check every layout has none).
local R = {}
local sqrt, max, min, floor, huge = math.sqrt, math.max, math.min, math.floor, math.huge

R.cell = 80          -- grid cell size (px)
R.pad = 1400         -- how far the grid reaches past the hull
R.margin = 50        -- clearance kept from the hull beyond the ship's own reach
R.bucket = 40        -- clearances are rounded up to this, to share grids
R.roomy = 400        -- room beyond a ship's own clearance that counts as open space
R.tightCost = 3      -- extra cost per cell of flying through a hemmed-in cell (0..1 tight)

-- Distance from a point to a convex polygon (0 inside).
local function polyDistance(poly, x, y)
	local inside, best = true, huge
	local n = #poly
	for i = 1, n, 2 do
		local ax, ay = poly[i], poly[i + 1]
		local bx, by = poly[(i + 1) % n + 1], poly[(i + 2) % n + 1]
		local ex, ey = bx - ax, by - ay
		-- Box2D polygons wind counter-clockwise: inside is left of every edge
		if ex * (y - ay) - ey * (x - ax) < 0 then inside = false end
		local l2 = max(1e-9, ex * ex + ey * ey)
		local f = max(0, min(1, ((x - ax) * ex + (y - ay) * ey) / l2))
		local dx, dy = ax + ex * f - x, ay + ey * f - y
		best = min(best, dx * dx + dy * dy)
	end
	return inside and 0 or sqrt(best)
end

-- The station's solid shapes in its own frame, with bounding boxes.
local function shapes(st)
	if st.routeShapes then return st.routeShapes end
	local list = { x1 = 0, y1 = 0, x2 = 0, y2 = 0 }
	for _, f in ipairs(st.body:getFixtures()) do
		local shape = f:getShape()
		if not f:isSensor() then
			local poly
			if shape:getType() == "polygon" then poly = { shape:getPoints() }
			elseif shape:getType() == "circle" then
				local cx, cy = shape:getPoint()
				local r = shape:getRadius()
				poly = {}
				for k = 0, 7 do
					local a = k * math.pi / 4
					-- (the octagon round the circle, so it is never smaller)
					poly[#poly + 1], poly[#poly + 2] = cx + math.cos(a) * r * 1.09, cy + math.sin(a) * r * 1.09
				end
			end
			if poly then
				local b = { poly = poly, x1 = huge, y1 = huge, x2 = -huge, y2 = -huge }
				for i = 1, #poly, 2 do
					b.x1, b.x2 = min(b.x1, poly[i]), max(b.x2, poly[i])
					b.y1, b.y2 = min(b.y1, poly[i + 1]), max(b.y2, poly[i + 1])
				end
				list[#list + 1] = b
				list.x1, list.y1 = min(list.x1, b.x1), min(list.y1, b.y1)
				list.x2, list.y2 = max(list.x2, b.x2), max(list.y2, b.y2)
			end
		end
	end
	-- Rotors turn on bodies of their own, so the loop above never saw them:
	-- Ceres Dock's whole wheel (960 px across the core) is one, and routes
	-- round the "real shape" ran straight through it while local avoidance
	-- left the station to them. Take each as the disc it sweeps, unless it
	-- sweeps over a berth or the dock (a crane swinging over the pads is
	-- meant to be docked under, as are MACK Industrial Works' cranes).
	for _, r in ipairs(st.rotors or {}) do
		local reach = 0
		for _, f in ipairs(r.body:getFixtures()) do
			if not f:isSensor() then
				local shape = f:getShape()
				if shape:getType() == "circle" then
					local cx, cy = shape:getPoint()
					reach = max(reach, sqrt(cx * cx + cy * cy) + shape:getRadius())
				elseif shape:getType() == "polygon" then
					local pts = { shape:getPoints() }
					for i = 1, #pts, 2 do reach = max(reach, sqrt(pts[i] ^ 2 + pts[i + 1] ^ 2)) end
				end
			end
		end
		local over = false
		local def = st.def or {}
		for _, b in ipairs(def.berths or {}) do
			if (b.x - r.x) ^ 2 + (b.y - r.y) ^ 2 < (reach + 200) ^ 2 then over = true end
		end
		for _, d in ipairs(st.docks or { st.dock }) do
			local cx, cy, a = d.xc or 0, d.yc or 0, d.a or 0
			for _, along in ipairs({ 0, d.x1 or 0, d.x2 or 0 }) do
				-- (the dock's frame, as docking.lua's dockWorld: along its
				-- axis, shifted xc along and yc across, then turned by a)
				local rx, ry = along + cx, cy
				local px, py = rx * math.cos(a) - ry * math.sin(a), rx * math.sin(a) + ry * math.cos(a)
				if (px - r.x) ^ 2 + (py - r.y) ^ 2 < reach * reach then over = true end
			end
		end
		if reach > 0 and not over then
			local poly, rr = {}, reach * 1.03
			for k = 0, 15 do
				local a = k * math.pi / 8
				poly[#poly + 1], poly[#poly + 2] = r.x + math.cos(a) * rr, r.y + math.sin(a) * rr
			end
			local b = { poly = poly, x1 = r.x - rr, y1 = r.y - rr, x2 = r.x + rr, y2 = r.y + rr }
			list[#list + 1] = b
			list.x1, list.y1 = min(list.x1, b.x1), min(list.y1, b.y1)
			list.x2, list.y2 = max(list.x2, b.x2), max(list.y2, b.y2)
		end
	end
	st.routeShapes = list
	return list
end

-- Clearance from (x, y) to the nearest solid part, capped at `cap`.
local function clearance(list, x, y, cap)
	local best = cap
	for _, b in ipairs(list) do
		if x > b.x1 - best and x < b.x2 + best and y > b.y1 - best and y < b.y2 + best then
			best = min(best, polyDistance(b.poly, x, y))
			if best <= 0 then return 0 end
		end
	end
	return best
end
R.clearance = function(st, x, y, cap) return clearance(shapes(st), x, y, cap or huge) end

-- The occupancy grid for ships needing `radius` of room, in the station's
-- frame: grid.free[i] for cell i.
local function grid(st, radius)
	radius = math.ceil(radius / R.bucket) * R.bucket
	st.routeGrids = st.routeGrids or {}
	local g = st.routeGrids[radius]
	if g then return g end
	local list = shapes(st)
	local c = R.cell
	local x0, y0 = list.x1 - R.pad, list.y1 - R.pad
	local w = math.ceil((list.x2 - list.x1 + 2 * R.pad) / c)
	local h = math.ceil((list.y2 - list.y1 + 2 * R.pad) / c)
	g = { x0 = x0, y0 = y0, w = w, h = h, radius = radius, free = {}, tight = {}, list = list }
	for j = 0, h - 1 do
		for i = 0, w - 1 do
			local x, y = x0 + (i + .5) * c, y0 + (j + .5) * c
			local room = clearance(list, x, y, radius + R.roomy + 1)
			g.free[j * w + i] = room > radius
			-- how hemmed in the cell is (0: open space): paths keep to the
			-- middle of a gap rather than skimming the wall, where a ship
			-- must crawl (AI.stationSpeedCap) and a nudge puts it on the hull
			g.tight[j * w + i] = max(0, 1 - (room - radius) / R.roomy)
		end
	end
	st.routeGrids[radius] = g
	return g
end

local function cellOf(g, x, y)
	local i, j = floor((x - g.x0) / R.cell), floor((y - g.y0) / R.cell)
	if i < 0 or j < 0 or i >= g.w or j >= g.h then return nil, i, j end
	return j * g.w + i, i, j
end
local function centre(g, k)
	local i, j = k % g.w, floor(k / g.w)
	return g.x0 + (i + .5) * R.cell, g.y0 + (j + .5) * R.cell
end

-- Clear for this ship all the way from a to b (checked against the real
-- shapes, not the grid, so a pulled-taut corner keeps its room).
-- fromShip: a starts at the ship itself, which may already be nearer the
-- hull than `room` (just off a berth, nudged by traffic). Then a way that
-- never takes it nearer than it already is counts as clear: otherwise
-- nothing was in sight from there, and the ship turned back for the nearest
-- roomy spot behind it and dithered.
local function lineClear(g, ax, ay, bx, by, room, fromShip, grow)
	-- From the ship the room it has now is enough. Passing a station
	-- (grow), that room grows back to the full room as the line gets away:
	-- a line out of a tight spot passes and one further in fails. (A flat
	-- "the room it has now" went negative for a ship already scraping the
	-- hull, every line passed, the station was ignored and police on a
	-- sweep rammed it.) A docking ship's look-ahead keeps the flat rule:
	-- its last straight runs close to the hull on purpose.
	local start = fromShip and clearance(g.list, ax, ay, room + 1) - 5
	local len = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
	local n = max(1, math.ceil(len / (R.cell * .5)))
	for k = 0, n do
		local f = k / n
		local need = room
		if start and start < room then need = grow and min(room, start + len * f) or start end
		if clearance(g.list, ax + (bx - ax) * f, ay + (by - ay) * f, room + 1) <= need then return false end
	end
	return true
end
R.lineClear = function(st, radius, ax, ay, bx, by) return lineClear(grid(st, radius), ax, ay, bx, by, radius) end

-- Binary heap on f.
local function push(heap, k, f)
	heap[#heap + 1] = { k, f }
	local i = #heap
	while i > 1 do
		local p = floor(i / 2)
		if heap[p][2] <= heap[i][2] then break end
		heap[p], heap[i] = heap[i], heap[p]
		i = p
	end
end
local function pop(heap)
	local top = heap[1]
	local last = table.remove(heap)
	if #heap > 0 then
		heap[1] = last
		local i = 1
		while true do
			local l, r, s = 2 * i, 2 * i + 1, i
			if heap[l] and heap[l][2] < heap[s][2] then s = l end
			if heap[r] and heap[r][2] < heap[s][2] then s = r end
			if s == i then break end
			heap[s], heap[i] = heap[i], heap[s]
			i = s
		end
	end
	return top[1]
end

-- The nearest free cell to (x, y), searching outward.
local function nearestFree(g, x, y)
	local k, i, j = cellOf(g, x, y)
	if k and g.free[k] then return k end
	i, j = max(0, min(g.w - 1, i)), max(0, min(g.h - 1, j))
	for ring = 0, max(g.w, g.h) do
		local best, bd
		for dj = -ring, ring do
			for di = -ring, ring do
				if max(math.abs(di), math.abs(dj)) == ring then
					local ii, jj = i + di, j + dj
					if ii >= 0 and jj >= 0 and ii < g.w and jj < g.h and g.free[jj * g.w + ii] then
						local cx, cy = centre(g, jj * g.w + ii)
						local d = (cx - x) ^ 2 + (cy - y) ^ 2
						if not bd or d < bd then best, bd = jj * g.w + ii, d end
					end
				end
			end
		end
		if best then return best end
	end
end

local steps = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

-- A* from cell a to cell b; a list of cells, or nil.
local function astar(g, a, b)
	if a == b then return { a } end
	local bx, by = centre(g, b)
	local cost, from, closed, heap = { [a] = 0 }, {}, {}, {}
	push(heap, a, 0)
	while #heap > 0 do
		local k = pop(heap)
		if k == b then
			local out = { b }
			while from[k] do k = from[k]; table.insert(out, 1, k) end
			return out
		end
		if not closed[k] then
			closed[k] = true
			local i, j = k % g.w, floor(k / g.w)
			for _, s in ipairs(steps) do
				local ii, jj = i + s[1], j + s[2]
				local n = jj * g.w + ii
				-- (a diagonal step needs both sides open, or it cuts a corner)
				if ii >= 0 and jj >= 0 and ii < g.w and jj < g.h and g.free[n] and not closed[n]
					and (s[1] == 0 or s[2] == 0 or g.free[j * g.w + ii] and g.free[jj * g.w + i]) then
					local c = cost[k] + ((s[1] ~= 0 and s[2] ~= 0) and 1.4142 or 1) * (1 + R.tightCost * g.tight[n])
					if not cost[n] or c < cost[n] then
						cost[n], from[n] = c, k
						local nx, ny = centre(g, n)
						push(heap, n, c + sqrt((nx - bx) ^ 2 + (ny - by) ^ 2) / R.cell)
					end
				end
			end
		end
	end
end

-- The last straight: from the point F out along (ux, uy) to the end E. F is
-- a point with room for the whole ship, `least` out from E if it can be
-- (a run to line up on), nearer if that's all the room there is (a berth
-- across a narrow channel), and the straight F-E is clear for the ship's
-- width. nil: no way in from this side.
function R.final(st, radius, width, ex, ey, ux, uy, least, shortest)
	local g = grid(st, radius)
	local function try(out)
		local fx, fy = ex + ux * out, ey + uy * out
		if clearance(g.list, fx, fy, radius + 1) > radius and lineClear(g, ex, ey, fx, fy, width) then return fx, fy end
	end
	for out = least, least + 1400, R.cell * .5 do
		local fx, fy = ex + ux * out, ey + uy * out
		if clearance(g.list, fx, fy, radius + 1) > radius then
			if lineClear(g, ex, ey, fx, fy, width) then return fx, fy end
			break
		end
	end
	for out = least - R.cell * .5, shortest or least, -R.cell * .5 do
		local fx, fy = try(out)
		if fx then return fx, fy end
	end
end

-- A path in the station's frame from (sx, sy) to the final point (fx, fy)
-- then on to the end (ex, ey). Returns a list of {x, y}, the index where
-- the final straight starts, or nil when there is no way.
function R.path(st, radius, width, sx, sy, fx, fy, ex, ey)
	local g = grid(st, radius)
	-- already on the final straight (a replan midway in): just keep going
	local lx, ly = fx - ex, fy - ey
	local l2 = lx * lx + ly * ly
	local along = ((sx - ex) * lx + (sy - ey) * ly) / max(1e-6, l2)
	local across = math.abs((sx - ex) * ly - (sy - ey) * lx) / sqrt(max(1e-6, l2))
	if along >= -0.05 and along <= 1.05 and across < width + 120 and lineClear(g, sx, sy, ex, ey, width) then
		return { { sx, sy }, { ex, ey } }, 1
	end
	local pts = { { sx, sy } }
	local start = cellOf(g, sx, sy)
	local a = start and g.free[start] and start or nearestFree(g, sx, sy)
	if not a then return nil end
	local b = cellOf(g, fx, fy)
	local goalCell = b and g.free[b] and b or nearestFree(g, fx, fy)
	local cells = astar(g, a, goalCell)
	if not cells then return nil end
	if a ~= start then
		-- (pressed against the hull or out in a bay: first out to open space)
		local cx, cy = centre(g, a)
		pts[#pts + 1] = { cx, cy }
	end
	-- pull the cell chain taut: from each kept point, the furthest one in sight
	local chain = {}
	for _, k in ipairs(cells) do local x, y = centre(g, k); chain[#chain + 1] = { x, y } end
	chain[#chain + 1] = { fx, fy }
	local from = pts[#pts]
	local i = 1
	while i <= #chain do
		local j = #chain
		while j > i and not lineClear(g, from[1], from[2], chain[j][1], chain[j][2], g.radius) do j = j - 1 end
		from = chain[j]
		pts[#pts + 1] = from
		i = j + 1
	end
	local finalIndex = #pts
	pts[#pts + 1] = { ex, ey }
	return pts, finalIndex
end

-- Going past or away from a station (not docking): from (sx, sy) towards
-- (tx, ty), both in the station's frame, the point to make for now. The
-- straight is taken where it's clear; otherwise a path round the real shape
-- out to where the straight leaves the station's reach (`out` from its
-- centre). nil: the straight is clear, nothing to do.
function R.around(st, radius, sx, sy, tx, ty, out)
	local g = grid(st, radius)
	-- clip the leg to the station's reach: past it there's nothing to hit
	local dx, dy = tx - sx, ty - sy
	local len = sqrt(dx * dx + dy * dy)
	if len < 1 then return nil end
	local ux, uy = dx / len, dy / len
	local b = sx * ux + sy * uy
	local c = sx * sx + sy * sy - out * out
	local exit = len
	if c < 0 then exit = min(len, -b + sqrt(b * b - c)) end
	local gx, gy = sx + ux * exit, sy + uy * exit
	if lineClear(g, sx, sy, gx, gy, radius, true, true) then return nil end
	local a = cellOf(g, sx, sy)
	a = a and g.free[a] and a or nearestFree(g, sx, sy)
	local goal = nearestFree(g, gx, gy)
	local cells = a and goal and astar(g, a, goal)
	if not cells then return nil end
	-- the furthest point along the way still in a straight line from here
	local bx, by = centre(g, cells[1])
	for i = #cells, 1, -1 do
		local cx, cy = centre(g, cells[i])
		if lineClear(g, sx, sy, cx, cy, radius, true, true) then bx, by = cx, cy; break end
	end
	return bx, by
end

-- How far it is to fly from (sx, sy) to each grid cell, round the station's
-- shape (one Dijkstra over the grid). Returns a function giving the cost to
-- a point in the station's frame, in px (nil: no way there).
function R.distances(st, radius, sx, sy)
	local g = grid(st, radius)
	local a = cellOf(g, sx, sy)
	a = a and g.free[a] and a or nearestFree(g, sx, sy)
	local cost, heap = {}, {}
	if a then cost[a] = 0; push(heap, a, 0) end
	local done = {}
	while #heap > 0 do
		local k = pop(heap)
		if not done[k] then
			done[k] = true
			local i, j = k % g.w, floor(k / g.w)
			for _, s in ipairs(steps) do
				local ii, jj = i + s[1], j + s[2]
				local n = jj * g.w + ii
				if ii >= 0 and jj >= 0 and ii < g.w and jj < g.h and g.free[n] and not done[n]
					and (s[1] == 0 or s[2] == 0 or g.free[j * g.w + ii] and g.free[jj * g.w + i]) then
					local c = cost[k] + ((s[1] ~= 0 and s[2] ~= 0) and 1.4142 or 1)
					if not cost[n] or c < cost[n] then cost[n] = c; push(heap, n, c) end
				end
			end
		end
	end
	return function(x, y)
		local k = nearestFree(g, x, y)
		return k and cost[k] and cost[k] * R.cell
	end
end

-- Is the straight from a to b clear for a ship needing `radius` (station
-- frame)? Used to keep the steering's look-ahead from cutting a corner.
function R.sight(st, radius, ax, ay, bx, by)
	return lineClear(grid(st, radius), ax, ay, bx, by, radius, true)
end

return R
