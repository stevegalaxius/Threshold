--[[
	Hull outlines made of parts. A hull in data/hulls.lua gives either one
	`shape` (x,y pairs, nose to +x) or a list of `parts`, each its own
	polygon that can overlap the others:

	  parts = {
	    { shape = { ... } },                          -- hull colour
	    { shape = { ... }, shade = 0.6 },             -- darker
	    { shape = { ... }, tint = { 0.3, -0.1, -0.2 } },  -- shifted toward red
	  }

	shade multiplies the ship's colour, tint is added to it (after shade).
	The wreck stays whole, but the parts besides the biggest can be shot
	off, each taking its share of the loot (Game:breakablePieces).

	Optional tags on a part (the F2 editor, src/editor/, sets them all):
	  name       label, for the editor and for reading the data file
	  color      { r, g, b }: a fixed colour that ignores the ship's paint
	             (shade and tint still apply to it)
	  mirror     true: also add a copy reflected across the ship's axis
	             (y -> -y), which breaks off on its own. Asymmetric bits
	             just leave it off.
	  layer      "hull" (default), "detail" (drawn without an outline) or
	             "glow" (no outline, drawn additively)
	  collide    false: drawn only, no physics shape on the wreck, never
	             takes hits and never breaks off (antennae, fins, glow)
	  sensor     true: shots hit it and it breaks off as usual, but nothing
	             bumps into it (satellite panels you fly through)
	  cargo      true: carries loot. If no part says cargo, every part does.
	  core       true: this part is the wreck's core instead of the biggest
	  breakable  false: never shoots off; stays with the core
	  armor      multiplier on the part's share of the wreck's toughness
	  mass       multiplier on the part's share of the wreck's weight when it
	             breaks away (heavy engine blocks, light fins)
	  explode    true: bursts into pickups when shot off instead of drifting
	             away as a small wreck
	  lights     lights placed on the part, in ship space, that go with it
	             when it breaks off and go dark on a wreck:
	               { x, y, kind = "window" | "nav" | "strobe",
	                 color = { r, g, b }, size = px, rate = flashes/s,
	                 phase = 0..1, w = px, h = px }
	             a window with w and h is a pane that size (a lit
	             rectangle); without, a small square of `size`
	             windows stutter when the ship is hit and go out one by one
	             as it's damaged; nav lights are steady, red to port and
	             green to starboard; strobes double-flash white
	  role       free tag for later systems: engine, cockpit, weapon, dock,
	             light, antenna, rack, ...

	HullShape.prepare fills in, for every part: tris (for filling a concave
	outline), cx/cy (its centre), area and reach (furthest point from the
	centre). hull.shape becomes every point of every part, which is all the
	code that only wants the hull's extent needs.
]]

local Paint = require("src.paint")
local HullShape = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

local function area(t)
	return abs((t[3] - t[1]) * (t[6] - t[2]) - (t[5] - t[1]) * (t[4] - t[2])) / 2
end

