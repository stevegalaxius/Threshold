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
	  Light.mesh(...)            a list of parts as the one mesh both draw
	  Light.build(...)           a hull out of plain polygons, for the same
	  Light.beginGlow/endGlow    round the world drawing: bright lines, engines
	                             and lamps bleed a little light (Render.world)

	Both are settings (src/settings.lua): litHulls and glow.
]]
local HullShape = require("src.hullshape")
local Paint = require("src.paint")
local lg = love.graphics
local sqrt, abs, max, min = math.sqrt, math.abs, math.max, math.min

local Light = { hulls = true, glow = true }

-- Toward the sun: up and to the left of the screen, and out of it.
Light.SUN = { -0.58, -0.63, 0.52 }

-- A part smaller than this on screen (px from its middle) is drawn flat.
local SMALLEST = 5
-- and trim smaller than this gets no line.
local TRIM = 14

-- Every part of a hull goes into one mesh: fills, outlines, trim and glow, in
-- the order they overlap, so a station of a hundred plates is one draw call
-- and not hundreds (that was most of a frame at Mars). What changes from
-- frame to frame is a uniform: the paint, the width of a line, and how big a
-- pixel is, which decides the parts too small for a bevel or for trim.
local HULL_GLSL = [[
varying vec3 normal;
varying vec2 at;
varying vec4 tone;       // colour, and how solid
varying vec2 kind;       // what the vertex belongs to (below), and 1 for bare metal
uniform float burn;      // 1 a wreck: sooted, its plates warped
#ifdef VERTEX
attribute vec3 Normal;   // a fill's slope; or which way a line's edge or a window's corner lies
attribute vec4 Tone;     // added to the paint, and the paint's shade
attribute vec4 Kind;     // 0 lit fill, 1 glow, 2 outline, 3 trim, 4 window; paint (0 first, 1 second, 2 none), +4 bare metal; the part's reach; opacity
uniform vec3 paintA;
uniform vec3 paintB;
uniform float dark;      // how dark a fill is beside its outline
uniform float thick;     // half an outline's width
uniform float px;        // world units to a screen pixel
uniform float pane;      // half a window's width
vec4 position(mat4 transform_projection, vec4 v) {
	// (the hull's own turn, so the lit side stays toward the sun)
	mat2 m = mat2(TransformMatrix);
	float size = max(length(m[0]), 1e-6);
	normal = vec3(0.0, 0.0, 1.0);
	at = v.xy;
	float bare = step(3.5, Kind.y);
	float slot = Kind.y - 4.0 * bare;
	kind = vec2(Kind.x, bare);
	vec3 c = Tone.rgb;
	if (slot < 0.5) c += paintA * Tone.a;
	else if (slot < 1.5) c += paintB * Tone.a;
	c = clamp(c, 0.0, 1.0);
	float solid = Kind.w;
	if (Kind.x < 1.5) {
		c *= dark;
		// burnt paint: most of its colour has gone
		float grey = (c.r + c.g + c.b) / 3.0 * 0.85;
		c = mix(c, grey * vec3(1.06, 1.0, 0.96), 0.62 * burn);
		if (Kind.x < 0.5) {
			if (Kind.z / px < SMALLEST) kind.x = 1.5;   // (drawn flat)
			else normal = vec3(m * Normal.xy / size, Normal.z);
		}
	} else if (Kind.x < 3.5) {
		// a line, as love draws its smooth ones: a solid middle, and an edge
		// a pixel wide fading out (Normal.z 1)
		float w = thick;
		if (Kind.x > 2.5) {
			// (trim: a thinner, fainter line, so it doesn't compete with the hull's)
			if (Kind.z / px <= TRIM) return vec4(2.0, 2.0, 0.0, 1.0);
			w *= 0.5;
			solid *= 0.55;
		} else c *= 1.15;
		c *= 1.0 - 0.6 * burn;
		float dot_ = 1.0 / size;
		v.xy += Normal.xy * max(0.0, w - 0.3 * dot_);
		v.xy += Normal.xy / max(length(Normal.xy), 1e-6) * dot_ * Normal.z;
	} else {
		v.xy += Normal.xy * pane;
	}
	tone = vec4(c, solid);
	return transform_projection * v;
}
#endif
#ifdef PIXEL
uniform vec3 sun;
uniform float panel;
uniform float seams;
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
// (colours come out multiplied by their opacity: a glow, with none, adds)
vec4 effect(vec4 unused, Image tex, vec2 tc, vec2 sc) {
	vec4 c = tone;
	if (kind.x > 0.5) return vec4(c.rgb * c.a, kind.x > 0.75 && kind.x < 1.25 ? 0.0 : c.a);
	float metal = kind.y;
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
	return vec4(mix(paint, bare, metal) * plate * (1.0 - 0.8 * soot) * c.a, c.a);
}
#endif
]]

