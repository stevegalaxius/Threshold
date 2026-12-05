--[[
	Side maps: the maps kept alive beside the one you're in.

	Near a lane or out in system space the game runs more than one map (a
	Game, src/game.lua) at once: the one you're in, plus side scenes it keeps
	stepping so you can see into them and fly across (Game:retainField). Each
	kind of travel keeps its side scenes in its own fields: a lane's trip,
	trail and stage (src/transit.lua), system space's bubbles and trail
	(src/system_space.lua). Nothing outside those files should reach into
	those fields. Ask here:

	  Sides.of(game[, kind])  the side scenes game keeps, each
	                          { scene, x, y, kind, ... } with (x, y) the
	                          scene's origin in game's frame. kind narrows it
	                          to one provider ("lane" or "space").
	  Sides.around(game)      every live map other than game, seen from game,
	                          also when game is itself a side scene (then the
	                          map you're in and its other sides are listed).
	  Sides.owns(game, id)    has one of game's side scenes woken this A-Life
	                          record? (Then game leaves it to that scene.)
	  Sides.root(game)        the map you're in, from any of its side scenes.
	  Sides.any(game)         is anything alive beside game? (No table made.)

	The lists are read-only: an empty one is shared.

	A new kind of side scene registers one provider with Sides.register and
	everything that asks here (combat, live-ship lookups, drawing, waking,
	saving) picks it up. src/live_ships.lua builds on Sides.around.
]]

local Sides = {}

-- Each provider appends { scene, x, y, ... } to list for game; listed in
-- the order they registered (lanes first, then system space).
local providers = {}

-- has(game): a cheap check that the provider might add anything, so the
-- common case (nothing beside you) costs no table per call: raycasts ask
-- this for every shot every step.
function Sides.register(kind, has, add)
	for _, p in ipairs(providers) do
		if p.kind == kind then p.has, p.add = has, add return end
	end
	providers[#providers + 1] = { kind = kind, has = has, add = add }
end

local EMPTY = setmetatable({}, { __newindex = function() error("Sides: the empty list is shared; copy it first") end })

-- Is anything alive beside game (or beside the map you're in, from a side
-- scene)?
function Sides.any(game)
	if not game then return false end
	if game.sideScene then return true end
	for _, p in ipairs(providers) do
		if p.has(game) then return true end
	end
	return false
end

function Sides.of(game, kind)
	if not game then return EMPTY end
	local list
	for _, p in ipairs(providers) do
		if (not kind or p.kind == kind) and p.has(game) then
			list = list or {}
			local first = #list + 1
			p.add(game, list)
			for i = first, #list do list[i].kind = list[i].kind or p.kind end
		end
	end
	return list or EMPTY
end

function Sides.root(game)
	return game.sideScene and game.mainScene or game
end

function Sides.around(game)
	if not Sides.any(game) then return EMPTY end
	local out = {}
	local top = Sides.root(game)
	local list = Sides.of(top)
	-- game's own origin in the root's frame (zero when game is the root)
	local gx, gy = 0, 0
	if top ~= game then
		for _, side in ipairs(list) do
			if side.scene == game then gx, gy = side.x, side.y break end
		end
		out[#out + 1] = { scene = top, x = -gx, y = -gy, kind = "main" }
	end
	local seen = { [game] = true, [top] = true }
	for _, side in ipairs(list) do
		local s = side.scene
		if not seen[s] and not s.released then
			seen[s] = true
			out[#out + 1] = { scene = s, x = side.x - gx, y = side.y - gy, kind = side.kind }
		end
	end
	return out
end

function Sides.owns(game, id)
	for _, side in ipairs(Sides.of(game)) do
		local s = side.scene
		if s and not s.released and s.alifeOnline and s.alifeOnline[id] then return true end
	end
	return false
end

return Sides
