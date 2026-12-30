--[[
	Part of tools/whale/bake.py: draws the generator's two surfaces (the
	body, then the opening over it, as the design draws them) once, flat,
	into one colour map and one normal map. The whale only ever turns, so
	the game draws that one picture on one quad; there's nothing to overlap.

	love tools/whale/flatten <in dir> <out dir> <texels per world px>
	<in dir> holds atlas_color.raw, atlas_normal.raw (half floats, RGBA)
	and grids.lua, as tools/whale/bake.py writes them; writes flat_color<i>.raw
	and flat_normal<i>.raw for each surface (alpha: covered / worn metal) and flat.lua (x, y,
	w, h in world px, then texels across and down) to <out dir>.
]]
local lg = love.graphics
-- (how many rings in from the opening's rim it melts into the body)
local RIM = { 10, 14 }

local function load(path)
	local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
	return s
end
local function save(path, s)
	local f = assert(io.open(path, "wb")); f:write(s); f:close()
end

function love.load(args)
	local inDir, outDir, k = args[1], args[2], tonumber(args[3])
	local g = assert(loadstring(load(inDir .. "/grids.lua")))()
	-- (half floats in and out: rounded to 8 bits, a slope steps visibly)
	local function image(name)
		local d = love.image.newImageData(g.size[1], g.size[2], "rgba16f", load(inDir .. "/atlas_" .. name .. ".raw"))
		local img = lg.newImage(d)
		img:setFilter("linear", "linear")
		return img
	end
	local color, normal = image("color"), image("normal")
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, grid in ipairs(g.grids) do
		local v = grid.v
		for i = 1, #v, 4 do
			x0, y0 = math.min(x0, v[i]), math.min(y0, v[i + 1])
			x1, y1 = math.max(x1, v[i]), math.max(y1, v[i + 1])
		end
	end
	-- (a few texels of margin, for filtering at the edge)
	x0, y0, x1, y1 = math.floor(x0) - 4, math.floor(y0) - 4, math.ceil(x1) + 4, math.ceil(y1) + 4
	local W, H = math.ceil((x1 - x0) * k), math.ceil((y1 - y0) * k)
	local meshes = {}
	for _, grid in ipairs(g.grids) do
		local v, src, h = {}, grid.v, grid.h
		-- (vertex alpha on the opening: how far in from its rim, over its
		-- first rings; bake.py melts the rim into the body with it)
		for i = 1, #src, 4 do
			local a = grid.rings and math.max(0, math.min(((((i - 1) / 4) % h) - RIM[1]) / (RIM[2] - RIM[1]), 1)) or 1
			v[#v + 1] = { (src[i] - x0) * k, (src[i + 1] - y0) * k, src[i + 2], src[i + 3], 1, 1, 1, math.max(a * a * (3 - 2 * a), 4 / 255) }  -- (never 0, "not covered"; vertex colours are 8-bit)
		end
		local map = {}
		local function cell(a, b)
			local q = a * h + b
			for _, c in ipairs({ q, q + h, q + h + 1, q, q + h + 1, q + 1 }) do map[#map + 1] = c end
		end
		-- (the opening ring by ring from its rim, so its folds lie the right way)
		if grid.rings then for b = 1, h - 1 do for a = 0, grid.w - 2 do cell(a, b) end end
		else for a = 0, grid.w - 2 do for b = 1, h - 1 do cell(a, b) end end end
		local m = lg.newMesh(v, "triangles", "static")
		m:setVertexMap(map)
		meshes[#meshes + 1] = m
	end
	-- Each surface on its own, so bake.py can lay the opening over the body.
	-- Alpha is coverage (times the rim ramp) on the colour map and worn
	-- metal on the normal map.
	local cover = lg.newShader([[
		vec4 effect(vec4 c, Image t, vec2 uv, vec2 sc) { return vec4(Texel(t, uv).rgb, c.a); }]])
	for i, m in ipairs(meshes) do
		for name, img in pairs({ color = color, normal = normal }) do
			local cv = lg.newCanvas(W, H, { format = "rgba16f" })
			lg.setCanvas(cv); lg.clear(0, 0, 0, 0)
			lg.setBlendMode("replace", "premultiplied")  -- (keep colour where the metal alpha is 0)
			lg.setShader(name == "color" and cover or nil)
			m:setTexture(img); lg.draw(m)
			lg.setShader(); lg.setCanvas()
			save(outDir .. "/flat_" .. name .. i .. ".raw", cv:newImageData():getString())
		end
	end
	save(outDir .. "/flat.lua", string.format("return { %d, %d, %d, %d, %d, %d }\n", x0, y0, x1 - x0, y1 - y0, W, H))
	love.event.quit()
end