local shader
local function hullShader()
	if shader == nil then
		local ok, sh = pcall(lg.newShader, (HULL_GLSL:gsub("SMALLEST", ("%.1f"):format(SMALLEST)):gsub("TRIM", ("%.1f"):format(TRIM))))
		shader = ok and sh or false
		if not ok then print("hull shader: " .. tostring(sh)) end
		if shader then
			local s = Light.SUN
			local l = sqrt(s[1] ^ 2 + s[2] ^ 2 + s[3] ^ 2)
			shader:send("sun", { s[1] / l, s[2] / l, s[3] / l })
		end
	end
	return shader
end

local FORMAT = { { "VertexPosition", "float", 2 }, { "Normal", "float", 3 }, { "Tone", "float", 4 }, { "Kind", "float", 4 } }

-- A part's fill as triangles, { x, y, nx, ny, nz } a corner: its flat top,
-- then a sloping strip inside each edge.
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
	return v
end

-- Each corner's miter for a line of half width 1 round an outline.
local function miters(s)
	local n, out = #s / 2, {}
	for i = 1, n do
		local h, j = (i - 2) % n + 1, i % n + 1
		local x, y = s[i * 2 - 1], s[i * 2]
		local sx, sy, tx, ty = x - s[h * 2 - 1], y - s[h * 2], s[j * 2 - 1] - x, s[j * 2] - y
		local sl, tl = max(sqrt(sx * sx + sy * sy), 1e-6), max(sqrt(tx * tx + ty * ty), 1e-6)
		sx, sy, tx, ty = sx / sl, sy / sl, tx / tl, ty / tl
		local det = sx * ty - sy * tx
		if abs(det) < 0.05 and sx * tx + sy * ty > 0 then out[i] = { -sy, sx }   -- (straight on)
		else
			if abs(det) < 1e-6 then det = 1e-6 end   -- (doubling right back)
			local k = ((sy - ty) * ty - (tx - sx) * tx) / det
			out[i] = { -sy + sx * k, sx + sy * k }
		end
	end
	return out
end

