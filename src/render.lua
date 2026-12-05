local Sides = require("src.side_maps")
local DebrisView = require("src.sleeping_debris_view")
local Pose = require("src.render_pose")
--[[
	Draws the world. All placeholder art: ships are their hull outlines,
	asteroids are polygons. The real look (photo collage and drawn art,
	nearest-neighbor scaled) replaces this later without touching the game
	code, since nothing here affects the simulation.
]]

local data = require("src.data")
local Icons = require("src.icons")

-- A dealer's lot ship moored outside: an amber FOR SALE placard over it,
-- upright whatever the berth's heading.
local function forSaleSign(x,y,hull,stationAngle)
 local lg=love.graphics;local HUD=require('src.hud')
 local previous=lg.getFont()
 lg.push();lg.translate(x,y);lg.rotate(-(stationAngle or 0));x,y=0,0
 local r=0;for i=1,#hull.shape,2 do r=math.max(r,math.abs(hull.shape[i]),math.abs(hull.shape[i+1])) end
 local font=HUD.font(28);local text='FOR SALE'
 local w,h=font:getWidth(text)+24,font:getHeight()+10
 local sy=y-r*0.6-h
 lg.setColor(0.12,0.08,0.02,0.85);lg.rectangle('fill',x-w/2,sy,w,h,6,6)
 lg.setColor(1,0.78,0.3,0.95);lg.setLineWidth(2);lg.rectangle('line',x-w/2,sy,w,h,6,6)
 lg.setFont(font);lg.print(text,x-w/2+12,sy+5)
 lg.pop()
 -- (put the font back: later screen text, like the F6 labels, inherits it)
 lg.setFont(previous)
end

local Ship = require("src.ship")
local EngineVisual = require("src.engine_visual")
local T = require("src.tuning")
local HullShape = require("src.hullshape")
local Fields = require("src.fields")

local Render = {}

local lg = love.graphics
local cos, sin, floor, max, min, pi, sqrt = math.cos, math.sin, math.floor, math.max, math.min, math.pi, math.sqrt

local COLORS = {
	space = { 0.02, 0.035, 0.06 },
	edge = { 0.4, 0.9, 1.0, 0.35 },
	gun = { 1.0, 0.92, 0.55 },
	artillery = { 1.0, 0.6, 0.25 },
	missile = { 1.0, 0.95, 0.9 },
	laser = { 0.6, 1.0, 1.0 },
	ammo = { 1.0, 0.78, 0.25 },
	salvage = { 0.45, 0.95, 0.85 },
	container = { 0.95, 0.55, 0.2 },
}
Render.COLORS = COLORS

-- Outlines are drawn in world units, so they'd thin to nothing zoomed out.
-- outline(w) keeps a line at least about w * 0.7 screen pixels wide.
local screenPx = 1
local function outline(w)
	return max(w, w * 0.7 * screenPx)
end

-- Conservative bounds include station approach lights and rotating parts.
-- Layouts are fixed for an entity's lifetime; editor rebuilds create new ones.
local function stationDrawRadius(e)
 if e.drawRadius then return e.drawRadius end
 local radius=e.radius
 for _,d in ipairs(e.docks or {e.dock}) do
  local x=math.abs(d.xc or 0)+math.abs(d.x2)+d.runway+40
  local y=math.abs(d.yc or 0)+d.hw*1.3
  radius=max(radius,sqrt(x*x+y*y))
 end
 for _,r in ipairs(e.rotors or {}) do
  radius=max(radius,e.radius+2*sqrt(r.x*r.x+r.y*r.y))
 end
 for _,b in ipairs(e.def.berths or {}) do
  local length=b.maxLength or b.size*T.berthShipScale*2
  local width=b.maxWidth or b.size*T.berthShipScale*1.1
  radius=max(radius,sqrt(b.x*b.x+b.y*b.y)+sqrt(length*length+width*width)/2)
 end
 e.drawRadius=radius
 return radius
end


-- Paint jobs the player can pick from (debug panel for now). Enemies get
-- their color from data/enemies.lua.
Render.PAINTS = require("src.paint").PRESETS

