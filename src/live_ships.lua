--[[
	Live ships: where an A-Life record's physics body is, if it has one.

	Each map (a Game, see src/game.lua) keeps the ships it has woken in
	game.alifeOnline[id]. More than one map can be alive at once: the one
	you're in, plus side scenes beside it (the planet behind a lane's mouth,
	the lane behind you, a cycler's map seen from system space; listed by
	Game:sideScenes in src/transit.lua and src/system_space.lua). A ship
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
	                        caller works on bodies in game.world (combat
	                        targets, NPC actions, docking lines): a body from
	                        another world can't touch them.
	  Live.pose(game, e)    x, y, vx, vy, angle of an entity that may be in
	                        another map, in game's frame (combat aim).
	  Live.release(game,id) fold the ship back into its record and take its
	                        body away, in whichever map holds it.

	Only the maps that own ships (src/alife.lua and its alife_* parts, src/game.lua, game_wrecks.lua, transit.lua
	and this file) write game.alifeOnline; tests/fast.lua checks that no other
	file reads it directly.
]]

local Live = {}

-- The map everything else is beside: a side scene points back at the game
-- you're in (Game:stepSides sets mainScene).
local function root(game)
	return game.sideScene and game.mainScene or game
end

local function sides(game)
	return game.sideScenes and game:sideScenes() or {}
end

local function usable(e)
	return e and not e.removed and not (e.body and e.body:isDestroyed())
end

function Live.here(game, id)
	local online = game and game.alifeOnline
	return online and online[id] or nil
end

-- Every live map with its origin in game's frame, this map first.
function Live.maps(game)
	local list = { { scene = game, x = 0, y = 0 } }
	if not game then return {} end
	local top = root(game)
	-- (most steps nothing is beside you: skip building the side list)
	if top == game and not (game.trip or game.trail or game.laneStage or game.space or game.spaceTrail) then
		return list
	end
	-- game's own origin in the root's frame (zero when game is the root)
	local gx, gy = 0, 0
	local around = sides(top)
	if top ~= game then
		for _, side in ipairs(around) do
			if side.scene == game then gx, gy = side.x, side.y break end
		end
		list[#list + 1] = { scene = top, x = -gx, y = -gy }
	end
	local seen = { [game] = true, [top] = true }
	for _, side in ipairs(around) do
		local s = side.scene
		if not seen[s] and not s.released then
			seen[s] = true
			list[#list + 1] = { scene = s, x = side.x - gx, y = side.y - gy }
		end
	end
	return list
end

function Live.find(game, id)
	if not game or id == nil then return nil end
	local e = Live.here(game, id)
	if e then return e, game, 0, 0 end
	if not (game.sideScene or game.sideScenes) then return nil end
	for i, m in ipairs(Live.maps(game)) do
		if i > 1 then
			local se = Live.here(m.scene, id)
			if usable(se) then return se, m.scene, m.x, m.y end
		end
	end
	return nil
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
