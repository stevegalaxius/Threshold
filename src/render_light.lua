--[[
	Light on the world: which way the sun shines, lit hulls and the glow.

	The look is lit vector art. A part keeps its bright outline in its own
	colour, as it always had; the dark fill inside it gets a bevel that
	catches the sun as the hull turns, with faint panel seams. Nothing here
	needs new art: the bevel is worked out from the part's own outline.

	  Light.SUN                  where the light comes from, everywhere
	  Light.drawHull(...)        HullShape.draw for things out in the world
	  Light.shape(...)           fill one polygon the same way, for machinery
	                             that isn't a hull
	  Light.build(...)           a hull out of plain polygons, for the same
	  Light.beginGlow/endGlow    round the world drawing: bright lines, engines
	                             and lamps bleed a little light (Render.world)

	Both are settings (src/settings.lua): litHulls and glow.
]]
local HullShape = require("src.hullshape")
local lg = love.graphics
local sqrt, abs, max, min = math.sqrt, math.abs, math.max, math.min

local Light = { hulls = true, glow = true }

-- Toward the sun: up and to the left of the screen, and out of it.
Light.SUN = { -0.58, -0.63, 0.52 }

-- A part smaller than this on screen (px from its middle) is drawn flat.
local SMALLEST = 5
-- and trim smaller than this gets no line.
local TRIM = 14

local HULL_GLSL = [[
varying vec3 normal;
varying vec2 at;
#ifdef VERTEX
attribute vec3 Normal;
vec4 position(mat4 transform_projection, vec4 v) {
	// (the hull's own turn, so the lit side stays toward the sun)
	mat2 m = mat2(TransformMatrix);
	normal = vec3(m * Normal.xy / max(length(m[0]), 1e-6), Normal.z);
	at = v.xy;
	return transform_projection * v;
}
#endif
#ifdef PIXEL
uniform vec3 sun;
uniform float panel;
uniform float seams;
uniform float metal;     // 1 bare metal, 0 paint
uniform float burn;      // 1 a wreck: sooted, its plates warped
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec4 effect(vec4 c, Image tex, vec2 tc, vec2 sc) {
	vec3 n = normal;
	float soot = 0.0;
	if (burn > 0.0) {
		vec2 q = at / panel;
		n.xy += burn * 0.8 * (vec2(cloud(q * 0.35), cloud(q * 0.35 + 17.0)) - 0.5);
		soot = burn * smoothstep(0.25, 0.8, 0.7 * cloud(q * 0.13 + 5.0) + 0.2 * cloud(q * 0.4) + 0.1 * cloud(q * 1.5));
	}
	n = normalize(n);
	float lit = max(dot(n, sun), 0.0);
	float shine = pow(max(dot(n, normalize(sun + vec3(0.0, 0.0, 1.0))), 0.0), 18.0);
	// plating: brick-laid panels, each a shade of its own
	vec2 g = at / panel;
	g.y += 0.5 * mod(floor(g.x), 2.0);
	vec2 f = fract(g);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float plate = mix(1.0, mix(0.92, 1.08, hash(floor(g))) * mix(0.82, 1.0, smoothstep(0.0, 0.05, edge)), seams);
	// paint is matte and keeps its colour; bare metal is darker where it faces
	// away and flares where it catches the sun, with a brushed grain
	vec3 paint = c.rgb * (0.45 + 1.25 * lit) + c.rgb * shine * 0.35;
	float grain = mix(1.0, 0.9 + 0.2 * hash(vec2(floor(at.y / panel * 14.0), 3.0)), seams);
	float sky = smoothstep(0.35, 0.95, lit);
	vec3 bare = (c.rgb * (0.22 + 1.5 * sky * sky) + mix(c.rgb, vec3(0.62, 0.68, 0.76), 0.6) * shine * 0.6) * grain;
	return vec4(mix(paint, bare, metal) * plate * (1.0 - 0.8 * soot), c.a);
}
#endif
]]

local shader
local function hullShader()
	if shader == nil then
		local ok, sh = pcall(lg.newShader, HULL_GLSL)
		shader = ok and sh or false
		if not ok then print("hull shader: " .. tostring(sh)) end
		if shader then
			local s = Light.SUN
			local l = sqrt(s[1] ^ 2 + s[2] ^ 2 + s[3] ^ 2)
			shader:send("sun", { s[1] / l, s[2] / l, s[3] / l })
			shader:send("burn", 0)
		end
	end
	return shader
end

local FORMAT = { { "VertexPosition", "float", 2 }, { "Normal", "float", 3 } }