-- Check one outline. Returns the outline (without a repeated closing
-- point) and its triangles, or nil and what's wrong with it.
function HullShape.check(s)
	if type(s) ~= "table" or #s < 6 or #s % 2 ~= 0 then
		return nil, "needs a shape of at least 3 x,y pairs"
	end
	-- A point repeated back to back (or an outline that repeats its first
	-- point to close itself) is fine, but dropped: LÖVE's line joins break
	-- at a zero-length edge, so the outline lost a side, and only on one
	-- copy of a mirrored part, since the twin runs the other way round.
	local trimmed = {}
	for k = 1, #s, 2 do
		local n = #trimmed
		if not (n >= 2 and trimmed[n - 1] == s[k] and trimmed[n] == s[k + 1]) then
			trimmed[n + 1], trimmed[n + 2] = s[k], s[k + 1]
		end
	end
	while #trimmed >= 8 and trimmed[#trimmed - 1] == trimmed[1] and trimmed[#trimmed] == trimmed[2] do
		trimmed[#trimmed], trimmed[#trimmed - 1] = nil, nil
	end
	-- (a degenerate sliver keeps its points, as before)
	if #trimmed >= 6 then s = trimmed end
	local ok, tris = pcall(love.math.triangulate, s)
	if not ok then return nil, "its outline crosses itself" end
	return s, tris
end

-- Is this part core (welded on, never shot off)? A mirrored part's
-- coreSide picks which copy: nil both, "original" or "twin" just one.
-- The old breakable = false means the same.
function HullShape.isCore(part)
	if part.breakable == false then return true end
	if not part.core then return false end
	if part.coreSide == "original" then return not part.twin end
	if part.coreSide == "twin" then return part.twin == true end
	return true
end

-- The mirror image of a part across the ship's axis, as its own part.
local function reflect(part)
	local twin = {}
	for k, v in pairs(part) do twin[k] = v end
	local s, out = part.shape, {}
	-- reversed, so the outline keeps its winding
	for k = #s - 1, 1, -2 do
		table.insert(out, s[k]); table.insert(out, -s[k + 1])
	end
	twin.shape, twin.mirror, twin.twin = out, nil, true
 if part.dockHeading~=nil then twin.dockHeading=-part.dockHeading end
 if part.dockY~=nil then twin.dockY=-part.dockY end
	if part.lights then
		twin.lights = {}
		for _, l in ipairs(part.lights) do
			local m = {}
			for k, v in pairs(l) do m[k] = v end
			m.y = -(l.y or 0)
			table.insert(twin.lights, m)
		end
	end
	return twin
end

-- Words painted on parts (part.text, in part.textColor), each as big as fits
-- its part's box. The Shipyard edits both on a prop's parts. px: world units
-- to a screen pixel, so small print is drawn from a small font and stays clean.
HullShape.TEXT = { 1, 1, 1 }
function HullShape.drawText(parts, px)
	local lg = love.graphics
	for _, part in ipairs(parts) do
		if part.text then
			local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
			for k = 1, #part.shape, 2 do
				x1, x2 = min(x1, part.shape[k]), max(x2, part.shape[k])
				y1, y2 = min(y1, part.shape[k + 1]), max(y2, part.shape[k + 1])
			end
			local HUD, previous = require("src.hud"), lg.getFont()
			local font, w, h, size
			for _, points in ipairs({ 128, 64, 32, 16 }) do
				font = HUD.font(points)
				w, h = font:getWidth(part.text), font:getHeight()
				size = min((x2 - x1) / w, (y2 - y1) / h) * 0.9
				if size >= px * 0.7 then break end
			end
			lg.setFont(font)
			lg.setColor(part.textColor or HullShape.TEXT)
			lg.print(part.text, (x1 + x2) / 2, (y1 + y2) / 2, 0, size, size, w / 2, h / 2)
			lg.setFont(previous)
		end
	end
end

function HullShape.prepare(def)
	def.parts = def.parts or { { shape = def.shape } }
	-- mirrored parts get their twin right after them
	local expanded = {}
	for _, part in ipairs(def.parts) do
		table.insert(expanded, part)
		if part.mirror and type(part.shape) == "table" then table.insert(expanded, reflect(part)) end
	end
	def.parts = expanded
	local all = {}
	for i, part in ipairs(def.parts) do
		local s, tris = HullShape.check(part.shape)
		if not s then error(("hull '%s' part %d %s"):format(def.id, i, tris), 0) end
		part.shape, part.tris = s, tris
		local A, cx, cy = 0, 0, 0
		for _, t in ipairs(tris) do
			local a = area(t)
			A = A + a
			cx = cx + (t[1] + t[3] + t[5]) / 3 * a
			cy = cy + (t[2] + t[4] + t[6]) / 3 * a
		end
		part.area = max(A, 1)
		part.cx, part.cy = cx / part.area, cy / part.area
		local reach = 0
		for k = 1, #s, 2 do
			reach = max(reach, sqrt((s[k] - part.cx) ^ 2 + (s[k + 1] - part.cy) ^ 2))
			table.insert(all, s[k]); table.insert(all, s[k + 1])
		end
		part.reach = reach
	end
	def.shape = all
end

-- A part's colour on a ship painted `col`.
function HullShape.color(part, col)
	if part.color then col = part.color
	elseif col.secondary then
		-- a ship's paint: parts wear metal unless marked primary or secondary
		col = part.paint == "primary" and col or part.paint == "secondary" and col.secondary or Paint.METAL
	end
	local s, t = part.shade or 1, part.tint
	local r, g, b = col[1] * s, col[2] * s, col[3] * s
	if t then r, g, b = r + t[1], g + t[2], b + t[3] end
	return { max(0, min(1, r)), max(0, min(1, g)), max(0, min(1, b)) }
end

-- Draw parts (all of the hull's, or just `only`: one part or a list of
-- them), offset by -ox,-oy.
-- fill(partColour) and line(partColour) return the colour to use, or nil
-- to skip that pass; lineWidth is for the outline.
function HullShape.draw(hull, col, fill, line, lineWidth, only, ox, oy)
	local lg = love.graphics
	local list = only and (only.shape and { only } or only) or hull.parts
	if ox then lg.push(); lg.translate(-ox, -oy) end
	-- part by part, so a later part sits on top of the ones before it
	if lineWidth then lg.setLineWidth(lineWidth) end
	for _, part in ipairs(list) do
		local pc = HullShape.color(part, col)
		local f = fill and fill(pc)
		if f then
			lg.setColor(f)
			if part.layer == "glow" then lg.setBlendMode("add") end
			for _, t in ipairs(part.tris) do lg.polygon("fill", t) end
			if part.layer == "glow" then lg.setBlendMode("alpha") end
		end
		local l = (part.layer == nil or part.layer == "hull") and line and line(pc)
		if l then
			lg.setColor(l)
			lg.polygon("line", part.shape)
		end
	end
	if ox then lg.pop() end
end

-- Where a ray from x,y along dx,dy last leaves the hull's outline (hull
-- parts only), so jet puffs sit on the real edge; nil if it misses. Cached
-- per hull and ray.
function HullShape.edge(hull, x, y, dx, dy)
	local cache = hull.edgeCache or {}
	hull.edgeCache = cache
	local key = x .. "," .. y .. "," .. dx .. "," .. dy
	local hit = cache[key]
	if hit == nil then
		local best = -1
		for _, part in ipairs(hull.parts or {}) do
			if part.layer == nil or part.layer == "hull" then
				local p, n = part.shape, #part.shape
				local jx, jy = p[n - 1], p[n]
				for k = 1, n, 2 do
					local ix, iy = p[k], p[k + 1]
					local ex, ey = ix - jx, iy - jy
					local den = dx * ey - dy * ex
					if den ~= 0 then
						local t = ((jx - x) * ey - (jy - y) * ex) / den
						local u = ((jx - x) * dy - (jy - y) * dx) / den
						if t >= 0 and u >= 0 and u <= 1 and t > best then best = t end
					end
					jx, jy = ix, iy
				end
			end
		end
		hit = best >= 0 and best or false
		cache[key] = hit
	end
	if hit then return x + dx * hit, y + dy * hit end
