--[[
	How each planet and moon looks from space: one shader, and a handful of
	numbers and colours per body in Look.looks.

	Three kinds: "air" (ground or sea under clouds, with an atmosphere),
	"rock" (bare ground, on the body's own lumpy outline) and "gas" (thin
	haze thickening down to a solid cloud deck). A gas giant's clouds are
	solid from where the crush starts (Game:spawnGasGiant), so they still
	tell you how deep is too deep. The cloud cities hang in the haze above,
	with the clouds drawn again in front of their stalks (Look.drawFront).

	To change a body's look, edit its entry; one without gets a look made
	from its own colour. Every field is optional:
	  low, high, tint  {r,g,b}  ground from its hollows to its heights, and patches
	  sea    {r,g,b}  colour of the sea, with level 0..1 for how much of it
	  air    {r,g,b}  the atmosphere's colour
	  clouds 0..1     how much cloud
	  caps   0..1     ice at the poles
	  cities 0..1     lights on the night side
	  craters, cracks 0..1   how strongly the ground is marked with them
	  bands  number   how many belts of cloud a gas giant has
	  storm  0..1     how torn its belts are
	  spin   number   how fast it turns, radians a second
]]
local Common = require("src.render_common")
local Light = require("src.render_light")
local lg = love.graphics
local cos, sin, max, min, floor, sqrt, pi = math.cos, math.sin, math.max, math.min, math.floor, math.sqrt, math.pi

local Look = { on = true }

Look.looks = {
	mercury = { low = { 0.20, 0.18, 0.17 }, high = { 0.62, 0.56, 0.50 }, tint = { 0.45, 0.36, 0.28 }, craters = 1 },
	venus = { low = { 0.42, 0.24, 0.10 }, high = { 0.70, 0.46, 0.22 }, air = { 1.0, 0.80, 0.42 }, clouds = 1, cloud = { 0.93, 0.80, 0.52 }, spin = 0.0008 },
	earth = { low = { 0.10, 0.20, 0.08 }, high = { 0.44, 0.36, 0.22 }, tint = { 0.50, 0.42, 0.24 }, sea = { 0.03, 0.13, 0.30 }, level = 0.54,
		air = { 0.35, 0.62, 1.0 }, clouds = 0.55, caps = 0.6, cities = 1, spin = 0.0006 },
	antichthon = { low = { 0.07, 0.17, 0.08 }, high = { 0.30, 0.34, 0.16 }, tint = { 0.34, 0.24, 0.12 }, sea = { 0.03, 0.15, 0.16 }, level = 0.45,
		air = { 0.45, 0.85, 0.55 }, clouds = 0.6, cities = 0.4, spin = 0.0006 },
	mars = { low = { 0.28, 0.11, 0.06 }, high = { 0.80, 0.42, 0.24 }, tint = { 0.34, 0.20, 0.16 }, air = { 0.95, 0.55, 0.38 }, clouds = 0.12, caps = 0.7,
		craters = 0.35, cities = 0.5, spin = 0.0006 },
	titan = { low = { 0.40, 0.22, 0.06 }, high = { 0.72, 0.44, 0.15 }, air = { 1.0, 0.66, 0.28 }, clouds = 0.9, cloud = { 0.88, 0.60, 0.26 }, spin = 0.0006 },
	jupiter = { low = { 0.36, 0.19, 0.10 }, high = { 0.86, 0.74, 0.58 }, tint = { 0.66, 0.34, 0.18 }, air = { 0.95, 0.72, 0.46 }, bands = 11, storm = 1 },
	saturn = { low = { 0.50, 0.38, 0.20 }, high = { 0.88, 0.78, 0.54 }, tint = { 0.72, 0.56, 0.32 }, air = { 0.96, 0.84, 0.56 }, bands = 15, storm = 0.45 },
	uranus = { low = { 0.24, 0.50, 0.56 }, high = { 0.58, 0.85, 0.88 }, tint = { 0.36, 0.66, 0.74 }, air = { 0.58, 0.92, 0.96 }, bands = 7, storm = 0.3 },
	neptune = { low = { 0.07, 0.14, 0.42 }, high = { 0.28, 0.48, 0.90 }, tint = { 0.55, 0.70, 0.95 }, air = { 0.36, 0.55, 1.0 }, bands = 8, storm = 0.8 },
	luna = { low = { 0.22, 0.22, 0.23 }, high = { 0.64, 0.63, 0.60 }, tint = { 0.24, 0.25, 0.28 }, craters = 1 },
	io = { low = { 0.46, 0.26, 0.06 }, high = { 0.88, 0.76, 0.34 }, tint = { 0.60, 0.22, 0.08 }, craters = 0.3 },
	europa = { low = { 0.52, 0.46, 0.40 }, high = { 0.86, 0.85, 0.80 }, tint = { 0.60, 0.42, 0.30 }, cracks = 1, craters = 0.1 },
	ganymede = { low = { 0.26, 0.24, 0.22 }, high = { 0.62, 0.60, 0.56 }, tint = { 0.40, 0.34, 0.29 }, cracks = 0.5, craters = 0.6 },
	callisto = { low = { 0.17, 0.15, 0.14 }, high = { 0.50, 0.46, 0.41 }, craters = 1 },
	enceladus = { low = { 0.50, 0.62, 0.70 }, high = { 0.90, 0.95, 0.98 }, tint = { 0.40, 0.68, 0.82 }, cracks = 0.9, craters = 0.25 },
	triton = { low = { 0.46, 0.44, 0.48 }, high = { 0.80, 0.80, 0.82 }, tint = { 0.68, 0.52, 0.50 }, cracks = 0.6, craters = 0.2 },
	pluto = { low = { 0.28, 0.18, 0.13 }, high = { 0.80, 0.70, 0.60 }, tint = { 0.42, 0.24, 0.17 }, craters = 0.5 },
}

