--[[
	Drawing planets, gas giants and their rings (meshes cached by radius).
	Called from Render.world (src/render.lua).
]]
local Common = require("src.render_common")
local COLORS, outline = Common.COLORS, Common.outline
local Pose = require("src.render_pose")
local Fields = require("src.fields")
local data = require("src.data")
local Icons = require("src.icons")
local Ship = require("src.ship")
local Look = require("src.planet_look")
local HullShape = require("src.hullshape")
local T = require("src.tuning")
local lg = love.graphics
local cos, sin, floor, max, min, pi, sqrt = math.cos, math.sin, math.floor, math.max, math.min, math.pi, math.sqrt

local M = {}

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
	local hw, hh = sw / 2 / cam.zoom + side + 8 * Common.screenPx, sh / 2 / cam.zoom + side + 8 * Common.screenPx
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
	-- (which look: the planet's own, src/planet_look.lua)
	local id = (e.look or game.fieldId or ""):lower()
	local clock = game.universe and game.universe.clock or game.time
	if e.rock then
		local look = Look.draw(id, "rock", x, y, R, c, clock, e.rock)
		if look then
			lg.setColor(look.high[1], look.high[2], look.high[3], 0.8)
			lg.setLineWidth(outline(2))
			lg.push(); lg.translate(x, y)
			lg.polygon("line", e.rock.outline)
			lg.pop()
			return
		end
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
		if Look.draw(id, "gas", x, y, R, c, clock) then return end
		-- a gas giant: see-through bands thickening toward the middle
		lg.setColor(c[1], c[2], c[3], 1)
		lg.draw(gasBody(R), x, y)
		lg.setColor(c[1], c[2], c[3], 0.5)
		lg.setLineWidth(outline(3))
		circleOutline(game, x, y, R)
		return
	end
	if Look.draw(id, "air", x, y, R, c, clock) then return end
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



M.drawPlanet = drawPlanet
M.drawRingNoise = drawRingNoise
M.ringFade = ringFade
return M
