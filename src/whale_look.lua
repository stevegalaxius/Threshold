--[[
	The whale at Pluto (docs/world/whale/README.md): how it's drawn.

	Its skin is a colour texture and a normal map on a coarse mesh
	(data/whale/, baked from the design by tools/whale/bake.py), lit by the
	same sun as everything else but in soft steps, so the folds read as
	drawn and not as a photo. The rib tips are bare-metal hull parts.

	  Whale.shape()        the baked shape (outline, solid, tips, grids)
	  Whale.draw(px, line) draw it round 0, 0; px: world units to a screen
	                       pixel, line: the outline's width
]]
local Light = require("src.render_light")
local lg = love.graphics

local Whale = {}

local shape
function Whale.shape()
	shape = shape or require("data.whale.shape")
	return shape
end

-- (the design's own numbers: its light, its steps, its worn metal)
local GLSL = [[
uniform Image normals;
uniform vec3 sun;
uniform vec2 size;
// Smooth (cubic B-spline) sampling from four bilinear taps: magnified,
// plain bilinear shows each texel as a soft diamond.
vec4 cubic(Image t, vec2 uv) {
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f, f3 = f2 * f;
	vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 s0 = w0 + w1, s1 = w2 + w3;
	vec2 o0 = (p - 0.5 + w1 / s0) / size, o1 = (p + 1.5 + w3 / s1) / size;
	return (Texel(t, vec2(o0.x, o0.y)) * s0.x + Texel(t, vec2(o1.x, o0.y)) * s1.x) * s0.y
		+ (Texel(t, vec2(o0.x, o1.y)) * s0.x + Texel(t, vec2(o1.x, o1.y)) * s1.x) * s1.y;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
	vec3 hide = cubic(tex, tc).rgb;
	vec4 q = cubic(normals, tc);
	vec3 n = normalize(q.xyz * 2.0 - 1.0);
	float d = max(dot(n, sun), 0.0);
	float x = d * 6.0;
	d = mix(d, (floor(x) + smoothstep(0.35, 0.65, fract(x))) / 6.0, 0.75);
	float s = pow(max(dot(n, normalize(sun + vec3(0.0, 0.0, 1.0))), 0.0), 14.0);
	vec3 skin = hide * (0.22 + 0.95 * d) + hide * s * 0.12;
	vec3 metal = hide * (0.30 + d * d) + vec3(0.62, 0.66, 0.70) * s * 0.38;
	return vec4(mix(skin, metal, q.a), 1.0);
}
]]

local function texture(name)
	local img = lg.newImage("data/whale/" .. name .. ".png", { mipmaps = true, linear = true })
	img:setFilter("linear", "linear", 4)
	return img
end

local function mesh(grid, img)
	local v, src = {}, grid.v
	for i = 1, #src, 4 do v[#v + 1] = { src[i], src[i + 1], src[i + 2] / 1e5, src[i + 3] / 1e5 } end
	local map, h = {}, grid.h
	local function cell(a, b)
		local k = a * h + b
		for _, c in ipairs({ k, k + h, k + h + 1, k, k + h + 1, k + 1 }) do map[#map + 1] = c end
	end
	-- (what's drawn later lies on top: the body from the head back, the
	-- opening ring by ring, rim first, so its folds overlap the right way)
	if grid.rings then
		for b = 1, h - 1 do for a = 0, grid.w - 2 do cell(a, b) end end
	else
		for a = 0, grid.w - 2 do for b = 1, h - 1 do cell(a, b) end end
	end
	local m = lg.newMesh(v, "triangles", "static")
	m:setVertexMap(map)
	m:setTexture(img)
	return m
end

local look
local function ready()
	if look then return look end
	local s = Whale.shape()
	local color = texture("color")
	look = { meshes = {}, normals = texture("normal") }
	for _, g in ipairs(s.grids) do look.meshes[#look.meshes + 1] = mesh(g, color) end
	local ok, sh = pcall(lg.newShader, GLSL)
	if ok then
		local v = Light.SUN
		local l = math.sqrt(v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2)
		sh:send("sun", { v[1] / l, v[2] / l, v[3] / l })
		sh:send("normals", look.normals)
		sh:send("size", { color:getWidth(), color:getHeight() })
		look.shader = sh
	else print("whale shader: " .. tostring(sh)) end
	return look
end

local LINE = { 0.60, 0.54, 0.49 }
-- (the dull steel the ribs show where the hide is worn through)
local TIP, TIP_FILL = { 0.56, 0.60, 0.64 }, { 0.52, 0.56, 0.60 }

function Whale.draw(px, line)
	local s, k = Whale.shape(), ready()
	-- (without the shader, or with lit hulls off, its colours alone, dimmed)
	if k.shader and Light.hulls then lg.setShader(k.shader); lg.setColor(1, 1, 1)
	else lg.setColor(0.55, 0.55, 0.55) end
	for _, m in ipairs(k.meshes) do lg.draw(m) end
	lg.setShader()
	lg.setColor(LINE)
	lg.setLineWidth(line)
	lg.polygon("line", s.outline)
	for _, tip in ipairs(s.tips) do
		-- (one plate the size of the whole end: no seams across it)
		if not Light.shape(tip, TIP_FILL, TIP, line * 0.8, true, px, 1e5) then
			lg.setColor(TIP_FILL[1] * 0.5, TIP_FILL[2] * 0.5, TIP_FILL[3] * 0.5)
			lg.polygon("fill", tip)
			lg.setColor(TIP)
			lg.setLineWidth(line * 0.8)
			lg.polygon("line", tip)
		end
	end
end

return Whale
