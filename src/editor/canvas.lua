--[[
	The Shipyard's drawing canvas: the view (pan and zoom), the grid, the
	design's parts, and the mouse tools that draw and edit them.

	Ship space has the nose along +x, like data/hulls.lua. Every function
	takes the editor state E (src/editor/init.lua).
]]

local HullShape = require("src.hullshape")
local data = require("src.data")

local Canvas = {}

local lg = love.graphics
local abs, floor, max, min, sqrt = math.abs, math.floor, math.max, math.min, math.sqrt

local VERTEX_PX = 8      -- how close the mouse has to be to grab a vertex
local EDGE_PX = 6        -- or an edge, to insert a point on it
local SLOT_PX = 7        -- radius of a slot's hardpoint marker

local SLOT_COLORS = require("src.hud").SLOT_COLOR
Canvas.SLOT_COLORS = SLOT_COLORS

-- The placed slot under a screen point.
function Canvas.slotAt(E, sx, sy)
	for i, slot in ipairs(E.design.slots or {}) do
		if slot.x then
			local x, y = Canvas.toScreen(E, slot.x, slot.y or 0)
			if (x - sx) ^ 2 + (y - sy) ^ 2 <= (SLOT_PX + 3) ^ 2 then return i end
		end
	end
	return nil
end

-- View transform ----------------------------------------------------------

function Canvas.toScreen(E, x, y)
	local v = E.view
	return lg.getWidth() / 2 + (x - v.x) * v.zoom, lg.getHeight() / 2 + (y - v.y) * v.zoom
end

function Canvas.toWorld(E, sx, sy)
	local v = E.view
	return (sx - lg.getWidth() / 2) / v.zoom + v.x, (sy - lg.getHeight() / 2) / v.zoom + v.y
end

function Canvas.snap(E, x, y)
	if not E.snap or love.keyboard.isDown("lalt", "ralt") then return floor(x + 0.5), floor(y + 0.5) end
	-- the grid as drawn: zoomed out, its lines double up until they're
	-- far enough apart to see, and snapping follows what you see
	local g = E.grid
	while g * E.view.zoom < 6 do g = g * 2 end
	return floor(x / g + 0.5) * g, floor(y / g + 0.5) * g
end

function Canvas.zoomAt(E, sx, sy, factor)
	local wx, wy = Canvas.toWorld(E, sx, sy)
	E.view.zoom = max(0.1, min(40, E.view.zoom * factor))
	local nx, ny = Canvas.toWorld(E, sx, sy)
	E.view.x, E.view.y = E.view.x + wx - nx, E.view.y + wy - ny
end

-- Geometry ----------------------------------------------------------------

local function inside(shape, x, y)
	local hit = false
	local n = #shape
	local jx, jy = shape[n - 1], shape[n]
	for k = 1, n, 2 do
		local ix, iy = shape[k], shape[k + 1]
		if (iy > y) ~= (jy > y) and x < (jx - ix) * (y - iy) / (jy - iy) + ix then hit = not hit end
		jx, jy = ix, iy
	end
	return hit
end
Canvas.inside = inside

local function segDist(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / l2)) or 0
	local qx, qy = ax + dx * t, ay + dy * t
	return sqrt((px - qx) ^ 2 + (py - qy) ^ 2)
end

-- The mirror image of an outline across the axis, winding kept.
function Canvas.reflected(shape)
	local out = {}
	for k = #shape - 1, 1, -2 do
		table.insert(out, shape[k]); table.insert(out, -shape[k + 1])
	end
	return out
end

function Canvas.area(shape)
	local a = 0
	local n = #shape
	for k = 1, n, 2 do
		local j = (k + 2 > n) and 1 or k + 2
		a = a + shape[k] * shape[j + 1] - shape[j] * shape[k + 1]
	end
	return abs(a) / 2
end

function Canvas.centre(shape)
	local cx, cy, n = 0, 0, #shape / 2
	for k = 1, #shape, 2 do cx, cy = cx + shape[k], cy + shape[k + 1] end
	return cx / n, cy / n
end

-- Which part is under a world point (topmost first), skipping hidden and
-- locked ones. Mirror twins count as their part.
function Canvas.partAt(E, x, y)
	local parts = E.design.parts
	for i = #parts, 1, -1 do
		local p = parts[i]
		if not p.hidden and not p.locked then
			if p.modelFace then return require('src.icon_model').pick(parts,x,y) end
			if inside(p.shape, x, y) then return i end
			if p.mirror and inside(Canvas.reflected(p.shape), x, y) then return i end
		end
	end
	return nil
end

-- The vertex of the selected part near a screen point (index of its x).
function Canvas.vertexAt(E, sx, sy)
	local p = E.sel and E.design.parts[E.sel]
	if not p or p.locked then return nil end
	local s = p.shape
	for k = 1, #s, 2 do
		local vx, vy = Canvas.toScreen(E, s[k], s[k + 1])
		if abs(vx - sx) <= VERTEX_PX and abs(vy - sy) <= VERTEX_PX then return k end
	end
	return nil
end

-- The edge of the selected part near a screen point: the index of the
-- vertex it starts at.
function Canvas.edgeAt(E, sx, sy)
	local p = E.sel and E.design.parts[E.sel]
	if not p or p.locked then return nil end
	local s = p.shape
	local n = #s
	for k = 1, n, 2 do
		local j = (k + 2 > n) and 1 or k + 2
		local ax, ay = Canvas.toScreen(E, s[k], s[k + 1])
		local bx, by = Canvas.toScreen(E, s[j], s[j + 1])
		if segDist(sx, sy, ax, ay, bx, by) <= EDGE_PX then return k end
	end
	return nil
end

-- The light near a screen point: part index and light index.
-- The nearest one within LIGHT_PX, so a tight row is still pickable.
local LIGHT_PX = 10
function Canvas.lightAt(E, sx, sy, radius)
	local parts = E.design.parts
	local best, bi, bj = (radius or LIGHT_PX) ^ 2, nil, nil
	for i = #parts, 1, -1 do
		local p = parts[i]
		if not p.hidden and not p.locked then
			for j, l in ipairs(p.lights or {}) do
				local x, y = Canvas.toScreen(E, l.x, l.y)
				local d = (x - sx) ^ 2 + (y - sy) ^ 2
				if d <= best then best, bi, bj = d, i, j end
			end
		end
	end
	return bi, bj
end

-- Remove every light within `radius` screen px of a point (the eraser).
function Canvas.eraseLights(E, sx, sy, radius)
	local gone = false
	for _, p in ipairs(E.design.parts) do
		if p.lights and not p.hidden and not p.locked then
			for j = #p.lights, 1, -1 do
				local x, y = Canvas.toScreen(E, p.lights[j].x, p.lights[j].y)
				if (x - sx) ^ 2 + (y - sy) ^ 2 <= radius ^ 2 then table.remove(p.lights, j); gone = true end
			end
			if #p.lights == 0 then p.lights = nil end
		end
	end
	if gone then E.lsel = nil end
	return gone
end

-- The berth under a screen point (stations): within its pad, or 10 px of
-- its centre when zoomed out.
function Canvas.berthAt(E, sx, sy)
	local best, bd
	for i, b in ipairs(E.design.berths or {}) do
		local bx, by = Canvas.toScreen(E, b.x, b.y)
		local d = sqrt((bx - sx) ^ 2 + (by - sy) ^ 2)
		local reach = max(10, (b.size or b.maxLength or 80) * 0.5 * E.view.zoom)
		if d <= reach and (not bd or d < bd) then best, bd = i, d end
	end
	return best
end

-- The turret under a screen point (stations).
function Canvas.turretAt(E, sx, sy)
	local best, bd
	for i, t in ipairs(E.design.turrets or {}) do
		local tx, ty = Canvas.toScreen(E, t.x, t.y)
		local d = sqrt((tx - sx) ^ 2 + (ty - sy) ^ 2)
		if d <= 10 and (not bd or d < bd) then best, bd = i, d end
	end
	return best
end

