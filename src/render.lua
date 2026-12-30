local Sides = require("src.side_maps")
local DebrisView = require("src.sleeping_debris_view")
local Pose = require("src.render_pose")
--[[
	Draws the world: lit vector art. Ships and stations are their hull
	outlines over lit fills (src/render_light.lua), planets are shaders
	(src/planet_look.lua), asteroids are polygons. Nothing here affects the
	simulation.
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
local Light = require("src.render_light")
local CyclerLook = require("src.cycler_look")
local HullShape = require("src.hullshape")
local Fields = require("src.fields")

local Render = {}

local lg = love.graphics
local cos, sin, floor, max, min, pi, sqrt = math.cos, math.sin, math.floor, math.max, math.min, math.pi, math.sqrt

local Common = require("src.render_common")
local COLORS, outline = Common.COLORS, Common.outline
Render.COLORS = COLORS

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
		lg.push();lg.translate(x,y);lg.scale(Common.screenPx)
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
local RockLook = require("src.rock_look")
local RUST = { 0.22, 0.13, 0.095 }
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
				if not RockLook.draw(e, x, y, c, sn, rare.fill[1], rare.fill[2], rare.fill[3], nil, Common.screenPx) then
					lg.setColor(rare.fill)
					lg.polygon("fill", polyB)
				end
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
			local lit = RockLook.draw(e, x, y, c, sn, f[1] * s, f[2] * s, f[3] * s, 0.6, Common.screenPx)
			if not lit then
				lg.setColor(f[1] * s, f[2] * s, f[3] * s, 0.55)
				lg.polygon("fill", polyB)
			end
			lg.setColor(l[1] * s, l[2] * s, l[3] * s)
			lg.setLineWidth(outline(2))
			lg.polygon("line", polyB)
			if lit then return end
			-- a frost glint across the face
			lg.setColor(1, 1, 1, 0.14)
			local gx, gy = -R * 0.25, -R * 0.25
			lg.circle("fill", x + gx * c - gy * sn, y + gx * sn + gy * c, R * 0.3, 12)
			return
		end
		lg.setColor(l[1] * s, l[2] * s, l[3] * s)
		lg.polygon("fill", polyA)
		local fr, fg, fb, rust = f[1] * s, f[2] * s, f[3] * s, nil
		if rare and e.chip then
			-- a rare chip is the ore itself
			fr, fg, fb = rare.chip[1], rare.chip[2], rare.chip[3]
		elseif e.ore and e.debris == "rock" then
			-- iron-bearing rock: rust-toned, some faces more than others
			fr, fg, fb = (f[1] * 0.6 + 0.62 * 0.4) * s, (f[2] * 0.6 + 0.4 * 0.4) * s, (f[3] * 0.6 + 0.3 * 0.4) * s
			rust = RUST
		end
		if not RockLook.draw(e, x, y, c, sn, fr, fg, fb, nil, Common.screenPx, rust) then
			lg.setColor(fr, fg, fb)
			lg.polygon("fill", polyB)
		end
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
			if not e.opened and e.scanned then
				-- a deep scanner's read of the gold inside: a faint outline
				place(e.core)
				lg.setColor(rare.line[1], rare.line[2], rare.line[3], 0.55)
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
		local lit = RockLook.giant(e)
		if lit then
			lg.setColor(1, 1, 1)
			lg.draw(lit)
		else
			lg.setColor(0.2 * s, 0.19 * s, 0.21 * s)
			for _, t in ipairs(e.tris) do lg.polygon("fill", t) end
			-- a few craters so it reads as rock at any zoom
			lg.setColor(0.15 * s, 0.14 * s, 0.16 * s)
			for _, c in ipairs(e.craters) do lg.circle("fill", c[1], c[2], c[3]) end
		end
		lg.setColor(0.6 * s, 0.58 * s, 0.62 * s)
		lg.setLineWidth(outline(3))
		lg.polygon("line", e.outline)
	else
		local f, l = e.fill or ROCK_FILL, e.line or ROCK_LINE
		if e.debris == "sat" then
			-- a boom out to two long solar wings, each split into cells
			local r = e.radius
			local h, w0, w1 = r * 0.16, r * 0.55, r * 1.25
			local glint = Light.hulls and max(0, cos(Pose.angle(e) * 2 + (e.blink or 0))) ^ 24 or 0
			lg.setLineWidth(outline(1))
			lg.setColor(l[1] * s, l[2] * s, l[3] * s, 0.8)
			lg.line(-w1, 0, w1, 0)
			for side = -1, 1, 2 do
				local x0 = side > 0 and w0 or -w1
				-- the cells flash as they turn through the sun
				lg.setColor(0.12 + 0.4 * glint, 0.2 + 0.45 * glint, 0.42 + 0.45 * glint)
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
			if e.debris ~= "sat" or not Light.shape(e.verts, { f[1] * s * 1.8, f[2] * s * 1.8, f[3] * s * 1.8 },
				{ l[1] * s, l[2] * s, l[3] * s }, outline(2), true, Common.screenPx, e.radius * 0.3) then
				lg.setColor(f[1] * s, f[2] * s, f[3] * s)
				lg.polygon("fill", e.verts)
				lg.setColor(l[1] * s, l[2] * s, l[3] * s)
				lg.setLineWidth(outline(2))
				lg.polygon("line", e.verts)
			end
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

-- The Heaven-Ladder's lit windows (src/game_giants.lua): warm rooms, a
-- dimmer corridor row down the middle, the odd green or cyan room.
local WIN = { { 1, 0.82, 0.5, 0.9 }, { 0.45, 0.95, 0.55, 0.75 }, { 0.55, 0.9, 1, 1 }, { 1, 0.6, 0.25, 0.8 } }
local STRUCTURE_LINE = { 0.5, 0.58, 0.68 }
-- (part of its mesh: there are thousands of them round the ring)
local function panes(e)
	if e.windows and not e.panes then
		e.panes = {}
		for i, w in ipairs(e.windows) do
			local c = WIN[w[3]]
			e.panes[i] = { w[1], w[2], c[1], c[2], c[3], c[4] }
		end
	end
	return e.panes
end
local function drawStructure(game, e)
	if e.role == "whale" then
		lg.push()
		lg.translate(Pose.position(e))
		lg.rotate(Pose.angle(e))
		require("src.whale_look").draw(Common.screenPx, outline(2))
		lg.pop()
		return
	end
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
	local pane = max(5, 1.6 * Common.screenPx)
	local lit = Light.shape(e.verts, fill, STRUCTURE_LINE, outline(2), false, Common.screenPx, 60, panes(e), pane)
	if not lit then
		lg.setColor(fill)
		lg.polygon("fill", e.verts)
		lg.setColor(STRUCTURE_LINE)
		lg.setLineWidth(outline(2))
		lg.polygon("line", e.verts)
	end
	-- running lights on every corner, blinking out of step
	local on = ((game.time + e.blink) % 1.6) < 0.25
	if on then
		local r = max(4, 3 * Common.screenPx)
		lg.setColor(e.role == "ring" and { 1, 0.35, 0.3 } or { 0.5, 0.9, 1 })
		for i = 1, #e.verts, 2 do lg.circle("fill", e.verts[i], e.verts[i + 1], r) end
	end
	if e.windows and not lit then
		local last
		for _, w in ipairs(e.windows) do
			if w[3] ~= last then lg.setColor(WIN[w[3]]); last = w[3] end
			lg.rectangle("fill", w[1] - pane, w[2] - pane * 0.6, pane * 2, pane * 1.2)
		end
	end
	-- gate lights either side of a gap in the ring: green, pulsing
	if e.gate and e.gate > 0 then
		local r = max(10, 5 * Common.screenPx)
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
	-- rotors first (under the core's docks and piers), each turned about
	-- its pivot by how far it has come round relative to the core
	local core = e.body:getAngle()
	if e.course then CyclerLook.plumes(e.def, e.course, nil, game.time) end
	local function rotors(over)
		for _, r in ipairs(e.rotors or {}) do
			if (r.over or false) == over then
				local parts = e.def.rotorParts[r.name]
				lg.push()
				lg.translate(r.x, r.y)
				lg.rotate(Pose.angle(r) - core)
				Light.drawHull(e.def, col, 0.37, outline(2), Common.screenPx, parts, r.x, r.y)
				HullShape.drawLights(e.def, game.time, Common.screenPx, parts, r.x, r.y)
				lg.pop()
			end
		end
	end
	rotors(false)
	Light.drawHull(e.def, col, 0.37, outline(2), Common.screenPx, e.def.staticParts)
	HullShape.drawLights(e.def, game.time, Common.screenPx, e.def.staticParts)
	rotors(true)
	-- turrets: a base and barrels, turned to where each is aiming (twice a
	-- ship mount's size, and never smaller than a few pixels)
	for _, w in ipairs(e.weapons or {}) do
		local sz = w.module.size
		local r = max((TURRET[sz] or 5) * 2, 4 * Common.screenPx)
		local len = max((BARREL[sz] or 8) * 3, 7 * Common.screenPx)
		local thick = max(((sz == "L") and 5 or (sz == "M") and 4 or 3) * 2, 2 * Common.screenPx)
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
			lg.circle("fill", L, 0, max(4, 2.5 * Common.screenPx))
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
		local lr = max(5, 3 * Common.screenPx)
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
   Light.drawHull(hull,tint,.22,outline(1.5),Common.screenPx)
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
	if w and w.planet then
		-- (the clouds themselves, in front of it)
		local Look = require("src.planet_look")
		local clock = game.universe and game.universe.clock or game.time
		if Look.drawFront((w.planet.look or ""):lower(), w.x, w.y, w.radius, c, clock, x - w.x, y - w.y, e.radius) then return end
	end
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

local SUN_AT = math.atan2(Light.SUN[2], Light.SUN[1])
-- A navigation buoy uses its F2 prop, or the original beacon when unassigned.
-- Billboards (the ads are in data/billboards.lua): the frame is the
-- billboard prop (data/wrecks/billboard.lua), lit like any hull, and the
-- ad's picture (data/billboards/<name>.png) fills its part named "screen".
local adImages, adScreen = {}, nil
local function adImage(name)
	local img = adImages[name]
	if img == nil then
		local path = "data/billboards/" .. name .. ".png"
		img = love.filesystem.getInfo(path) and lg.newImage(path) or false
		if img then img:setFilter("nearest", "nearest") end
		adImages[name] = img
	end
	return img
end
local function screenBox(def)
	if adScreen and adScreen.def == def then return adScreen end
	local box = { def = def, x0 = -160, y0 = -80, x1 = 160, y1 = 80 }
	for _, part in ipairs(def.parts or {}) do
		if part.name == "screen" then
			box.x0, box.y0, box.x1, box.y1 = math.huge, math.huge, -math.huge, -math.huge
			for k = 1, #part.shape, 2 do
				box.x0, box.x1 = min(box.x0, part.shape[k]), max(box.x1, part.shape[k])
				box.y0, box.y1 = min(box.y0, part.shape[k + 1]), max(box.y1, part.shape[k + 1])
			end
		end
	end
	adScreen = box
	return box
end
local function drawAd(game, x, y, angle, name)
	local def = data.wrecks.billboard
	if not def then return end
	local box = screenBox(def)
	-- the buoys' beacon wave, rolling out from it (as drawBuoy's)
	local t = (game.time * 0.5 + (x * 0.0007) % 1) % 1
	lg.setColor(1, 0.75, 0.25, 0.35 * (1 - t))
	lg.setLineWidth(outline(2))
	lg.circle("line", x, y, 200 + t * 600)
	lg.push(); lg.translate(x, y); lg.rotate(angle)
	Light.drawHull(def, def.color or { 0.55, 0.63, 0.74 }, 0.37, outline(2), Common.screenPx)
	local img = adImage(name)
	if img then
		-- (lit up, so its bright colours catch the glow, like windows do)
		lg.setColor(0.92, 0.92, 0.92)
		lg.draw(img, box.x0, box.y0, 0, (box.x1 - box.x0) / img:getWidth(), (box.y1 - box.y0) / img:getHeight())
	end
	HullShape.drawLights(def, game.time, Common.screenPx)
	-- (its screen on the screen this frame, for its hover card: Cargo.drawAdTooltip)
	local ax, ay = lg.transformPoint(box.x0, box.y0)
	local bx, by = lg.transformPoint(box.x1, box.y0)
	local dx, dy = lg.transformPoint(box.x0, box.y1)
	lg.pop()
	game.adsShown = game.adsShown or {}
	table.insert(game.adsShown, { ax, ay, bx - ax, by - ay, dx - ax, dy - ay, text = (require("src.world_layout").ads[name] or {}).text })
end
-- Whether (x, y) is within reach of the screen (for the ones in system space).
local function adOnScreen(game, x, y)
	local w, h = lg.getDimensions()
	local reach = (sqrt(w * w + h * h) / 2 + 400) * Common.screenPx
	return (x - game.camera.x) ^ 2 + (y - game.camera.y) ^ 2 < reach * reach
end
-- The ads round the planets and moons in this map, and round its busy
-- stations (W.defaults.orbitAds, W.navigation[area].busy).
-- The ads a power runs (data/billboards.lua), in name order; and the one
-- that stands at a spot: picked from the pool by the spot's key, so it
-- stays put as the pool grows or shrinks around it.
local adPools = {}
local function adPool(power)
	power = power or "independent"
	local pool = adPools[power]
	if not pool then
		pool = {}
		for name, ad in pairs(require("src.world_layout").ads) do
			local runs = not ad.powers   -- (none listed: it runs everywhere)
			for _, p in ipairs(ad.powers or {}) do runs = runs or p == power end
			if runs then pool[#pool + 1] = name end
		end
		table.sort(pool)
		adPools[power] = pool
	end
	return pool
end
local function powerOf(area, id)
	local Rep = require("src.reputation")
	return (id and Rep.NODES[id]) or Rep.ofArea(area) or Rep.ofArea(Fields.mapOf(area))
end
local function adAt(pool, key)
	local h = 5381
	for c = 1, #key do h = (h * 33 + key:byte(c)) % 2147483647 end
	return pool[h % #pool + 1]
end
local adCounts
local function drawOrbitAds(game, nearPoint)
	local layout = require("src.world_layout")
	local L = require("src.locations")
	local clock = game.universe and game.universe.clock or 0
	for area, nav in pairs(layout.navigation) do
		local F = Fields[area]
		local ads = adPool(powerOf(area))
		if F and (area == game.fieldId or Fields.mapOf(area) == game.fieldId) then
			local cx, cy = Fields.center(area)
			local o = setmetatable(nav.orbitAds or {}, { __index = layout.defaults.orbitAds })
			local n = 0
			local function ring(count, radius)
				for k = 1, count do
					local m = { type = "orbit", radius = radius, surface = F.planetR, phase = o.phase + (k - 0.5) * pi * 2 / count + radius * 1e-4 }
					local x, y, a = L.motionPosition(m, clock)
					x, y = x + cx, y + cy
					n = n + 1
					if #ads > 0 and nearPoint(x, y, 600) then drawAd(game, x, y, a + pi / 2, adAt(ads, area .. radius .. ":" .. k)) end
				end
			end
			if F.stationTrack then
				ring(o.near, F.stationTrack + o.nearAt)
				ring(o.far, F.stationTrack + ((F.radius or F.stationTrack * 2) - F.stationTrack) * o.farAt)
			end
			-- (round each station, as many as its traffic earns: W.stationAdCounts)
			adCounts = adCounts or layout.stationAdCounts()
			local d = layout.defaults.stationAds
			for id, count in pairs(adCounts[area] or {}) do
				local pool = adPool(powerOf(area, id))
				if L.byId[id] and #pool > 0 then
					local x, y = L.position(id, clock)
					local seed = #id * 0.37
					for k = 1, count do
						-- (golden-angle turns, each a little further out: a loose cloud, not a ring)
						local a = seed + k * 2.39996
						local off = d.ring + max(0, k - 3) * d.ringEach
						local ax, ay = x + cos(a) * off, y + sin(a) * off
						if nearPoint(ax, ay, 600) then drawAd(game, ax, ay, a + pi / 2, adAt(pool, id .. ":" .. k)) end
					end
				end
			end
		end
	end
end

local function drawBuoy(game, e)
	local x, y = Pose.position(e)
 local def=e.propId and data.wrecks[e.propId]
 if def then
  local scale=e.propScale or 1
  local col=def.color or {.55,.63,.74}
  lg.push();lg.translate(x,y);lg.rotate(Pose.angle(e));lg.scale(scale)
  Light.drawHull(def,col,.37,outline(2)/scale,Common.screenPx/scale)
  HullShape.drawLights(def,game.time,Common.screenPx/scale)
  lg.pop()
  return
 end
	local px = Common.screenPx
	local r = max(14, 5 * px)
	local t = (game.time * 0.5 + e.blink) % 1
	lg.setColor(1, 0.75, 0.25, 0.35 * (1 - t))
	lg.setLineWidth(outline(2))
	lg.circle("line", x, y, r * (1.5 + t * 6))
	for k = 0, 5 do
		-- (six faces of a cap, lit like the rocks')
		local a, b = k * pi / 3, (k + 1) * pi / 3
		local lit = Light.hulls and max(0, cos((a + b) / 2 - SUN_AT)) or 0.3
		lg.setColor(0.13 + 0.24 * lit, 0.145 + 0.26 * lit, 0.17 + 0.29 * lit)
		lg.polygon("fill", x, y, x + cos(a) * r, y + sin(a) * r, x + cos(b) * r, y + sin(b) * r)
	end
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

-- The gun itself as a lit hull: two armoured rails with decking between,
-- clamped at each joint, a collar at the muzzle and the breech block behind.
local guns = {}
local function driverHull(len, hw, dw, wall)
	local key = len .. ":" .. hw
	if guns[key] then return guns[key] end
	local parts = {}
	local function box(x1, y1, x2, y2, layer, shade)
		parts[#parts + 1] = { x1, y1, x2, y1, x2, y2, x1, y2, layer = layer, shade = shade }
	end
	local rail, c = hw * 0.66, hw * 0.12
	for k = 0, 6 do box(len * k / 7, -rail, len * (k + 1) / 7, rail, "detail", 0.55) end
	for side = -1, 1, 2 do
		parts[#parts + 1] = { 0, side * rail, len, side * rail, len, side * (hw - c), len - c * 2, side * hw, 0, side * hw }
	end
	for k = 1, 6 do box(len * k / 7 - hw * 0.09, -hw, len * k / 7 + hw * 0.09, hw, "detail", 0.9) end
	parts[#parts + 1] = { -wall, -dw, -wall * 0.25, -dw, 0, -hw, 0, hw, -wall * 0.25, dw, -wall, dw }
	guns[key] = Light.build("driver", parts, true)
	return guns[key]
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
	local lr = max(5, 3 * Common.screenPx)
	lg.push()
	lg.translate(x, y)
	lg.rotate(e.angle)
	-- the barrel: a long armoured rail running out from the breech
	local dw, wall = hw * 1.3, 60
	Light.drawHull(driverHull(len, hw, dw, wall), { 0.55, 0.63, 0.74 }, 0.37, outline(2), Common.screenPx)
	-- coils lighting up down the barrel, faster while it's firing
	local rate = p and p.launch and 3 or 0.8
	for i = 0, 9 do
		local k = (i / 10 + game.time * rate) % 1
		lg.setColor(coil[1], coil[2], coil[3], (locked and 0.25 or 0.8) * (1 - k))
		lg.rectangle("fill", k * len - 8, -hw + 10, 16, hw * 2 - 20)
	end
	-- the breech: hazard-striped, lit green while it has you
	lg.setColor(0.09, 0.1, 0.13)
	lg.rectangle("fill", -wall * 0.8, -dw * 0.9, wall * 0.45, dw * 1.8)
	lg.setColor(locked and { 1, 0.3, 0.25 } or busy and { 0.4, 1, 0.55 } or { 0.95, 0.75, 0.25 })
	for k = -3, 2 do
		lg.rectangle("fill", -wall * 0.8, dw * 0.9 * k / 3, wall * 0.45, dw * 0.9 / 6)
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

-- How fast you're going, fired by a deadspace gate (Game:deepSpeed): dust
-- fixed in space all round you, each speck drawn as the streak it leaves in
-- deepDustStreak s, so it pours past the faster you go. Where the specks are
-- is worked out from the cell they're in, so nothing is kept.
local function drawSpeedDust(game)
	local v, dx, dy = game:deepSpeed()
	if not v or v < 2000 then return end
	local cam = game.camera
	local w, h = lg.getDimensions()
	local reach = sqrt(w * w + h * h) / 2 / cam.zoom
	local C = T.deepDustCell
	local len = min(v * T.deepDustStreak, C * 1.5)
	local x1, x2 = floor((cam.x - reach) / C), floor((cam.x + reach) / C)
	local y1, y2 = floor((cam.y - reach) / C), floor((cam.y + reach) / C)
	local a = min(0.55, (v - 2000) / 20000 + 0.15)
	lg.setLineWidth(max(1, 1.5 / cam.zoom))
	for cx = x1, x2 do
		for cy = y1, y2 do
			local seed = (cx * 73856093 + cy * 19349663) % 2147483647
			for k = 1, T.deepDust do
				seed = (seed * 48271) % 2147483647
				local fx = seed / 2147483647
				seed = (seed * 48271) % 2147483647
				local fy = seed / 2147483647
				seed = (seed * 48271) % 2147483647
				local b = 0.4 + 0.6 * seed / 2147483647
				local x, y = (cx + fx) * C, (cy + fy) * C
				lg.setColor(0.8, 0.85, 0.95, a * b)
				lg.line(x, y, x + dx * len * b, y + dy * len * b)
			end
		end
	end
end

-- Streaks off a ship a deadspace gate is carrying (you, or one flying its
-- lane), as long as it goes in deepTrail s: thin lines, no glow.
local function drawSpeedTrail(game, e)
	local v, dx, dy
	if e == game.player then v, dx, dy = game:deepSpeed()
	elseif e.deepShot or e.launch and e.launch.shot then
		local vx, vy = e.body:getLinearVelocity()
		v = sqrt(vx * vx + vy * vy)
		if e.launch and e.launch.speed then v = e.launch.speed end
		if v > 1 then
			local s = sqrt(vx * vx + vy * vy)
			if s > 1 then dx, dy = vx / s, vy / s else v = nil end
		end
	end
	if not v or not dx or v < 2000 then return end
	local x, y = Pose.position(e)
	local size = e.halfLength
	local len = min(v * T.deepTrail, size * 40)
	lg.setLineWidth(max(1, size * 0.05))
	for k = -2, 2 do
		local ox, oy = -dy * k * size * 0.3, dx * k * size * 0.3
		local l = len * (1 - math.abs(k) * 0.2)
		lg.setColor(0.85, 0.9, 1, 0.35 * (1 - math.abs(k) * 0.25))
		lg.line(x + ox - dx * size * 0.6, y + oy - dy * size * 0.6, x + ox - dx * (size * 0.6 + l), y + oy - dy * (size * 0.6 + l))
	end
end

local M_render_planets = require("src.render_planets")
local drawPlanet, drawRingNoise, ringFade = M_render_planets.drawPlanet, M_render_planets.drawRingNoise, M_render_planets.ringFade

local function drawShip(game, e)
	-- inside a station: not drawn (parked on a berth: drawn)
	if e.dockState and e.dockState.done and not e.dockState.berth then return end
	drawReentry(e, e.halfLength)
	drawSpeedTrail(game, e)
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
	-- A jet sits where its line of push leaves the hull's outline, so it
	-- looks attached whatever the shape; the old fixed spot if the line
	-- misses the hull. ax,ay is where the line starts inside the hull.
	local function jet(px, py, ax, ay, dx, dy, k)
		local ex, ey = HullShape.edge(hull, ax, ay, dx, dy)
		puff(ex or px, ey or py, dx, dy, k)
	end
	if math.abs(e.sideBurn) > 0.05 then
		local s = e.sideBurn > 0 and -1 or 1          -- pushing right fires the left-side jets
		local k = math.abs(e.sideBurn)
		jet(e.noseX * 0.4, s * R * 0.75, e.noseX * 0.4, 0, 0, s, k)
		jet(e.tailX * 0.5, s * R * 0.75, e.tailX * 0.5, 0, 0, s, k)
	end
	if math.abs(e.turnBurn or 0) > 0.05 then      -- jets helping a big hull turn
		local s = e.turnBurn > 0 and -1 or 1
		local k = math.abs(e.turnBurn)
		jet(e.noseX * 0.6, s * R * 0.75, e.noseX * 0.6, 0, 0, s, k)
		jet(e.tailX * 0.6, -s * R * 0.75, e.tailX * 0.6, 0, 0, -s, k)
	end
	if (e.foreBurn or 0) > 0.05 then                 -- jets standing in for the engine
		jet(e.tailX * 0.8, -R * 0.3, 0, -R * 0.1, -1, 0, e.foreBurn)
		jet(e.tailX * 0.8, R * 0.3, 0, R * 0.1, -1, 0, e.foreBurn)
	end
	if e.retroBurn > 0.05 then
		jet(e.noseX * 0.6, -R * 0.35, 0, -R * 0.1, 1, 0, e.retroBurn)
		jet(e.noseX * 0.6, R * 0.35, 0, R * 0.1, 1, 0, e.retroBurn)
	end

	-- Weapon barrels, each rotated to where its mount points it (slot.aim).
	-- Fixed and gimballed guns sit under the hull; turrets sit on top of it.
	local function barrel(w)
		require('src.weapon_visual').draw(w, col, dark, outline(1.5))
	end
	for _, w in ipairs(e.weapons) do
		if w.mount ~= "turret" then barrel(w) end
	end
	Light.drawHull(hull, col, 0.22, outline(2), Common.screenPx / (e.drawScale or 1))
	if not e.unpiloted then   -- nobody aboard: running lights off
		HullShape.drawLights(hull, game.time, Common.screenPx, nil, nil, nil,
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
local M_render_effects = require("src.render_effects")
local drawBeams, drawContainer, drawDecoys, drawEffects, drawHusk, drawJobSites, drawLootHover, drawPickups, drawProjectiles, drawRange, drawTractor, drawTractorBeams, glow = M_render_effects.drawBeams, M_render_effects.drawContainer, M_render_effects.drawDecoys, M_render_effects.drawEffects, M_render_effects.drawHusk, M_render_effects.drawJobSites, M_render_effects.drawLootHover, M_render_effects.drawPickups, M_render_effects.drawProjectiles, M_render_effects.drawRange, M_render_effects.drawTractor, M_render_effects.drawTractorBeams, M_render_effects.glow

local function drawFieldWorld(game, F, px, py)
	if not F or not F.planetR then return end
	if F.rocky and not F.rockShape then F.rockShape = Fields.rockShape(F.name, F.planetR, F.lumpy, F.maria) end
	drawPlanet(game, { look = F.name, radius = F.planetR, hue = F.hue or { 0.9, 0.7, 0.5 }, gas = F.gas, rings = F.rings,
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
			-- (a moon built into this map is drawn as what's in it)
			if id ~= game.fieldId and not live[id] and not require('src.fields').holds(game,id) then
				local cx, cy = Fields.bodyCenter(id, clock)
				drawFieldWorld(game, Fields[id], cx - ox, cy - oy)
			end
		end
		-- cyclers passing through (src/cyclers.lua): the hull itself, never
		-- smaller than T.cyclerFarSize, so you can see one coming
		for _, id in ipairs(require("src.cyclers").passing(planet, clock)) do
			if id ~= game.fieldId and not live[id] then
				local cx, cy = Fields.bodyCenter(id, clock)
				CyclerLook.drawFar(id, cx - ox, cy - oy, clock, game.time)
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
	local lr = max(5, 3 * Common.screenPx)
	-- billboards in the gaps of the highways (by who holds the planet)
	local ads = adPool(powerOf(planet))
	local every, side = layout.defaults.billboardEvery or 2, layout.defaults.billboardSide or 900
	local buoys = game.spaceBuoys or {}
	for bi, b in ipairs(buoys) do
		-- (in the gap after every billboardEvery-th buoy, halfway to the next of its chain)
		local nb = buoys[bi + 1]
		if #ads > 0 and b.k % every == 1 and nb and nb.from == b.from and nb.to == b.to and not (b.hidden or nb.hidden) then
			local n = floor(bi / every)
			local off = (n % 2 == 0) and side or -side
			local ax, ay = (b.x + nb.x) / 2 - sin(b.a) * off, (b.y + nb.y) / 2 + cos(b.a) * off
			if adOnScreen(game, ax, ay) then drawAd(game, ax, ay, b.a, adAt(ads, b.from .. b.to .. ":" .. b.k)) end
		end
	end
	for _, b in ipairs(game.spaceBuoys or {}) do
	if not b.hidden then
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
end

-- The world, with the glow of its bright things round it (src/render_light.lua).
local drawWorld
function Render.world(game, overlay, boundaryAngle)
	local glowing = not overlay and Light.beginGlow()
	drawWorld(game, overlay, boundaryAngle)
	if glowing then Light.endGlow() end
end

function drawWorld(game, overlay, boundaryAngle)
	-- (a live side scene is stepped, so its bodies are where they are)
	local restorePreview = overlay and not game.live and require("src.preview").begin(game)
	Common.screenPx = 1 / game.camera.zoom
	game.adsShown = {}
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
			drawWorld(scene, true, angle)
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
	drawSpeedDust(game)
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
		-- (one circling a merged moon's well: its radius and angle are
		-- round the moon, not the map's well, so it is placed properly.
		-- Taken as round the planet it was drawn as a ghost rock low over
		-- Mars, inside the Heaven-Ladder, that vanished as the view moved.)
		if o.well and o.well ~= well then
			if not e.removed then debris(e, game:sleeperPos(e)) end
		elseif not e.removed and not (nearest and o.r and (o.r < nearest or o.r > furthest)) then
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
	drawOrbitAds(game, nearPoint)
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
	require("src.mining").draw(game,Common.screenPx)
	drawLootHover(game)
	drawTractor(game)
	drawTractorBeams(game)
	for _,e in ipairs(game.entities) do
		local target=e.tractorTarget
		if not e.isPlayer and not e.dead and e.intent and e.intent.tractor and target and target.count>0 then
			local x,y=Pose.position(e)
			lg.setColor(.35,.8,1,.6);lg.setLineWidth(Common.screenPx*1.5);lg.line(x,y,target.x,target.y)
		end
	end
	drawProjectiles(game)
	for _, e in ipairs(game.entities) do
		if e.kind == "ship" and visible(e) then drawShip(game, e) end
	end
	drawBeams(game)
	drawEffects(game)
	game:drawComputers(Common.screenPx)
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