end

-- Is x,y inside a part's outline?
function HullShape.contains(part, x, y)
	local s = part.shape
	local hit, n = false, #s
	local jx, jy = s[n - 1], s[n]
	for k = 1, n, 2 do
		local ix, iy = s[k], s[k + 1]
		if (iy > y) ~= (jy > y) and x < (jx - ix) * (y - iy) / (jy - iy) + ix then hit = not hit end
		jx, jy = ix, iy
	end
	return hit
end

HullShape.WINDOW = { 1, 0.86, 0.55 }
HullShape.PORT = { 1, 0.15, 0.12 }       -- nav lights: red to port (y < 0)
HullShape.STARBOARD = { 0.15, 1, 0.3 }   -- green to starboard (y > 0)
HullShape.STROBE = { 1, 1, 1 }

-- A steady 0..1 number per light, from where it sits.
local function hash(l)
	local v = math.sin(l.x * 12.9898 + l.y * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- A light's default colour: windows warm (some cooler), nav lights by
-- side (white on the spine), strobes white.
function HullShape.lightColor(l)
	if l.color then return l.color end
	if l.kind == "nav" then
		if l.y < -0.5 then return HullShape.PORT elseif l.y > 0.5 then return HullShape.STARBOARD end
		return HullShape.STROBE
	elseif l.kind == "strobe" then
		return HullShape.STROBE
	end
	local h = hash(l)
	if h > 0.8 then return { 0.75, 0.9, 1 } end      -- the odd cabin in cold light
	return HullShape.WINDOW
end

-- How bright a light is at `time` (0 = off), for a ship in state
-- { damage = 0..1, flash = >0 just after a hit }.
--   window  steady; they stutter when the ship's hit and go out one by
--           one as it's damaged
--   nav     steady running light
--   strobe  a sharp double flash, rate times a second
function HullShape.brightness(l, time, state)
	time = time or 0
	local damage = state and state.damage or 0
	local flash = state and state.flash or 0
	local h = hash(l)
	if l.kind == "strobe" then
		-- Match the editor: omitted phase means zero, independent of position.
		local t = (time * (l.rate or 1) + (l.phase or 0)) % 1
		return (t < 0.04 or (t > 0.1 and t < 0.14)) and 1 or 0
	end
	if l.kind == "nav" then
		if flash > 0 and math.sin(time * 70 + h * 40) > 0.3 then return 0.2 end
		return 1
	end
	-- windows
	if h < damage * 1.1 then return 0 end               -- this deck's lost power
	if flash > 0 and math.sin(time * 55 + h * 90) > 0 then return 0 end
	return 1
end

-- Draw the lights on parts (all of the hull's, or `only`), offset like
-- HullShape.draw. px is how big one screen pixel is in ship units, so
-- each kind can hold its own on screen:
--   nav lights keep a small core and halo however far out you zoom, so
--     you can always tell which way your ship is pointing
--   windows keep about a pixel
--   strobes keep a pixel-sized flash; their flare is true to size, so it
--     shows up close and shrinks away zoomed out
function HullShape.drawLights(hull, time, px, only, ox, oy, state)
	local lg = love.graphics
	px = px or 0
	local list = only and (only.shape and { only } or only) or hull.parts
	if ox then lg.push(); lg.translate(-ox, -oy) end
	for _, part in ipairs(list) do
		for _, l in ipairs(part.lights or {}) do
			local b = HullShape.brightness(l, time, state)
			if b > 0 then
				local c = HullShape.lightColor(l)
				-- nav lights default bigger in ship units, so they grow as you zoom in
				local size = l.size or (l.kind == "nav" and 3 or 1.2)
				if l.kind == "nav" then
					local core = max(size * 0.6, 0.65 * px)
					lg.setBlendMode("add")
					lg.setColor(c[1], c[2], c[3], 0.35 * b)
					lg.circle("fill", l.x, l.y, max(size * 1.8, 1.75 * px))
					lg.setBlendMode("alpha")
					lg.setColor(c[1] * 0.7 + 0.3, c[2] * 0.7 + 0.3, c[3] * 0.7 + 0.3, b)
					lg.circle("fill", l.x, l.y, core)
				elseif l.kind == "strobe" then
					-- always a visible pip; the flare only when close enough
					local fade = px > 0 and min(1, 0.5 + size / (3 * px)) or 1
					lg.setBlendMode("add")
					lg.setColor(c[1], c[2], c[3], 0.5 * b * fade)
					lg.circle("fill", l.x, l.y, size * 3)
					lg.setBlendMode("alpha")
					lg.setColor(1, 1, 1, b * fade)
					lg.circle("fill", l.x, l.y, max(size * 0.7, 0.9 * px))
				else
					lg.setColor(c[1], c[2], c[3], 0.9 * b)
					if l.w or l.h then
						-- a pane: a lit rectangle, at least a pixel each way
						local w, h = max(l.w or size, 0.8 * px), max(l.h or size, 0.8 * px)
						lg.rectangle("fill", l.x - w / 2, l.y - h / 2, w, h)
					else
						local w = max(size, 0.8 * px)
						lg.rectangle("fill", l.x - w * 0.6, l.y - w * 0.6, w * 1.2, w * 1.2)
					end
				end
			end
		end
	end
	if ox then lg.pop() end
end

return HullShape
