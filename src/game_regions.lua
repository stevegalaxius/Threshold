--[[
	Regions: the moons built into their planet's map (T.mergedMoons,
	docs/world/one-space-per-planet.md). Each merged moon's map is built
	into the planet's game at its place (Fields.center), with its own
	gravity well; its locations already answer in the planet's coordinates
	(src/locations.lua L.position). self.regions[id] = { id, cx, cy, R,
	well, field }.

	A moon's own builder lays its planet, rock and containers round 0, 0,
	so it runs as if the moon's map were loaded (self.field, self.fieldId,
	self.arenaRadius and self.well swapped in) and what it made is then
	moved out to the moon's centre. Its stations and buoys are bound to
	their locations, already in place, and stay where they are.

	Added to Game by src/game.lua: require("src.game_regions")(Game).
]]

local Fields = require("src.fields")

return function(Game)

-- The area the player is in: a region's (a merged moon, outpost or
-- hideout) when inside one, else this map's.
function Game:playerArea()
	local p = self.player
	if p and p.body and not p.dead and not p.body:isDestroyed() then return self:areaAt(p.body:getPosition()) end
	return self.fieldId
end

-- Whether area is built in this map: its own, or a merged moon of it.
function Game:holds(area)
	return area ~= nil and (area == self.fieldId or Fields.mapOf(area) == self.fieldId)
end

-- The well whose current and pull apply at (x, y): a merged moon's inside
-- its map, else the map's own.
function Game:wellAt(x, y)
	local regions = self.regions
	if regions and x then
		for _, r in pairs(regions) do
			if (x - r.cx) ^ 2 + (y - r.cy) ^ 2 < r.R * r.R then return r.well end
		end
	end
	return self.well
end

-- The area (x, y) is in: a merged moon's id inside its map, else this map's.
function Game:areaAt(x, y)
	local regions = self.regions
	if regions and x then
		for id, r in pairs(regions) do
			if (x - r.cx) ^ 2 + (y - r.cy) ^ 2 < r.R * r.R then return id end
		end
	end
	return self.fieldId
end

-- Run fn as if region id's map were the one loaded: its field, radius and
-- well in place of this map's (for the per-well jobs: the air, crashing
-- into the planet, rock falling in).
local SWAP = { "field", "arenaRadius", "well", "beltLanes", "rockKeepOut" }
function Game:withRegion(id, fn)
	local r = self.regions and self.regions[id]
	if not r then return fn() end
	local saved = {}
	for _, k in ipairs(SWAP) do saved[k] = self[k] end
	self.field, self.arenaRadius, self.well = r.field, r.R, r.well
	self.beltLanes, self.rockKeepOut = r.beltLanes, r.rockKeepOut
	local ok, err = pcall(fn)
	for _, k in ipairs(SWAP) do self[k] = saved[k] end
	if not ok then error(err, 0) end
end

-- fn once for this map's own well, then once inside each region.
function Game:eachWell(fn)
	fn()
	for id in pairs(self.regions or {}) do self:withRegion(id, fn) end
end

-- Build merged moon id into this (its planet's) map.
function Game:buildRegion(id)
	local F = Fields[id]
	local cx, cy = Fields.center(id)
	local e0, s0 = #self.entities, #(self.sleepers or {})
	local saved = {}
	for _, k in ipairs(SWAP) do saved[k] = self[k] end
	local fieldId = self.fieldId
	self.field, self.arenaRadius, self.well = F, F.radius or 10000, nil
	self.beltLanes, self.rockKeepOut = nil, nil
	self.fieldId = id
	local ok, err = pcall(function()
		F.build(self)
		self:spawnLaneBuoys()
		local area = self.universe and self.universe.areas and self.universe.areas[id]
		if area then
			local Game_ = getmetatable(self).__index
			if Game_.staging then Game_.staging.noYield = true end
			self:restoreArea(area, true)
			if Game_.staging then Game_.staging.noYield = nil end
			-- (saved from now on as the planet's map's, where it now is)
			if not self.preview then self.universe.areas[id] = nil end
		end
	end)
	local well, lanes, keep = self.well, self.beltLanes, self.rockKeepOut
	self.fieldId = fieldId
	for _, k in ipairs(SWAP) do self[k] = saved[k] end
	if not ok then error(err, 0) end
	-- Out to the moon's centre: everything its builder laid round 0, 0
	-- (stations and buoys are bound to their locations, already there).
	for i = e0 + 1, #self.entities do
		local e = self.entities[i]
		if e.body and not e.locationId and not e.removed then
			local x, y = e.body:getPosition()
			e.body:setPosition(x + cx, y + cy)
			if e.orbit then e.orbit.cx, e.orbit.cy = e.orbit.cx + cx, e.orbit.cy + cy end
		end
	end
	local sl = self.sleepers or {}
	local View = require("src.sleeping_debris_view")
	for i = s0 + 1, #sl do
		local e = sl[i]
		View.remove(sl, e)
		if e.body then e.body.x, e.body.y = e.body.x + cx, e.body.y + cy end
		local o = e.sleep
		if o and o.x then o.x, o.y = o.x + cx, o.y + cy end
		if o and o.r and not o.still then o.well = well end
		View.add(sl, e)
	end
	if well then well.x, well.y, well.R = well.x + cx, well.y + cy, F.radius end
	self.regions = self.regions or {}
	-- (what it made, to take away again if the region goes: a hideout's)
	local made = {}
	for i = e0 + 1, #self.entities do made[#made + 1] = self.entities[i] end
	local slept = {}
	for i = s0 + 1, #sl do slept[#slept + 1] = sl[i] end
	self.regions[id] = { id = id, cx = cx, cy = cy, R = F.radius, well = well, field = F,
		beltLanes = lanes, rockKeepOut = keep, made = made, slept = slept }
end

-- Build or drop the regions of hideouts that came or went since this map
-- was built (Fields.setHideouts, as wildcat sites open and close).
function Game:syncRegions()
	if self.regionsVersion == Fields.hideoutsVersion or not Fields.merged(self.fieldId) then return end
	self.regionsVersion = Fields.hideoutsVersion
	for id, r in pairs(self.regions or {}) do
		if Fields[id] ~= r.field or Fields.mergedMoon(id) ~= self.fieldId then self:dropRegion(id) end
	end
	for _, m in ipairs(Fields.systemBodies(self.fieldId, true)) do
		if Fields.mergedMoon(m) and not (self.regions and self.regions[m]) then
			self:buildRegion(m)
			-- (its satellites, as a map loaded with it would have them)
			require("src.satellites").populateRegion(self, m)
		end
	end
end
function Game:dropRegion(id)
	local r = self.regions and self.regions[id]
	if not r then return end
	self.regions[id] = nil
	-- (what it made may have gone to sleep since, or woken: each from
	-- wherever it is now)
	local gone = {}
	for _, e in ipairs(r.made or {}) do gone[e] = true end
	for _, e in ipairs(r.slept or {}) do gone[e] = true end
	local sl = self.sleepers or {}
	local View = require("src.sleeping_debris_view")
	for i = #sl, 1, -1 do
		local e = sl[i]
		if gone[e] then gone[e] = nil; View.remove(sl, e); table.remove(sl, i) end
	end
	for e in pairs(gone) do
		if not e.removed and e ~= self.player and not e.alifeId and e.body and e.body.isDestroyed then self:remove(e, true) end
	end
end

end