-- A list of parts as one mesh. ship: parts wear paint or bare metal
-- (src/paint.lua); otherwise the trim and masts are the metal, and the rest is
-- the first paint. line: which paint outlines wear, when it isn't the part's
-- own. windows: { x, y, r, g, b, a } each, drawn over it all.
function Light.mesh(parts, ship, line, windows)
	local v, map = {}, {}
	for _, part in ipairs(parts) do
		-- the same choices as HullShape.color
		local t, shade, slot = part.tint or { 0, 0, 0 }, part.shade or 1, 0
		local fixed = part.color
		if not fixed and ship then
			if part.paint == "secondary" then slot = 1
			elseif part.paint ~= "primary" then fixed = Paint.METAL end
		end
		local r, g, b = t[1], t[2], t[3]
		if fixed then r, g, b, slot = r + fixed[1] * shade, g + fixed[2] * shade, b + fixed[3] * shade, 2 end
		local glow, trim = part.layer == "glow", part.layer == "detail"
		local bare
		if part.bare ~= nil then bare = part.bare
		elseif part.color or part.tint then bare = false
		elseif ship then bare = part.paint == nil
		else bare = trim end
		local reach = part.reach
		if glow then
			for _, tri in ipairs(part.tris) do
				for k = 1, 5, 2 do
					v[#v + 1] = { tri[k], tri[k + 1], 0, 0, 1, r, g, b, shade, 1, slot, reach, 1 }
					map[#map + 1] = #v
				end
			end
		else
						for _, q in ipairs(Light.bevel(part)) do
				v[#v + 1] = { q[1], q[2], q[3], q[4], q[5], r, g, b, shade, 0, slot + (bare and 4 or 0), reach, 1 }
				map[#map + 1] = #v
			end
		end
		if line ~= false and (part.layer == nil or part.layer == "hull" or trim) then
			local s, to = part.shape, trim and 3 or 2
			local m, base = miters(s), #v
			local n = #s / 2
			for i = 1, n do
				-- across the line: faded edge, solid, solid, faded edge
				for k = 0, 3 do
					local side = k < 2 and 1 or -1
					local fade = (k == 0 or k == 3) and 1 or 0
					v[#v + 1] = { s[i * 2 - 1], s[i * 2], m[i][1] * side, m[i][2] * side, fade, r, g, b, shade, to, line or slot, reach, 1 - fade }
				end
			end
			for i = 0, n - 1 do
				local a, c = base + i * 4, base + (i + 1) % n * 4
				for k = 1, 3 do
					for _, q in ipairs({ a + k, a + k + 1, c + k, a + k + 1, c + k + 1, c + k }) do map[#map + 1] = q end
				end
			end
		end
	end
	for _, w in ipairs(windows or {}) do
		local base = #v
		for k = 0, 3 do
			v[#v + 1] = { w[1], w[2], (k == 0 or k == 3) and -1 or 1, k < 2 and -0.6 or 0.6, 0, w[3], w[4], w[5], 0, 4, 2, 0, w[6] }
		end
		for _, q in ipairs({ 1, 2, 3, 1, 3, 4 }) do map[#map + 1] = base + q end
	end
	if #v == 0 then return false end
	local m = lg.newMesh(FORMAT, v, "triangles", "static")
	m:setVertexMap(map)
	return m
end

-- (a uniform is only sent when it isn't what the shader already holds)
local sent = {}
local function number(sh, name, v)
	if sent[name] ~= v then sent[name] = v; sh:send(name, v) end
end
local function color(sh, name, r, g, b)
	local s = sent[name]
	if not s then s = {}; sent[name] = s end
	if s[1] ~= r or s[2] ~= g or s[3] ~= b then
		s[1], s[2], s[3] = r, g, b
		sh:send(name, s)
	end
end
local function draw(sh, m, dark, lineWidth, px, panel, burn)
	number(sh, "dark", dark)
	number(sh, "thick", lineWidth / 2)
	number(sh, "px", px)
	number(sh, "panel", panel)
	-- (seams only once a plate is more than a few pixels)
	number(sh, "seams", max(0, min(1, (panel / px - 6) / 10)))
	number(sh, "burn", burn)
	lg.setColor(1, 1, 1)
	lg.setBlendMode("alpha", "premultiplied")
	lg.setShader(sh)
	lg.draw(m)
	lg.setShader()
	lg.setBlendMode("alpha")
end

local meshes = { [true] = setmetatable({}, { __mode = "k" }), [false] = setmetatable({}, { __mode = "k" }) }
local ONE = {}

-- Like HullShape.draw with a fill of `dark` times the part's colour and the
-- part's own colour for the outline, lit when the setting is on. px: world
-- units to a screen pixel. burn: a wreck, 0 to 1 (sooted, its outline dead).
-- A mesh is kept for each list of parts, so a list is made once and kept; it
-- may lose parts (a wreck shot up), but a part's own fields don't change.
function Light.drawHull(hull, col, dark, lineWidth, px, only, ox, oy, burn)
	local sh = Light.hulls and hullShader()
	if not sh then
		return HullShape.draw(hull, col, function(c) return { c[1] * dark, c[2] * dark, c[3] * dark } end,
			function(c) return c end, lineWidth, only, ox, oy)
	end
	local key = only or hull.parts
	local list = key
	if key.shape then ONE[1] = key; list = ONE end
	local second = col.secondary
	local kept = meshes[second ~= nil]
	local k = kept[key]
	if not k or k.n ~= #list then
		if k and k.mesh then k.mesh:release() end
		k = { n = #list, mesh = Light.mesh(list, second ~= nil) }
		kept[key] = k
	end
	if not k.mesh then return end
	color(sh, "paintA", col[1], col[2], col[3])
	if second then color(sh, "paintB", second[1], second[2], second[3]) end
	if ox then lg.push(); lg.translate(-ox, -oy) end
	-- a station's plates are bigger than a ship's
	draw(sh, k.mesh, dark, lineWidth, px, (hull.docks ~= nil or hull.big) and 60 or 9, burn or 0)
	if ox then lg.pop() end
end

-- A polygon that isn't part of a hull (the Heaven-Ladder's arcs, a dead
-- satellite's body), filled in the colour `fill` and outlined in `line`.
-- windows: as in Light.mesh, pane their half width. The mesh is kept for as
-- long as the verts table is. False when it can't: draw it flat instead.
local loose = setmetatable({}, { __mode = "k" })
function Light.shape(verts, fill, line, lineWidth, bare, px, panel, windows, pane)
	local sh = Light.hulls and hullShader()
	if not sh then return false end
	local m = loose[verts]
	if m == nil then
		local ok, tris = pcall(love.math.triangulate, verts)
		m = ok and Light.mesh({ { shape = verts, tris = tris, reach = 1e9, bare = bare } }, false, 1, windows) or false
		loose[verts] = m
	end
	if not m then return false end
	color(sh, "paintA", fill[1], fill[2], fill[3])
	-- (an outline comes out 1.15 times its colour)
	color(sh, "paintB", line[1] / 1.15, line[2] / 1.15, line[3] / 1.15)
	if windows then number(sh, "pane", pane) end
	draw(sh, m, 1, lineWidth, px, panel, 0)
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
