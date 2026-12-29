--[[
	Drawing for what moves and flashes in a map: tractor and satellite beams,
	containers, loot, husks, drills, projectiles, decoys, pickups, effects,
	weapon range and job sites. Called from Render.world (src/render.lua).
]]
local Common = require("src.render_common")
local COLORS, outline = Common.COLORS, Common.outline
local Pose = require("src.render_pose")
local Fields = require("src.fields")
local data = require("src.data")
local Icons = require("src.icons")
local Ship = require("src.ship")
local HullShape = require("src.hullshape")
local T = require("src.tuning")
local Light = require("src.render_light")
local lg = love.graphics
local cos, sin, floor, max, min, pi, sqrt = math.cos, math.sin, math.floor, math.max, math.min, math.pi, math.sqrt

local M = {}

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
local boxes = {}
-- (an emptied one is dull, as its outline always was)
local function containerHull(w, h, k)
	local key = w .. ":" .. h .. ":" .. k
	if boxes[key] then return boxes[key] end
	local x, y, t = w / 2, h / 2, w * 0.05
	local parts = { { -x, -y, x, -y, x, y, -x, y } }
	-- corrugated sides, and a frame at each end
	for i = 1, 5 do
		local lx = -x + w * i / 6
		parts[#parts + 1] = { lx - t, -y * 0.8, lx + t, -y * 0.8, lx + t, y * 0.8, lx - t, y * 0.8, layer = "detail", color = COLORS.container, shade = k }
	end
	boxes[key] = Light.build("container", parts)
	return boxes[key]
end

local function drawContainer(game, e)
	local x, y = Pose.position(e)
	lg.push()
	lg.translate(x, y)
	lg.rotate(Pose.angle(e))
	local c = COLORS.container
	local full = next(e.loot) ~= nil
	local w, h = e.w, e.h
	if Light.hulls then
		local k = full and 0.9 or 0.45
		local hull = containerHull(w, h, k)
		Light.drawHull(hull, { c[1] * k, c[2] * k, c[3] * k }, 0.3, outline(1.5), Common.screenPx)
		lg.pop()
		return
	end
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
		local col = { min(1, h.color[1] * k), min(1, h.color[2] * k), min(1, h.color[3] * k) }
		Light.drawHull(h.hull, col, 0.6, outline(1), Common.screenPx, h.partsLeft)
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
	if Light.hulls then
		Light.drawHull(h.hull, h.color, 0.3, outline(2), Common.screenPx,
			h.part or h.partsLeft, h.part and h.part.cx, h.part and h.part.cy, 1)
	else
		HullShape.draw(h.hull, h.color, function() return { 0.06, 0.06, 0.07 } end,
			function(c) return { c[1] * 0.35, c[2] * 0.35, c[3] * 0.35 } end, outline(2),
			h.part or h.partsLeft, h.part and h.part.cx, h.part and h.part.cy)
	end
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
	-- the shaft is a round bar: dark, lit along the side toward the sun
	local bar = max(w.w.width or 6, 3 * px)
	local side = -sin(a) * Light.SUN[1] + cos(a) * Light.SUN[2]
	lg.setColor(0.24, 0.25, 0.28)
	lg.setLineWidth(bar)
	lg.line(wx, wy, ex, ey)
	local hx, hy = -sin(a) * side * bar * 0.4, cos(a) * side * bar * 0.4
	lg.setColor(0.62, 0.65, 0.7)
	lg.setLineWidth(bar * 0.35)
	lg.line(wx + hx, wy + hy, ex + hx, ey + hy)
	lg.setLineWidth(bar * 0.35)
	-- chain teeth running along the shaft, like a chainsaw
	if w.firing then
		local step, off = 7, (game.time * 140) % 7
		local nx, ny = -sin(a), cos(a)
		lg.setColor(0.6, 0.56, 0.45)
		for d = off, reach - 4, step do
			local cx, cy = wx + cos(a) * d, wy + sin(a) * d
			lg.line(cx + nx * 3, cy + ny * 3, cx + nx * 5 + cos(a) * 2, cy + ny * 5 + sin(a) * 2)
			lg.line(cx - nx * 3, cy - ny * 3, cx - nx * 5 - cos(a) * 2, cy - ny * 5 - sin(a) * 2)
		end
	end
	local r = w.w.bitSize or (9 + (({ S = 0, M = 4, L = 8 })[w.module.size] or 0))
	local spin = game.time * 30
	for k = 0, 2 do
		local b = spin + k * pi * 2 / 3
		-- (each blade brightens as it comes round to the light)
		local lit = 0.65 + 0.35 * sin(b)
		lg.setColor(0.85 * lit, 0.75 * lit, 0.45 * lit)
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
			-- a few soft puffs drifting apart, brighter on the sunny side
			for j = 1, 5 do
				local a = j * pi * 0.4 + fx.x * 0.37
				local d = fx.r * (0.15 + 0.5 * k)
				local lit = 0.42 + 0.14 * (cos(a) * Light.SUN[1] + sin(a) * Light.SUN[2])
				lg.setColor(lit, lit, lit * 1.08, (1 - k) ^ 1.5 * 0.5)
				glowAt(fx.x + cos(a) * d, fx.y + sin(a) * d, fx.r * (0.55 + 0.5 * k + 0.06 * j))
			end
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
			-- a hot heart in an orange bloom, throwing streaks out to the edge
			-- of the blast
			local q, x, y, r = 1 - k, fx.x, fx.y, fx.r
			lg.setBlendMode("add")
			lg.setColor(1, 0.5, 0.18, q * 0.55)
			glowAt(x, y, r * (0.8 + k * 0.7))
			lg.setColor(1, 0.92, 0.72, q * q)
			glowAt(x, y, r * (0.5 - k * 0.2))
			lg.setLineWidth(max(1, r * 0.035 * q))
			local out = 1 - q * q
			for j = 1, 9 do
				local h = sin(j * 12.9898 + x * 0.7 + y * 0.3) * 43.7
				h = h - floor(h)
				local a = (j + h * 1.6) * pi * 2 / 9
				local to = r * (0.25 + 0.75 * out) * (0.4 + 0.6 * (h * 7 % 1))
				lg.setColor(1, 0.8 - 0.35 * k, 0.45 - 0.3 * k, q)
				lg.line(x + cos(a) * to * (0.35 + 0.5 * k), y + sin(a) * to * (0.35 + 0.5 * k), x + cos(a) * to, y + sin(a) * to)
			end
			lg.setLineWidth(1)
			lg.setBlendMode("alpha")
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
	-- (a mark with no range is a place to fly to, on the HUD only)
	local sites = {}
	for _, m in ipairs(require("src.quests").markers(game)) do if m.range then sites[#sites + 1] = m end end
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
		local band = max(R * 0.05, 18 * Common.screenPx)
		for i = 1, 6 do
			local f = i / 6
			lg.setColor(0.35, 1, 0.55, (0.05 + 0.04 * pulse) * (1 - f) * a)
			lg.setLineWidth(band / 6 * 1.4)
			lg.circle("line", m.x, m.y, R - band * f, 160)
		end
		lg.setColor(0.55, 1, 0.65, (0.55 + 0.35 * pulse) * a)
		lg.setLineWidth(max(2, 2.5 * Common.screenPx))
		lg.circle("line", m.x, m.y, R, 160)
		-- dashes running round it, so it reads as a boundary and not an orbit
		local dashes, spin = 48, t * 0.05
		lg.setColor(0.75, 1, 0.8, 0.6 * a)
		lg.setLineWidth(max(3, 5 * Common.screenPx))
		for i = 0, dashes - 1 do
			local a0 = spin + i * 2 * pi / dashes
			lg.arc("line", "open", m.x, m.y, R + band * 0.35, a0, a0 + pi / dashes * 0.8, 6)
		end
		-- the spot itself: a pulsing beacon
		lg.setColor(0.4, 1, 0.6, 0.25 + 0.25 * pulse)
		glowAt(m.x, m.y, max(R * 0.08, 60 * Common.screenPx) * (0.8 + 0.4 * pulse))
		lg.setColor(0.8, 1, 0.85, 0.9)
		glowAt(m.x, m.y, max(R * 0.015, 10 * Common.screenPx))
	end
	lg.setBlendMode("alpha")
	-- once inside, a line under the site's own label says it counts here
	for _, m in ipairs(sites) do
		if (px - m.x) ^ 2 + (py - m.y) ^ 2 <= m.range * m.range then
			local text = "In range \194\183 use the " .. ((data.items[m.quest.item] or {}).name or "job item") .. " from your hold (U)"
			lg.push(); lg.translate(m.x, m.y); lg.scale(Common.screenPx)
			local font = HUD.font(14); lg.setFont(font)
			local w = font:getWidth(text)
			lg.setColor(0, 0, 0, 0.55); lg.rectangle("fill", -w / 2 - 8, 40, w + 16, 22, 4, 4)
			lg.setColor(0.6, 1, 0.7, 1); lg.print(text, -w / 2, 43)
			lg.pop()
		end
	end
end

-- A field's world drawn at (px, py), as seen from outside its map.

M.drawBeams = drawBeams
M.drawContainer = drawContainer
M.drawDecoys = drawDecoys
M.drawEffects = drawEffects
M.drawHusk = drawHusk
M.drawJobSites = drawJobSites
M.drawLootHover = drawLootHover
M.drawPickups = drawPickups
M.drawProjectiles = drawProjectiles
M.drawRange = drawRange
M.drawTractor = drawTractor
M.drawTractorBeams = drawTractorBeams
M.glow = glow
return M
