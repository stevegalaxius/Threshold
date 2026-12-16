-- love . --probe spacenav: the system-space nav mesh (src/space_nav.lua)
-- for every space: how big it is, how long it takes to build, to search
-- every route between its places, and to join a job out in the rock.
return function(game)
	local T = require("src.tuning")
	local SN = require("src.space_nav")
	local data = require("src.data")
	local clock = love.timer.getTime
	local ships = { { hull = "mule" }, { hull = "wasp" } }
	for _, s in ipairs(ships) do if not data.hulls[s.hull] then s.hull = next(data.hulls) end end
	local names = {}
	for planet in pairs(T.systemSpace) do names[#names + 1] = planet end
	table.sort(names)
	local rng = love.math.newRandomGenerator(7)
	for _, planet in ipairs(names) do
		local t0 = clock()
		local m = SN.mesh(planet)
		local build = clock() - t0
		local edges, places = 0, {}
		for _, n in ipairs(m.nodes) do edges = edges + #n.edges end
		for id in pairs(m.places) do places[#places + 1] = id end
		table.sort(places)
		local p = SN.profile(ships[1], 600)
		t0 = clock()
		local routes, missing = 0, 0
		for _, a in ipairs(places) do for _, b in ipairs(places) do
			if a ~= b then
				local path = SN.route(m, a, b, p)
				routes = routes + 1
				if not path then missing = missing + 1 end
			end
		end end
		local routeTime = clock() - t0
		local R = T.systemSpace[planet].radius
		t0 = clock()
		local jobs, worst = 60, 0
		for _ = 1, jobs do
			local a, d = rng:random() * 2 * math.pi, math.sqrt(rng:random()) * R * 0.9
			local b, e = rng:random() * 2 * math.pi, math.sqrt(rng:random()) * R * 0.9
			local s0 = clock()
			SN.path(m, math.cos(a) * d, math.sin(a) * d, math.cos(b) * e, math.sin(b) * e, p)
			worst = math.max(worst, clock() - s0)
		end
		local jobTime = (clock() - t0) / jobs
		print(("[spacenav] %-10s nodes %5d edges %6d places %3d  build %6.1f ms  %4d routes %7.1f ms (%d missing)  point-to-point %5.2f ms avg, %5.2f worst"):format(
			planet, #m.nodes, edges / 2, #places, build * 1000, routes, routeTime * 1000, missing, jobTime * 1000, worst * 1000))
	end
end
