--[[
	Live ships: where an A-Life record's physics body is, if it has one.

	Each map (a Game, see src/game.lua) keeps the ships it has woken in
	game.alifeOnline[id]. More than one map can be alive at once: the one
	you're in, plus side scenes beside it (the planet behind a lane's mouth,
	the lane behind you, a cycler's map seen from system space; listed by
	src/side_maps.lua). A ship
	that is awake in a side scene is not in game.alifeOnline, so code that
	only looks there treats it as asleep and runs its offline twin as well,
	or draws it twice.

	Ask here instead of reading alifeOnline directly:

	  Live.find(game, id)   the ship wherever it is awake: e, scene, ox, oy.
	                        (ox, oy) is the scene's origin in game's frame, so
	                        the ship is at body position + (ox, oy) as game
	                        sees it. This map is looked at first.
	  Live.awake(game, id)  true if any live map has woken it. Use this before
	                        running an offline step for the record.
	  Live.here(game, id)   only this map's physics world. Use it where the
	                        caller steers bodies in game.world (NPC actions,
	                        docking lines). Combat crosses maps: see
	                        Game:raycast and Live.pose.
	  Live.each(game, fn)   every entity in every live map, fn(e, x, y, scene)
	                        in game's frame: targets, scans, map dots.
	  Live.pose(game, e)    x, y, vx, vy, angle of an entity that may be in
	                        another map, in game's frame (combat aim).
	  Live.release(game,id) fold the ship back into its record and take its
	                        body away, in whichever map holds it.

	Only the maps that own ships (src/alife.lua and its alife_* parts, src/game.lua, game_wrecks.lua, transit.lua
	and this file) write game.alifeOnline; tests/fast.lua checks that no other
	file reads it directly.
]]

local Live = {}

local Sides = require("src.side_maps")
local root = Sides.root

local function usable(e)
	return e and not e.removed and not (e.body and e.body:isDestroyed())
end

function Live.here(game, id)
	local online = game and game.alifeOnline
	return online and online[id] or nil
end

-- Every live map with its origin in game's frame, this map first
-- (src/side_maps.lua lists the rest).
function Live.maps(game)
	if not game then return {} end
	if not Sides.any(game) then return { { scene = game, x = 0, y = 0 } } end
	local list = { { scene = game, x = 0, y = 0 } }
	for _, m in ipairs(Sides.around(game)) do list[#list + 1] = m end
	return list
end

function Live.find(game, id)
	if not game or id == nil then return nil end
	local e = Live.here(game, id)
	if e then return e, game, 0, 0 end
	if not Sides.any(game) then return nil end
	for i, m in ipairs(Live.maps(game)) do
		if i > 1 then
			local se = Live.here(m.scene, id)
			if usable(se) then return se, m.scene, m.x, m.y end
		end
	end
	return nil
end

-- Live.find for many ids in a row (a loop over every record): lists the
-- maps beside you once instead of once per id. Live.find on a miss builds
-- that list afresh, and per-frame UI loops over hundreds of records made
-- enough garbage for a GC sweep every half second (frame hitches).
-- Use the finder within one frame only; maps can open and close between.
function Live.finder(game)
	if not game or not Sides.any(game) then
		return function(id)
			local e = Live.here(game, id)
			if e then return e, game, 0, 0 end
		end
	end
	local maps = Live.maps(game)
	return function(id)
		if id == nil then return nil end
		local e = Live.here(game, id)
		if e then return e, game, 0, 0 end
		for i = 2, #maps do
			local m = maps[i]
			local se = Live.here(m.scene, id)
			if usable(se) then return se, m.scene, m.x, m.y end
		end
	end
end

-- Which map an entity's body lives in: an A-Life ship knows its map, the
-- player is always in the map you're in, anything else is taken as game's.
local function ownerOf(game, e)
	if e.alifeGame and not e.alifeGame.released then return e.alifeGame end
	if e.isPlayer then return root(game) end
	return game
end

-- Where e is as game sees it, for an entity that may live in another map
-- (a combat target across the seam): x, y, vx, vy, angle in game's frame.
Live.mapOf = ownerOf

function Live.pose(game, e)
	local x, y = e.body:getPosition()
	local vx, vy = e.body:getLinearVelocity()
	local a = e.body:getAngle()
	local owner = ownerOf(game, e)
	if owner ~= game then
		for _, m in ipairs(Live.maps(game)) do
			if m.scene == owner then return x + m.x, y + m.y, vx, vy, a end
		end
	end
	return x, y, vx, vy, a
end

-- Every entity in every live map, as game sees it: fn(e, x, y, scene) with
-- (x, y) in game's frame. For "what's around me" questions (targets, scans,
-- map dots); not for physics, which only meets bodies in its own world.
-- Dead, removed and bodiless entities are skipped. fn returning true stops.
function Live.each(game, fn)
	for _, m in ipairs(Live.maps(game)) do
		for _, e in ipairs(m.scene.entities or {}) do
			if not e.dead and not e.removed and e.body and not (e.body.isDestroyed and e.body:isDestroyed()) then
				local x, y = e.body:getPosition()
				if fn(e, x + m.x, y + m.y, m.scene) then return end
			end
		end
	end
end

function Live.awake(game, id)
	return Live.find(game, id) ~= nil
end

function Live.release(game, id)
	local e, scene = Live.find(game, id)
	if not e then return nil end
	require("src.alife").capture(scene, e, false)
	if not e.removed then scene:remove(e, true) end
	scene.alifeOnline[id] = nil
	return e
end

return Live