-- A part as a mesh: its flat top, then a sloping strip inside each edge.
function Light.bevel(part)
	local s = part.shape
	local n = #s / 2
	local v = {}
	for _, t in ipairs(part.tris) do
		for k = 1, 5, 2 do v[#v + 1] = { t[k], t[k + 1], 0, 0, 1 } end
	end
	local A, round, out = 0, 0, {}
	for i = 1, n do
		local j = i % n + 1
		local x1, y1, x2, y2 = s[i * 2 - 1], s[i * 2], s[j * 2 - 1], s[j * 2]
		local dx, dy = x2 - x1, y2 - y1
		local l = max(sqrt(dx * dx + dy * dy), 1e-6)
		A, round = A + x1 * y2 - x2 * y1, round + l
		out[i] = { dy / l, -dx / l }
	end
	if A < 0 then for _, e in ipairs(out) do e[1], e[2] = -e[1], -e[2] end end
	-- a share of the part's own thickness, so a thin arm isn't all slope
	local w = abs(A) / max(round, 1e-6) * 0.42
	local inner = {}
	for i = 1, n do
		local a, b = out[(i - 2) % n + 1], out[i]
		local d = max(0.5, 1 + a[1] * b[1] + a[2] * b[2])   -- (a sharp corner's miter is cut short)
		inner[i] = { s[i * 2 - 1] - (a[1] + b[1]) / d * w, s[i * 2] - (a[2] + b[2]) / d * w }
	end
	for i = 1, n do
		local j = i % n + 1
		local x, y = out[i][1], out[i][2]
		local a = { s[i * 2 - 1], s[i * 2], x, y, 0.5 }
		local b = { s[j * 2 - 1], s[j * 2], x, y, 0.5 }
		local c = { inner[j][1], inner[j][2], x * 0.5, y * 0.5, 0.9 }
		local d = { inner[i][1], inner[i][2], x * 0.5, y * 0.5, 0.9 }
		for _, q in ipairs({ a, b, c, a, c, d }) do v[#v + 1] = q end
	end
	return lg.newMesh(FORMAT, v, "triangles", "static")
end

local bevels = setmetatable({}, { __mode = "k" })

-- Like HullShape.draw with a fill of `dark` times the part's colour and the
-- part's own colour for the outline, lit when the setting is on. px: world
-- units to a screen pixel. burn: a wreck, 0 to 1 (sooted, its outline dead).
function Light.drawHull(hull, col, dark, lineWidth, px, only, ox, oy, burn)
	local sh = Light.hulls and hullShader()
	if not sh then
		return HullShape.draw(hull, col, function(c) return { c[1] * dark, c[2] * dark, c[3] * dark } end,
			function(c) return c end, lineWidth, only, ox, oy)
	end
	local list = only and (only.shape and { only } or only) or hull.parts
	if ox then lg.push(); lg.translate(-ox, -oy) end
	lg.setLineWidth(lineWidth)
	-- a station's plates are bigger than a ship's
	local big = hull.docks ~= nil or hull.big
	burn = burn or 0
	if burn > 0 then sh:send("burn", burn) end
	local line = 1 - 0.6 * burn
	local panel = big and 60 or 9
	sh:send("panel", panel)
	-- (seams only once a plate is more than a few pixels)
	sh:send("seams", max(0, min(1, (panel / px - 6) / 10)))
	-- on a ship, parts wear paint or bare metal (src/paint.lua); on a station
	-- the trim and masts are the metal, and the rest is its colour
	local ship = col.secondary ~= nil
	for _, part in ipairs(list) do
		local c = HullShape.color(part, col)
		local r, g, b = c[1] * dark, c[2] * dark, c[3] * dark
		if burn > 0 then
			-- burnt paint: most of its colour has gone
			local grey, q = (r + g + b) / 3 * 0.85, 0.62 * burn
			r, g, b = r + (grey * 1.06 - r) * q, g + (grey - g) * q, b + (grey * 0.96 - b) * q
		end
		if part.layer == "glow" then
			lg.setColor(r, g, b)
			lg.setBlendMode("add")
			for _, t in ipairs(part.tris) do lg.polygon("fill", t) end
			lg.setBlendMode("alpha")
		elseif part.reach / px < SMALLEST then
			lg.setColor(r, g, b)
			for _, t in ipairs(part.tris) do lg.polygon("fill", t) end
		else
			local m = bevels[part]
			if not m then m = Light.bevel(part); bevels[part] = m end
			local bare
			if part.color or part.tint then bare = false
			elseif ship then bare = part.paint == nil
			else bare = part.layer == "detail" end
			sh:send("metal", bare and 1 or 0)
			lg.setShader(sh)
			lg.setColor(r, g, b)
			lg.draw(m)
			lg.setShader()
		end
		if part.layer == nil or part.layer == "hull" then
			lg.setColor(c[1] * 1.15 * line, c[2] * 1.15 * line, c[3] * 1.15 * line)
			lg.polygon("line", part.shape)
		elseif part.layer == "detail" and part.reach / px > TRIM then
			-- (trim: a thinner, fainter line, so it doesn't compete with the hull's)
			lg.setLineWidth(lineWidth * 0.5)
			lg.setColor(c[1] * line, c[2] * line, c[3] * line, 0.55)
			lg.polygon("line", part.shape)
			lg.setLineWidth(lineWidth)
		end
	end
	if burn > 0 then sh:send("burn", 0) end
	if ox then lg.pop() end
end

-- Fill a polygon that isn't part of a hull (the Heaven-Ladder's arcs, a dead
-- satellite's body) in the colour set as r, g, b. The bevel is kept for as
-- long as the verts table is. False when it can't: draw it flat instead.
local loose = setmetatable({}, { __mode = "k" })
function Light.shape(verts, r, g, b, bare, px, panel)
	local sh = Light.hulls and hullShader()
	if not sh then return false end
	local m = loose[verts]
	if m == nil then
		local ok, tris = pcall(love.math.triangulate, verts)
		m = ok and Light.bevel({ shape = verts, tris = tris }) or false
		loose[verts] = m
	end
	if not m then return false end
	sh:send("panel", panel)
	sh:send("seams", max(0, min(1, (panel / px - 6) / 10)))
	sh:send("metal", bare and 1 or 0)
	lg.setShader(sh)
	lg.setColor(r, g, b)
	lg.draw(m)
	lg.setShader()
	return true
end

-- A hull for drawHull out of plain shapes, for machinery with no design of
-- its own. Each part is a polygon with its layer and colour in the same table.
function Light.build(id, parts, big)
	local def = { id = id, parts = {}, big = big }
	for i, p in ipairs(parts) do
		local s = {}
		for k, v in ipairs(p) do s[k] = v end
		def.parts[i] = { shape = s, layer = p.layer, color = p.color, shade = p.shade }
	end
	HullShape.prepare(def)
	return def
end

-- The glow ---------------------------------------------------------------------

local BRIGHT_GLSL = [[
vec4 effect(vec4 c, Image tex, vec2 tc, vec2 sc) {
	vec3 v = Texel(tex, tc).rgb;
	float m = max(v.r, max(v.g, v.b));
	return vec4(v * smoothstep(0.62, 1.0, m), 1.0);
}
]]
local BLUR_GLSL = [[
uniform vec2 dir;
vec4 effect(vec4 c, Image tex, vec2 tc, vec2 sc) {
	vec4 v = Texel(tex, tc) * 0.227027;
	v += (Texel(tex, tc + dir * 1.384615) + Texel(tex, tc - dir * 1.384615)) * 0.316216;
	v += (Texel(tex, tc + dir * 3.230769) + Texel(tex, tc - dir * 3.230769)) * 0.070270;
	return v;
}
]]
local glow       -- { w, h, dpi, scene, a, b }, or false when it can't be made
local bright, blur

local function buffers()
	local w, h = lg.getDimensions()
	local dpi = lg.getDPIScale()
	if glow == false or (glow and glow.w == w and glow.h == h and glow.dpi == dpi) then return glow end
	if glow then glow.scene:release(); glow.a:release(); glow.b:release() end
	local ok, made = pcall(function()
		bright = bright or lg.newShader(BRIGHT_GLSL)
		blur = blur or lg.newShader(BLUR_GLSL)
		local qw, qh = max(1, math.ceil(w / 4)), max(1, math.ceil(h / 4))
		return { w = w, h = h, dpi = dpi, qw = qw, qh = qh, scene = lg.newCanvas(w, h),
			a = lg.newCanvas(qw, qh, { dpiscale = 1 }), b = lg.newCanvas(qw, qh, { dpiscale = 1 }) }
	end)
	glow = ok and made or false
	if not ok then print("glow: " .. tostring(made)) end
	return glow
end

-- Returns whether the world is now being drawn aside for endGlow. (Not when
-- it's already going into someone else's canvas.)
function Light.beginGlow()
	if not Light.glow or lg.getCanvas() then return false end
	local g = buffers()
	if not g then return false end
	lg.setCanvas({ g.scene, stencil = true })
	lg.clear(lg.getBackgroundColor())
	return true
end

function Light.endGlow()
	local g = glow
	lg.push("all")
	lg.origin()
	lg.setScissor()
	lg.setColor(1, 1, 1)
	lg.setBlendMode("none")
	lg.setCanvas(g.a)
	lg.setShader(bright)
	lg.draw(g.scene, 0, 0, 0, g.qw / g.w, g.qh / g.h)
	lg.setShader(blur)
	for i = 1, 2 do
		lg.setCanvas(g.b); blur:send("dir", { i / g.qw, 0 }); lg.draw(g.a)
		lg.setCanvas(g.a); blur:send("dir", { 0, i / g.qh }); lg.draw(g.b)
	end
	lg.setCanvas()
	lg.setShader()
	lg.draw(g.scene)
	lg.setBlendMode("add", "premultiplied")
	lg.setColor(0.7, 0.7, 0.7)
	lg.draw(g.a, 0, 0, 0, g.w / g.qw, g.h / g.qh)
	lg.pop()
	lg.setCanvas()   -- (pop brings back the canvas push saw)
end

return Light
