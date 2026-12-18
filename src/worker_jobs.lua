--[[
	The jobs the background thread can do (src/worker.lua). Each takes plain
	data and returns plain data; none of them can see the game. They run in
	the thread when there is one and on the main thread when there isn't,
	so they must give the same answer either way.
]]
local J = {}

-- A route between two locations (src/travelgraph.lua). The map layout is
-- the thread's own copy, read from the same files; `version` is the
-- caller's navigation versions for the two areas, and if they aren't the
-- thread's (the layout was edited in this session) it says so instead of
-- answering from an old map.
function J.route(source, target, clock, exact, version)
	local G = require("src.travelgraph")
	if version and version ~= G.versionOf(source, target) then return "stale" end
	return G.plan(source, target, clock, exact or nil) or false
end

-- The wildcat hideouts in the system spaces just now (Fields.setHideouts):
-- sent to the route thread whenever they change, so its map has them too.
function J.hideouts(list)
	require("src.fields").setHideouts(list)
	return true
end

-- The forward bases out in the system spaces (Fields.setBaseNodes), sent
-- whenever they change, so the route thread's maps have their nodes too.
function J.baseNodes(list)
	require("src.fields").setBaseNodes(list)
	return true
end

-- A ship's way across a system space on the nav mesh (src/space_flight.lua
-- SF.way, B-095): a search of up to tens of ms, here instead of in the
-- sim step. `r` is the record cut down to what its profile reads (ship
-- hull, fit and radius, speed, caution). `version` is the caller's
-- hideouts for the planet; if the thread's differ it says "stale" and the
-- caller searches itself. A rebuild under way here is finished first: the
-- thread can wait, and a way on an old mesh is the thing to avoid.
function J.navWay(planet, version, ax, ay, bx, by, r, to, clock)
	local SN = require("src.space_nav")
	if version ~= SN.versionOf(planet) then return "stale" end
	SN.finish(planet)
	return require("src.space_flight").way(planet, ax, ay, bx, by, r, to, clock) or false
end

-- A way round scenery for one ship (src/local_navigation.lua): the search
-- over a grid of points between it and where it's going. `flat` is the
-- obstacles as numbers (src/pathsearch.lua packs and unpacks them).
function J.path(x, y, gx, gy, radius, padding, direct, flat)
	local P = require("src.pathsearch")
	return P.search(x, y, gx, gy, radius, padding, direct, P.unpack(flat))
end

return J