-- Heading (whole degrees) from a berth's spot toward a point; with no
-- drag, out from the station's centre.
local function berthHeading(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	if dx * dx + dy * dy < 16 then dx, dy = x1, y1 end
	if dx == 0 and dy == 0 then return 0 end
	return floor(math.deg(math.atan2(dy, dx)) + 0.5) % 360
end

-- A new light like the light tool's settings.
-- The window pane the Lights tool makes: width and height in px, sized
-- for the design (station panes are big, a ship's are a pixel or two).
function Canvas.paneSize(E)
	local ship = E.design.kind ~= "station"
	return E.paneW or (ship and 2 or 18), E.paneH or (ship and 1.5 or 12)
end

-- A placed light takes the Lights tool's settings: kind, size, and a
-- colour from the chosen palette (auto leaves it to the game's default).
local function newLight(E, x, y)
	local l = { x = x, y = y, kind = E.lightKind }
	if E.lightKind == "strobe" then l.rate, l.phase = 1, 0 end
	if l.kind == "window" then
		l.w, l.h = Canvas.paneSize(E)
	elseif E.lightSize then
		l.size = E.lightSize
	end
	local pal = Canvas.WINDOW_PALETTES and Canvas.WINDOW_PALETTES[E.windowPalette or "auto"]
	if pal then local c = pal[love.math.random(#pal)]; l.color = { c[1], c[2], c[3] } end
	return l
end

-- Mouse tools ---------------------------------------------------------------

local function pressed(E, sx, sy, button)
 if E.design.kind=='icon' then
  E.sel=nil;E.vsel=nil;E.drawing=nil;E.tool='solid'
  if button==2 or button==3 then E.drag={kind='pan',sx=sx,sy=sy,vx=E.view.x,vy=E.view.y};return end
  if button~=1 then return end
  local x,y=Canvas.toWorld(E,sx,sy);local i=require('src.icon_model').pick(E.design.parts,x,y)
  E.boxSel=i and E.design.parts[i].box or nil;E.faceSel=nil
  if i then E.drag={kind='solid',i=E.boxSel,lx=x,ly=y,pushed=false} end
  return
 end
	local wx, wy = Canvas.toWorld(E, sx, sy)
	if button == 2 and E.tool == "draw" and E.drawing then
		-- right click while drawing takes the last point back
		table.remove(E.drawing); table.remove(E.drawing)
		if #E.drawing == 0 then E.drawing = nil end
		return
	end
	if button == 2 and E.tool == "light" then
		-- right drag with the light tool erases lights under the cursor
		E.pushUndo()
		E.drag = { kind = "erase" }
		Canvas.eraseLights(E, sx, sy, E.eraseRadius)
		return
	end
	if button == 2 and E.tool == "turret" then
		local i = Canvas.turretAt(E, sx, sy)
		if i then
			E.pushUndo()
			table.remove(E.design.turrets, i)
			if #E.design.turrets == 0 then E.design.turrets = nil end
			E.tsel = nil
			return
		end
	end
	if E.tool == "muzzle" and (button == 1 or button == 2) then
		local m = E.design.muzzles or {}
		E.design.muzzles = m
		if button == 2 then
			local best, bd = nil, 12
			for i, q in ipairs(m) do
				local qx, qy = Canvas.toScreen(E, q[1], q[2])
				local d = math.sqrt((qx - sx) ^ 2 + (qy - sy) ^ 2)
				if d < bd then best, bd = i, d end
			end
			if best then E.pushUndo(); table.remove(m, best) end
			return
		end
		local px, py = Canvas.snap(E, wx, wy)
		E.pushUndo()
		table.insert(m, { px, py })
		return
	end
	if button == 2 and E.tool == "berth" then
		local i = Canvas.berthAt(E, sx, sy)
		if i then
			E.pushUndo()
			table.remove(E.design.berths, i)
			if #E.design.berths == 0 then E.design.berths = nil end
			E.bsel = nil
			return
		end
	end
	if button == 2 or button == 3 then
		E.drag = { kind = "pan", sx = sx, sy = sy, vx = E.view.x, vy = E.view.y }
		return
	end
	if button ~= 1 then return end
	local now = love.timer.getTime()
	local double = E.lastClick and now - E.lastClick.t < 0.3 and abs(E.lastClick.x - sx) < 6 and abs(E.lastClick.y - sy) < 6
	E.lastClick = { t = now, x = sx, y = sy }

	if E.tool == "draw" then
		local px, py = Canvas.snap(E, wx, wy)
		local d = E.drawing
		if d and #d >= 6 then
			local fx, fy = Canvas.toScreen(E, d[1], d[2])
			if abs(fx - sx) <= VERTEX_PX and abs(fy - sy) <= VERTEX_PX then
				E.finishDrawing()
				return
			end
		end
		E.drawing = E.drawing or {}
		table.insert(E.drawing, px); table.insert(E.drawing, py)
		return
	end

	if E.tool == "light" then
		local px, py = Canvas.snap(E, wx, wy)
		-- the part under the click; on a mirror twin, place on its source
		-- part at the reflected spot (the twin gets the mirror image)
		local parts, hit, flip = E.design.parts, nil, false
		for i = #parts, 1, -1 do
			local p = parts[i]
			if not p.hidden and not p.locked then
				if inside(p.shape, px, py) then hit = i break end
				if p.mirror and inside(Canvas.reflected(p.shape), px, py) then hit, flip = i, true break end
			end
		end
		if not hit then E.say("Lights go on a part: click on one") return end
		E.drag = { kind = "lights", part = hit, flip = flip, x1 = px, y1 = py, x2 = px, y2 = py }
		return
	end

	if E.tool == "turret" then
		local px, py = Canvas.snap(E, wx, wy)
		E.pushUndo()
		E.design.turrets = E.design.turrets or {}
		local t = { x = px, y = py, module = E.turretModule }
		local m = data.modules[t.module]
		if m and m.family == "bay" then t.heading = berthHeading(px, py, px, py) end
		table.insert(E.design.turrets, t)
		E.tsel, E.bsel = #E.design.turrets, nil
		return
	end

	if E.tool == "pivot" then
		local r = E.rotorSel and E.design.rotors and E.design.rotors[E.rotorSel]
		if not r then E.say("Pick a rotor in the tool panel first") return end
		local px, py = Canvas.snap(E, wx, wy)
		E.pushUndo()
		r.x, r.y = px, py
		return
	end

	if E.tool == "berth" then
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "berth", x1 = px, y1 = py, x2 = px, y2 = py }
		return
	end

	if E.tool == "rect" then
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "rect", x1 = px, y1 = py, x2 = px, y2 = py }
		return
	end

	-- select tool: a vertex of the selected part, an edge (double click
	-- inserts a point), a part, or nothing
	local ti = Canvas.turretAt(E, sx, sy)
	if ti then
		E.tsel, E.bsel, E.lsel, E.vsel = ti, nil, nil, nil
		local t = E.design.turrets[ti]
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "turretmove", i = ti, ox = t.x - px, oy = t.y - py, pushed = false }
		return
	end
	E.tsel = nil
	local bi = Canvas.berthAt(E, sx, sy)
	if bi then
		E.bsel, E.lsel, E.vsel = bi, nil, nil
		local b = E.design.berths[bi]
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "berthmove", i = bi, ox = b.x - px, oy = b.y - py, pushed = false }
		return
	end
	E.bsel = nil
	local shift = love.keyboard.isDown("lshift", "rshift")
	local li, lj = Canvas.lightAt(E, sx, sy)
	if li then
		E.lmulti = E.lmulti or {}
		local key = li .. ":" .. lj
		if shift then
			-- shift-click adds the light to the selection, or takes it out
			if E.sel == li and E.lsel == lj then
				local k, v = next(E.lmulti)
				if k then E.lmulti[k] = nil; E.sel, E.lsel = v[1], v[2] else E.lsel = nil end
			elseif E.lmulti[key] then E.lmulti[key] = nil
			else
				if E.sel and E.lsel then E.lmulti[E.sel .. ":" .. E.lsel] = { E.sel, E.lsel } end
				E.sel, E.lsel = li, lj
			end
			E.vsel = nil
			return
		end
		-- clicking a light already in the selection keeps the group to drag it
		if not (E.lmulti[key] or (E.sel == li and E.lsel == lj)) then E.lmulti = {} end
		if E.lmulti[key] then E.lmulti[key] = nil; if E.lsel then E.lmulti[E.sel .. ":" .. E.lsel] = { E.sel, E.lsel } end end
		E.sel, E.vsel, E.lsel, E.vmulti = li, nil, lj, {}
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "light", lx = px, ly = py, pushed = false }
		return
	end
	if not shift then E.lsel, E.lmulti = nil, {} end
	local si = E.showSlots ~= false and Canvas.slotAt(E, sx, sy)
	if si then
		E.slotSel = si
		E.drag = { kind = "slot", i = si, pushed = false }
		return
	end
	local k = Canvas.vertexAt(E, sx, sy)
	if k then
		E.vmulti = E.vmulti or {}
		if shift then
			-- shift-click adds the point to the selection, or takes it out
			if E.vsel == k then E.vsel = next(E.vmulti); if E.vsel then E.vmulti[E.vsel] = nil end
			elseif E.vmulti[k] then E.vmulti[k] = nil
			else if E.vsel then E.vmulti[E.vsel] = true end; E.vsel = k end
			return
		end
		if not (E.vmulti[k] or E.vsel == k) then E.vmulti = {} end
		if E.vmulti[k] then E.vmulti[k] = nil; if E.vsel then E.vmulti[E.vsel] = true end end
		E.vsel = k
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "vertex", lx = px, ly = py, pushed = false }
		return
	end
	if double then
		local e = Canvas.edgeAt(E, sx, sy)
		if e then
			E.pushUndo()
			local px, py = Canvas.snap(E, wx, wy)
			local s = E.design.parts[E.sel].shape
			table.insert(s, e + 2, py)
			table.insert(s, e + 2, px)
			E.vsel = e + 2
			E.drag = { kind = "vertex", k = e + 2, pushed = true }
			return
		end
	end
	local i = Canvas.partAt(E, wx, wy)
	E.vsel = nil
	local shift = love.keyboard.isDown("lshift", "rshift")
	E.multi = E.multi or {}
	if i and shift and not E.design.parts[i].fromBox then
		-- shift-click adds a part to the selection, or takes it out
		if i == E.sel then
			E.sel = next(E.multi); if E.sel then E.multi[E.sel] = nil end
		elseif E.multi[i] then E.multi[i] = nil
		else
			if E.sel then E.multi[E.sel] = true end
			E.sel = i
		end
	elseif i and E.design.parts[i].fromBox then
		-- a box face: pick its box (the numbers are in the Boxes list); Delete hides the face
		local q = E.design.parts[i]
		E.sel, E.multi, E.boxSel, E.faceSel = nil, {}, q.box, q.face
	elseif i then
		E.boxSel, E.faceSel = nil, nil
		-- clicking inside the selection keeps it, to drag the group
		if i ~= E.sel and not E.multi[i] then E.multi = {} end
		if E.multi[i] then E.multi[i] = nil; E.multi[E.sel] = true end
		E.sel = i
		local px, py = Canvas.snap(E, wx, wy)
		E.drag = { kind = "part", lx = px, ly = py, pushed = false }
	else
		-- empty space: drag a box to select every part inside it
		E.boxSel, E.faceSel = nil, nil
		-- what the box takes: parts, lights, or the selected part's points
		local mode = E.boxMode or "parts"
		if mode == "points" and not E.sel then mode = "parts" end
		if not shift then
			if mode == "parts" then E.sel, E.multi = nil, {} end
			E.lsel, E.lmulti, E.vmulti = nil, {}, {}
			if mode ~= "points" then E.vsel = nil end
		end
		E.drag = { kind = "marquee", mode = mode, x1 = wx, y1 = wy, x2 = wx, y2 = wy }
	end