local GLSL = [[
uniform Image noiseTex;
uniform vec3 sun;
uniform vec3 low;
uniform vec3 high;
uniform vec3 tint;
uniform vec3 sea;
uniform vec3 air;
uniform vec3 cloudColor;
uniform vec4 ground;    // sea level, caps, craters, cracks
uniform vec4 weather;   // clouds, cities, bands, storm
uniform vec3 seed;
uniform vec4 spin;      // cos and sin of the ground's turn, then the clouds'
uniform float kind;     // 0 air, 1 rock, 2 gas
uniform float haze;     // how far the air reaches, in radii
uniform float deck;     // where a gas giant's cloud deck starts, in radii
uniform vec4 front;      // clouds in front (Look.drawFront): start and end, in radii; their grain; how far round
uniform vec2 middle;     // and round where
uniform float detail;   // how many layers of noise are bigger than a pixel
#ifdef PIXEL
// Smooth noise in 3D from one texture read: the blue of the lattice is the
// red one layer along, so the two blend to the height between.
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = i.xy + vec2(37.0, 17.0) * i.z + f.xy;
	vec2 rg = Texel(noiseTex, (uv + 0.5) / 256.0).rg;
	return mix(rg.r, rg.g, f.z);
}
float layers(vec3 p, float n) {
	float a = 0.5;
	float s = 0.0;
	float t = 0.0;
	for (int i = 0; i < 11; i++) {
		if (float(i) >= n) break;
		s += a * noise(p);
		t += a;
		p = p * 2.03 + vec3(11.7, 19.2, 13.1);
		a *= 0.52;
	}
	return s / t;
}
// Bowls with a raised rim: height near the nearest of a jittered grid of
// middles. Returns how the ground tilts there, for the light.
vec3 crater(vec3 p, float size) {
	vec3 q = p * size;
	vec3 c = floor(q);
	vec3 slope = vec3(0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = c + vec3(float(x), float(y), float(z));
		vec3 r = fract(sin(vec3(dot(g, vec3(127.1, 311.7, 74.7)), dot(g, vec3(269.5, 183.3, 246.1)), dot(g, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
		vec3 d = q - (g + 0.2 + 0.6 * r);
		float R = 0.16 + 0.3 * r.x * r.y;
		float l = length(d) / R;
		if (l < 1.5) slope += d / (R * max(l, 0.05)) * (smoothstep(0.25, 0.85, l) * (1.0 - smoothstep(0.85, 1.0, l)) * -1.0
			+ smoothstep(1.0, 1.1, l) * (1.0 - smoothstep(1.1, 1.5, l)) * 0.6);
	}
	return slope;
}
vec3 turn(vec3 n, vec2 cs) { return vec3(n.x * cs.x + n.z * cs.y, n.y, n.z * cs.x - n.x * cs.y); }

vec4 effect(vec4 c, Image tex, vec2 tc, vec2 sc) {
	vec2 p = tc;
	float r = length(p);
	vec2 rim = p / max(r, 0.0001);
	// how much daylight the edge of the disc gets on this side
	float day = smoothstep(-0.45, 0.6, dot(rim, normalize(sun.xy)));

	if (kind < 1.5 && kind > 0.5) r = min(r, 0.999);   // (a lumpy rock's outline is the disc)
	else if (kind > 1.5) { if (r > 1.0 + haze) discard; }
	else if (r > 1.0) {
		float h = (r - 1.0) / haze;
		if (h > 1.0) discard;
		float a = (exp(-h * 5.0) * 0.6 + 0.12) * (1.0 - h) * (0.12 + 0.88 * day);
		return vec4(air * 0.62, a);
	}
	vec3 n = vec3(rim * min(r, 1.0), sqrt(max(0.0, 1.0 - r * r)));
	float d = dot(n, sun);
	vec3 q = turn(n, spin.xy) + seed;

	if (kind > 1.5) {
		float storm = weather.w;
		vec3 w = vec3(layers(q * 3.0, 4.0), layers(q * 3.0 + 7.0, 4.0), layers(q * 14.0, 4.0)) - 0.5;
		float lat = q.y + 0.10 * storm * w.x + 0.025 * storm * w.z;
		float belts = noise(vec3(lat * weather.z, 2.5, 3.5));
		float fine = layers(vec3(q.x * 4.0 + w.x * 5.0 * storm, lat * 40.0, q.z * 4.0), min(detail, 9.0));
		float billow = layers(q * 26.0 + w * 9.0, max(detail - 3.0, 2.0));
		vec3 col = mix(low, high, smoothstep(0.3, 0.7, belts * 0.55 + fine * 0.45));
		col = mix(col, tint, smoothstep(0.52, 0.72, noise(vec3(lat * weather.z * 0.6, 8.5, 1.5)) * 0.6 + fine * 0.4) * 0.7);
		col *= 0.72 + 0.56 * billow;
		float light = 0.05 + 0.9 * smoothstep(-0.15, 0.8, d);
		// from empty space down to the solid deck in one go: thicker, brighter
		// and more like the clouds the deeper, with no line at the cloud tops
		float top = 1.0 + haze;
		float u = clamp((top - r) / (top - deck), 0.0, 1.0);
		u = clamp(u + (billow - 0.5) * 0.6 * u * (1.0 - u), 0.0, 1.0);
		col *= light;
		col = mix(air * 0.5 * light, col / (1.0 + 0.45 * col), smoothstep(0.1, 0.9, u));
		float a = u * u * (3.0 - 2.0 * u);
		if (front.w > 0.0) {
			// the clouds again, in front of something sunk in them: the same
			// colour as behind it, so only what they cover shows it
			float low = clamp((front.x - r) / (front.x - front.y), 0.0, 1.0);
			low = smoothstep(0.0, 1.0, low + (layers(q * front.z + w * 6.0, 6.0) - 0.5) * 3.2 * low * (1.0 - low));
			float away = length(p - middle) / front.w;
			a = max(low, 0.34 * a) * (1.0 - smoothstep(0.8, 1.0, away));
		}
		return vec4(col, a);
	}

	float e = layers(q * 2.6, detail);
	float m = layers(q * 7.0 + 3.0, max(detail - 1.0, 3.0));
	vec3 bump = vec3(0.0);
	if (ground.z > 0.0 && kind > 0.5) {
		bump = (crater(q, 3.0) + crater(q + 5.0, 8.0) * 0.8 + crater(q + 9.0, 22.0) * 0.55) * ground.z;
		bump = vec3(bump.x * spin.x - bump.z * spin.y, bump.y, bump.z * spin.x + bump.x * spin.y);
	}
	vec3 land = mix(low, high, smoothstep(0.32, 0.68, e * 0.45 + m * 0.55));
	land = mix(land, tint, smoothstep(0.5, 0.64, noise(q * 2.2 + 31.0) * 0.6 + m * 0.4) * 0.8);
	if (ground.w > 0.0) {
		float k = abs(layers(q * 3.0 + 17.0, min(detail, 6.0)) - 0.5);
		float k2 = abs(layers(q * 7.0 + 41.0, min(detail, 5.0)) - 0.5);
		land = mix(land, tint * 0.75, ground.w * max(1.0 - smoothstep(0.0, 0.014, k), (1.0 - smoothstep(0.0, 0.016, k2)) * 0.6));
	}
	float dry = 1.0;
	vec3 col = land;
	if (ground.x > 0.0) {
		dry = smoothstep(ground.x - 0.006, ground.x + 0.006, e);
		vec3 water = sea * mix(0.7, 1.9, smoothstep(ground.x - 0.12, ground.x, e));
		float glint = pow(max(dot(n, normalize(sun + vec3(0.0, 0.0, 1.0))), 0.0), 50.0);
		col = mix(water + vec3(0.30, 0.34, 0.36) * glint, land, dry);
	}
	if (ground.y > 0.0) col = mix(col, vec3(0.80, 0.85, 0.90), smoothstep(1.0 - ground.y * 0.16, 1.02 - ground.y * 0.14, abs(n.y) + (m - 0.5) * 0.16));
	float light = smoothstep(-0.10, 0.85, dot(normalize(n + bump * 0.5 + vec3(m - 0.5, e - 0.5, 0.0) * (kind > 0.5 ? 0.9 : 0.25)), sun));
	float cover = 0.0;
	if (weather.x > 0.0) {
		vec3 s = turn(n, spin.zw) + seed;
		vec3 w = vec3(layers(s * 3.0, 4.0), layers(s * 3.0 + 5.0, 4.0), 0.5) - 0.5;
		float t = layers(vec3(s.x, s.y * 1.6, s.z) * 4.0 + w * 2.4, detail);
		float edge = 0.76 - 0.42 * weather.x;
		cover = smoothstep(edge, edge + 0.2, t);
		col = mix(col, cloudColor * (0.72 + 0.4 * t), cover * 0.92);
	}
	col *= 0.035 + 1.0 * light;
	if (weather.y > 0.0 && d < 0.08) {   // (only the night side: it's a lot of noise to work out)
		float town = smoothstep(0.60, 0.80, noise(q * 230.0)) * smoothstep(0.50, 0.66, layers(q * 20.0, 4.0));
		col += vec3(1.0, 0.68, 0.34) * town * dry * weather.y * (1.0 - smoothstep(-0.12, 0.08, d)) * (1.0 - cover);
	}
	if (kind < 0.5) col += air * pow(1.0 - n.z, 3.5) * (0.04 + 0.34 * day);
	// rolled off below what glows (src/render_light.lua), so ships and
	// lamps outshine the ground
	return vec4(col / (1.0 + 0.45 * col), 1.0);
}
#endif
]]

-- 256 x 256 random heights, the second channel the same heights shifted by
-- (37, 17), which is what noise() above needs.
local function noiseImage()
	local rng = love.math.newRandomGenerator(5171)
	local v = {}
	for i = 0, 256 * 256 - 1 do v[i] = rng:random() end
	local d = love.image.newImageData(256, 256, "rg16f")
	d:mapPixel(function(x, y) return v[y * 256 + x], v[(y + 17) % 256 * 256 + (x + 37) % 256], 0, 1 end)
	local img = lg.newImage(d)
	img:setFilter("linear", "linear")
	img:setWrap("repeat", "repeat")
	return img
end

local shader
local function ready()
	if shader == nil then
		local ok, sh = pcall(function()
			local s = lg.newShader(GLSL)
			s:send("noiseTex", noiseImage())
			local v = Light.SUN
			local l = sqrt(v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2)
			s:send("sun", { v[1] / l, v[2] / l, v[3] / l })
			return s
		end)
		shader = ok and sh or false
		if not ok then print("planet shader: " .. tostring(sh)) end
	end
	return shader
end

-- A body's look with every field filled in, made once.
local full = {}
local function lookOf(id, hue, kind)
	local key = id .. kind
	local f = full[key]
	if f then return f end
	local k = Look.looks[id] or {}
	local function shade(s) return { hue[1] * s, hue[2] * s, hue[3] * s } end
	local n = 0
	for i = 1, #id do n = (n * 31 + id:byte(i)) % 997 end
	f = {
		low = k.low or shade(0.35), high = k.high or shade(0.95), sea = k.sea or { 0, 0, 0 },
		air = k.air or hue, cloud = k.cloud or { 0.88, 0.91, 0.95 },
		ground = { k.sea and k.level or 0, k.caps or 0, k.craters or (kind == "rock" and 0.8 or 0), k.cracks or 0 },
		weather = { k.clouds or 0, k.cities or 0, k.bands or 10, k.storm or 0.6 },
		seed = { n % 7 * 3 + 10, 0, n % 11 * 2 + 10 }, spin = k.spin or (kind == "gas" and 0.0004) or 0,
	}
	f.tint = k.tint or { (f.low[1] + f.high[1]) / 2, (f.low[2] + f.high[2]) / 2, (f.low[3] + f.high[3]) / 2 }
	full[key] = f
	return f
end

-- A rock's outline as a fan about its middle.
local function outlineMesh(outline, R)
	local v = { { 0, 0, 0, 0 } }
	for i = 1, #outline + 1, 2 do
		local k = (i - 1) % #outline + 1
		local x, y = outline[k], outline[k + 1]
		-- (texture coordinates are where on the disc a corner is: its edge)
		local l = sqrt(x * x + y * y)
		v[#v + 1] = { x / R, y / R, x / l, y / l }
	end
	return lg.newMesh(v, "fan", "static")
end

local KIND = { air = 0, rock = 1, gas = 2 }
local square
local function unitSquare(reach, x, y)
	x, y = x or 0, y or 0
	square = square or lg.newMesh(4, "fan", "stream")
	local s = reach
	local l, t, r, b = x - s, y - s, x + s, y + s
	square:setVertices({ { l, t, l, t }, { r, t, r, t }, { r, b, r, b }, { l, b, l, b } })
	return square
end

-- How deep the air is drawn: a planet's as deep as it is to fly through
-- (well.atmo, src/game_planets.lua).
Look.AIR, Look.GAS_AIR = 840, 1500

-- Draw a body of radius R at x, y. what: "air", "rock" or "gas"; rock: its
-- Fields.rockShape. False when it can't (the setting is off, no shader):
-- the caller draws the plain one. Otherwise the look it used.
function Look.draw(id, what, x, y, R, hue, clock, rock, front)
	local sh = Look.on and ready()
	if not sh then return false end
	local f = lookOf(id, hue, what)
	sh:send("kind", KIND[what])
	sh:send("low", f.low); sh:send("high", f.high); sh:send("tint", f.tint)
	sh:send("sea", f.sea); sh:send("air", f.air); sh:send("cloudColor", f.cloud)
	sh:send("ground", f.ground); sh:send("weather", f.weather); sh:send("seed", f.seed)
	local a = clock * f.spin
	local b = a * 1.35 + 1
	sh:send("spin", { cos(a), sin(a), cos(b), sin(b) })
	local haze = (what == "gas" and Look.GAS_AIR or Look.AIR) / R
	sh:send("haze", haze)
	sh:send("deck", 12 / 13)
	-- noise layers halve in size each time, from about R / 3: no use going
	-- below a pixel
	sh:send("detail", max(3, min(11, math.log(R / 3 / Common.screenPx) / math.log(2) + 1)))
	lg.setColor(1, 1, 1)
	lg.setShader(sh)
	local mesh
	sh:send("front", { 0, 0, 0, 0 })
	if front then
		-- (only the square round it)
		local cx, cy, k = front[1] / R, front[2] / R, front[3] / R
		local mid = sqrt(cx * cx + cy * cy)
		sh:send("front", { mid - 0.05 * k, mid - 1.8 * k, R / 420, 5.6 * k })
		sh:send("middle", { cx, cy })
		mesh = unitSquare(5.6 * k, cx, cy)
	elseif what == "rock" then
		rock.mesh = rock.mesh or outlineMesh(rock.outline, R)
		mesh = rock.mesh
	else
		mesh = unitSquare(1 + haze)
	end
	lg.draw(mesh, x, y, 0, R, R)
	lg.setShader()
	return f
end

-- A gas giant's clouds in front of a cloud city, so it stands in them: a
-- thin haze over all of it, thickening until its stalk is lost. dx, dy: the
-- city from the planet's middle; size: its radius.
function Look.drawFront(id, x, y, R, hue, clock, dx, dy, size)
	return Look.draw(id, "gas", x, y, R, hue, clock, nil, { dx, dy, size })
end

return Look
