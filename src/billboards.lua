-- Draws the billboards. Everything about them is content: which ads show
-- where is data/billboards.lua, and each ad is a prop in data/wrecks/.
local data = require("src.data")
local HullShape = require("src.hullshape")
local Light = require("src.render_light")
local Common = require("src.render_common")
local Pose = require("src.render_pose")
local Rep = require("src.reputation")
local B = { list = require("data.billboards") }

local warned = {}
local function drawAd(game, id, x, y)
	local def, size = data.wrecks[id], B.list.size
	if not def then
		if not warned[id] then warned[id] = true; print("billboards: no prop called " .. tostring(id)) end
		return
	end
	local cam, lg = game.camera, love.graphics
	local reach = 600 * size
	if math.abs(x - cam.x) > lg.getWidth() / 2 / cam.zoom + reach or math.abs(y - cam.y) > lg.getHeight() / 2 / cam.zoom + reach then return end
	local px = Common.screenPx / size
	lg.push(); lg.translate(x, y); lg.scale(size)
	-- (lit from its own lamps, so brighter than a hull)
	Light.drawHull(def, { 0.55, 0.63, 0.74 }, 0.8, Common.outline(1.5) / size, px)
	HullShape.drawText(def.parts, px)
	HullShape.drawLights(def, game.time, px)
	lg.pop()
end

-- Every billboard in this map: calls each(ad id, x, y).
function B.each(game, each)
	local list = B.list
	local n = 0
	for _, b in ipairs(game.spaceBuoys or {}) do
		if b.k % list.every == 0 and not b.hidden then
			local ads = list.lanes[Rep.ofArea(b.from)]
			n = n + 1
			if ads and #ads > 0 then
				each(ads[n % #ads + 1], b.x - math.sin(b.a) * list.offset, b.y + math.cos(b.a) * list.offset)
			end
		end
	end
	for _, e in ipairs(game.entities) do
		if e.kind == "station" and e.locationId then
			for _, s in ipairs(list.stations) do
				if s.station == e.locationId then
					local x, y = Pose.position(e)
					each(s.ad, x + s.x, y + s.y)
				end
			end
		end
	end
end

function B.draw(game)
	B.each(game, function(id, x, y) drawAd(game, id, x, y) end)
end

return B