-- The backdrop: each place's own look of space (src/sky.lua).
function Render.background(cam, area, game)
	-- (on a lane: how far you've slowed, from the launch speed down to the
	-- speed you arrive at, brings up the destination's look)
	local toward, arrived
	if game and game.space then
		-- a system space lies in its planet's sky
		area = game.space.system
	elseif game and game.lane and game.trip and game.trip.moon then
		-- The entire moon corridor lies in the same planetary sky.
		area = game.trip.from
	elseif game and game.lane and game.trip and game.player and game.player.body and not game.player.body:isDestroyed() then
		toward = game.trip.to
		local s = game:toLane(Pose.position(game.player))
		local v0, v1 = game:shotLaunch(), T.laneEntrySpeed
		arrived = v0 > v1 and 1 - (game:shotSpeed(s) - v1) / (v0 - v1) or 0
		arrived = max(0, min(1, arrived)) ^ 2   -- (faint while you're still fast, most of it in the last stretch)
	end
	require("src.sky").draw(cam, area, toward, arrived)
end

local function drawLocalBoundary(game, labelAngle)
	if game.lane then return end
	lg.push("all")
	lg.setLineWidth(1)

	-- Arena edge: a faint dashed line where the soft brake starts (past
	-- it, you slow down and drift back: Game:applyBoundary). In an
	-- open-edge system that's well out past the map itself.
	local c = COLORS.edge
	lg.setColor(c[1], c[2], c[3], c[4] * 0.6)
	local E, n = game:edgeRadius(), 360
	-- (a map in a system space has no edge of its own)
	if E == math.huge then n = 0 end
	for i = 0, n - 1, 2 do
		local a1, a2 = i / n * pi * 2, (i + 1) / n * pi * 2
		lg.line(cos(a1) * E, sin(a1) * E, cos(a2) * E, sin(a2) * E)
	end
	local R = game.arenaRadius
	-- the ways out to moons (src/moons.lua): a solid, brighter stretch of
	-- it, with ticks pointing out. Cross it heading out and you're off.
	local arc = T.departArc / 2 / R
	for _, g in ipairs(game.moonGates or {}) do
		local pts = {}
		for i = 0, 32 do
			local a = g.a - arc + 2 * arc * i / 32
			pts[#pts + 1] = cos(a) * R; pts[#pts + 1] = sin(a) * R
		end
		lg.setColor(0.6, 0.9, 1, 0.55)
		lg.setLineWidth(outline(3))
		lg.line(pts)
		lg.setColor(0.6, 0.9, 1, 0.3)
		for i = 0, 8 do
			local a = g.a - arc + 2 * arc * i / 8
			lg.line(cos(a) * R, sin(a) * R, cos(a) * (R + 500), sin(a) * (R + 500))
		end
		lg.setLineWidth(1)
	end

	if labelAngle then
		-- The label belongs to this map edge, never to the camera.
		local x,y=cos(labelAngle)*game.arenaRadius,sin(labelAngle)*game.arenaRadius
		lg.push();lg.translate(x,y);lg.scale(screenPx)
		lg.setColor(.6,.9,1,.55);lg.setLineWidth(1)
		lg.line(0,0,cos(labelAngle)*22,sin(labelAngle)*22)
		lg.translate(cos(labelAngle)*22,sin(labelAngle)*22)
		local tx,ty,align=-125,sin(labelAngle)>0 and 0 or -18,"center"
		if cos(labelAngle)>.4 then tx,ty,align=0,-8,"left"
		elseif cos(labelAngle)<-.4 then tx,ty,align=-250,-8,"right" end
		lg.printf(game.field.name:upper().." / LOCAL SPACE",tx,ty,250,align)
		lg.pop()
	end
	lg.pop()
end

-- Re-entry glow: a hot plasma sheath on the leading side of anything
-- ploughing through the atmosphere (e.reentry, set by Game:updateAtmosphere).
local function drawReentry(e, size)
	local h = e.reentry
	if not h then return end
	local x, y = Pose.position(e)
	local dx, dy = e.reentryX, e.reentryY
	local flick = 0.85 + love.math.random() * 0.3
	lg.setBlendMode("add")
	for k = 4, 1, -1 do
		local r = size * (0.6 + k * 0.3 + h * 0.5) * flick
		lg.setColor(1, 0.35 + k * 0.12, 0.1 + k * 0.08, (0.12 + 0.2 * h) * (1.2 - k * 0.2))
		lg.circle("fill", x + dx * size * 0.4, y + dy * size * 0.4, r)
	end
	-- white-hot core on the leading edge
	lg.setColor(1, 0.95, 0.8, 0.6 * h * flick)
	lg.circle("fill", x + dx * size * 0.8, y + dy * size * 0.8, size * (0.25 + 0.3 * h))
	-- flames streaming behind
	lg.setLineWidth(max(2, size * 0.18))
	for k = -2, 2 do
		local ox, oy = -dy * k * size * 0.3, dx * k * size * 0.3
		local len = size * (2.5 + 4 * h) * (1 - math.abs(k) * 0.18) * flick
		lg.setColor(1, 0.55, 0.2, (0.25 + 0.4 * h) * (1 - math.abs(k) * 0.25))
		lg.line(x + ox, y + oy, x + ox - dx * len, y + oy - dy * len)
	end
	lg.setBlendMode("alpha")
end

local ROCK_FILL, ROCK_LINE = { 0.24, 0.24, 0.27 }, { 0.6, 0.62, 0.68 }

-- Debris is drawn as two filled polygons, the outline as the same shape a
-- little bigger underneath in the line colour: filled polygons batch into
-- a single draw call however many there are, where outlines (lines) are
-- built shape by shape on the CPU.
local polyA, polyB = {}, {}
-- How rare ore shows in rock and ice (src/rock_chips.lua).
local RARE_LOOK = {
	gold_ore = { line = { 0.92, 0.74, 0.32 }, fleck = { 1, 0.92, 0.62 }, chip = { 0.62, 0.48, 0.2 } },
	cryo_crystal = { fill = { 0.47, 0.27, 0.63 }, line = { 0.78, 0.6, 1 } },
}
local RockChips = require("src.rock_chips")
local function drawAsteroid(e,time, drawX, drawY)
 if e.exhaustHit and e.verts and time and time-e.exhaustHit<.3 then
  local x,y=drawX,drawY
  if not x then x,y=Pose.position(e) end
  lg.push('all');lg.translate(x,y);lg.rotate(Pose.angle(e))
  lg.setColor(1,.35,.05,math.max(0,1-(time-e.exhaustHit)/.3))
  lg.setLineWidth(outline(5));lg.polygon('line',e.verts);lg.pop()
 end
	drawReentry(e, e.radius)
	local x, y = drawX, drawY
	if not x then x, y = Pose.position(e) end
	if not e.giant and e.verts and e.debris ~= "sat" and not e.reentry then
		local s, a = e.shade, Pose.angle(e)
		local f, l = e.fill or ROCK_FILL, e.line or ROCK_LINE
		local k = 1 + outline(2) / (e.radius * 0.8)
		local c, sn = cos(a), sin(a)
		local v = e.verts
		local n = #v
		for i = 1, n, 2 do
			local vx, vy = v[i], v[i + 1]
			local rx, ry = vx * c - vy * sn, vx * sn + vy * c
			polyA[i], polyA[i + 1] = x + rx * k, y + ry * k
			polyB[i], polyB[i + 1] = x + rx, y + ry
		end
		for i = n + 1, max(#polyA, #polyB) do polyA[i], polyB[i] = nil, nil end
		local R = e.radius
		-- a point given in units of the radius, turned with the rock
		local rare = e.rare and RARE_LOOK[e.rare]
		-- a shape in the rock's own frame, turned and placed
		local function place(p)
			for i = 1, #p, 2 do
				local px, py = p[i], p[i + 1]
				polyA[i], polyA[i + 1] = x + px * c - py * sn, y + px * sn + py * c
			end
			for i = #p + 1, #polyA do polyA[i] = nil end
			return polyA
		end
		if e.debris == "ice" then
			-- clear ice: the stars show through it, and so does a crystal
			-- frozen inside (src/rock_chips.lua)
			if rare and e.chip then
				lg.setColor(rare.fill)
				lg.polygon("fill", polyB)
				lg.setColor(rare.line)
				lg.setLineWidth(outline(1.5))
				lg.polygon("line", polyB)
				return
			end
			if rare and e.core then
				place(e.core)
				lg.setColor(rare.fill)
				lg.polygon("fill", polyA)
				lg.setColor(rare.line)
				lg.setLineWidth(outline(1.5))
				lg.polygon("line", polyA)
			end
			lg.setColor(f[1] * s, f[2] * s, f[3] * s, 0.55)
			lg.polygon("fill", polyB)
			lg.setColor(l[1] * s, l[2] * s, l[3] * s)
			lg.setLineWidth(outline(2))
			lg.polygon("line", polyB)
			-- a frost glint across the face
			lg.setColor(1, 1, 1, 0.14)
			local gx, gy = -R * 0.25, -R * 0.25
			lg.circle("fill", x + gx * c - gy * sn, y + gx * sn + gy * c, R * 0.3, 12)
			return
		end
		lg.setColor(l[1] * s, l[2] * s, l[3] * s)
		lg.polygon("fill", polyA)
		if rare and e.chip then
			-- a rare chip is the ore itself
			lg.setColor(rare.chip)
		else
			lg.setColor(f[1] * s, f[2] * s, f[3] * s)
		end
		lg.polygon("fill", polyB)
		if rare and not e.chip and e.core then
			if e.opened then
				-- cut open: the core is a gold face in the stone
				place(e.core)
				lg.setColor(rare.chip)
				lg.polygon("fill", polyA)
				lg.setColor(rare.line)
				lg.setLineWidth(outline(1.5))
				lg.polygon("line", polyA)
			end
			-- veins running in toward it (where the stone is still there)
			local v, inside = e.verts, RockChips.inside
			lg.setColor(rare.line)
			lg.setLineWidth(max(1, e.radius0 and e.radius0 * 0.04 or R * 0.04))
			for _, line in ipairs(e.veins or {}) do
				for i = 1, #line - 2, 2 do
					local ax, ay, bx, by = line[i], line[i + 1], line[i + 2], line[i + 3]
					if inside(v, ax, ay) and inside(v, bx, by) then
						lg.line(x + ax * c - ay * sn, y + ax * sn + ay * c, x + bx * c - by * sn, y + bx * sn + by * c)
					end
				end
			end
			if not e.opened then
				-- a glint where each vein meets the core
				lg.setColor(rare.fleck)
				for _, line in ipairs(e.veins or {}) do
					local ax, ay = line[3], line[4]
					if inside(v, ax, ay) then lg.circle("fill", x + ax * c - ay * sn, y + ax * sn + ay * c, max(1.5, R * 0.04), 6) end
				end
			end
		end
		return
	end
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(e))
	local s = e.shade
	if e.giant then
		lg.setColor(0.2 * s, 0.19 * s, 0.21 * s)
		for _, t in ipairs(e.tris) do lg.polygon("fill", t) end
		-- a few craters so it reads as rock at any zoom
		lg.setColor(0.15 * s, 0.14 * s, 0.16 * s)
		for _, c in ipairs(e.craters) do lg.circle("fill", c[1], c[2], c[3]) end
		lg.setColor(0.6 * s, 0.58 * s, 0.62 * s)
		lg.setLineWidth(outline(3))
		lg.polygon("line", e.outline)
	else
		local f, l = e.fill or ROCK_FILL, e.line or ROCK_LINE
		if e.debris == "sat" then
			-- a boom out to two long solar wings, each split into cells
			local r = e.radius
			local h, w0, w1 = r * 0.16, r * 0.55, r * 1.25
			lg.setLineWidth(outline(1))
			lg.setColor(l[1] * s, l[2] * s, l[3] * s, 0.8)
			lg.line(-w1, 0, w1, 0)
			for side = -1, 1, 2 do
				local x0 = side > 0 and w0 or -w1
				lg.setColor(0.12, 0.2, 0.42)
				lg.rectangle("fill", x0, -h, w1 - w0, h * 2)
				lg.setColor(0.35, 0.5, 0.8, 0.7)
				for k = 1, 3 do
					local cx = x0 + (w1 - w0) * k / 4
					lg.line(cx, -h, cx, h)
				end
				lg.rectangle("line", x0, -h, w1 - w0, h * 2)
			end
			-- a dish on the bus
			lg.setColor(l[1] * s, l[2] * s, l[3] * s)
			lg.arc("line", "open", 0, -r * 0.45, r * 0.22, 0.2, pi - 0.2)
		end
		if e.verts then
			lg.setColor(f[1] * s, f[2] * s, f[3] * s)
			lg.polygon("fill", e.verts)
			lg.setColor(l[1] * s, l[2] * s, l[3] * s)
			lg.setLineWidth(outline(2))
			lg.polygon("line", e.verts)
		else
			lg.setColor(f[1] * s, f[2] * s, f[3] * s)
			lg.circle("fill", 0, 0, e.radius * 0.9)
			lg.setColor(l[1] * s, l[2] * s, l[3] * s)
			lg.circle("line", 0, 0, e.radius * 0.9)
		end
		if e.debris == "sat" and (e.blink + love.timer.getTime()) % 1.5 < 0.2 then
			lg.setColor(0.4, 1, 0.5)
			lg.circle("fill", 0, 0, max(3, e.radius * 0.12))
		elseif e.debris == "ice" then
			-- a frost glint across the face
			lg.setColor(1, 1, 1, 0.18)
			lg.circle("fill", -e.radius * 0.25, -e.radius * 0.25, e.radius * 0.3)
		end
	end
	lg.pop()
	-- heated rock: glowing orange over its whole face
	if e.reentry then
		lg.setBlendMode("add")
		lg.setColor(1, 0.45, 0.15, 0.45 * e.reentry)
		if e.verts then
			lg.push()
			lg.translate(x, y)
			lg.rotate(Pose.angle(e))
			lg.polygon("fill", e.verts)
			lg.pop()
		else
			lg.circle("fill", x, y, e.radius * 0.9)
		end
		lg.setBlendMode("alpha")
	end
end

local function drawStructure(game, e)
	-- a turning structure (the Heaven-Ladder's ring): its verts are in world
	-- coordinates, so draw them through its body's transform
	local moving = e.body:getType() ~= "static"
	if moving then
		local bx, by = Pose.position(e)
		lg.push()
		lg.translate(bx, by)
		lg.rotate(Pose.angle(e))
	end
	local fill = (e.role == "hub") and { 0.2, 0.23, 0.28 } or (e.role == "ladder" or e.role == "tether") and { 0.26, 0.17, 0.13 } or { 0.16, 0.18, 0.22 }
	lg.setColor(fill)
	lg.polygon("fill", e.verts)
	lg.setColor(0.5, 0.58, 0.68)
	lg.setLineWidth(outline(2))
	lg.polygon("line", e.verts)
	-- running lights on every corner, blinking out of step
	local on = ((game.time + e.blink) % 1.6) < 0.25
	if on then
		local r = max(4, 3 * screenPx)
		lg.setColor(e.role == "ring" and { 1, 0.35, 0.3 } or { 0.5, 0.9, 1 })
		for i = 1, #e.verts, 2 do lg.circle("fill", e.verts[i], e.verts[i + 1], r) end
	end
	-- the Heaven-Ladder's lit windows (src/transit.lua): warm rooms, a
	-- dimmer corridor row down the middle, the odd green or cyan room
	if e.windows then
		local s = max(5, 1.6 * screenPx)
		local WIN = { { 1, 0.82, 0.5, 0.9 }, { 0.45, 0.95, 0.55, 0.75 }, { 0.55, 0.9, 1, 1 }, { 1, 0.6, 0.25, 0.8 } }
		local last
		for _, w in ipairs(e.windows) do
			if w[3] ~= last then lg.setColor(WIN[w[3]]); last = w[3] end
			lg.rectangle("fill", w[1] - s, w[2] - s * 0.6, s * 2, s * 1.2)
		end
	end
	-- gate lights either side of a gap in the ring: green, pulsing
	if e.gate and e.gate > 0 then
		local r = max(10, 5 * screenPx)
		local glow = 0.5 + 0.5 * math.sin(game.time * 4)
		lg.setColor(0.4, 1, 0.55, 0.5 + 0.5 * glow)
		local v = e.verts
		if e.gate % 2 == 1 then
			lg.circle("fill", (v[1] + v[7]) / 2, (v[2] + v[8]) / 2, r)
		end
		if e.gate >= 2 then
			lg.circle("fill", (v[3] + v[5]) / 2, (v[4] + v[6]) / 2, r)
		end
	end
	if moving then lg.pop() end
end

local BARREL = { S = 7, M = 10, L = 16 }
local TURRET = { S = 4, M = 6, L = 9 }   -- turret base radius

-- A wheel station: smooth ring, spokes and hub, with lit windows along
-- the ring that turn with it.
local function drawStation(game, e)
	local x, y = Pose.position(e)
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(e))
	-- the layout's parts (src/stations.lua), then their windows and beacons
	local col = e.def.color or { 0.55, 0.63, 0.74 }
	local function dark(c) return { c[1] * 0.37, c[2] * 0.37, c[3] * 0.37 } end
	local function same(c) return c end
	-- rotors first (under the core's docks and piers), each turned about
	-- its pivot by how far it has come round relative to the core
	local core = e.body:getAngle()
	local function rotors(over)
		for _, r in ipairs(e.rotors or {}) do
			if (r.over or false) == over then
				local parts = e.def.rotorParts[r.name]
				lg.push()
				lg.translate(r.x, r.y)
				lg.rotate(Pose.angle(r) - core)
				HullShape.draw(e.def, col, dark, same, outline(2), parts, r.x, r.y)
				HullShape.drawLights(e.def, game.time, screenPx, parts, r.x, r.y)
				lg.pop()
			end
		end
	end
	rotors(false)
	HullShape.draw(e.def, col, dark, same, outline(2), e.def.staticParts)
	HullShape.drawLights(e.def, game.time, screenPx, e.def.staticParts)
	rotors(true)
	-- turrets: a base and barrels, turned to where each is aiming (twice a
	-- ship mount's size, and never smaller than a few pixels)
	for _, w in ipairs(e.weapons or {}) do
		local sz = w.module.size
		local r = max((TURRET[sz] or 5) * 2, 4 * screenPx)
		local len = max((BARREL[sz] or 8) * 3, 7 * screenPx)
		local thick = max(((sz == "L") and 5 or (sz == "M") and 4 or 3) * 2, 2 * screenPx)
		lg.push()
		lg.translate(w.slot.x, w.slot.y)
		lg.rotate(w.aim or 0)
		lg.setColor(data.LASERS[w.w.kind] and (w.w.color or { 0.6, 0.95, 1 }) or { 0.75, 0.78, 0.82 })
		if w.mount == "bay" then
			-- (drawn below)
		elseif w.bay then
			lg.rectangle("fill", -r * 0.2, -r * 0.8, r * 1.6, r * 1.6)
		else
			local n, gap = w.w.barrels or 1, (w.w.barrelGap or 8) * 2
			for b = 1, n do
				local off = (b - (n + 1) / 2) * gap
				lg.rectangle("fill", 0, off - thick / 2, len, thick)
			end
		end
		if w.mount == "bay" then
			-- a fixed launch bay: a box with its mouth along the heading,
			-- lit red while it has a target
			lg.setColor(col[1] * 0.3, col[2] * 0.3, col[3] * 0.3)
			lg.rectangle("fill", -r * 1.4, -r, r * 2.8, r * 2)
			lg.setColor(w.target and { 1, 0.4, 0.35 } or col)
			lg.setLineWidth(outline(1.5))
			lg.rectangle("line", -r * 1.4, -r, r * 2.8, r * 2)
			lg.rectangle("fill", r * 1.1, -r * 0.6, r * 0.3, r * 1.2)
		else
			lg.setColor(col[1] * 0.3, col[2] * 0.3, col[3] * 0.3)
			lg.circle("fill", 0, 0, r)
			lg.setColor(w.target and { 1, 0.4, 0.35 } or col)
			lg.setLineWidth(outline(1.5))
			lg.circle("line", 0, 0, r)
		end
		lg.pop()
	end
	-- Berth lights show occupancy in green and delivery reservations in cyan.
	local berths = e.def.berths
	if berths and #berths > 0 then
		local taken = {}
		for _, o in ipairs(game.entities) do
			local ds = o.dockState
			if ds and ds.station == e and ds.berth then taken[ds.berth] = true end
		end
  local record=game:stationParkingRecord(e)
  for _,rec in ipairs(game:stationRoster(e)) do
   local slot=rec.mooring and record.moorings and record.moorings[rec.mooring]
   if slot and slot.berth then taken[slot.berth]=true end
  end
		local reserved = {}
		for _, claim in ipairs(require('src.dealer_parking').claims(game.universe, e.locationId or e.key)) do
			if claim.mooring then reserved[claim.mooring] = true end
		end
		lg.setLineWidth(outline(1.5))
		for i, b in ipairs(berths) do
			lg.push()
			lg.translate(b.x, b.y)
			lg.rotate(math.rad(b.heading))
			local L, W = (b.maxLength or b.size * 2) / 2, (b.maxWidth or b.size * 1.1) / 2
			if reserved[i] then
				lg.setColor(0.35, 0.86, 1, 0.14)
				lg.rectangle("fill", -L, -W, L * 2, W * 2)
				lg.setColor(0.35, 0.86, 1, 0.65)
				lg.line(-L, W, L, -W)
			else
				lg.setColor(0.95, 0.75, 0.25, 0.35)
			end
			lg.rectangle("line", -L, -W, L * 2, W * 2)
			local t = min(L, W) * 0.3
			if reserved[i] then lg.setColor(0.35, 0.86, 1, 0.85) else lg.setColor(0.95, 0.75, 0.25, 0.8) end
			for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
				local cx, cy = c[1] * L, c[2] * W
				lg.line(cx - c[1] * t, cy, cx, cy, cx, cy - c[2] * t)
			end
			lg.setColor(taken[i] and { 0.4, 1, 0.55 } or reserved[i] and { 0.35, 0.86, 1 } or { 0.95, 0.75, 0.25 })
			lg.circle("fill", L, 0, max(4, 2.5 * screenPx))
			lg.pop()
		end
	end
	-- each dock's door and runway, in the dock's own frame (a tunnel gets
	-- both ends)
	local busy = false
	for _, o in ipairs(game.entities) do
		if o.dockState and o.dockState.station == e and not o.dockState.done then busy = true end
	end
	for _, d in ipairs(e.docks or { e.dock }) do
	for _, side in ipairs(d.both and { 1, -1 } or { 1 }) do
		lg.push()
		lg.rotate(d.a or 0)
		lg.translate(d.xc or 0, d.yc or 0)
		lg.scale(side, side)
		local x2, hw = d.x2, d.hw
		-- the door: hazard-striped, lit while a ship is coming in. The
		-- stripes sit centred in six equal bands, so the far end of a
		-- tunnel (this frame turned half round) lines up with the near one.
		local dw = hw * 0.7
		lg.setColor(0.09, 0.1, 0.13)
		lg.rectangle("fill", x2 - d.wall, -dw, d.wall, dw * 2)
		lg.setColor(busy and { 0.4, 1, 0.55 } or { 0.95, 0.75, 0.25 })
		for k = -3, 2 do
			local y0 = dw * k / 3 + dw / 12
			lg.rectangle("fill", x2 - d.wall, y0, d.wall, dw / 6)
		end
		-- Runway lights: two rows running out from the door, plus a centre
		-- line of strobes chasing in toward it. Lights only: nothing out
		-- there collides.
		local lr = max(5, 3 * screenPx)
		local step = 80
		local n = floor(d.runway / step)
		for i = 0, n do
			local lx = x2 + 30 + i * step
			local fade = 1 - i / (n + 1) * 0.6
			lg.setColor(0.35, 1, 0.5, 0.75 * fade)
			lg.circle("fill", lx, dw, lr)
			lg.circle("fill", lx, -dw, lr)
			local phase = (game.time * 1.6 + i / n) % 1
			if phase < 0.12 then
				lg.setColor(1, 1, 1, fade)
				lg.circle("fill", lx, 0, lr * 1.8)
			else
				lg.setColor(1, 1, 1, 0.12 * fade)
				lg.circle("fill", lx, 0, lr)
			end
		end
		lg.setColor(1, 0.7, 0.2, (game.time % 0.8) < 0.4 and 1 or 0.35)
		lg.circle("fill", x2, hw, lr * 1.4)
		lg.circle("fill", x2, -hw, lr * 1.4)
		lg.pop()
	end
	end
 local record=game:stationParkingRecord(e)
 local forSale={}
 for _,lot in ipairs(require('src.dealers').lots(game.universe,e)) do forSale[lot]=true end
 for _,rec in ipairs(game:stationRoster(e)) do
  local slot=rec.mooring and record.moorings and record.moorings[rec.mooring]
  if slot then
   local pose=game:berthPose(e,rec.mooring,rec.hull) or slot
   lg.push();lg.translate(pose.x,pose.y);lg.rotate(math.rad(pose.heading or 0))
   local tint=rec.color or rec.paint and require('src.paint').preset(rec.paint) or {.55,.8,.85}
   local hull=data.hulls[rec.hull];local loadout=rec.loadout or hull.loadout
   local dark={tint[1]*.22,tint[2]*.22,tint[3]*.22}
   local weapons=require('src.weapon_visual')
   weapons.drawLoadout(hull,loadout,tint,dark,outline(1.5),false)
   HullShape.draw(hull,tint,function(c)return {c[1]*.22,c[2]*.22,c[3]*.22}end,
    function(c)return c end,outline(1.5))
   weapons.drawLoadout(hull,loadout,tint,dark,outline(1.5),true)
   lg.pop()
   if forSale[rec] then forSaleSign(pose.x,pose.y,data.hulls[rec.hull],Pose.angle(e)) end
  end
 end
	lg.pop()
end

-- A cloud city: a station layout (src/stations.lua) like any other, then
-- the haze: every part below the cloud tops fades into the planet.
local function drawCity(game, e)
	drawStation(game, e)
	local w = game.well
	local c = w and w.planet and w.planet.hue or { 0.85, 0.65, 0.45 }
	local x, y = Pose.position(e)
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(e))
	for _, p in ipairs(e.def.parts) do
		local depth = (p.cy - e.cloudY) / 3000
		if depth > 0 and p.tris and (p.layer or "hull") == "hull" then
			lg.setColor(c[1], c[2], c[3], min(0.75, depth * 0.45))
			for _, t in ipairs(p.tris) do lg.polygon("fill", t) end
		end
	end
	lg.pop()
end

-- A navigation buoy uses its F2 prop, or the original beacon when unassigned.
local function drawBuoy(game, e)
	local x, y = Pose.position(e)
 local def=e.propId and data.wrecks[e.propId]
 if def then
  local scale=e.propScale or 1
  local col=def.color or {.55,.63,.74}
  lg.push();lg.translate(x,y);lg.rotate(Pose.angle(e));lg.scale(scale)
  HullShape.draw(def,col,function(c)return {c[1]*.37,c[2]*.37,c[3]*.37} end,
   function(c)return c end,outline(2)/scale)
  HullShape.drawLights(def,game.time,screenPx/scale)
  lg.pop()
  return
 end
	local px = screenPx
	local r = max(14, 5 * px)
	local t = (game.time * 0.5 + e.blink) % 1
	lg.setColor(1, 0.75, 0.25, 0.35 * (1 - t))
	lg.setLineWidth(outline(2))
	lg.circle("line", x, y, r * (1.5 + t * 6))
	lg.setColor(0.2, 0.22, 0.26)
	lg.circle("fill", x, y, r, 6)
	lg.setColor(0.6, 0.66, 0.74)
	lg.circle("line", x, y, r, 6)
	lg.setColor(1, 0.75, 0.25, t < 0.15 and 1 or 0.4)
	lg.circle("fill", x, y, r * 0.4)
end

-- Mass drivers: a capture ring at the breech and a rail running outward,
-- with lights chasing along it in the direction it fires.
local function drawBreech(e)
	local x, y = Pose.position(e)
	local h = (e.barrel or T.driverBarrel) / 2
	return x - cos(e.angle) * h, y - sin(e.angle) * h
end

local function drawDriver(game, e)
	local x, y = drawBreech(e)
	local p = e.driverShip or game.player
	local busy = p and not p.dead and ((p.launch and p.launch.driver==e) or (p.driverTractor and p.driverTractor.driver==e) or (game.driverMenu and game.driverMenu.driver == e))
	-- a site's acceleration gate (src/sites.lua) is the same machine, smaller,
	-- its coils lit in the site's colour, its breech red while it's locked
	local len, hw = e.barrel or T.driverBarrel, e.hw or 80
	local coil = e.color or { 0.6, 0.95, 1 }
	local locked = e.gate and not game:gateOpen(e)
	local lr = max(5, 3 * screenPx)
	lg.push()
	lg.translate(x, y)
	lg.rotate(e.angle)
	-- the barrel: a long armoured rail running out from the breech
	lg.setColor(0.2, 0.23, 0.28)
	lg.rectangle("fill", 0, -hw, len, hw * 2)
	lg.setColor(0.55, 0.63, 0.74)
	lg.setLineWidth(outline(2))
	lg.rectangle("line", 0, -hw, len, hw * 2)
	for k = 1, 6 do
		local cx = len * k / 7
		lg.line(cx, -hw, cx, hw)
	end
	-- coils lighting up down the barrel, faster while it's firing
	local rate = p and p.launch and 3 or 0.8
	for i = 0, 9 do
		local k = (i / 10 + game.time * rate) % 1
		lg.setColor(coil[1], coil[2], coil[3], (locked and 0.25 or 0.8) * (1 - k))
		lg.rectangle("fill", k * len - 8, -hw + 10, 16, hw * 2 - 20)
	end
	-- the breech: hazard-striped, lit green while it has you
	local dw, wall = hw * 1.3, 60
	lg.setColor(0.09, 0.1, 0.13)
	lg.rectangle("fill", -wall, -dw, wall, dw * 2)
	lg.setColor(locked and { 1, 0.3, 0.25 } or busy and { 0.4, 1, 0.55 } or { 0.95, 0.75, 0.25 })
	for k = -3, 2 do
		lg.rectangle("fill", -wall, dw * k / 3, wall, dw / 6)
	end
	-- runway lights back along the approach, strobes chasing in to the
	-- breech; off while someone's in it (the gun swings, they'd only mislead)
	-- drawn on the edges of the zone that actually catches you
	local rw = e.zoneWidth or T.driverZoneWidth
	local step = 75
	local n = floor((e.zone or T.driverZone) / step)
	for i = 0, (busy or locked) and -1 or n do
		local lx = -wall - 30 - i * step
		local fade = 1 - i / (n + 1) * 0.6
		lg.setColor(0.35, 1, 0.5, 0.75 * fade)
		lg.circle("fill", lx, rw, lr)
		lg.circle("fill", lx, -rw, lr)
		local phase = (game.time * 1.6 + i / n) % 1
		if phase < 0.12 then
			lg.setColor(1, 1, 1, fade)
			lg.circle("fill", lx, 0, lr * 1.8)
		else
			lg.setColor(1, 1, 1, 0.12 * fade)
			lg.circle("fill", lx, 0, lr)
		end
	end
	lg.setColor(1, 0.7, 0.2, (game.time % 0.8) < 0.4 and 1 or 0.35)
	lg.circle("fill", -wall, dw, lr * 1.4)
	lg.circle("fill", -wall, -dw, lr * 1.4)
	lg.circle("fill", len, hw, lr * 1.4)
	lg.circle("fill", len, -hw, lr * 1.4)
	lg.pop()
end

-- The transit lane: a faint glow under its arc, fading out past its
-- edges the way the buff does, so the road reads without markings.
local function drawLane(game)
	local lane = game.lane
	-- a moon trip is just open space: no road drawn
	if game.trip and game.trip.moon then return end
	-- the stretch the camera can see, with room to spare, so the glow never
	-- ends on screen
	local cam = game.camera
	local cs = game:toLane(cam.x, cam.y)
	local w, h = lg.getDimensions()
	local view = sqrt(w * w + h * h) / cam.zoom + T.laneWidth * 2
	local W = T.laneWidth
	local s1, s2 = max(-lane.half, cs - view), min(lane.half, cs + view)
	local pts = {}
	for s = s1, s2, 300 do
		local x, y = game:fromLane(s, 0)
		pts[#pts + 1] = x
		pts[#pts + 1] = y
	end
	if #pts < 4 then return end
	-- the road fades out over its last stretch as the planet comes up
	local fade = max(0, min(1, (lane.half - cs) / 15000))
	-- (no glow under the road: the lane is just space, and its rocks)
	-- the far end
	if lane.half - cs < view then
		local x1, y1 = game:fromLane(lane.half, -W)
		local x2, y2 = game:fromLane(lane.half, W)
		lg.setColor(0.6, 0.95, 1, 0.5 * fade)
		lg.setLineWidth(outline(4))
		lg.line(x1, y1, x2, y2)
	end
end

-- The lane buff: a crackling outline round any ship inside a transit
-- lane.
local function drawLaneBuff(e)
	-- the mass driver's glow: while it's firing you, then fading off as
	-- its kick settles in the lane (not just for being in a lane)
	local K = e.laneKick
	local buff = e.driverProtected and 1 or K and max(0, 1 - K.t / T.laneKickTime) or e.laneFade
	if not buff or buff <= 0 or (e.dockState and e.dockState.done and not e.dockState.berth) then return end
	local x, y = Pose.position(e)
	local size = e.halfLength
	local hot = 0
	local flick = (0.85 + love.math.random() * 0.3) * buff
	lg.setBlendMode("add")
	for k = 3, 1, -1 do
		lg.setColor(0.45 + hot * 0.5, 0.85, 1 - hot * 0.4, (0.1 + 0.08 * hot) * (1.4 - k * 0.3))
		lg.circle("fill", x, y, size * (1 + k * 0.35 + hot * 0.4) * flick)
	end
	lg.setColor(0.8 + hot * 0.2, 0.95, 1, 0.5 + 0.3 * hot)
	lg.setLineWidth(max(1.5, size * 0.06))
	lg.circle("line", x, y, size * (1.15 + hot * 0.25) * flick, 24)
	-- streaks trailing behind, like re-entry flames but cold blue, longer
	-- the faster you go
	local vx, vy = e.body:getLinearVelocity()
	local sp = sqrt(vx * vx + vy * vy)
	if sp > 200 then
		local dx, dy = vx / sp, vy / sp
		local h = min(1.5, sp / T.laneEntrySpeed)
		lg.setLineWidth(max(2, size * 0.14))
		for k = -2, 2 do
			local ox, oy = -dy * k * size * 0.35, dx * k * size * 0.35
			local len = size * (2 + 4 * h) * (1 - math.abs(k) * 0.18) * flick
			lg.setColor(0.5, 0.85, 1, (0.18 + 0.25 * h) * (1 - math.abs(k) * 0.25) * buff)
			lg.line(x + ox, y + oy, x + ox - dx * len, y + oy - dy * len)
		end
	end
	lg.setBlendMode("alpha")
end

local PLANET_SEGMENTS = 2048   -- big planets need a smooth edge up close

-- Discs that size, made once into meshes (a 2048-sided shape
-- rebuilt every frame is expensive; a mesh is drawn in one call).
local meshes = {}
local function disc(r)
	local key = "d" .. r
	local m = meshes[key]
	if not m then
		local v = { { 0, 0 } }
		for i = 0, PLANET_SEGMENTS do
			local a = i / PLANET_SEGMENTS * pi * 2
			v[#v + 1] = { cos(a) * r, sin(a) * r }
		end
		m = lg.newMesh(v, "fan", "static")
		meshes[key] = m
	end
	return m
end

-- A gas giant's body: twelve see-through discs, each smaller than the last,
-- as one mesh of rings whose opacity is what that many discs add up to.
-- (Twelve discs drawn over each other blended most of the screen twelve
-- times whenever the planet was in view.)
local gasBodies = {}
local function gasBody(R)
	local m = gasBodies[R]
	if m then return m end
	local v, map = {}, {}
	for k = 1, 12 do
		local outer = floor(R * (1 - (k - 1) / 13))
		local inner = k < 12 and floor(R * (1 - k / 13)) or 0
		local alpha = 1 - (1 - 0.045) ^ k
		local base = #v
		for i = 0, PLANET_SEGMENTS do
			local a = i / PLANET_SEGMENTS * pi * 2
			v[#v + 1] = { cos(a) * outer, sin(a) * outer, 0, 0, 1, 1, 1, alpha }
			v[#v + 1] = { cos(a) * inner, sin(a) * inner, 0, 0, 1, 1, 1, alpha }
		end
		for i = 0, PLANET_SEGMENTS - 1 do
			local n = base + i * 2
			map[#map + 1] = n + 1; map[#map + 1] = n + 2; map[#map + 1] = n + 3
			map[#map + 1] = n + 2; map[#map + 1] = n + 4; map[#map + 1] = n + 3
		end
	end
	m = lg.newMesh(v, "triangles", "static")
	m:setVertexMap(map)
	gasBodies[R] = m
	return m
end

-- A big circle's outline, only the part of it on screen. (All 2048 sides
-- were worked into a line every frame, though up close a few dozen show.)
local unit
local function circleOutline(game, x, y, R)
	if not unit then
		unit = {}
		for i = 0, PLANET_SEGMENTS do
			local a = i / PLANET_SEGMENTS * pi * 2
			unit[i * 2 + 1], unit[i * 2 + 2] = cos(a), sin(a)
		end
	end
	local cam = game.camera
	local sw, sh = lg.getDimensions()
	local side = 2 * pi * R / PLANET_SEGMENTS
	local hw, hh = sw / 2 / cam.zoom + side + 8 * screenPx, sh / 2 / cam.zoom + side + 8 * screenPx
	local cx, cy = cam.x, cam.y
	local run, was, px, py = nil, false, nil, nil
	local whole = true
	for i = 0, PLANET_SEGMENTS do
		local qx, qy = x + unit[i * 2 + 1] * R, y + unit[i * 2 + 2] * R
		local on = math.abs(qx - cx) < hw and math.abs(qy - cy) < hh
		if on then
			if not run then
				run = {}
				if px then run[1], run[2] = px, py end   -- (the side coming in from off screen)
			end
			run[#run + 1] = qx; run[#run + 1] = qy
		else
			whole = false
			if run then
				run[#run + 1] = qx; run[#run + 1] = qy   -- (and the side going out)
				if #run >= 4 then lg.line(run) end
				run = nil
			end
		end
		px, py = qx, qy
	end
	if run then
		if whole then lg.circle("line", x, y, R, PLANET_SEGMENTS)
		elseif #run >= 4 then lg.line(run) end
	end
end

-- A ring's ice, drawn as one noise pattern over the screen (a shader):
-- fine streaks running round the planet over slower blotches, fixed to
-- the world like the rock in it, fading in and out at each band's edges
-- and thinned along the buoy corridors. It has no edges and no specks, so
-- it reads as the ring's body and never as something to hit.
-- bands: { inner, outer, alpha, fade in, fade out, peak, spread, floor }
-- round (x, y), peak and spread as in Fields.ringShape;
-- lanes: { ax, ay, bx, by } segments, clear their half width.
local ringShader
local RING_GLSL = [[
uniform vec2 center;
uniform vec4 bands[8];
uniform vec2 fades[8];
uniform vec3 shapes[8];
uniform int nBands;
uniform vec4 lanes[8];
uniform int nLanes;
uniform float laneClear;
uniform vec3 holes[8];
uniform int nHoles;
uniform float zoom;
uniform vec3 view;
#ifdef PIXEL
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
	               mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
	               mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
	// (the world point under this pixel: love batches the quad already
	// transformed, so it can't come from the vertex)
	vec2 wpos = view.xy + sc * view.z;
	vec2 p = wpos - center;
	float d = length(p);
	float a = 0.0;
	// (a band across, b.w: a straight stretch of belt, measured off its
	// centre line instead of round the middle)
	float dn = d;
	for (int i = 0; i < 8; i++) {
		if (i >= nBands) break;
		vec4 b = bands[i];
		vec2 f = fades[i];
		float bd = b.w > 0.5 ? abs(p.y) : d;
		float m = (f.x > 0.0 ? smoothstep(b.x, b.x + f.x, bd) : step(b.x, bd))
		        * (f.y > 0.0 ? 1.0 - smoothstep(b.y - f.y, b.y, bd) : step(bd, b.y));
		vec3 sh = shapes[i];
		if (sh.y > 0.0) { float k = (bd - sh.x) / sh.y; m *= max(sh.z, exp(-k * k)); }
		if (m * b.z > a) { a = m * b.z; dn = bd; }
	}
	// (none of it inside a map: the bubbles out in a belt)
	for (int i = 0; i < 8; i++) {
		if (i >= nHoles) break;
		a *= smoothstep(holes[i].z, holes[i].z + 8000.0, length(wpos - holes[i].xy));
	}
	if (a <= 0.0) discard;
	// streaks: tight across the ring, long round it (or along the belt)
	float n = noise(vec3(dn / 1400.0, p / 14000.0)) * 0.55
	        + noise(vec3(dn / 520.0 + 11.0, p / 7000.0)) * 0.3;
	// the finest only once it's more than a few pixels on screen
	n += noise(vec3(dn / 160.0 + 23.0, p / 2600.0)) * 0.15 * smoothstep(0.03, 0.12, zoom);
	float blot = noise(vec3(p / 5000.0, 3.0));
	float v = a * (0.25 + 1.3 * n * n + 0.35 * blot);
	for (int i = 0; i < 8; i++) {
		if (i >= nLanes) break;
		vec2 ab = lanes[i].zw - lanes[i].xy;
		float t = clamp(dot(wpos - lanes[i].xy, ab) / max(dot(ab, ab), 1.0), 0.0, 1.0);
		float e = length(wpos - lanes[i].xy - ab * t);
		v *= mix(0.3, 1.0, smoothstep(laneClear * 0.5, laneClear, e));
	}
	return vec4(color.rgb, v * color.a);
}
#endif
]]
local function drawRingNoise(game, x, y, bands, lanes, clear, color, holes)
	if #bands == 0 then return end
	local cam = game.camera
	local zoom = max(cam.zoom, 0.001)
	local w, h = lg.getDimensions()
	local hw, hh = w / 2 / zoom + 50 / zoom, h / 2 / zoom + 50 / zoom
	-- nothing of the ring on screen
	local lo, hi = math.huge, 0
	for _, b in ipairs(bands) do lo, hi = min(lo, b[1]), max(hi, b[2]) end
	local ax, ay = math.abs(cam.x - x), math.abs(cam.y - y)
	local nx, ny = max(ax - hw, 0), max(ay - hh, 0)
	if nx * nx + ny * ny > hi * hi or (ax + hw) ^ 2 + (ay + hh) ^ 2 < lo * lo then return end
	if not ringShader then
		local ok, sh = pcall(lg.newShader, RING_GLSL)
		ringShader = ok and sh or false
		if not ok then print("ring shader: " .. tostring(sh)) end
	end
	if not ringShader then return end
	local sh = ringShader
	local bs, fs, ss = {}, {}, {}
	for i = 1, min(#bands, 8) do
		local b = bands[i]
		bs[i] = { b[1], b[2], b[3], b.across and 1 or 0 }
		fs[i] = { b[4] or 0, b[5] or 0 }
		ss[i] = { b[6] or 0, b[7] or 0, b[8] or 0 }
	end
	sh:send("center", { x, y })
	sh:send("bands", unpack(bs))
	sh:send("fades", unpack(fs))
	if sh:hasUniform("shapes") then sh:send("shapes", unpack(ss)) end
	sh:send("nBands", #bs)
	sh:send("zoom", zoom)
	local wx0, wy0 = lg.inverseTransformPoint(0, 0)
	local wx1 = lg.inverseTransformPoint(1, 0)
	sh:send("view", { wx0, wy0, wx1 - wx0 })
	local ls = {}
	for i = 1, min(#(lanes or {}), 8) do ls[i] = lanes[i] end
	if sh:hasUniform("lanes") and #ls > 0 then sh:send("lanes", unpack(ls)) end
	if sh:hasUniform("nLanes") then sh:send("nLanes", #ls) end
	if sh:hasUniform("laneClear") then sh:send("laneClear", clear or 1) end
	local hs = {}
	for i = 1, min(#(holes or {}), 8) do hs[i] = holes[i] end
	if sh:hasUniform("holes") and #hs > 0 then sh:send("holes", unpack(hs)) end
	if sh:hasUniform("nHoles") then sh:send("nHoles", #hs) end
	lg.setShader(sh)
	if color then lg.setColor(color[1], color[2], color[3], 1) else lg.setColor(0.86, 0.9, 0.96, 1) end
	lg.rectangle("fill", cam.x - hw, cam.y - hh, hw * 2, hh * 2)
	lg.setShader()
end
-- how strong a ring band's ice shows, from its rock per million px^2
local function ringAlpha(perMillion) return min(0.16, 0.04 + perMillion * 0.25) end
-- a band's soft edge: a fifth of its width, at most 1500 px
local function ringFade(b1, b2) return min(1500, (b2 - b1) * 0.2) end

-- The planet, with a hazy atmosphere and dashed rings that turn with the
-- planet's field so you can see which way it drags you.

local cloudBands = {}
local viewX, viewY, viewW, viewH
local function drawPlanet(game, e)
	local x, y = Pose.position(e)
	local R, c = e.radius, e.hue
	-- nothing of it on screen (its drift rings reach R + 6000, a gas giant's
	-- own rings further): most of a map is out of sight of its planet, and
	-- the hazes and dashes were drawn all the same
	do
		local reach = R + 6200
		for _, band in ipairs(e.rings or {}) do if band[2] + 200 > reach then reach = band[2] + 200 end end
		local cam = game.camera
		local sw, sh = lg.getDimensions()
		if math.abs(x - cam.x) > sw / 2 / cam.zoom + reach or math.abs(y - cam.y) > sh / 2 / cam.zoom + reach then return end
		viewX, viewY, viewW, viewH = cam.x, cam.y, sw / 2 / cam.zoom, sh / 2 / cam.zoom
	end
	local w = game.well
	local dir = (w and w.swirl or 0) >= 0 and 1 or -1
	-- dashed rings that drift the way the well turns
	lg.setLineWidth(outline(2))
	for k = 1, 4 do
		local rr = R + k * 1500
		local n = floor(pi * rr / 900) * 2
		local turn = dir * game.time * 150 / rr
		lg.setColor(c[1], c[2], c[3], 0.16 - k * 0.025)
		-- (only the dashes on screen: a big planet has hundreds a ring)
		local dash = 2 * pi * rr / n
		local dw, dh = viewW + dash, viewH + dash
		for i = 0, n - 1, 2 do
			local a1 = turn + i / n * pi * 2
			local x1, y1 = x + cos(a1) * rr, y + sin(a1) * rr
			if math.abs(x1 - viewX) < dw and math.abs(y1 - viewY) < dh then
				local a2 = turn + (i + 1) / n * pi * 2
				lg.line(x1, y1, x + cos(a2) * rr, y + sin(a2) * rr)
			end
		end
	end
	if e.rock then
		-- an airless rock: lumpy, cratered, no haze
		local rk = e.rock
		if not rk.tris then rk.tris = love.math.triangulate(rk.outline) end
		lg.push()
		lg.translate(x, y)
		lg.setColor(c[1] * 0.4, c[2] * 0.4, c[3] * 0.4)
		for _, t in ipairs(rk.tris) do lg.polygon("fill", t) end
		for _, m in ipairs(rk.maria or {}) do
			lg.setColor(c[1] * 0.27, c[2] * 0.27, c[3] * 0.28)
			lg.circle("fill", m[1], m[2], m[3], 48)
		end
		for _, cr in ipairs(rk.craters) do
			lg.setColor(c[1] * 0.3, c[2] * 0.3, c[3] * 0.3)
			lg.circle("fill", cr[1], cr[2], cr[3], 32)
			lg.setColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55)
			lg.setLineWidth(outline(2))
			lg.circle("line", cr[1], cr[2], cr[3], 32)
		end
		lg.setColor(c[1], c[2], c[3], 0.9)
		lg.setLineWidth(outline(3))
		lg.polygon("line", rk.outline)
		lg.pop()
		return
	end
	if e.gas then
		-- its rings: the ice's noise, brighter where it's denser
		local bands = {}
		for i, band in ipairs(e.rings or {}) do
			local f = ringFade(band[1], band[2])
			bands[i] = { band[1], band[2], ringAlpha(band[3]), f, f }
		end
		drawRingNoise(game, x, y, bands)
		-- a gas giant: see-through bands thickening toward the middle
		lg.setColor(c[1], c[2], c[3], 1)
		lg.draw(gasBody(R), x, y)
		lg.setColor(c[1], c[2], c[3], 0.5)
		lg.setLineWidth(outline(3))
		circleOutline(game, x, y, R)
		return
	end
	-- atmosphere haze
	for k = 6, 1, -1 do
		lg.setColor(c[1], c[2], c[3], 0.05)
		lg.draw(disc(floor(R + k * 140)), x, y)
	end
	lg.setColor(c[1] * 0.35, c[2] * 0.35, c[3] * 0.4)
	lg.draw(disc(floor(R)), x, y)
	-- cloud bands, clipped to the disc (triangulated once per radius:
	-- love.math.triangulate every frame was the planet's main cost)
	lg.setColor(c[1] * 0.45, c[2] * 0.45, c[3] * 0.5)
	local bands = cloudBands[R]
	if not bands then
		bands = {}
		for k = -2, 2 do
			local y1, y2 = k * R * 0.3 - R * 0.05, k * R * 0.3 + R * 0.05
			local pts = {}
			for i = 0, 32 do
				local yy = y1 + (y2 - y1) * i / 32
				pts[#pts + 1] = sqrt(max(0, R * R - yy * yy)) * 0.98
				pts[#pts + 1] = yy
			end
			for i = 32, 0, -1 do
				local yy = y1 + (y2 - y1) * i / 32
				pts[#pts + 1] = -sqrt(max(0, R * R - yy * yy)) * 0.98
				pts[#pts + 1] = yy
			end
			for _, t in ipairs(love.math.triangulate(pts)) do bands[#bands + 1] = t end
		end
		cloudBands[R] = bands
	end
	lg.push()
	lg.translate(x, y)
	for _, t in ipairs(bands) do lg.polygon("fill", t) end
	lg.pop()
	lg.setColor(c[1], c[2], c[3], 0.9)
	lg.setLineWidth(outline(3))
	circleOutline(game, x, y, R)
end


local function drawShip(game, e)
	-- inside a station: not drawn (parked on a berth: drawn)
	if e.dockState and e.dockState.done and not e.dockState.berth then return end
	drawReentry(e, e.halfLength)
	drawLaneBuff(e)
	local x, y = Pose.position(e)
	local a = Pose.angle(e)
	local hull = e.hull
	local col = e.color
	local dark = { col[1] * 0.22, col[2] * 0.22, col[3] * 0.22 }

	lg.push()
	lg.translate(x, y)
	lg.rotate(a)
	if e.drawScale then lg.scale(e.drawScale) end

	-- Everything below is in the ship's own frame: +x is the nose, +y its right side.
	local R = hull.radius
	EngineVisual.draw(e,game.time)
	-- Maneuvering thrusters: small puffs on the side opposite the push.
	local function puff(px, py, dx, dy, k)
		local len = R * 0.45 * k * (0.8 + love.math.random() * 0.4)
		local qx, qy = -dy * 3, dx * 3
		lg.setColor(1, 0.6, 0.25, 0.75)
		lg.polygon("fill", px + qx, py + qy, px - qx, py - qy, px + dx * len, py + dy * len)
	end
	if math.abs(e.sideBurn) > 0.05 then
		local s = e.sideBurn > 0 and -1 or 1          -- pushing right fires the left-side jets
		local k = math.abs(e.sideBurn)
		puff(e.noseX * 0.4, s * R * 0.75, 0, s, k)
		puff(e.tailX * 0.5, s * R * 0.75, 0, s, k)
	end
	if math.abs(e.turnBurn or 0) > 0.05 then      -- jets helping a big hull turn
		local s = e.turnBurn > 0 and -1 or 1
		local k = math.abs(e.turnBurn)
		puff(e.noseX * 0.6, s * R * 0.75, 0, s, k)
		puff(e.tailX * 0.6, -s * R * 0.75, 0, -s, k)
	end
	if (e.foreBurn or 0) > 0.05 then                 -- jets standing in for the engine
		puff(e.tailX * 0.8, -R * 0.3, -1, 0, e.foreBurn)
		puff(e.tailX * 0.8, R * 0.3, -1, 0, e.foreBurn)
	end
	if e.retroBurn > 0.05 then
		puff(e.noseX * 0.6, -R * 0.35, 1, 0, e.retroBurn)
		puff(e.noseX * 0.6, R * 0.35, 1, 0, e.retroBurn)
	end

	-- Weapon barrels, each rotated to where its mount points it (slot.aim).
	-- Fixed and gimballed guns sit under the hull; turrets sit on top of it.
	local function barrel(w)
		require('src.weapon_visual').draw(w, col, dark, outline(1.5))
	end
	for _, w in ipairs(e.weapons) do
		if w.mount ~= "turret" then barrel(w) end
	end
	HullShape.draw(hull, col, function(c) return { c[1] * 0.22, c[2] * 0.22, c[3] * 0.22 } end,
		function(c) return c end, outline(2))
	if not e.unpiloted then   -- nobody aboard: running lights off
		HullShape.drawLights(hull, game.time, screenPx, nil, nil, nil,
			{ damage = 1 - (e.armor or e.stats.armor) / math.max(e.stats.armor, 1), flash = e.flash })
	end
	if e.flash > 0 then
		HullShape.draw(hull, col, function() return { 1, 1, 1, 0.8 } end)
	end
	for _, w in ipairs(e.weapons) do
		if w.mount == "turret" then barrel(w) end
	end
	require('src.berths').draw(e, outline)   -- ships riding on its berths
	lg.pop()

	-- Armor bar for damaged enemies
	if not e.isPlayer and e.armor < e.stats.armor then
		local wdt = hull.radius * 2
		local fr = e.armor / e.stats.armor
		lg.setColor(0, 0, 0, 0.6)
		lg.rectangle("fill", x - wdt / 2, y - hull.radius - 12, wdt, 4)
		lg.setColor(e.color)
		lg.rectangle("fill", x - wdt / 2, y - hull.radius - 12, wdt * fr, 4)
	end
end

-- Tractor beam: a soft line to whatever it's reeling in, and its reach
-- while the key is held; a fainter one to a wreck you're looting.
local function drawTractor(game)
	local p = game.player
	if not p or p.dead then return end
	local x, y = Pose.position(p)
	local c = COLORS.laser
	local held = game.looting
	if held and not held.removed and not p.intent.tractor then
		-- holding what you're looting: a fainter beam
		local tx, ty = Pose.position(held)
		lg.setColor(c[1], c[2], c[3], 0.15)
		lg.setLineWidth(5)
		lg.line(x, y, tx, ty)
		lg.setColor(c[1], c[2], c[3], 0.45)
		lg.setLineWidth(1)
		lg.line(x, y, tx, ty)
		return
	end
	if not p.intent.tractor then return end
	lg.setColor(c[1], c[2], c[3], 0.08)
	lg.setLineWidth(1)
	lg.circle("line", x, y, Ship.tractorRange(p) + p.hull.radius, 64)
	local k = p.tractorTarget
	if not k and p.towTarget and not p.towTarget.removed then
		local tx, ty = Pose.position(p.towTarget)
		k = { x = tx, y = ty }
	end
	if k then
		lg.setColor(c[1], c[2], c[3], 0.25)
		lg.setLineWidth(6)
		lg.line(x, y, k.x, k.y)
		lg.setColor(c[1], c[2], c[3], 0.7)
		lg.setLineWidth(1.5)
		lg.line(x, y, k.x, k.y)
	end
end

-- The same beam, for ships held at a satellite berth (src/satellites.lua):
-- from the satellite's docking module to the ship while it's pulled in,
-- fainter once it's moored. NPCs on a satellite work action (a refuel, a
-- hub visit) are held the same way.
local function satBeam(x1, y1, x2, y2, faint)
	local c = COLORS.laser
	lg.setColor(c[1], c[2], c[3], faint and 0.15 or 0.25)
	lg.setLineWidth(faint and 5 or 6)
	lg.line(x1, y1, x2, y2)
	lg.setColor(c[1], c[2], c[3], faint and 0.45 or 0.7)
	lg.setLineWidth(faint and 1 or 1.5)
	lg.line(x1, y1, x2, y2)
end
local function dockPoint(sat, i)
	local d = require("src.satellites").docks(sat.hull)[i or 1]
	if d then return Pose.point(sat, d.cx, d.cy) end
	return Pose.position(sat)
end
local function drawTractorBeams(game)
	local Sat = require("src.satellites")
	for _, e in ipairs(game.entities) do
		if e.kind == "ship" and not e.dead and e.body then
			local ds = e.dockState
			local sat, i, faint
			if ds and ds.station and ds.station.sat and ds.station.entity then
				sat, i, faint = ds.station.entity, ds.satBerthIndex, ds.done
			else
				local r = e.alifeId and game.universe.npcs[e.alifeId]
				local a = r and r.action
				if a and (a.operation == "satservice" or a.operation == "hubservice") and a.phase == "working" then
					sat, i, faint = Sat.entity(game, a.target.id), a.target.berth, true
				end
			end
			if sat and sat.body and not sat.body:isDestroyed() then
				local sx, sy = dockPoint(sat, i)
				local x, y = Pose.position(e)
				satBeam(sx, sy, x, y, faint)
			end
			if ds and ds.phase == "tractor" and ds.station.kind == "station" then
				local st, d = ds.station, ds.dock or ds.station.dock
				local sx, sy
				if ds.mooring then
					local p = ds.mooring
					local a = math.rad(p.heading or 0)
					sx, sy = Pose.point(st, p.x - cos(a)*45, p.y - sin(a)*45)
				else
					local a = d.a or 0
					local lx, ly = d.x2 * (ds.side or 1) + (d.xc or 0), d.yc or 0
					sx, sy = Pose.point(st, lx*cos(a) - ly*sin(a), lx*sin(a) + ly*cos(a))
				end
				local x, y = Pose.position(e)
				satBeam(sx, sy, x, y, false)
			end
			-- a station's tractor pushing it off the runway
			local push = e.runwayPush
			if push then
				local x, y = Pose.position(e)
				satBeam(push.x, push.y, x, y, false)
			end
		end
	end
end

-- Cargo containers: a corrugated box, brighter when it has cargo in it.
local function drawContainer(game, e)
	local x, y = Pose.position(e)
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(e))
	local c = COLORS.container
	local full = next(e.loot) ~= nil
	local w, h = e.w, e.h
	lg.setColor(c[1] * 0.18, c[2] * 0.18, c[3] * 0.18)
	lg.rectangle("fill", -w / 2, -h / 2, w, h)
	lg.setColor(c[1], c[2], c[3], full and 0.9 or 0.45)
	lg.setLineWidth(outline(1.5))
	lg.rectangle("line", -w / 2, -h / 2, w, h)
	lg.setLineWidth(outline(1))
	lg.setColor(c[1], c[2], c[3], full and 0.45 or 0.2)
	for i = 1, 5 do
		local lx = -w / 2 + w * i / 6
		lg.line(lx, -h / 2 + 3, lx, h / 2 - 3)
	end
	lg.pop()
end

-- What a tap of the tractor key would open: a ring around it.
local function drawLootHover(game)
	local e = game.hoverLoot
	if not e or e.removed then return end
	local x, y = Pose.position(e)
	lg.setColor(1, 1, 1, 0.55)
	lg.setLineWidth(outline(1.5))
	lg.circle("line", x, y, e.radius + 8, 48)
end

-- Husks: the dead ship's outline, burnt dark, with a faint glow of its
-- paint and the odd flicker of fire.
local function drawHusk(game, h)
	local x, y = Pose.position(h)
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(h))
	-- a working satellite (src/satellites.lua) is lit and in full colour;
	-- one out of fuel is dimmer, with most of its windows dark
	if h.sat and not h.part then
		local r = game.universe and game.universe.satellites and game.universe.satellites[h.sat]
		local dry = r and r.fuel and r.fuel <= 0
		local k = dry and 0.7 or 1.25
		HullShape.draw(h.hull, h.color, function(c) return dry and { c[1] * 0.7, c[2] * 0.7, c[3] * 0.7 } or c end,
			function(c) return { min(1, c[1] * k), min(1, c[2] * k), min(1, c[3] * k) } end, outline(1), h.partsLeft)
		HullShape.drawLights(h.hull, game.time, 1 / game.camera.zoom, h.partsLeft, nil, nil, dry and { damage = 0.85 } or nil)
		-- a forward base's moored hulls, each on its mooring (Sat.moorings:
		-- the design's berths, drawn like a carrier's)
		if r and r.kind == "fob" then
			local st = game.universe.stations and game.universe.stations["sat:" .. r.id]
			if st and ((st.hangar and #st.hangar > 0) or (st.tenants and #st.tenants > 0)) then
				local carried = {}
				for _, rec in ipairs(st.hangar or {}) do if rec.fobBerth then carried[rec.fobBerth] = rec end end
				for _, rec in ipairs(st.tenants or {}) do if rec.fobBerth then carried[rec.fobBerth] = rec end end
				require("src.berths").draw({ carried = carried, hull = { berths = require("src.satellites").moorings(r) } }, outline)
			end
		end
		lg.pop()
		return
	end
	-- a whole wreck, or one part broken off (drawn about its own centre)
	HullShape.draw(h.hull, h.color, function() return { 0.06, 0.06, 0.07 } end,
		function(c) return { c[1] * 0.35, c[2] * 0.35, c[3] * 0.35 } end, outline(2),
		h.part or h.partsLeft, h.part and h.part.cx, h.part and h.part.cy)
	local f = sin(game.time * 7 + h.flicker) * sin(game.time * 3.1 + h.flicker * 2)
	if f > 0.6 then
		lg.setColor(1, 0.55, 0.2, (f - 0.6) * 2)
		lg.circle("fill", h.part and 0 or h.tailX * 0.3, 0, 3)
	end
	lg.pop()
end

-- A mining drill: a shaft out of the nose with a spinning bit at the tip.
local function drawDrill(game, e, w)
	local wx, wy = Pose.point(e, w.slot.x or 0, w.slot.y or 0)
	local a = Pose.angle(e) + (w.aim or 0)
	local reach = (w.w.length or e.halfLength * 2) * w.extend
	-- it shudders while it bites into something
	if w.drillHit then
		local j = 1.5
		wx, wy = wx + (love.math.random() - 0.5) * j, wy + (love.math.random() - 0.5) * j
	end
	local ex, ey = wx + cos(a) * reach, wy + sin(a) * reach
	local px = 1 / game.camera.zoom
	lg.setColor(0.45, 0.47, 0.5)
	lg.setLineWidth(max(w.w.width or 6, 3 * px))
	lg.line(wx, wy, ex, ey)
	-- chain teeth running along the shaft, like a chainsaw
	if w.firing then
		local step, off = 7, (game.time * 140) % 7
		local nx, ny = -sin(a), cos(a)
		lg.setColor(0.9, 0.85, 0.7)
		for d = off, reach - 4, step do
			local cx, cy = wx + cos(a) * d, wy + sin(a) * d
			lg.line(cx + nx * 3, cy + ny * 3, cx + nx * 5 + cos(a) * 2, cy + ny * 5 + sin(a) * 2)
			lg.line(cx - nx * 3, cy - ny * 3, cx - nx * 5 - cos(a) * 2, cy - ny * 5 - sin(a) * 2)
		end
	end
	local r = w.w.bitSize or (9 + (({ S = 0, M = 4, L = 8 })[w.module.size] or 0))
	local spin = game.time * 30
	lg.setColor(0.85, 0.75, 0.45)
	for k = 0, 2 do
		local b = spin + k * pi * 2 / 3
		lg.polygon("fill", ex + cos(a) * r, ey + sin(a) * r,
			ex + cos(a + pi / 2) * r * 0.6 * cos(b), ey + sin(a + pi / 2) * r * 0.6 * cos(b),
			ex - cos(a + pi / 2) * r * 0.6 * cos(b), ey - sin(a + pi / 2) * r * 0.6 * cos(b))
	end
	lg.setLineWidth(1)
end

local function drawBeams(game)
	for _, e in ipairs(game.entities) do
		if (e.kind == "ship" or e.kind == "station") and e.weapons then
			for _, w in ipairs(e.weapons) do
				if w.w.kind == "drill" and (w.extend or 0) > 0 and e.body then drawDrill(game, e, w) end
				-- Lasers: a very bright flash per line that fades out over its life.
				local b = w.beams
				local age = b and (game.time - b.t)
				if b and age < b.life then
					local k = b.alpha or 1 -- a laser is on or off: no fade-out
					local c = b.color
					local px = 1 / game.camera.zoom
					local wd = (b.width or 1)
					lg.setBlendMode("add")
					for _, l in ipairs(b.lines) do
						-- A hit ends in a bright spot on the target; a miss
						-- fades out over the far part of its reach instead.
						local segs = l[5] and 1 or 12
						for sgi = 1, segs do
							local t0, t1 = (sgi - 1) / segs, sgi / segs
							local f = l[5] and 1 or min(1, (1 - t0) / 0.6)
							local x0, y0 = l[1] + (l[3] - l[1]) * t0, l[2] + (l[4] - l[2]) * t0
							local x1, y1 = l[1] + (l[3] - l[1]) * t1, l[2] + (l[4] - l[2]) * t1
							lg.setColor(c[1], c[2], c[3], 0.35 * k * f)
							lg.setLineWidth(max(18, 10 * px) * wd)
							lg.line(x0, y0, x1, y1)
							lg.setColor(c[1], c[2], c[3], 0.7 * k * f)
							lg.setLineWidth(max(8, 4 * px) * wd)
							lg.line(x0, y0, x1, y1)
							lg.setColor(1, 1, 1, k * f)
							lg.setLineWidth(max(3, 2 * px) * wd)
							lg.line(x0, y0, x1, y1)
						end
						if l[5] then
							lg.setColor(1, 1, 1, k)
							lg.circle("fill", l[3], l[4], (8 + love.math.random() * 4) * k * wd)
						end
					end
					lg.setBlendMode("alpha")
				end
			end
		end
	end
end

local SHELL = { S = 3, M = 4, L = 6 }
local AIRBURST_COLOR={.55,.9,1,1}
local TORPEDO = { S = 4, M = 10, L = 16 }
local MISSILE = { S = 3, M = 5, L = 8 }

-- Shots keep a minimum on-screen size, so they stay visible zoomed out.
-- A soft white ball, bright in the middle, fading to nothing at the edge
-- (blast flashes).
local glowImage
local engineGlow
local function glow()
	if not glowImage then
		local n = 128
		local d = love.image.newImageData(n, n)
		d:mapPixel(function(px, py)
			local dx, dy = (px + 0.5) / n * 2 - 1, (py + 0.5) / n * 2 - 1
			local a = max(0, 1 - sqrt(dx * dx + dy * dy))
			return 1, 1, 1, a * a
		end)
		glowImage = lg.newImage(d)
	end
	return glowImage
end

-- Draw the glow ball at x, y: radius r along angle a, stretched by `long`.
local function glowAt(x, y, r, a, long)
	local img = glow()
	local s = r * 2 / img:getWidth()
	lg.draw(img, x, y, a or 0, s * (long or 1), s, img:getWidth() / 2, img:getHeight() / 2)
end

-- A missile or torpedo's engine: a hot, flickering glow behind it, and a
-- big bright bloom for the first moments after launch.
engineGlow = function(game, p, r, px)
	local a = math.atan2(p.vy, p.vx)
	local tx, ty = p.x - cos(a) * r * 2.5, p.y - sin(a) * r * 2.5
	local fl = 0.85 + love.math.random() * 0.3
	local born = p.born and (game.time - p.born) or 1
	local launch = max(0, 1 - born / 0.35)
	lg.setBlendMode("add")
	lg.setColor(1, 0.55, 0.2, 0.55 * fl)
	glowAt(tx, ty, max(r * 6, 6 * px) * fl, a, 1.8)
	lg.setColor(1, 0.95, 0.8, 0.9)
	glowAt(tx, ty, max(r * 2.2, 2.5 * px), a, 1.6)
	if launch > 0 then
		lg.setColor(1, 0.75, 0.4, launch * 0.8)
		glowAt(tx, ty, r * 26 * (1.2 - launch * 0.4), 0, 1)
		lg.setColor(1, 1, 0.9, launch)
		glowAt(tx, ty, r * 9, 0, 1)
	end
	lg.setBlendMode("alpha")
end

local function drawProjectiles(game)
	local zoom = game.camera.zoom
	local px = 1 / zoom                            -- one screen pixel in world units
	local trail = 1
	lg.setLineWidth(max(1.5, 0.9 * px))
	for _, p in ipairs(game.projectiles) do
		if p.kind == "gun" then
			-- rounds fade out as they lose punch over their range
			local c = p.airburst and AIRBURST_COLOR or COLORS.gun
			local fade = p.maxLife and (0.15 + 0.85 * max(0, p.life / p.maxLife)) or 1
			lg.setColor(c[1], c[2], c[3], (c[4] or 1) * fade)
			lg.line(p.x - p.vx * 0.014 * trail, p.y - p.vy * 0.014 * trail, p.x, p.y)
		elseif p.kind == "artillery" then
			lg.setColor(COLORS.artillery)
			lg.circle("fill", p.x, p.y, max(SHELL[p.size] or 4, 1.3 * px))
			lg.setColor(1, 0.9, 0.7, 0.5)
			lg.line(p.x - p.vx * 0.012 * trail, p.y - p.vy * 0.012 * trail, p.x, p.y)
		elseif p.kind == "torpedo" then
			local r = max(TORPEDO[p.size] or 5, 1.8 * px)
			engineGlow(game, p, r * 1.4, px)
			lg.setColor(1, 0.35, 0.2, 0.35)
			lg.circle("fill", p.x, p.y, r * 2.2)
			lg.setColor(1, 0.55, 0.3, 0.7)
			-- the trail never reaches back past where it was launched
			local tl = 0.03 * trail
			if p.ox then
				local sp = sqrt(p.vx * p.vx + p.vy * p.vy)
				local flown = sqrt((p.x - p.ox) ^ 2 + (p.y - p.oy) ^ 2)
				if sp > 0 then tl = min(tl, flown / sp) end
			end
			lg.line(p.x - p.vx * tl, p.y - p.vy * tl, p.x, p.y)
			lg.setColor(1, 0.9, 0.75)
			lg.circle("fill", p.x, p.y, r)
		elseif p.kind == "missile" then
			engineGlow(game, p, MISSILE[p.size] or 3, px)
			local a = math.atan2(p.vy, p.vx)
			lg.setColor(1, 0.7, 0.3, 0.6)
			local r = MISSILE[p.size] or 3
			lg.line(p.x, p.y, p.x - cos(a) * r * 7 * trail, p.y - sin(a) * r * 7 * trail)
			lg.setColor(COLORS.missile)
			lg.circle("fill", p.x, p.y, max(r, 1.2 * px))
		end
	end
end

-- Countermeasure flares: hot, flickering points.
local function drawDecoys(game)
	if not game.decoys or #game.decoys == 0 then return end   -- (a blend switch ends the batch)
	lg.setBlendMode("add")
	for _, d in ipairs(game.decoys or {}) do
		local k = math.min(1, d.life)
		local r = 6 + love.math.random() * 5
		lg.setColor(1, 0.75, 0.35, 0.35 * k)
		lg.circle("fill", d.x, d.y, r * 2.2)
		lg.setColor(1, 0.95, 0.8, k)
		lg.circle("fill", d.x, d.y, r * 0.6)
	end
	lg.setBlendMode("alpha")
end

local function drawPickups(game)
	local p = game.player
	local live = p and not p.dead and not p.dockState and p.body
	local range = live and Ship.tractorRange(p)
	local pulse = 0.5 + 0.5 * math.sin((game.time or 0) * 3)
	for _, k in ipairs(game.pickups) do
		local item = data.items[k.item] or { kind = "salvage" }   -- an id no longer in the game
		local c = (item.kind == "salvage") and COLORS.salvage or COLORS.ammo
		local blink = 1
		local reach = Icons.worldReach(k.item)
		local r = reach and math.max(6, reach) or 8
		-- a dark backing so the item reads against the starfield
		lg.setColor(0, 0, 0, 0.35)
		lg.circle("fill", k.x, k.y, r + 3)
		-- in tractor range: a faint breathing halo, the hint that it can be caught
		if range and Ship.distanceTo(p, k.x, k.y) < range then
			lg.setColor(c[1], c[2], c[3], 0.10 + 0.12 * pulse)
			lg.setLineWidth(outline(1))
			lg.circle("line", k.x, k.y, r + 4 + pulse * 1.5)
		end
		if k == game.hoverPickup then
			lg.setColor(1, 1, 1, 0.6)
			lg.setLineWidth(outline(1.5))
			lg.circle("line", k.x, k.y, reach and math.max(12, reach + 6) or 16)
		end
		-- drawn art: the item at its real size, tumbling
		if Icons.drawWorld(k.item, k.x, k.y, k.spin, blink, outline(1)) then goto continue end
		lg.push()
		lg.translate(k.x, k.y)
		lg.rotate(k.spin)
		lg.setColor(c[1], c[2], c[3], 0.25 * blink)
		lg.rectangle("fill", -8, -8, 16, 16)
		lg.setColor(c[1], c[2], c[3], blink)
		lg.setLineWidth(outline(2))
		lg.rectangle("line", -5, -5, 10, 10)
		lg.pop()
		::continue::
	end
end

local function drawEffects(game)
	for _, fx in ipairs(game.effects) do
		local k = fx.t / fx.life
		if fx.kind == "flash" then
			-- a white-hot core inside an orange bloom, gone in a blink
			local img = glow()
			local s = fx.r * 2 / img:getWidth()
			lg.setBlendMode("add")
			lg.setColor(1, 0.65, 0.3, (1 - k) ^ 2 * 0.95)
			lg.draw(img, fx.x, fx.y, 0, s * (1 + k * 0.4), nil, img:getWidth() / 2, img:getHeight() / 2)
			lg.setColor(1, 1, 0.92, (1 - k) ^ 3)
			lg.draw(img, fx.x, fx.y, 0, s * 0.55, nil, img:getWidth() / 2, img:getHeight() / 2)
			lg.setBlendMode("alpha")
		elseif fx.kind == "shockwave" then
			-- a ring that races out and thins as it goes
			local e = 1 - (1 - k) ^ 3
			local r = fx.r * e
			lg.setBlendMode("add")
			lg.setColor(1, 0.9, 0.75, (1 - k) ^ 2 * 0.12)
			lg.circle("fill", fx.x, fx.y, r, 64)
			lg.setColor(1, 0.92, 0.8, (1 - k) ^ 2 * 0.85)
			lg.setLineWidth(max(1, fx.r * 0.06 * (1 - k)))
			lg.circle("line", fx.x, fx.y, r, 64)
			lg.setBlendMode("alpha")
			lg.setLineWidth(1)
		elseif fx.kind == "warp_in" then
			lg.push('all')
			lg.setBlendMode('add')
			local radius=fx.r*(.2+k*2)
			lg.setColor(.25,.7,1,(1-k)*.8)
			lg.setLineWidth(outline(3))
			lg.circle('line',fx.x,fx.y,radius,48)
			lg.setColor(.7,.9,1,(1-k)^2*.7)
			lg.circle('fill',fx.x,fx.y,fx.r*(1-k),32)
			lg.pop()
		elseif fx.kind == "spark" then
			local c = fx.color or { 1, 0.8, 0.5 }
			lg.setColor(c[1], c[2], c[3], 1 - k)
			lg.rectangle("fill", floor(fx.x), floor(fx.y), 2, 2)
		elseif fx.kind == "explosion" and fx.dust then
			lg.setColor(0.6, 0.6, 0.65, (1 - k) * 0.35)
			lg.circle("fill", fx.x, fx.y, fx.r * (0.5 + k * 0.8))
		elseif fx.kind == "airburst" then
			lg.setBlendMode('add')
			lg.setColor(.55,.85,1,(1-k)^2*.65)
			-- sized to the blast: the flash and streaks reach the full
			-- radius that does damage, with a faint ring marking its edge
			glowAt(fx.x,fx.y,fx.r*(.3+k*.7))
			lg.setColor(.8,.95,1,(1-k)^2*.5)
			lg.setLineWidth(outline(1))
			lg.circle('line',fx.x,fx.y,fx.r*(.6+k*.4))
			lg.setColor(.8,.95,1,(1-k)^2)
			lg.setLineWidth(outline(1.5))
			for j=1,8 do
				local a=j*pi/4+fx.x*.01
				local inner,outer=fx.r*(.1+k*.6),fx.r*(.35+k*.65)
				lg.line(fx.x+cos(a)*inner,fx.y+sin(a)*inner,fx.x+cos(a)*outer,fx.y+sin(a)*outer)
			end
			lg.setBlendMode('alpha')
		elseif fx.kind == "explosion" then
			lg.setColor(1, 0.75, 0.4, (1 - k) * 0.25)
			lg.circle("fill", fx.x, fx.y, fx.r * (0.3 + k * 0.7))
			lg.setColor(1, 0.85, 0.6, 1 - k)
			lg.setLineWidth(3 * (1 - k) + 1)
			lg.circle("line", fx.x, fx.y, fx.r * (0.4 + k * 0.8))
		elseif fx.kind == "muzzle" then
			-- a hot bloom thrown forward from the barrel, gone in a blink
			local q = 1 - k
			local sz = fx.size or 1
			local fx2, fy2 = fx.x + cos(fx.a) * 6 * sz, fx.y + sin(fx.a) * 6 * sz
			lg.setBlendMode("add")
			lg.setColor(1, 0.6, 0.25, 0.7 * q)
			glowAt(fx2, fy2, 18 * sz * (0.8 + k * 0.4), fx.a, 2.2)
			lg.setColor(1, 0.97, 0.85, q)
			glowAt(fx2, fy2, 7 * sz, fx.a, 2.6)
			lg.setBlendMode("alpha")
		end
	end
end

-- Faint ring at the reach of the player's longest weapon, so artillery range is readable.
local function drawRange(game)
	local p = game.player
	if not p or p.dead then return end
	local reach = 0
	for _, w in ipairs(p.weapons) do
		if not w.bay then reach = max(reach, w.ammo and data.items[w.ammo].shot.range or w.w.range or 0) end
	end
	if reach <= 0 then return end
	local x, y = Pose.position(p)
	lg.setColor(0.6, 0.95, 1, 0.07)
	lg.setLineWidth(1)
	lg.circle("line", x, y, reach, 96)
end

-- Job sites (src/quest_sites.lua): a glowing fence round the spot where an
-- active job's item has to be used. Only the player's view draws it: it is
-- not an object in the world, NPCs never see it. It brightens once you're
-- inside, where using the item counts.
local function drawJobSites(game)
	local p = game.player
	if not game.universe or not p or p.dead or not p.body then return end
	local sites = require("src.quests").markers(game)
	if #sites == 0 then return end
	local px, py = Pose.position(p)
	local t = game.time or 0
	local HUD = require("src.hud")
	lg.setBlendMode("add")
	for _, m in ipairs(sites) do
		local R = m.range
		local inside = (px - m.x) ^ 2 + (py - m.y) ^ 2 <= R * R
		local pulse = 0.5 + 0.5 * sin(t * 2.2)
		local a = inside and 1 or 0.65
		-- the fence: a soft band just inside the line, then the line itself
		local band = max(R * 0.05, 18 * screenPx)
		for i = 1, 6 do
			local f = i / 6
			lg.setColor(0.35, 1, 0.55, (0.05 + 0.04 * pulse) * (1 - f) * a)
			lg.setLineWidth(band / 6 * 1.4)
			lg.circle("line", m.x, m.y, R - band * f, 160)
		end
		lg.setColor(0.55, 1, 0.65, (0.55 + 0.35 * pulse) * a)
		lg.setLineWidth(max(2, 2.5 * screenPx))
		lg.circle("line", m.x, m.y, R, 160)
		-- dashes running round it, so it reads as a boundary and not an orbit
		local dashes, spin = 48, t * 0.05
		lg.setColor(0.75, 1, 0.8, 0.6 * a)
		lg.setLineWidth(max(3, 5 * screenPx))
		for i = 0, dashes - 1 do
			local a0 = spin + i * 2 * pi / dashes
			lg.arc("line", "open", m.x, m.y, R + band * 0.35, a0, a0 + pi / dashes * 0.8, 6)
		end
		-- the spot itself: a pulsing beacon
		lg.setColor(0.4, 1, 0.6, 0.25 + 0.25 * pulse)
		glowAt(m.x, m.y, max(R * 0.08, 60 * screenPx) * (0.8 + 0.4 * pulse))
		lg.setColor(0.8, 1, 0.85, 0.9)
		glowAt(m.x, m.y, max(R * 0.015, 10 * screenPx))
	end
	lg.setBlendMode("alpha")
	-- once inside, a line under the site's own label says it counts here
	for _, m in ipairs(sites) do
		if (px - m.x) ^ 2 + (py - m.y) ^ 2 <= m.range * m.range then
			local text = "In range \194\183 use the " .. ((data.items[m.quest.item] or {}).name or "job item") .. " from your hold (U)"
			lg.push(); lg.translate(m.x, m.y); lg.scale(screenPx)
			local font = HUD.font(14); lg.setFont(font)
			local w = font:getWidth(text)
			lg.setColor(0, 0, 0, 0.55); lg.rectangle("fill", -w / 2 - 8, 40, w + 16, 22, 4, 4)
			lg.setColor(0.6, 1, 0.7, 1); lg.print(text, -w / 2, 43)
			lg.pop()
		end
	end
end

-- A field's world drawn at (px, py), as seen from outside its map.
local function drawFieldWorld(game, F, px, py)
	if not F or not F.planetR then return end
	if F.rocky and not F.rockShape then F.rockShape = Fields.rockShape(F.name, F.planetR, F.lumpy, F.maria) end
	drawPlanet(game, { radius = F.planetR, hue = F.hue or { 0.9, 0.7, 0.5 }, gas = F.gas, rings = F.rings,
		rock = F.rocky and F.rockShape or nil,
		body = { getPosition = function() return px, py end } })
end

-- A system space (src/system_space.lua): its nav buoys, and every bubble
-- that isn't alive beside you drawn as its planet or moon at its place, so
-- you can see where everything is from anywhere in the system.
local function drawSystemSpace(game, overlay)
	local planet = game.space and game.space.system or Fields.systemOf(game.fieldId or "")
	if not planet then return end
	local clock = game.universe and game.universe.clock or 0
	if not overlay then
		local live = {}
		for _, side in ipairs(Sides.of(game, "space")) do
			if side.bubble then live[side.bubble] = true end
		end
		local ox, oy = 0, 0
		if not game.space then ox, oy = Fields.bodyCenter(game.fieldId, clock) end
		for _, id in ipairs(Fields.systemBodies(planet)) do
			if id ~= game.fieldId and not live[id] then
				local cx, cy = Fields.bodyCenter(id, clock)
				drawFieldWorld(game, Fields[id], cx - ox, cy - oy)
			end
		end
		-- cyclers passing through (src/cyclers.lua): a wheel at the hull,
		-- never smaller than a few pixels, so you can see one coming
		local Cyclers = require("src.cyclers")
		for _, id in ipairs(Cyclers.passing(planet, clock)) do
			if id ~= game.fieldId and not live[id] then
				local cx, cy = Fields.bodyCenter(id, clock)
				cx, cy = cx - ox, cy - oy
				local r = max(1400, 7 * screenPx)
				local a = clock * 0.03
				lg.setColor(0.75, 0.8, 0.9, 0.85)
				lg.setLineWidth(max(30, 1.5 * screenPx))
				lg.circle("line", cx, cy, r)
				for k = 0, 3 do
					local b = a + k * pi / 2
					lg.line(cx, cy, cx + cos(b) * r, cy + sin(b) * r)
				end
				lg.setLineWidth(1)
			end
		end
	end
	-- the rings out past its map's edge (Fields.ringBands), thinner along
	-- the buoy corridors
	local ring = Fields.ringBands(planet)
	if #ring > 0 and not overlay then
		local px, py = 0, 0
		if not game.space then px, py = Fields.bodyCenter(game.fieldId, clock); px, py = -px, -py end
		local bands = {}
		for i, b in ipairs(ring) do
			local f = ringFade(b[1], b[2])
			-- (a band from the middle has no inner edge to fade)
			bands[i] = { b[1], b[2], b.ice, b[1] > 0 and f or 0, f, b.peak, b.spread, b.floor or (b.peak and 0.15), across = b.across }
		end
		local lanes = {}
		for _, l in ipairs(Fields.spaceLinks(planet)) do
			local ax, ay, bx, by = Fields.spaceEnds(l[1], l[2], clock)
			lanes[#lanes + 1] = { ax + px, ay + py, bx + px, by + py }
		end
		-- (a belt runs right through the middle: its maps are holes in it)
		local holes = {}
		if ring[1].across then
			for _, id in ipairs(Fields.systemBodies(planet, true)) do
				local cx, cy = Fields.bodyCenter(id, clock)
				holes[#holes + 1] = { cx + px, cy + py, Fields[id].radius }
			end
		end
		drawRingNoise(game, px, py, bands, lanes, T.spaceCorridor, ring[1].dust, holes)
	end
	-- the buoys: the same machine as a planet's trade buoys (its F2 prop
	-- when the world layout gives one), each with runway lights reaching
	-- toward its neighbours, strobes chasing out along the way to go
	local layout = require("src.world_layout")
	local nav = layout.navigation and layout.navigation[planet]
	local prop = nav and nav.buoyProp or layout.defaults and layout.defaults.buoyProp
	if prop and not (data.wrecks[prop] and data.wrecks[prop].kind == "prop") then prop = nil end
	local lr = max(5, 3 * screenPx)
	for _, b in ipairs(game.spaceBuoys or {}) do
		for _, arm in ipairs(b.arms or {}) do
			local ax, ay = cos(arm.a), sin(arm.a)
			-- a short, dim row: just enough to read as a chain
			local n = 5
			for i = 1, n do
				local fade = 1 - i / (n + 1)
				local lx, ly = b.x + ax * (100 + i * 110), b.y + ay * (100 + i * 110)
				local lit = (game.time * 0.8 - i / n) % 1 < 0.12
				lg.setColor(0.35, 1, 0.5, (lit and 0.7 or 0.25) * fade)
				lg.circle("fill", lx, ly, lr)
			end
		end
		b.blink = b.blink or b.k * 0.37 % 1
		b.body = b.body or { getPosition = function() return b.x, b.y end, getAngle = function() return b.a end }
		b.propId = prop
		drawBuoy(game, b)
	end
end

function Render.world(game, overlay, boundaryAngle)
	-- (a live side scene is stepped, so its bodies are where they are)
	local restorePreview = overlay and not game.live and require("src.preview").begin(game)
	screenPx = 1 / game.camera.zoom
	if not overlay then
		Render.background(game.camera, game.fieldId, game)
	end
	-- the maps alive beside this one (src/transit.lua): the one you left
	-- behind the lane's mouth, the one ahead built for you to fly into, the
	-- lane behind you once you're out of it. Each is drawn at its offset,
	-- under this map's own things.
	if not overlay then
		for _, side in ipairs(Sides.of(game)) do
			local scene = side.scene
			scene.time = game.time
			scene.camera.x, scene.camera.y = game.camera.x - side.x, game.camera.y - side.y
			scene.camera.zoom = game.camera.zoom
			scene.camera.ox, scene.camera.oy = game.camera.ox, game.camera.oy
			local angle
			if game.lane and not side.trail then
				local ex, ey = game:fromLane(side.origin and -game.lane.half or game.lane.half, 0)
				angle = math.atan2(ey - side.y, ex - side.x)
			end
			Render.world(scene, true, angle)
		end
	end
	game.camera:apply()
	drawLocalBoundary(game,boundaryAngle)
	drawSystemSpace(game, overlay)
	if game.lane then
		-- the planet you left off the edge of (a moon trip loaded from a
		-- save, whose map isn't kept alive behind the mouth)
		if game.trip and game.trip.moon then
			local o = game.trip.origin
			if o and not overlay and not game.trip.originScene then drawFieldWorld(game, require("src.fields")[game.trip.from], o.x, o.y) end
		end
		drawLane(game)
	end
	drawRange(game)
	if not overlay then drawJobSites(game) end
	drawPickups(game)
	drawDecoys(game)
	-- only what's on screen (with a margin for big things)
	local cam = game.camera
	local sw, sh = lg.getDimensions()
	local hw, hh = sw / 2 / cam.zoom + 300, sh / 2 / cam.zoom + 300
	local cx, cy = cam.x, cam.y
	local function visible(e)
		local x,y=Pose.position(e)
		local radius=e.radius or 0
		if e.kind=='structure' then
			-- Structures store their polygon centre in body-local coordinates,
			-- including static ladder pieces whose body itself is at (0,0).
			x,y=Pose.point(e, e.cx,e.cy)
		elseif e.kind=='station' then radius=stationDrawRadius(e)
		elseif e.kind=='ship' then radius=e.halfLength+e.hull.radius end
		return math.abs(x-cx)<hw+radius and math.abs(y-cy)<hh+radius
	end
	local function nearPoint(x, y, reach)
		return math.abs(x - cx) < hw + reach and math.abs(y - cy) < hh + reach
	end
	local function near(e, reach)
		local x, y = Pose.position(e)
		return nearPoint(x, y, reach)
	end
	-- sleeping debris: where its orbit has carried it
	-- debris too small to see as a shape on screen is drawn as one batch of
	-- points instead (a ring zoomed out is thousands of them)
	local dots, dotR = {}, 2.5 / cam.zoom
	local function debris(e, x, y)
		if math.abs(x - cx) < hw and math.abs(y - cy) < hh then
			if e.radius < dotR and not e.reentry and not (e.exhaustHit and game.time-e.exhaustHit<.3) then
				dots[#dots + 1] = x; dots[#dots + 1] = y
			else
				drawAsteroid(e, game.time, x, y)
			end
		end
	end
	-- (how near and how far the screen is from the well's middle: debris
	-- circling nearer or further than that can't be on it, and isn't placed)
	local well, nearest, furthest = game.well, nil, nil
	if well then
		local ax, ay = math.abs(well.x - cx), math.abs(well.y - cy)
		local ix, iy = max(ax - hw, 0), max(ay - hh, 0)
		nearest, furthest = sqrt(ix * ix + iy * iy), sqrt((ax + hw) ^ 2 + (ay + hh) ^ 2)
	end
	-- and which way round from the well the screen lies (ac, give or take
	-- span): with the well off screen, debris circling at the right
	-- distance but on another bearing can't be on it either. Only its angle
	-- is worked out for that, not where it is (a ring is thousands of rocks,
	-- nearly all of them round the other way).
	local ac, span
	if well and nearest > 0 then
		local atan2 = math.atan2
		ac = atan2(cy - well.y, cx - well.x)
		span = 0
		for _, c in ipairs({ { -hw, -hh }, { hw, -hh }, { -hw, hh }, { hw, hh } }) do
			local d = (atan2(cy + c[2] - well.y, cx + c[1] - well.x) - ac + pi) % (2 * pi) - pi
			if d < 0 then d = -d end
			if d > span then span = d end
		end
		span = span + 0.01
	end
	local now, twoPi = game.time, 2 * pi
	local function moving(e)
		local o = e.sleep
		if not e.removed and not (nearest and o.r and (o.r < nearest or o.r > furthest)) then
			if ac and o.r then
				local d = (o.a + o.rate * (now - o.t) - ac + pi) % twoPi - pi
				if d < span and d > -span then
					local a = o.a + o.rate * (now - o.t)
					debris(e, well.x + cos(a) * o.r, well.y + sin(a) * o.r)
				end
			else
				debris(e, game:sleeperPos(e))
			end
		end
	end
	if game.sleepers then
		DebrisView.visit(game.sleepers, cx, cy, hw, hh, nearest, furthest, debris, moving)
	end
	for _, e in ipairs(game.entities) do
		if e.kind == "asteroid" and not e.giant and e.line then
			local x, y = Pose.position(e)
			if math.abs(x - cx) < hw and math.abs(y - cy) < hh then
				if e.radius < dotR and not e.reentry and not (e.exhaustHit and game.time-e.exhaustHit<.3) then
					dots[#dots + 1] = x; dots[#dots + 1] = y
				else
					drawAsteroid(e,game.time)
				end
			end
		elseif e.kind == "asteroid" then drawAsteroid(e,game.time)
		elseif e.kind == "structure" then if visible(e) then drawStructure(game, e) end
		elseif e.kind == "planet" then drawPlanet(game, e)
		elseif e.kind == "station" then
			if visible(e) then
				if e.city then drawCity(game, e) else drawStation(game, e) end
			end
		-- (the rest, too, only when some of it could be on screen)
		elseif e.kind == "buoy" then if near(e, 1500) then drawBuoy(game, e) end
		elseif e.kind == "driver" then
			local bx, by = drawBreech(e)
			if nearPoint(bx, by, (e.barrel or T.driverBarrel) + (e.zone or T.driverZone) + 400) then drawDriver(game, e) end
		elseif e.kind == "husk" or e.kind == "satellite" then if near(e, 1200) then drawHusk(game, e) end
		elseif e.kind == "container" then if near(e, 600) then drawContainer(game, e) end end
	end
	if #dots > 0 then
		lg.setColor(0.62, 0.7, 0.76)
		lg.setPointSize(2)
		lg.points(dots)
	end
	require("src.mining").draw(game,screenPx)
	drawLootHover(game)
	drawTractor(game)
	drawTractorBeams(game)
	for _,e in ipairs(game.entities) do
		local target=e.tractorTarget
		if not e.isPlayer and not e.dead and e.intent and e.intent.tractor and target and target.count>0 then
			local x,y=Pose.position(e)
			lg.setColor(.35,.8,1,.6);lg.setLineWidth(screenPx*1.5);lg.line(x,y,target.x,target.y)
		end
	end
	drawProjectiles(game)
	for _, e in ipairs(game.entities) do
		if e.kind == "ship" and visible(e) then drawShip(game, e) end
	end
	drawBeams(game)
	drawEffects(game)
	game:drawComputers(screenPx)
	game.camera:release()
	-- A-Life debug overlay (F6 / N on the local map), drawn in screen space
	local Overlay = require("src.ui.alife_overlay")
	if Overlay.state.overlay or Overlay.state.selected then
		Overlay.draw(game, function(_, x, y) return game.camera:toScreen(x, y) end, require("src.hud").font(12))
	end
	if restorePreview then restorePreview() end
end

Render.ship = drawShip

return Render