end

-- Every selected light (the light tables), the primary first.
function Canvas.lightSelection(E)
	local out, parts = {}, E.design.parts
	local function add(i, j) local p = parts[i]; local l = p and p.lights and p.lights[j]; if l then out[#out + 1] = l end end
	if E.sel and E.lsel then add(E.sel, E.lsel) end
	for _, v in pairs(E.lmulti or {}) do if not (v[1] == E.sel and v[2] == E.lsel) then add(v[1], v[2]) end end
	return out
end

-- Every selected point of the selected part (index of its x), primary first.
function Canvas.vertexSelection(E)
	local out = {}
	local p = E.sel and E.design.parts[E.sel]
	if not p then return out end
	if E.vsel then out[1] = E.vsel end
	for k in pairs(E.vmulti or {}) do if k ~= E.vsel and p.shape[k] then out[#out + 1] = k end end
	return out
end

-- Every selected part's index, the primary first.
function Canvas.selection(E)
	local out = {}
	if E.sel then out[1] = E.sel end
	for k in pairs(E.multi or {}) do if k ~= E.sel and E.design.parts[k] then out[#out + 1] = k end end
	return out
end

-- Moving drags (a light, point, slot, part, berth or turret) only start
-- once the mouse has gone a few pixels from where it was pressed, so a
-- click that only means to select never nudges anything.
local MOVES = { solid=true, light = true, vertex = true, slot = true, part = true, berthmove = true, turretmove = true }
local DRAG_PX = 4

function Canvas.mousepressed(E, sx, sy, button)
	pressed(E, sx, sy, button)
	if E.drag then E.drag.sx0, E.drag.sy0 = sx, sy end
end

function Canvas.mousemoved(E, sx, sy)
	local d = E.drag
	if not d then return end
	if MOVES[d.kind] and not d.moving then
		if (sx - d.sx0) ^ 2 + (sy - d.sy0) ^ 2 < DRAG_PX ^ 2 then return end
		d.moving = true
	end
	if d.kind == "erase" then
		Canvas.eraseLights(E, sx, sy, E.eraseRadius)
		return
	end
	if d.kind == "pan" then
		E.view.x = d.vx - (sx - d.sx) / E.view.zoom
		E.view.y = d.vy - (sy - d.sy) / E.view.zoom
		return
	end
	local wx, wy = Canvas.toWorld(E, sx, sy)
	local px, py = Canvas.snap(E, wx, wy)
	if d.kind=='solid' then
  local b=E.design.boxes[d.i];if not b then return end
  local k=(E.design.boxView or {1})[1]
  local dx,dz=(wx-d.lx)/k,-(wy-d.ly)/(.55*k)
  if math.abs(dx)+math.abs(dz)>1e-8 then
   if not d.pushed then E.pushUndo();d.pushed=true end
   b.x=(b.x or 0)+dx;b.z=(b.z or 0)+dz;d.lx,d.ly=wx,wy
   require('src.icons').syncBoxes(E.design)
  end
 elseif d.kind == "marquee" then
		d.x2, d.y2 = wx, wy
	elseif d.kind == "rect" or d.kind == "lights" or d.kind == "berth" then
		d.x2, d.y2 = px, py
	elseif d.kind == "turretmove" then
		local t = E.design.turrets and E.design.turrets[d.i]
		local nx, ny = px + d.ox, py + d.oy
		if t and (t.x ~= nx or t.y ~= ny) then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			t.x, t.y = nx, ny
		end
	elseif d.kind == "berthmove" then
		local b = E.design.berths and E.design.berths[d.i]
		local nx, ny = px + d.ox, py + d.oy
		if b and (b.x ~= nx or b.y ~= ny) then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			b.x, b.y = nx, ny
		end
	elseif d.kind == "light" then
		local dx, dy = px - d.lx, py - d.ly
		if dx ~= 0 or dy ~= 0 then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			for _, l in ipairs(Canvas.lightSelection(E)) do l.x, l.y = l.x + dx, l.y + dy end
			d.lx, d.ly = px, py
		end
	elseif d.kind == "vertex" then
		local dx, dy = px - d.lx, py - d.ly
		if dx ~= 0 or dy ~= 0 then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			local s = E.design.parts[E.sel].shape
			for _, k in ipairs(Canvas.vertexSelection(E)) do s[k], s[k + 1] = s[k] + dx, s[k + 1] + dy end
			d.lx, d.ly = px, py
		end
	elseif d.kind == "slot" then
		local slot = E.design.slots[d.i]
		if slot and (slot.x ~= px or slot.y ~= py) then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			slot.x, slot.y = px, py
		end
	elseif d.kind == "part" then
		local dx, dy = px - d.lx, py - d.ly
		if dx ~= 0 or dy ~= 0 then
			if not d.pushed then E.pushUndo(); d.pushed = true end
			for _, idx in ipairs(Canvas.selection(E)) do
				local p = E.design.parts[idx]
				local s = p.shape
				for k = 1, #s, 2 do s[k], s[k + 1] = s[k] + dx, s[k + 1] + dy end
				for _, l in ipairs(p.lights or {}) do l.x, l.y = l.x + dx, l.y + dy end
				if p.dockX~=nil then p.dockX,p.dockY=p.dockX+dx,p.dockY+dy end
			end
			d.lx, d.ly = px, py
		end
	end
end

function Canvas.mousereleased(E, sx, sy, button)
	local d = E.drag
	E.drag = nil
	if d and d.kind == "marquee" then
		local x1, x2 = min(d.x1, d.x2), max(d.x1, d.x2)
		local y1, y2 = min(d.y1, d.y2), max(d.y1, d.y2)
		if x2 - x1 < 2 / E.view.zoom and y2 - y1 < 2 / E.view.zoom then return end
		local function inbox(x, y) return x >= x1 and x <= x2 and y >= y1 and y <= y2 end
		if d.mode == "lights" then
			E.lmulti = E.lmulti or {}
			for i, p in ipairs(E.design.parts) do
				if not p.hidden and not p.locked then
					for j, l in ipairs(p.lights or {}) do
						if inbox(l.x, l.y) then
							if E.lsel then E.lmulti[E.sel .. ":" .. E.lsel] = { E.sel, E.lsel } end
							E.sel, E.lsel = i, j
						end
					end
				end
			end
			return
		elseif d.mode == "points" then
			local p = E.design.parts[E.sel]
			E.vmulti = E.vmulti or {}
			for k = 1, #p.shape, 2 do
				if inbox(p.shape[k], p.shape[k + 1]) then
					if E.vsel then E.vmulti[E.vsel] = true end
					E.vsel = k
				end
			end
			return
		end
		E.multi = E.multi or {}
		for i, p in ipairs(E.design.parts) do
			if not p.hidden then
				-- a part is in the box when its whole outline is
				local all = true
				for k = 1, #p.shape, 2 do
					local x, y = p.shape[k], p.shape[k + 1]
					if x < x1 or x > x2 or y < y1 or y > y2 then all = false break end
				end
				if all then
					if E.sel and E.sel ~= i then E.multi[E.sel] = true end
					E.sel = i
				end
			end
		end
		return
	end
	if d and d.kind == "lights" then
		-- a click places one light; a drag places a row along it
		local pts = {}
		local dx, dy = d.x2 - d.x1, d.y2 - d.y1
		local len = sqrt(dx * dx + dy * dy)
		-- for window panes the spacing is the gap between them
		local step = E.lightSpacing
		if E.lightKind == "window" then
			local pw, ph = Canvas.paneSize(E)
			step = step + (math.abs(dx) >= math.abs(dy) and pw or ph)
		end
		if len < step * 0.5 then
			pts[1] = { d.x1, d.y1 }
		else
			local n = math.max(1, floor(len / step + 0.5))
			for k = 0, n do pts[#pts + 1] = { d.x1 + dx * k / n, d.y1 + dy * k / n } end
		end
		E.pushUndo()
		local p = E.design.parts[d.part]
		p.lights = p.lights or {}
		for _, q in ipairs(pts) do
			table.insert(p.lights, newLight(E, floor(q[1] + 0.5), floor((d.flip and -q[2] or q[2]) + 0.5)))
		end
		return
	end
	if d and d.kind == "berth" then
		E.pushUndo()
		E.design.berths = E.design.berths or {}
		table.insert(E.design.berths, { x = d.x1, y = d.y1, heading = berthHeading(d.x1, d.y1, d.x2, d.y2), size = E.design.kind and E.design.kind ~= "satellite" and E.berthSize or E.shipBerthSize })
		E.bsel = #E.design.berths
		return
	end
	if d and d.kind == "rect" then
		local x1, x2 = min(d.x1, d.x2), max(d.x1, d.x2)
		local y1, y2 = min(d.y1, d.y2), max(d.y1, d.y2)
		if x2 - x1 >= 1 and y2 - y1 >= 1 then
			if (E.primitive or "rect") == "truss" then
				local shapes = Canvas.truss(E, x1, y1, x2, y2)
				E.pushUndo()
				for _, v in ipairs(shapes) do E.addPart(v, true) end
			else
				E.addPart(Canvas.primitive(E, x1, y1, x2, y2))
			end
		end
	end
end

-- The outline the primitive tool makes inside a dragged box: a rectangle,
-- an ellipse (a circle when the box is square; hold shift to force one),
-- or a box with chamfered corners.
function Canvas.primitive(E, x1, y1, x2, y2)
	local kind = E.primitive or "rect"
	if kind == "ellipse" then
		local cx, cy, rx, ry = (x1 + x2) / 2, (y1 + y2) / 2, (x2 - x1) / 2, (y2 - y1) / 2
		if love.keyboard.isDown("lshift", "rshift") then rx = math.min(rx, ry); ry = rx end
		local n, v = E.primSides or 24, {}
		for k = 0, n - 1 do
			local a = k / n * 2 * math.pi
			v[#v + 1] = math.floor(cx + math.cos(a) * rx + 0.5)
			v[#v + 1] = math.floor(cy + math.sin(a) * ry + 0.5)
		end
		return v
	elseif kind == "chamfer" then
		local c = math.min(E.primChamfer or 16, (x2 - x1) / 2, (y2 - y1) / 2)
		return { x1 + c, y1, x2 - c, y1, x2, y1 + c, x2, y2 - c, x2 - c, y2, x1 + c, y2, x1, y2 - c, x1, y1 + c }
	end
	return { x1, y1, x2, y1, x2, y2, x1, y2 }
end

-- Scaffolding: a lattice truss filling a dragged box. It runs along the
-- box's long side as two rails with struts between them, one part per
-- member so the gaps stay see-through. Patterns: "warren" (zig-zag),
-- "x" (cross-braced bays) or "ladder" (rungs only). Returns a list of
-- outlines.
function Canvas.truss(E, x1, y1, x2, y2)
	local along = x2 - x1 >= y2 - y1          -- true: runs left to right
	local L = along and (x2 - x1) or (y2 - y1)
	local W = along and (y2 - y1) or (x2 - x1)
	local t = min(E.trussThick or 2, W / 2)
	local bay = max(E.trussBay or 16, 2)
	local n = max(1, floor(L / bay + 0.5))
	local step = L / n
	local pattern = E.trussPattern or "warren"
	-- u along the truss, w across it; map back to world points
	local function pt(v, u, w)
		if along then v[#v + 1], v[#v + 2] = x1 + u, y1 + w
		else v[#v + 1], v[#v + 2] = x1 + w, y1 + u end
	end
	local shapes = {}
	local function quad(a, b, c, d)   -- each {u, w}
		local v = {}
		pt(v, a[1], a[2]); pt(v, b[1], b[2]); pt(v, c[1], c[2]); pt(v, d[1], d[2])
		shapes[#shapes + 1] = v
	end
	-- the two rails
	quad({ 0, 0 }, { L, 0 }, { L, t }, { 0, t })
	quad({ 0, W - t }, { L, W - t }, { L, W }, { 0, W })
	if W - 2 * t < 0.5 then return shapes end
	local top, bot = t, W - t
	local function rung(u)
		u = max(0, min(L - t, u - t / 2))
		quad({ u, top }, { u + t, top }, { u + t, bot }, { u, bot })
	end
	local function diag(ua, ub)      -- from (ua, top) to (ub, bot)
		local h = t / 2
		quad({ ua - h, top }, { ua + h, top }, { ub + h, bot }, { ub - h, bot })
	end
	local h = t / 2
	if pattern == "ladder" then
		for k = 0, n do rung(k * step) end
	elseif pattern == "x" then
		for k = 0, n do rung(k * step) end
		for k = 0, n - 1 do
			local a, b = k * step + h, (k + 1) * step - h
			diag(a, b); diag(b, a)
		end
	else
		rung(0); rung(L)
		for k = 0, n - 1 do
			local a, b = k * step + h, (k + 1) * step - h
			if k % 2 == 0 then diag(a, b) else diag(b, a) end
		end
	end
	return shapes
end

-- Scale keeping -------------------------------------------------------------

-- every point of a hull's parts, mirrors included
local function extent(parts)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in ipairs(parts or {}) do
		local s = p.shape or {}
		for k = 1, #s - 1, 2 do
			local x, y = s[k], s[k + 1]
			x0, x1 = min(x0, x), max(x1, x)
			y0, y1 = min(y0, y, p.mirror and -y or y), max(y1, y, p.mirror and -y or y)
		end
	end
	if x0 > x1 then return nil end
	return x0, x1, y0, y1
end
Canvas.extent = extent

-- the reference ship from the Compare window, faint, behind the design
local function drawGhost(E, hull)
	lg.setLineWidth(1.5 / E.view.zoom)
	for _, p in ipairs(hull.parts or {}) do
		if p.shape and #p.shape >= 6 then
			lg.setColor(1, 0.8, 0.4, 0.06)
			pcall(lg.polygon, "fill", p.shape)
			lg.setColor(1, 0.8, 0.4, 0.35)
			lg.polygon("line", p.shape)
			if p.mirror then
				local r = Canvas.reflected(p.shape)
				lg.setColor(1, 0.8, 0.4, 0.06)
				pcall(lg.polygon, "fill", r)
				lg.setColor(1, 0.8, 0.4, 0.35)
				lg.polygon("line", r)
			end
		end
	end
end

-- Drawing -------------------------------------------------------------------

local function grid(E)
	local w, h = lg.getWidth(), lg.getHeight()
	local x1, y1 = Canvas.toWorld(E, 0, 0)
	local x2, y2 = Canvas.toWorld(E, w, h)
	local g = E.grid
	while g * E.view.zoom < 6 do g = g * 2 end
	lg.setLineWidth(1)
	for x = floor(x1 / g) * g, x2, g do
		local sx = Canvas.toScreen(E, x, 0)
		local major = x % (g * 8) == 0
		lg.setColor(1, 1, 1, major and 0.09 or 0.035)
		lg.line(sx, 0, sx, h)
	end
	for y = floor(y1 / g) * g, y2, g do
		local _, sy = Canvas.toScreen(E, 0, y)
		local major = y % (g * 8) == 0
		lg.setColor(1, 1, 1, major and 0.09 or 0.035)
		lg.line(0, sy, w, sy)
	end
	-- the axes: the ship's spine (y = 0) and its centre (x = 0)
	local ox, oy = Canvas.toScreen(E, 0, 0)
	lg.setColor(0.4, 0.7, 1, 0.35)
	lg.line(0, oy, w, oy)
	lg.line(ox, 0, ox, h)
	-- the nose arrow
	lg.setColor(0.4, 0.7, 1, 0.8)
	local ax = ox + 60
	lg.polygon("fill", ax + 12, oy, ax, oy - 6, ax, oy + 6)
	lg.print("nose", ax + 16, oy - 7)
end

function Canvas.draw(E)
	lg.push("all")
	lg.clear(0.04, 0.045, 0.06)
	grid(E)
	local v = E.view
	lg.push()
	lg.translate(lg.getWidth() / 2 - v.x * v.zoom, lg.getHeight() / 2 - v.y * v.zoom)
	lg.scale(v.zoom)
	local ghost = not E.design.kind and require("src.editor.comparison").ghostHull()
	if ghost then drawGhost(E, ghost) end

	-- Use the chosen default equipment and the same geometry as live ships.
	local weapons = {}
	if not E.design.kind and E.preview == "normal" then
		local loadout = E.ensureLoadout()
		for i, slot in ipairs(E.design.slots or {}) do
			local m = loadout[i] and data.modules[loadout[i]]
			if m and m.weapon and data.fits(slot, m) then
				weapons[#weapons+1] = { slot=slot, module=m, w=m.weapon,
					group=slot.family, mount=slot.mount or E.stat("mount") or "gimbal", aim=0 }
			end
		end
	end
	local function drawWeapons(turrets)
		for _, w in ipairs(weapons) do
			if (w.mount == "turret") == turrets then
				local col = E.previewPaint()
				require('src.weapon_visual').draw(w, col,
					{col[1]*.22,col[2]*.22,col[3]*.22}, 1.5/v.zoom)
			end
		end
	end
	drawWeapons(false)
	E.errors = {}
	-- each part on its own, so a broken one shows red without hiding the rest
	local col = E.previewPaint()
	-- break-apart preview: parts that can be shot off drift out from the
	-- core and back
	local corePart = E.coreIndex and E.design.parts[E.coreIndex]
	local ccx, ccy = 0, 0
	if corePart and #corePart.shape >= 2 then ccx, ccy = Canvas.centre(corePart.shape) end
	local spread = (1 - math.cos(love.timer.getTime() * 1.6)) * 0.5 * 40
	local isIcon=E.design.kind=='icon'
 if isIcon then require('src.icon_model').draw(E.design.parts,1) end
 for i, p in ipairs(E.design.parts) do
		if not isIcon and not p.hidden then
			local list = { p }
			if p.mirror then
				local twin = {}
				for k, x in pairs(p) do twin[k] = x end
				twin.shape = Canvas.reflected(p.shape)
				if p.lights then
					twin.lights = {}
					for _, l in ipairs(p.lights) do
						local m = {}
						for k2, x2 in pairs(l) do m[k2] = x2 end
						m.y = -l.y
						table.insert(twin.lights, m)
					end
				end
				table.insert(list, twin)
			end
			for _, q in ipairs(list) do
				-- (a cycler's bells, shown lit)
				if E.design.kind == "station" and (q.role == "engine" or q.role == "retro") and #q.shape >= 6 then
					require("src.cycler_look").plume(q, 0.4, love.timer.getTime())
				end
				local moved = E.preview == "break" and i ~= E.coreIndex and q.breakable ~= false and q.collide ~= false and #q.shape >= 2
				if moved then
					local qx, qy = Canvas.centre(q.shape)
					local dx, dy = qx - ccx, qy - ccy
					local l = math.max(sqrt(dx * dx + dy * dy), 1)
					lg.push()
					lg.translate(dx / l * spread, dy / l * spread)
				end
				local s, tris = HullShape.check(q.shape)
				if not s then
					E.errors[i] = tris
					lg.setColor(1, 0.2, 0.2, 0.35)
					if #q.shape >= 6 then lg.polygon("line", q.shape) end
				else
					local pc = HullShape.color(q, col)
					local wreck = E.preview == "wreck" or E.preview == "break"
					local fillCol = wreck and { pc[1] * 0.12, pc[2] * 0.12, pc[3] * 0.12 } or { pc[1] * (q.fill or 0.22), pc[2] * (q.fill or 0.22), pc[3] * (q.fill or 0.22) }
					if q.layer == "glow" then fillCol = wreck and { 0.05, 0.05, 0.05 } or pc end
					if q.layer == "detail" then fillCol = wreck and fillCol or { pc[1] * 0.5, pc[2] * 0.5, pc[3] * 0.5 } end
					-- glass (icons): a dark see-through tint, as src/icons.lua draws it
					if q.layer == "glass" and not wreck then fillCol = { pc[1] * 0.45, pc[2] * 0.45, pc[3] * 0.45, 0.75 } end
					if E.preview == "collision" and q.collide == false then fillCol = { 0.15, 0.15, 0.15, 0.4 } end

     lg.setColor(fillCol)
					if q.layer == "glow" and not wreck then lg.setBlendMode("add") end
					for _, t in ipairs(tris) do lg.polygon("fill", t) end
					lg.setBlendMode("alpha")
					if q.layer == nil or q.layer == "hull" or q.layer == "glass" then
						lg.setColor(wreck and { pc[1] * 0.35, pc[2] * 0.35, pc[3] * 0.35 } or pc)
						lg.setLineWidth(1.5 / v.zoom)
						lg.polygon("line", s)
					end
     if q.fromBox and q.box == E.boxSel and (E.faceSel == nil or q.face == E.faceSel) then
						lg.setColor(1, 1, 1, 0.9)
						lg.setLineWidth(3 / v.zoom)
						lg.polygon("line", s)
					end
					if E.preview == "collision" and q.collide ~= false then
						lg.setColor(0.3, 1, 0.5, 0.5)
						lg.setLineWidth(1 / v.zoom)
						for _, t in ipairs(tris) do lg.polygon("line", t) end
					end
				end
				if s then HullShape.drawText({ q }, 1 / v.zoom) end
				if q.lights and E.preview ~= "wreck" and E.preview ~= "break" then
					HullShape.drawLights(nil, love.timer.getTime(), 1 / v.zoom, q, nil, nil,
						{ damage = E.previewDamage, flash = E.previewFlash })
				end
				if moved then lg.pop() end
			end
		end
	end

 if E.design.kind=='icon' and E.boxSel then
  local x0,y0,x1,y1=math.huge,math.huge,-math.huge,-math.huge
  for _,p in ipairs(E.design.parts) do if p.modelFace and p.box==E.boxSel then
   for k=1,#p.shape,2 do x0,y0,x1,y1=math.min(x0,p.shape[k]),math.min(y0,p.shape[k+1]),math.max(x1,p.shape[k]),math.max(y1,p.shape[k+1]) end
  end end
  if x0<x1 then lg.setColor(1,.8,.35,.8);lg.setLineWidth(1.5/v.zoom);lg.rectangle('line',x0,y0,x1-x0,y1-y0) end
 end
	drawWeapons(true)
	lg.pop()

	-- berths: a pad the size of the biggest ship that fits, nose arrow
	-- showing which way it parks
	local function pad(x, y, heading, size, sel, alpha)
		local cx, cy = Canvas.toScreen(E, x, y)
		local a = math.rad(heading)
		local c, sn = math.cos(a), math.sin(a)
		local L, W
		if type(size) == "table" then   -- a hull berth: its own length and width
			local bl, bw = require("src.berths").size(size)
			L, W = bl * 0.5 * v.zoom, bw * 0.5 * v.zoom
		else
			L, W = size * v.zoom, size * 0.55 * v.zoom
		end
		local function pt(u, w) return cx + u * c - w * sn, cy + u * sn + w * c end
		local x1, y1 = pt(-L, -W); local x2, y2 = pt(L, -W); local x3, y3 = pt(L, W); local x4, y4 = pt(-L, W)
		lg.setColor(0.95, 0.75, 0.25, alpha)
		lg.setLineWidth(sel and 2.5 or 1.5)
		lg.polygon("line", x1, y1, x2, y2, x3, y3, x4, y4)
		local ax, ay = pt(max(L, 8) + 10, 0)
		local bx, by = pt(L * 0.3, 0)
		lg.line(bx, by, ax, ay)
		local hx, hy = pt(max(L, 8) + 2, -5); local kx, ky = pt(max(L, 8) + 2, 5)
		lg.line(hx, hy, ax, ay, kx, ky)
		lg.circle("fill", cx, cy, sel and 4 or 3)
	end
	if not E.design.kind or E.design.kind == "satellite" then   -- a hull's ship berths, a satellite's moorings
		for i, b in ipairs(E.design.berths or {}) do
			pad(b.x, b.y, b.heading or 0, b, E.bsel == i, E.bsel == i and 1 or 0.7)
			local cx, cy = Canvas.toScreen(E, b.x, b.y)
			lg.print("B" .. i, cx + 6, cy + 4)
		end
		if E.drag and E.drag.kind == "berth" then
			local d = E.drag
			pad(d.x1, d.y1, berthHeading(d.x1, d.y1, d.x2, d.y2), { size = E.shipBerthSize }, true, 0.5)
		end
	end
	if E.design.kind == "station" then
		for i, b in ipairs(E.design.berths or {}) do
			pad(b.x, b.y, b.heading or 0, b.size or 80, E.bsel == i, E.bsel == i and 1 or 0.7)
			local cx, cy = Canvas.toScreen(E, b.x, b.y)
			lg.print("B" .. i, cx + 6, cy + 4)
		end
		-- turrets: a ring and a barrel, red for missiles and torpedoes
		for i, t in ipairs(E.design.turrets or {}) do
			local cx, cy = Canvas.toScreen(E, t.x, t.y)
			local m = data.modules[t.module]
			local aux = m and m.family == "bay"
			local c = aux and { 1, 0.5, 0.4 } or { 0.6, 0.85, 1 }
			local sel = E.tsel == i
			local r = max(6, ({ S = 8, M = 12, L = 18 })[m and m.size or "M"] * v.zoom)
			lg.setColor(c[1], c[2], c[3], sel and 1 or 0.8)
			lg.setLineWidth(sel and 2.5 or 1.5)
			if aux then
				-- a fixed bay: a box and an arrow along its heading
				local a = math.rad(t.heading or (t.x == 0 and t.y == 0 and 0 or math.deg(math.atan2(t.y, t.x))))
				local c2, s2 = math.cos(a), math.sin(a)
				lg.rectangle("line", cx - r, cy - r, r * 2, r * 2)
				lg.line(cx, cy, cx + c2 * r * 2.4, cy + s2 * r * 2.4)
				lg.circle("fill", cx + c2 * r * 2.4, cy + s2 * r * 2.4, 3)
			else
				lg.circle("line", cx, cy, r)
				lg.line(cx, cy, cx + r * 1.8, cy)
			end
			lg.print("T" .. i, cx + 6, cy + 4)
		end
		-- rotor pivots: a cross in a ring, the selected rotor's brightest,
		-- with a dashed line to each of its parts' centres
		for name, r in pairs(E.design.rotors or {}) do
			local cx, cy = Canvas.toScreen(E, r.x or 0, r.y or 0)
			local sel = E.tool == "pivot" and E.rotorSel == name
			lg.setColor(0.45, 1, 0.75, sel and 1 or 0.6)
			lg.setLineWidth(sel and 2.5 or 1.5)
			lg.circle("line", cx, cy, sel and 11 or 8)
			lg.line(cx - 15, cy, cx + 15, cy)
			lg.line(cx, cy - 15, cx, cy + 15)
			lg.print(name, cx + 12, cy - 18)
			if sel then
				lg.setColor(0.45, 1, 0.75, 0.35)
				lg.setLineWidth(1)
				for _, p in ipairs(E.design.parts) do
					if p.rotor == name then
						local sx, sy, n = 0, 0, 0
						for j = 1, #p.shape, 2 do sx, sy, n = sx + p.shape[j], sy + p.shape[j + 1], n + 1 end
						local px, py = Canvas.toScreen(E, sx / n, sy / n)
						lg.line(cx, cy, px, py)
					end
				end
			end
		end
		if E.drag and E.drag.kind == "berth" then
			local d = E.drag
			pad(d.x1, d.y1, berthHeading(d.x1, d.y1, d.x2, d.y2), E.berthSize, true, 0.5)
		end
	end

	-- Preview the actual door, interior and tractor corridor for every dock.
	if E.design.kind=="station" then
		local Dock=require("src.dock_geometry")
		local previewParts={}
		for i,p in ipairs(E.design.parts) do
		 previewParts[#previewParts+1]={index=i,part=p}
		 if p.mirror then
		  local twin={}
		  for k,v in pairs(p) do twin[k]=v end
		  twin.shape=Canvas.reflected(p.shape)
		  if p.dockHeading~=nil then twin.dockHeading=-p.dockHeading end
		  if p.dockY~=nil then twin.dockY=-p.dockY end
		  previewParts[#previewParts+1]={index=i,part=twin}
		 end
		end
		for _,entry in ipairs(previewParts) do
		 local i,p=entry.index,entry.part
		 if p.dock and not p.hidden then
		  local ok,d=pcall(Dock.build,p)
		  if ok then
		   for _,side in ipairs(d.both and {1,-1} or {1}) do
		    local function point(x,y) return Canvas.toScreen(E,Dock.point(d,x,y,side)) end
		    local pts={}
		    for _,v in ipairs({{d.x2,-d.capture},{d.x2+d.runway,-d.capture},{d.x2+d.runway,d.capture},{d.x2,d.capture}}) do
		     local x,y=point(v[1],v[2]);pts[#pts+1]=x;pts[#pts+1]=y
		    end
		    lg.setColor(.25,1,.65,i==E.sel and .14 or .06);lg.polygon("fill",pts)
		    lg.setColor(.35,1,.7,.7);lg.setLineWidth(1);lg.polygon("line",pts)
		    local x,y=point(d.x2,-d.hw);local xx,yy=point(d.x2,d.hw)
		    lg.setColor(1,.75,.3,1);lg.setLineWidth(3);lg.line(x,y,xx,yy)
		    x,y=point(d.x1,0);xx,yy=point(d.x2+d.runway,0)
		    lg.setLineWidth(1);lg.line(x,y,xx,yy)
		   end
		  end
		 end
		end
	end

	-- slot hardpoints: where guns fire from and engines burn
	for i, slot in ipairs(E.design.slots or {}) do
		if slot.x then
			local sx, sy = Canvas.toScreen(E, slot.x, slot.y or 0)
			local c = SLOT_COLORS[slot.family] or { 1, 1, 1 }
			lg.setColor(c[1], c[2], c[3], E.slotSel == i and 1 or 0.75)
			lg.setLineWidth(E.slotSel == i and 2.5 or 1.5)
			lg.circle("line", sx, sy, SLOT_PX)
			if slot.family == "hardpoint" or slot.family == "bay" then
				-- a tick for the way it faces
				local a = math.rad(slot.heading or 0)
				lg.line(sx + math.cos(a) * SLOT_PX, sy + math.sin(a) * SLOT_PX, sx + math.cos(a) * (SLOT_PX + 9), sy + math.sin(a) * (SLOT_PX + 9))
			end
			lg.print(("%d%s"):format(i, slot.family:sub(1, 1):upper()), sx + SLOT_PX + 2, sy - 7)
		end
	end

	-- extra selected lights and points: rings
	for _, v in pairs(E.lmulti or {}) do
		local q = E.design.parts[v[1]]
		local l = q and q.lights and q.lights[v[2]]
		if l then
			local x, y = Canvas.toScreen(E, l.x, l.y)
			lg.setLineWidth(1.5); lg.setColor(1, 1, 1, 0.9); lg.circle("line", x, y, 7)
		end
	end
	do
		local q = E.sel and E.design.parts[E.sel]
		for k in pairs(E.vmulti or {}) do
			if q and q.shape[k] then
				local x, y = Canvas.toScreen(E, q.shape[k], q.shape[k + 1])
				lg.setColor(1, 1, 1); lg.rectangle("fill", x - 4, y - 4, 8, 8)
			end
		end
	end
	-- the rest of a multi-selection: plain outlines
	for k in pairs(E.multi or {}) do
		local q = E.design.parts[k]
		if q and k ~= E.sel and not q.hidden then
			local pts = {}
			for j = 1, #q.shape, 2 do
				local sx, sy = Canvas.toScreen(E, q.shape[j], q.shape[j + 1])
				pts[#pts + 1], pts[#pts + 2] = sx, sy
			end
			lg.setLineWidth(2); lg.setColor(1, 0.85, 0.3, 0.6)
			if #pts >= 6 then lg.polygon("line", pts) end
		end
	end
	if E.drag and E.drag.kind == "marquee" then
		local d = E.drag
		local ax, ay = Canvas.toScreen(E, d.x1, d.y1)
		local bx, by = Canvas.toScreen(E, d.x2, d.y2)
		lg.setLineWidth(1); lg.setColor(1, 0.85, 0.3, 0.8)
		lg.rectangle("line", min(ax, bx), min(ay, by), abs(bx - ax), abs(by - ay))
	end
	-- selection: outline, vertices, centre
	local p = E.sel and E.design.parts[E.sel]
	-- (handles only with the select tool; other tools just show a faint outline)
	if p and not p.hidden then
		local editing = E.tool == "select"
		local pts = {}
		for k = 1, #p.shape, 2 do
			local sx, sy = Canvas.toScreen(E, p.shape[k], p.shape[k + 1])
			table.insert(pts, sx); table.insert(pts, sy)
		end
		lg.setLineWidth(editing and 2 or 1)
		local oc = E.errors[E.sel] and { 1, 0.3, 0.3 } or { 1, 0.85, 0.3 }
		lg.setColor(oc[1], oc[2], oc[3], editing and 1 or 0.35)
		if #pts >= 6 then lg.polygon("line", pts) end
		for k = 1, editing and #pts or 0, 2 do
			local big = k == E.vsel
			lg.setColor(big and { 1, 1, 1 } or { 1, 0.85, 0.3 })
			lg.rectangle(big and "fill" or "line", pts[k] - 4, pts[k + 1] - 4, 8, 8)
		end
	end

	-- the outline being drawn, and the rubber band to the mouse
	local mx, my = love.mouse.getPosition()
	if E.drawing then
		local pts = {}
		for k = 1, #E.drawing, 2 do
			local sx, sy = Canvas.toScreen(E, E.drawing[k], E.drawing[k + 1])
			table.insert(pts, sx); table.insert(pts, sy)
		end
		local wx, wy = Canvas.snap(E, Canvas.toWorld(E, mx, my))
		local ex, ey = Canvas.toScreen(E, wx, wy)
		table.insert(pts, ex); table.insert(pts, ey)
		lg.setColor(0.5, 1, 0.6)
		lg.setLineWidth(1.5)
		if #pts >= 4 then lg.line(pts) end
		for k = 1, #pts - 2, 2 do lg.rectangle("line", pts[k] - 3, pts[k + 1] - 3, 6, 6) end
		if E.mirrorNew then
			-- where the mirror twin will land
			lg.setColor(0.5, 1, 0.6, 0.3)
			local mp = {}
			for k = 1, #pts, 2 do
				local wx2, wy2 = Canvas.toWorld(E, pts[k], pts[k + 1])
				local sx2, sy2 = Canvas.toScreen(E, wx2, -wy2)
				table.insert(mp, sx2); table.insert(mp, sy2)
			end
			if #mp >= 4 then lg.line(mp) end
		end
	end
	if E.drag and E.drag.kind == "rect" then
		local d = E.drag
		local ax, ay = Canvas.toScreen(E, d.x1, d.y1)
		local bx, by = Canvas.toScreen(E, d.x2, d.y2)
		lg.setColor(0.5, 1, 0.6)
		local x1, y1, x2, y2 = min(d.x1, d.x2), min(d.y1, d.y2), max(d.x1, d.x2), max(d.y1, d.y2)
		if x2 - x1 >= 1 and y2 - y1 >= 1 then
			local list = (E.primitive or "rect") == "truss" and Canvas.truss(E, x1, y1, x2, y2)
				or { Canvas.primitive(E, x1, y1, x2, y2) }
			for _, v in ipairs(list) do
				local sv = {}
				for k = 1, #v, 2 do sv[k], sv[k + 1] = Canvas.toScreen(E, v[k], v[k + 1]) end
				lg.polygon("line", sv)
			end
		else
			lg.rectangle("line", min(ax, bx), min(ay, by), abs(bx - ax), abs(by - ay))
		end
	end

	-- the light under the mouse, and the eraser's reach
	if E.tool == "select" then
		local hi, hj = Canvas.lightAt(E, mx, my)
		if hi then
			local l = E.design.parts[hi].lights[hj]
			local lx, ly = Canvas.toScreen(E, l.x, l.y)
			lg.setColor(1, 1, 1, 0.6)
			lg.setLineWidth(1)
			lg.circle("line", lx, ly, 5)
		end
	end
	if E.tool == "light" then
		lg.setColor(1, 0.4, 0.4, (E.drag and E.drag.kind == "erase") and 0.7 or 0.2)
		lg.setLineWidth(1)
		lg.circle("line", mx, my, E.eraseRadius)
	end

	-- the selected light, and the row being placed
	local sp = E.sel and E.design.parts[E.sel]
	local sl = sp and E.lsel and sp.lights and sp.lights[E.lsel]
	if sl then
		local lx, ly = Canvas.toScreen(E, sl.x, sl.y)
		lg.setColor(1, 1, 1)
		lg.setLineWidth(1.5)
		lg.circle("line", lx, ly, 7)
	end
	if E.drag and E.drag.kind == "lights" then
		local d = E.drag
		local ax, ay = Canvas.toScreen(E, d.x1, d.y1)
		local bx, by = Canvas.toScreen(E, d.x2, d.y2)
		lg.setColor(1, 0.86, 0.55, 0.8)
		lg.setLineWidth(1)
		lg.line(ax, ay, bx, by)
	end

	-- weapons: the mount (pivot and line of fire), its turret ring, and
	-- the muzzle points shots leave from
	if E.design.kind == "weapon" then
		local ox, oy = Canvas.toScreen(E, 0, 0)
		local fx = Canvas.toScreen(E, 30, 0)
		lg.setLineWidth(1)
		lg.setColor(1, 1, 1, 0.25)
		lg.line(ox, oy, fx, oy)
		lg.line(ox, oy - 6, ox, oy + 6)
		local r = ({ S = 4, M = 6, L = 9 })[E.design.module and E.design.module.size] or 5
		lg.setColor(0.5, 0.8, 1, 0.35)
		lg.circle("line", ox, oy, r * v.zoom)
		for i, q in ipairs(E.design.muzzles or {}) do
			local qx, qy = Canvas.toScreen(E, q[1], q[2])
			lg.setColor(1, 0.75, 0.3)
			lg.circle("line", qx, qy, 4)
			lg.line(qx, qy, qx + 8, qy)
			lg.print(tostring(i), qx + 5, qy - 16)
		end
	end

	-- icons: the hold footprint (one box per cell), and the art as the
	-- game draws it: in a hold stack, and floating in space at true size
	if E.design.kind == "icon" then
		local Icons = require("src.icons")
		local fw, fh = Icons.footprint(E.design.item, E.design)
		local bw, bh = Icons.box(E.design.item, E.design)
		local ax, ay = Canvas.toScreen(E, -bw, -bh)
		local bx, by = Canvas.toScreen(E, bw, bh)
		lg.setLineWidth(1)
		lg.setColor(1, 0.85, 0.4, 0.18)
		for i = 1, fw - 1 do local x = ax + (bx - ax) * i / fw; lg.line(x, ay, x, by) end
		for j = 1, fh - 1 do local y = ay + (by - ay) * j / fh; lg.line(ax, y, bx, y) end
		lg.setColor(1, 0.85, 0.4, 0.7)
		lg.rectangle("line", ax, ay, bx - ax, by - ay)
		lg.print(("%d x %d cells"):format(fw, fh), ax, ay - 16)
		Canvas.drawIconPreview(E)
	end

	-- the cursor's position in ship space
	local wx, wy = Canvas.snap(E, Canvas.toWorld(E, mx, my))
	lg.setColor(1, 1, 1, 0.6)
	lg.print(("%d, %d   zoom %.1fx"):format(wx, wy, v.zoom), 340, lg.getHeight() - 22)
	-- the design's size, and the reference's, so scale is never a guess
	if not E.design.kind then
		local function size(parts)
			local x0, x1, y0, y1 = extent(parts)
			return x0 and ("%d x %d px"):format(x1 - x0, y1 - y0) or "--"
		end
		local text = "size " .. size(E.design.parts)
		if ghost then text = text .. ("    outline: %s %s"):format(ghost.name or ghost.id, size(ghost.parts)) end
		lg.print(text, 340, lg.getHeight() - 40)
	end
	lg.pop()
end


-- The icon preview, bottom right: the art in a hold stack at the cargo
-- screen's two cell sizes, and tumbling in space at its real size beside
-- a ship for scale.
function Canvas.drawIconPreview(E)
	local Icons = require("src.icons")
	local HUD = require("src.hud")
	local d = E.design
	local icon = { item = d.item, parts = {} }
	for _, p in ipairs(d.parts) do
		if not p.hidden and HullShape.check(p.shape) then icon.parts[#icon.parts + 1] = p end
	end
	local fw, fh = Icons.footprint(d.item, d)
	local item = data.items[d.item] or {}
	local c = Icons.paint(d)
	local CS = require("src.ui.station").CELL
	local W, H = math.max(360,fw*CS+24), fh*CS+160
	local x0, y0 = math.max(330,lg.getWidth() - W - 312), lg.getHeight() - H - 34
	lg.setColor(0.02, 0.025, 0.035, 0.92)
	lg.rectangle("fill", x0, y0, W, H, 4, 4)
	lg.setColor(1, 1, 1, 0.25)
	lg.rectangle("line", x0 + 0.5, y0 + 0.5, W - 1, H - 1, 4, 4)
	lg.setColor(1, 1, 1, 0.6)
	lg.print(("Preview: %d px cells (as in cargo)"):format(CS), x0 + 8, y0 + 6)
	-- hold stacks, as the cargo screen draws them
	local x = x0 + 8
	for _, cs in ipairs({ CS }) do
		local w, h = fw * cs, fh * cs
		if x + w > x0 + W - 8 then break end
		lg.setColor(.065,.075,.083,.98)
		lg.rectangle("fill", x + 1, y0 + 25, w - 2, h - 2)
		local bw, bh = Icons.box(d.item, d)
		local s = math.min((w - 3) / (bw * 2), (h - 3) / (bh * 2))
		lg.push()
		lg.translate(x + w / 2, y0 + 24 + h / 2)
		lg.scale(s)
		Icons.drawArt(icon, c, 1, 1.5 / s, true)
		lg.pop()
		x = x + w + 10
	end
	-- in space, at the size it floats at, beside a Wisp (zoom 2)
	local Z = 2
	local sy = y0 + H - 60
	lg.setColor(1, 1, 1, 0.6)
	lg.print("Preview: in space (zoom 2, beside a Wisp)", x0 + 8, sy - 50)
	local wisp = data.hulls.intaki_wisp
	if wisp then
		lg.push()
		lg.translate(x0 + 90, sy)
		lg.scale(Z)
		HullShape.draw(wisp, { 0.6, 0.65, 0.7 }, function(pc) return { pc[1] * 0.22, pc[2] * 0.22, pc[3] * 0.22 } end, function(pc) return pc end, 1 / Z)
		lg.pop()
	end
	local r = 4
	for _, p in ipairs(icon.parts) do for k = 1, #p.shape - 1, 2 do r = math.max(r, math.sqrt(p.shape[k] ^ 2 + p.shape[k + 1] ^ 2)) end end
	icon.reach = r
	local k = Icons.WORLD * Z
	lg.push()
	lg.translate(x0 + 250, sy)
	lg.rotate(love.timer.getTime() * 0.4)
	lg.scale(k)
	Icons.drawArt(icon, c, 1, 1.5 / k, true)
	lg.pop()
end

return Canvas
