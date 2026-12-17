local Live = require("src.live_ships")
--[[
	Enemy AI. It doesn't move ships directly: it fills in the same intent
	table the player's controls fill (thrust, strafe, aim point, fire), and
	the ship code turns that into forces like it does for you.

	The AI works out which way it wants to go in the world, then converts
	that into nose-relative thrust. Ships with strong side thrusters can
	strafe while keeping their guns on you; ships without them have to turn
	toward where they're going (turn and burn) and can't shoot while they do.

	Styles (set per enemy in data/enemies.lua):
	  rush   close in; with ram = true it keeps pushing into you
	  orbit  circle the target at its preferred range
	  kite   hold long range and back off when you get close
	  trader neutral hauler: flies its route (e.route, a list of stations
	         and buoys) and only fires back at whoever attacked it
]]

local Ship = require("src.ship")
local T = require("src.tuning")
local Personality = require("src.personality")
local data = require("src.data")

local Security=require("src.security")
local Combat=require("src.combat")
local Nav=require("src.local_navigation")
local Hires=require("src.hires")
local Fuel=require('src.reactor_fuel')
local AI = {}

local sqrt, cos, sin, max, min, random = math.sqrt, math.cos, math.sin, math.max, math.min, love.math.random

local atan2 = math.atan2 or math.atan
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

local function norm(x, y)
	local l = sqrt(x * x + y * y)
	if l < 1e-6 then return 0, 0, 0 end
	return x / l, y / l, l
end

-- Scripted encounters and drones use their local target rules.
local function pickTarget(game, e, x, y)
	-- Inside a site: wildcats at their posts fight the player and any
	-- bounty hunters in the pocket; hunters fight the wildcats (src/wildcats.lua).
	if e.siteEnemy or e.siteHunter then
		local best, bestD = nil, math.huge
		for _, o in ipairs(game.entities) do
			if o ~= e and o.kind == "ship" and not o.dead and not o.removed and not o.dockState then
				local foe
				if e.siteHunter then foe = o.siteEnemy else foe = o.siteHunter or o.isPlayer end
				if foe then
					local ox, oy = o.body:getPosition()
					local d = (ox - x) ^ 2 + (oy - y) ^ 2
					if d < bestD then best, bestD = o, d end
				end
			end
		end
		if not best then return nil end
		if e.siteEnemy and not e.aggro then
			-- what it can see: a long cone ahead of its nose, and only close
			-- by all round (sensors, or the sound of a drive at its back)
			local seen = bestD < T.siteNearSense ^ 2
			if not seen and bestD < T.siteSightRange ^ 2 then
				local bx, by = best.body:getPosition()
				local off = wrap(atan2(by - y, bx - x) - e.body:getAngle())
				seen = math.abs(off) < T.siteSightCone
			end
			if seen or e.lastHitTime then
				-- one of a group comes under fire or spots you: its whole group comes
				e.aggro = true
				if e.siteGroup then
					for _, o in ipairs(game.entities) do
						if o.siteGroup == e.siteGroup and not o.dead and not o.removed then o.aggro = true end
					end
				end
			else return nil end
		end
		return best
	end
	if not e.drone then
		local p = game.player
		if not p or p.dead or p.dockState then return nil end
		-- an idle enemy wakes up when the player comes close or shoots it
		if not e.aggro then
			local px, py = p.body:getPosition()
			if (px - x) ^ 2 + (py - y) ^ 2 < T.aggroRange ^ 2 or e.lastHitTime then e.aggro = true else return nil end
		end
		return p
	end
	-- NPC drones follow their owner's current fight. Player and station
	-- drones can acquire targets on their own.
	local own = e.owner
	if own and own.kind == "ship" and not own.isPlayer then
		if own.dead or own.removed or not own.body or own.body:isDestroyed() then return nil end
		local target = own.aiFightTarget or own.combatTarget or own.aggressor
		if Combat.hostile(game, e, target) then return target end
		return nil
	end
	local st = e.owner and e.owner.kind == "station" and e.owner
	local reach = st and (game.STATION_DRONE_REACH or 5000) + 1000 or 3000
	local best, bestD = nil, reach * reach
	Live.each(game, function(o, ox, oy)
		if Combat.hostile(game, e, o) then
			local d = (ox - x) ^ 2 + (oy - y) ^ 2
			if d < bestD then best, bestD = o, d end
		end
	end)
	return best
end


-- Velocity control. With little drag a ship coasts a long way, so heading
-- for where it wants to be overshoots and swings back and forth. Instead
-- an AI works out the velocity it wants and thrusts along the difference
-- between that and the velocity it has: full thrust when it's aiResponse
-- px/s or more off, easing in as it gets close.
local function steerVelocity(wvx, wvy, vx, vy)
	local nx, ny, l = norm(wvx - vx, wvy - vy)
	local k = min(1, l / T.aiResponse)
	return nx * k, ny * k, l
end

-- Share the existing trader velocity controller across local flight,
-- powered departure, and lane cruise, including turn-helm haulers.
function AI.faceDirection(e,mx,my)
 if mx*mx+my*my<1e-8 then e.intent.strafe=0;return 1 end
 local diff=wrap(atan2(my,mx)-e.body:getAngle())
 local torque,cap=Ship.turnLimits(e)
 local brake=sqrt(2*.8*torque/math.max(1,e.body:getInertia())*math.abs(diff))
 local spin=min(cap,math.abs(diff)*T.aimGain,brake)*(diff<0 and -1 or 1)
 e.intent.strafe=cap>0 and spin/cap or 0
 return cos(diff)
end
function AI.driveVelocity(e, wvx, wvy, mx, my, throttle)
 local control=e.aiVelocity or {};e.aiVelocity=control
 control.x,control.y,control.mx,control.my,control.throttle,control.combat=wvx,wvy,mx,my,throttle,false
 local it = e.intent
 local x, y = e.body:getPosition()
 local vx, vy = e.body:getLinearVelocity()
	local sx, sy, err = steerVelocity(wvx, wvy, vx, vy)
	local a = e.body:getAngle()
	local nx, ny = cos(a), sin(a)
	if Ship.turnHelm(e) then
		-- Keep the nose on the route while retro thrust handles braking.
		-- A small velocity error must not reverse the requested heading.
		-- But a turn-helm hull has no side thrust: velocity across its nose
		-- never goes away while it keeps facing the route, so a hauler
		-- coming in crabwise slid straight into the station it was
		-- avoiding. When the error across the route is large, point the
		-- engines along the error instead (the retros when they're strong
		-- enough and that end is nearer the route), then go back to the route.
		local fx,fy=mx,my
		local along=(wvx-vx)*mx+(wvy-vy)*my
		local lx,ly=(wvx-vx)-along*mx,(wvy-vy)-along*my
		local lateral=sqrt(lx*lx+ly*ly)
		local limit=e.aiSliding and T.aiSlideRelease or T.aiSlideCorrect
		e.aiSliding=err>1 and lateral>limit or nil
		if e.aiSliding then
			local ex,ey=(wvx-vx)/err,(wvy-vy)/err
			local s=e.stats
			-- Main engine or retros, whichever end already points nearer the
			-- change, kept until the other is clearly nearer. Chosen by the
			-- route instead, every replan of a dodge (the route heading swings
			-- as it goes round a rock) flipped the hull end for end: it spent
			-- the dodge turning with its engines off and hit the rock it saw.
			local retro=s.retroThrust>=s.thrust*.5 or s.thrust<=0
			local toward=ex*nx+ey*ny
			if not retro then e.aiSlideBack=nil
			elseif e.aiSlideBack then e.aiSlideBack=toward<.3 or nil
			else e.aiSlideBack=toward<-.3 or nil end
			if e.aiSlideBack or s.thrust<=0 then ex,ey=-ex,-ey end
			fx,fy=ex,ey
		else e.aiSlideBack=nil end
		local facing=AI.faceDirection(e,fx,fy)
		it.thrust=facing>.6 and (sx*nx+sy*ny)*throttle or 0
	else
		-- a nimbler hull points down the route (or at whoever's shooting
		-- at it) and uses every thruster to match the velocity it wants
		local tx, ty = Ship.toLocal(e, sx * throttle, sy * throttle)
		it.thrust, it.strafe = tx, ty
		e.routeAimX, e.routeAimY = x + mx * 300, y + my * 300
	end
end

function AI.driveCombatVelocity(e,vx,vy,throttle)
 local control=e.aiVelocity or {};e.aiVelocity=control
 control.x,control.y,control.throttle,control.combat=vx,vy,throttle,true
 local currentX,currentY=e.body:getLinearVelocity()
 local x,y=steerVelocity(vx,vy,currentX,currentY)
 e.intent.thrust,e.intent.strafe=Ship.toLocal(e,x*throttle,y*throttle)
end

-- How hard a ship can slow down along a line: its retro thrusters, or
-- whatever it has when it turns round to use the main engine.
local function brakeAccel(e)
 return Nav.brakeAccel(e)
end

-- Braking left over for a stop inside a planet's gravity band. Diving at
-- a cloud city, the cloud-top pull (and the air's sink) works against the
-- brakes all the way down: planned with the full brake figure a ship
-- arrived far too fast and rammed the hull or sank past it.
local function stopBrake(game,e,x,y,sx,sy)
 local brake=brakeAccel(e)
 local w=game:wellAt(sx,sy)
 if not w then return brake end
 local dx,dy,d=sx-x,sy-y,sqrt((sx-x)^2+(sy-y)^2)
 if d<1 then return brake end
 dx,dy=dx/d,dy/d
 local pull=0
 for _,p in ipairs({{x,y},{sx,sy},{(x+sx)/2,(y+sy)/2}}) do
  local gx,gy=game:surfacePullAt(p[1],p[2])
  local r=sqrt((p[1]-w.x)^2+(p[2]-w.y)^2)
  if w.atmo and r>1 then
   local depth=max(0,min(1,1-(r-w.radius)/w.atmo))
   gx,gy=gx-(p[1]-w.x)/r*70*depth,gy-(p[2]-w.y)/r*70*depth
  end
  pull=max(pull,gx*dx+gy*dy)
 end
 return max(brake*.25,brake-pull/.6)
end

function AI.navigate(game,e,dx,dy,want,fx,fy,boostDistance)
 if want<1 then
  local a=e.body:getAngle()
  AI.driveVelocity(e,fx,fy,cos(a),sin(a),e.def and e.def.ai.throttle or 1)
  e.intent.boost=false;return
 end
 local mx,my,scale,danger,clear=Nav.steer(game,e,dx,dy,want,fx,fy,{brake=brakeAccel(e),distance=boostDistance})
 AI.driveVelocity(e,fx+mx*want*scale,fy+my*want*scale,mx,my,e.def and e.def.ai.throttle or 1)
 Nav.boost(e,mx,my,want,boostDistance or 0,clear,danger,boostDistance~=nil)
end

-- A station with several docks: the one whose runway is nearest e, chosen
-- once per stop (kept in e.approach) so the ship doesn't dither between two.
local function runwayPoint(stop, d)
	local a, lx = d.a or 0, d.x2 + d.runway * 0.6 + (d.xc or 0)
	local ly = d.yc or 0
	return stop.body:getWorldPoint(lx * math.cos(a) - ly * math.sin(a), lx * math.sin(a) + ly * math.cos(a))
end
local function approachDock(e, stop)
	local docks = stop.docks
	if not e or not docks or #docks < 2 then return stop.dock end
	local ap = e.approach
	if ap and ap.stop == stop then return ap.dock end
	local x, y = e.body:getPosition()
	local best, bestD
	for _, d in ipairs(docks) do
		local px, py = runwayPoint(stop, d)
		local dd = (px - x) ^ 2 + (py - y) ^ 2
		if not best or dd < bestD then best, bestD = d, dd end
	end
	e.approach = { stop = stop, dock = best }
	return best
end
AI.approachDock = approachDock

-- Where a route stop is right now: on a station's runway, or on a buoy.
-- e (optional): the ship heading there, which picks among several docks.
local function stopPoint(stop, e)
	if stop.dock then
		-- out on the runway, where the station's tractor picks it up
		local d = approachDock(e, stop)
		local a, lx = d.a or 0, d.x2 + d.runway * 0.6 + (d.xc or 0)
		local ly = d.yc or 0
		return stop.body:getWorldPoint(lx * math.cos(a) - ly * math.sin(a), lx * math.sin(a) + ly * math.cos(a))
	end
	return stop.body:getPosition()
end

AI.stopPoint = stopPoint

-- How far a station's hull reaches from its centre (its fixtures' furthest
-- corner), worked out once.
local function hullRadius(st)
	if st.navRadius then return st.navRadius end
	local r = 0
	for _, f in ipairs(st.body:getFixtures()) do
		local shape = f:getShape()
		if not f:isSensor() and shape:getType() == "polygon" then
			local pts = { shape:getPoints() }
			for i = 1, #pts, 2 do r = max(r, sqrt(pts[i] ^ 2 + pts[i + 1] ^ 2)) end
		elseif not f:isSensor() and shape:getType() == "circle" then
			local cx, cy = shape:getPoint()
			r = max(r, sqrt(cx * cx + cy * cy) + shape:getRadius())
		end
	end
	st.navRadius = r
	return r
end

AI.hullRadius = hullRadius

-- How fast a ship flying its own errands (salvage, work, holding) may go
-- this close to a station: a crawl right at the hull, rising with the gap.
-- Salvagers chasing a wreck beside a station hit its hull at 800-1,000 px/s.
function AI.stationSpeedCap(game, e, x, y, aheadOnly)
	local cap, near, nearGap = math.huge, nil, math.huge
	for _, st in ipairs(game.entities) do
		if st.kind == "station" and not st.removed and st.body and not st.city then
			local sx, sy = st.body:getPosition()
			local gap = sqrt((x - sx) ^ 2 + (y - sy) ^ 2) - hullRadius(st) - (e.halfLength or 100)
			-- Inside the hull's circle (a bay, between arms) the circle says
			-- "touching" however much room there is, and a ship leaving
			-- Providence's bay crawled at the floor speed for twenty seconds:
			-- measure the gap to the real shape instead.
			if gap < 1500 then
				local lx, ly = st.body:getLocalPoint(x, y)
				gap = require("src.dock_route").clearance(st, lx, ly, gap + hullRadius(st) + 1600) - (e.halfLength or 100)
			end
			-- Only as slow as it takes to stop short of the hull (with half
			-- its braking held back): a flat 120 + 0.4 px/s per px of gap had
			-- ships idling at walking pace the whole way round a station.
			-- At any range, not only inside 1,500 px: police on a sweep came
			-- in at 1,500 px/s, met the cap 1,400 px out and could not shed
			-- the speed in time, and hit the hull at 800.
			-- Heading away from it, though, there's nothing to brake for.
			local vx, vy = e.body:getLinearVelocity()
			local svx, svy = st.body:getLinearVelocity()
			local closing = (vx - svx) * (sx - x) + (vy - svy) * (sy - y) > 0
			-- Heading for the middle is not the only way in: a ship sliding
			-- past (or round, on its way by) meets an arm or a ring side-on,
			-- and police sweeping past Ceres Dock hit it at 570 px/s with the
			-- middle never ahead. So look where its motion carries it over
			-- the time it takes to react and half its stop, and brake for the
			-- nearest hull along that.
			local aheadHit = false
			if gap < 1500 then
				local rvx, rvy = st.body:getLinearVelocityFromWorldPoint(x, y)
				rvx, rvy = vx - rvx, vy - rvy
				local v = sqrt(rvx * rvx + rvy * rvy)
				if v > 150 then
					local react = T.aiSteerEvery + (e.hull and Ship.turnHelm(e) and T.rockReactTurn or T.rockReactStrafe)
					local reach = (e.halfLength or 100)
					for _, t in ipairs({ react * .5, react, react + v / max(1, Nav.brakeAccel(e)) * .5 }) do
						local lx, ly = st.body:getLocalPoint(x + rvx * t, y + rvy * t)
						local ahead = require("src.dock_route").clearance(st, lx, ly, gap + reach + 1) - reach
						if ahead < gap then gap, closing, aheadHit = max(0, ahead), true, true end
					end
				end
			end
			-- (on a planned way in the route hugs the hull by design: brake
			-- only when its motion, not its place, is taking it into it)
			if aheadOnly and not (aheadHit and gap < 60) then closing, gap = false, 1e9 end
			if closing or gap < 300 then cap = min(cap, sqrt(150 ^ 2 + Nav.brakeAccel(e) * max(0, gap))) end
			if gap < nearGap then near, nearGap = st, gap end
		end
	end
	-- the speed is meant relative to that station, which moves and turns
	return cap, nearGap < 1500 and near or nil, nearGap
end

-- Neutral trader. Flies stop to stop along e.route (helm = "turn" hulls:
-- strafe intent turns the hull), easing off when it isn't facing where
-- it's going. Its turrets track and fire on whoever last attacked it,
-- while they're in range and alive; otherwise it doesn't shoot.
local function trade(game, e, dt)
	local it, ai = e.intent, e.def.ai
	local x, y = e.body:getPosition()
	local vx, vy = e.body:getLinearVelocity()
	local route = e.route
	it.thrust, it.strafe, it.firePrimary = 0, 0, false
	local cvx, cvy = nil, nil
	local fx, fy, waiting
	if e.alifeCycler then cvx, cvy, fx, fy, waiting = require("src.npc_cycler").steer(game, e) end
	if cvx then
		-- round other ships like any trader (Nav.steer), relative to the
		-- hull's pace while merging: a dozen ships flying blind onto one hull
		-- rammed each other and flew through each other's exhaust
		fx, fy = fx or 0, fy or 0
		local rx, ry = cvx - fx, cvy - fy
		local want = math.sqrt(rx * rx + ry * ry)
		-- In the belt's rock (src/space_nav.lua's terrain) it flies as any
		-- ship there does (AI.flyNav): no faster than it can dodge, round the
		-- rock near it by a plan, and never on the burner. A crowd leaving
		-- Providence's stop burned sideways out of the cleared corridor and
		-- into the rock with nothing but last-moment steering to save it.
		local rock, clearWay = false, true
		-- (not in the planet's own map round it, nor over a moon built into it)
		if game.space and want > 1 and not waiting and not (game.space.core and (x * x + y * y < (game.field.radius or 0) ^ 2 or game:areaAt(x, y) ~= game.fieldId)) then
			local SN = require("src.space_nav")
			local planet = game.space.system
			local wx, wy = SN.toWheel(planet, x, y, game.universe.clock)
			local cover, boulders = SN.terrain(planet, wx, wy)
			rock = cover >= T.navRockCover or boulders > 0
			if rock then
				local safe = require("src.rock_pace").safeSpeed(e.alifeRecord and e.alifeRecord.ship, cover)
				local look = math.max(T.navLook, want * 2)
				local ax, ay = x + rx / want * look, y + ry / want * look
				local hx, hy, detour = Nav.waypoint(game, e, ax, ay)
				if hx then
					local dx, dy, leg = norm(hx - x, hy - y)
					rx, ry = dx * want, dy * want
					if detour then safe = safe * 0.8 end
				end
				if want > safe then rx, ry, want = rx / want * safe, ry / want * safe, safe end
				cvx, cvy = fx + rx, fy + ry
			end
		end
		if want > 1 then
			local mx, my, scale, _, clear = Nav.steer(game, e, rx, ry, want, fx, fy, { brake = brakeAccel(e) })
			cvx, cvy = fx + mx * want * scale, fy + my * want * scale
			clearWay = clear ~= false
		end
		-- off to catch a cycler: hold at the waiting spot, then burn along
		-- its pass to keep pace with the hull (src/npc_cycler.lua CT.steer)
		local speed = math.sqrt(cvx * cvx + cvy * cvy)
		local dx, dy = speed > 1 and cvx / speed or 0, speed > 1 and cvy / speed or 0
		-- (waiting at the stop among the crowd, it only ever nudges, and
		-- coasts when it's near enough its pace: burning to hold its spot
		-- against every bump scorched the ships round it)
		local evx, evy = e.body:getLinearVelocity()
		if waiting and (evx - cvx) ^ 2 + (evy - cvy) ^ 2 < T.cyclerWaitPull ^ 2 then
			it.thrust, it.strafe = 0, 0
		else
			AI.driveVelocity(e, cvx, cvy, dx, dy, waiting and math.min(ai.throttle or 1, T.cyclerWaitThrottle) or ai.throttle)
		end
		-- (the burner only into a clear way out of the rock, as Nav.boost has it
		-- for everyone else)
		if speed > (e.npcCruise or 600) and not waiting and not rock then Nav.boost(e, dx, dy, speed, math.huge, clearWay, 0, true)
		else e.aiBoost = false; it.boost = false end
	elseif e.alifeSpace and e.alifeRecord and require("src.space_flight").of(e.alifeRecord) then
		AI.flyNav(game, e, e.alifeRecord)
	elseif e.alifeEgress then
		local a = e.alifeSpace and require("src.alife").spaceHeading(game, e) or e.egressHeading or e.body:getAngle()
		local dx, dy = cos(a), sin(a)
		local speed = e.egressSpeed or e.npcCruise or ai.cruise or T.traderCruise
		local mx,my,scale,danger,clear=Nav.steer(game,e,dx,dy,speed,0,0,{brake=brakeAccel(e)})
		AI.driveVelocity(e,mx*speed*scale,my*speed*scale,mx,my,ai.throttle)
		Nav.boost(e,mx,my,speed,math.huge,clear,danger,true)
	elseif route and #route > 0 then
		e.routeIndex = e.routeIndex or 1
		local stop = route[e.routeIndex]
		if stop.removed then
			-- A persistent NPC's stops come from its record: rebuild them
			-- rather than reindexing (which would desync record and route).
			local record = e.alifeId and game.universe.npcs[e.alifeId]
			if record and record.route then require("src.alife").bindRoute(game, e, record); return end
			table.remove(route, e.routeIndex); e.routeIndex = 1; return
		end
		local sx, sy = stopPoint(stop, e)
		-- A dock is flown into along its axis: from anywhere else the ship
		-- first makes for a marker well out on that axis, clear of the hull,
		-- and only turns in once it's lined up in the cone before the door.
		-- Straight at the runway, a hauler coming from the side or behind
		-- swung across the station and into its hull.
		local planned, approach
		if stop.dock and stop.body and e.alifeId then
			local d = approachDock(e, stop)
			local lx, ly = stop.body:getLocalPoint(x, y)
			local a = d.a or 0
			local c, s = cos(a), sin(a)
			local rx, ry = lx * c + ly * s - (d.xc or 0), -lx * s + ly * c - (d.yc or 0)
			local lined = rx > d.x2 + 100 and math.abs(ry) < max(d.hw * 1.5, (rx - d.x2) * T.npcDockCone)
			if not stop.city and not stop.sat then
				-- planned route round the hull and in (src/docking.lua),
				-- once we know it isn't waiting in line
				planned = { d = d, ry = ry, side = (d.both and rx < 0) and -1 or 1 }
				e.dockMarker = true
			elseif not lined then
				local mx = max(d.x2 + d.runway * 1.5, hullRadius(stop) + (e.halfLength or 100) + T.npcDockMarker)
				-- each ship its own spot round the marker, inside the cone, so
				-- a planet-side port's traffic doesn't gather on one point
				-- off each end of the runway
				local fa, fb = require("src.queue").spreadOf(e.alifeId)
				mx = mx + (fa * 0.5 + 0.5) * T.dockWaitSpread
				local across = fb * min(T.dockWaitSpread * 0.5, (mx - d.x2) * T.npcDockCone * 0.8)
				local px, py = mx + (d.xc or 0), (d.yc or 0) + across
				sx, sy = stop.body:getWorldPoint(px * c - py * s, px * s + py * c)
				e.dockMarker = true
			else e.dockMarker = nil end
		end
		-- not its turn yet at this driver or dock: hold in line (src/queue.lua)
		local queued,queuePlace,runwayBusy
		local staging
		if e.alifeId then queued,queuePlace,runwayBusy=require("src.queue").holding(game,e,stop,true) end
		if queued then
			-- Real docks need hull clearance. A station on another map is
			-- only a route point and uses the queue's default spacing.
			local lineStart
			if stop.kind == "station" and stop.body and stop.body.getFixtures then
				lineStart = hullRadius(stop) + (e.halfLength or 100) + T.npcDockMarker
			end
			if stop.city and game.well and stop.body then
				sx, sy = require("src.queue").cityHoldPoint(game, e, stop, queuePlace)
				staging = true
			elseif planned then
				local slot = max(1, queuePlace - (runwayBusy and 0 or 1))
				local DA = require("src.docking")
				local waiting = e.dockStaging
				local lateral = waiting and waiting.stop == stop and waiting.dock == planned.d
					and waiting.lateral or (planned.ry * planned.side >= 0 and 1 or -1)
				e.dockStaging = {stop = stop, dock = planned.d, lateral = lateral}
				local wx, wy = DA.stagingPoint(game, e, stop, planned.side, planned.d, lateral, slot)
				if wx then sx, sy, staging = wx, wy, true end
			end
			if not staging then sx, sy = require("src.queue").holdPoint(queued, game.universe.clock, e.routeIndex, queuePlace, lineStart) end
		else
			e.dockStaging, e.cityHold = nil, nil
		end
		-- the driver is taken (the player sitting in it, or a ship launching)
		-- and this one has no turn booked to wait for: line up behind it anyway
		-- rather than flying into the breech, first come first served
		local record = e.alifeId and game.universe.npcs[e.alifeId]
		local g = not queued and record and record.route and stop.kind == "driver" and stop.driver
		if g and g.driverShip and g.driverShip ~= e and not g.driverShip.dead and not g.driverShip.removed then
			e.busyWait, e.busyWaitSince = g, e.busyWaitSince or game.universe.clock
			local place, Q, key = 1, require("src.queue"), require("src.locations").canonical(stop.locationId)
			for _, r in pairs(game.universe.npcs) do if r.queue and r.queue.key == key and Q.waiting(r, game.universe.clock) then place = place + 1 end end
			for _, o in ipairs(game.entities) do
				if o ~= e and o.busyWait == g and not o.dead and (o.busyWaitSince < e.busyWaitSince or o.busyWaitSince == e.busyWaitSince and tostring(o.alifeId) < tostring(e.alifeId)) then place = place + 1 end
			end
			queued = record
			sx, sy = require("src.queue").holdPoint(record, game.universe.clock, e.routeIndex, place)
		else e.busyWait, e.busyWaitSince = nil, nil end
		if planned and not queued then
			local DA = require("src.docking")
			local bx, by = stop.body:getPosition()
			local near = (x - bx) ^ 2 + (y - by) ^ 2 < (hullRadius(stop) + (e.halfLength or 100) + T.dockApproachRange) ^ 2
			local ap = near and DA.plan(game, e, stop, planned.d)
			if not near then
				-- still on the way: an ordinary leg to the waiting point,
				-- going round anything (this station included) in the way
				e.dockApproach = nil
				local wx, wy = DA.waitPoint(game, e, stop, planned.side, planned.d, planned.ry * planned.side, true)
				sx, sy = game.dockWorld(stop, planned.side, wx, wy, planned.d)
			elseif not ap.berth and require("src.queue").dockBusy(game, stop, planned.d, e) then
				-- the dock is in use: wait off to the side of the runway, out of the way
				local wx, wy = DA.waitPoint(game, e, stop, planned.side, planned.d, planned.ry * planned.side, true)
				sx, sy = game.dockWorld(stop, planned.side, wx, wy, planned.d)
			else
				local wx, wy, want, nx, ny, _, active = DA.steer(game, e, stop, planned.d, brakeAccel(e))
				sx, sy = wx, wy
				approach = { want = want, nx = nx, ny = ny, routed = not active.pts.fallback }
				if active.crossing then
					sx, sy = x, y
					staging = true
					approach.want = 0
				end
				e.dockMarker = nil
			end
		elseif not planned then e.dockApproach = nil end
		local _, _, d = norm(sx - x, sy - y)
		e.aiApproach=not queued and d<1200 and (stop.dock or stop.driver or stop.kind=='moon_gate')
		-- Around a planet, follow the arc of the track instead of cutting
		-- the chord (which would run through the rock belt): aim a little
		-- way ahead along the circle until the stop is close.
		local hx, hy = sx, sy
		-- (round the well both are in: from a planet's well to a merged
		-- moon's, T.mergedMoons, the chord)
		local w = game:wellAt(sx, sy)
		if w ~= game:wellAt(x, y) then w = nil end
		local gateApproach = not queued and e.alifeId and (stop.kind == "moon_gate" or e.taskWorker and stop.kind == "driver") and e.travelGraph
		-- On the nav mesh's way to this stop (T.navMeshLocal,
		-- src/space_flight.lua SF.way): aim a little ahead along it until
		-- the stop is close, then in as before.
		local rec = e.alifeRecord
		local wayPace
		if rec and not queued and stop.locationId and rec.navWay then
			local SF = require("src.space_flight")
			local previous = route[(e.routeIndex-2)%#route+1]
			local navWay, planet = SF.wayOf(rec, previous and previous.locationId, stop.locationId)
			if navWay then
				-- (never the orbit arc: its way round can be the other way)
				gateApproach, w = false, nil
				local clock = game.universe.clock
				-- (never back along it: the stop's drift, drawn into the aim
				-- below, would otherwise pull where the ship projects to back
				-- with it, and the ship after that)
				-- (the way ends where the stop will be as the leg ends, so it's
				-- flown as planned, then straight in once close)
				if e.navWayOf ~= navWay then e.navWayOf, e.navWayF = navWay, 0 end
				local f = SF.progress(planet, navWay, x, y, clock)
				f = max(f, e.navWayF or 0)
				e.navWayF = f
				local len = max(1, navWay.time * max(1, rec.speed or 600))
				local look = max(T.navLook, sqrt(vx * vx + vy * vy) * 2)
				local g = min(1, f + look / len)
				if g < 1 and d > T.navLook then
					-- (on its own side of the way: SF.sampleWay)
					hx, hy = SF.sampleWay(planet, navWay, rec, g, clock)
				end
				-- (and at its record's pace, to the end: B-094)
				if f < 1 then wayPace = SF.pace(navWay, rec, f, clock) end
				-- (but never held back by it while still by the station it
				-- left: ahead of its clock it crawled at a fraction of cruise
				-- past the spinning hull, which swept it round and back, B-097;
				-- the clock takes the time back further out)
				local cruise = e.npcCruise or ai.cruise or T.traderCruise
				local from = previous and previous.body and not previous.removed and previous
				if wayPace and wayPace < cruise and from then
					local px, py = from.body:getPosition()
					if (x - px) ^ 2 + (y - py) ^ 2 < (T.navPaceClear + (from.radius or 0)) ^ 2 then wayPace = cruise end
				end
			end
		end
		if gateApproach then
			local G = require("src.travelgraph")
			local previous = route[(e.routeIndex-2)%#route+1]
			local edge = {from=previous.locationId, to=stop.locationId}
			-- (a route that wraps or crosses regions has no local edge here)
			if not (e.travelGraph.nodes[edge.from] and e.travelGraph.nodes[edge.to]) then gateApproach = false end
		end
		if gateApproach then
			local G = require("src.travelgraph")
			local previous = route[(e.routeIndex-2)%#route+1]
			local edge = {from=previous.locationId, to=stop.locationId}
			local clock = game.universe.clock
			local origin = require("src.alife").arrivalLeg(e.alifeRecord,edge)
			local way = require("src.alife").stopTurn(e.alifeRecord,stop.locationId)
			local p = G.project(e.travelGraph, edge, x, y, clock, origin, way)
			local look = math.max(500, math.sqrt(vx*vx+vy*vy)*1.5)
			local ahead = math.min(1, p + look/math.max(1,G.length(e.travelGraph,edge,clock,origin)))
			hx,hy = G.point(e.travelGraph,edge,ahead,clock,origin,way)
			if ahead == 1 then hx,hy = sx,sy end
		elseif w then
			local rs = sqrt((sx - w.x) ^ 2 + (sy - w.y) ^ 2)
			local am = atan2(y - w.y, x - w.x)
			local gap = Nav.orbitTurn(atan2(sy - w.y, sx - w.x) - am, e.orbitStop == stop and e.orbitTurn)
			-- (first look at this stop: keep the way round its record's leg
			-- was already going offline, instead of a fresh shorter-way pick)
			if e.orbitStop ~= stop and e.alifeRecord then
				gap = require("src.travelgraph").turned(gap, require("src.alife").stopTurn(e.alifeRecord, stop.locationId))
			end
			e.orbitStop, e.orbitTurn = stop, gap
			-- Cloud-city traffic must finish circling above the gravity band
			-- before descending toward the tunnel's outer runway.
			local stepA = stop.city and 0.08 or 0.2
			if math.abs(gap) > stepA then
				local ah = am + (gap > 0 and stepA or -stepA)
				local currentR = sqrt((x - w.x)^2 + (y - w.y)^2)
				local lookR = currentR + (rs - currentR) * stepA / math.abs(gap)
				if stop.city then
					-- Bring the orbital waypoint down to the tunnel over the
					-- last arc segment, including when the city drifts away.
					local high = max(currentR, w.radius + T.surfacePullRange + 1000)
					local fraction = min(1, (math.abs(gap) - stepA) / stepA)
					lookR = rs + (high - rs) * fraction
				end
				hx, hy = w.x + cos(ah) * lookR, w.y + sin(ah) * lookR
			end
		end
		-- A mass driver only takes a ship from its loading zone, a narrow
		-- strip behind the breech along the barrel (Game:requestDriver).
		-- Following the travel graph's edge, which ends at the driver's middle,
		-- the ship came alongside or in over the barrel, missed the strip,
		-- and sat pushing at the gun. Close in, it comes round to the back of
		-- the breech instead and flies up the barrel's axis.
		if stop.kind == "driver" and stop.driver and not queued then
			local g = stop.driver
			local bx, by = game:driverBreech(g)
			if (x - bx) ^ 2 + (y - by) ^ 2 < 2500 ^ 2 then
				local lx, ly = game:driverLocal(g, x, y)
				local zl, zw = g.zone or T.driverZone, g.zoneWidth or T.driverZoneWidth
				local side = ly >= 0 and 1 or -1
				local tx, ty
				if lx < 150 and lx > -zl and math.abs(ly) < zw * 0.7 then
					tx, ty = 0, 0                              -- lined up: in to the breech
				elseif lx < -zl * 0.3 then
					tx, ty = -zl * 0.6, 0                      -- behind it: onto the axis
				elseif math.abs(ly) < zw + 300 then
					tx, ty = lx, side * (zw + 500)             -- over the barrel: out to the side first
				else
					tx, ty = -zl * 0.6, side * (zw + 400)      -- beside it: round to the back
				end
				local dx, dy = cos(g.angle), sin(g.angle)
				hx, hy = bx + dx * tx - dy * ty, by + dy * tx + dx * ty
			end
		end
		-- Once lined up in the cone it flies in to its own dock, which can sit
		-- well inside the hull's circle (Providence's is deep in the
		-- horseshoe): steering round that station there turned it away from
		-- the door every time and left it circling for ever.
		local docking = stop.dock and e.alifeId and not e.dockMarker and stop or nil
		-- A ship waiting in line goes round every station on the way to its
		-- place, its own included. (It used to skip this, and one whose place
		-- was on the far side flew straight through the hull to reach it.)
		if queued then docking = nil end
		-- Round any station in the way along its real shape (src/dock_route.lua):
		-- out of a bay, off a berth, past a hull. The circle rules this
		-- replaced (outOfRunway, aroundStations) knew nothing of a ship
		-- already inside the circle, and one undocked in Providence's bay
		-- dithered between them and the local detour for twenty seconds.
		e.passingStation = nil
		-- (just off a berth in a bay: held from re-docking until it's out)
		if e.bayExit and (e.bayExit.removed or (x - e.bayExit.body:getX()) ^ 2 + (y - e.bayExit.body:getY()) ^ 2 > hullRadius(e.bayExit) ^ 2) then e.bayExit = nil end
		if not (approach and approach.routed) then
			local px, py, st = require("src.docking").around(game, e, x, y, hx, hy, docking)
			e.aroundLeg = nil
			if px then hx, hy = px, py; e.aroundLeg = sqrt((px - x) ^ 2 + (py - y) ^ 2) end
			-- Local avoidance leaves the station to the way round only while
			-- there is one. On a clear straight it still watches the hull: a
			-- spinning ring's spokes swing into a line that was clear, and
			-- sweeping police slid into Providence that way.
			e.passingStation = px and st or nil
		end
		if w and not stop.city and not stop.surfaceMine then
			local rx,ry=x-w.x,y-w.y;local r=sqrt(rx*rx+ry*ry)
			local safe=w.radius+min(T.surfacePullRange,w.radius*.5)+500
			-- A stop that itself sits inside the band (the Heaven-Ladder
			-- anchors) must stay reachable: hold its altitude, no higher.
			safe=min(safe,sqrt((sx-w.x)^2+(sy-w.y)^2))
			if r>0 and r<safe then hx,hy=w.x+rx/r*safe,w.y+ry/r*safe end
		end
		local ux, uy = norm(hx - x, hy - y)
		-- buoys are passed by; stations are docked at (Game:updateDocking
		-- catches it on the runway and moves it on after it launches)
		if d < 450 and not stop.dock and not stop.hold and not queued then
			if e.alifeId and Security.visit(game,e,stop,require("src.alife")) then return end
			if e.alifeId and e.taskWorker and stop.kind=="driver" and stop.driver then
				if game:requestDriver(e,stop.driver,stop.destination) then
				 it.thrust,it.strafe=0,0;return
				end
			elseif e.alifeId and stop.kind=="moon_gate" then
				e.alifeDepart=true;it.thrust,it.strafe=0,0;return
			else
				e.routeIndex=e.routeIndex%#route+1
				local r=e.alifeRecord
				if r and require('src.alife').refreshBuoy(r,e.routeIndex,game.universe.clock,x,y) then
					require('src.alife').bindRoute(game,e,r)
					return
				end
			end
		end
		-- The speed it wants: its cruise, but no faster than it can shed
		-- before the stop (down to a crawl for a station's runway, or a
		-- steady pass at a buoy). Measured against the planet's current,
		-- which is what the stations and buoys ride.
		local cruise = e.npcCruise or ai.cruise or T.traderCruise
		local pass = queued and 0 or (stop.dock or stop.inspection or stop.kind=='driver') and 60 or cruise * 0.6
		local sb = stopBrake(game, e, x, y, sx, sy)
		local want = min(cruise, sqrt(pass * pass + 2 * sb * 0.6 * max(0, d - 150)))
		-- Steer around things on the way. A hauler turns slowly and coasts
		-- far, so it looks much further ahead than a fighter, lets avoidance
		-- outweigh the route, and slows down while something's in the way.
		local fx0, fy0 = e.flowX or 0, e.flowY or 0
		if gateApproach then
			-- Match the endpoint velocity: gates are fixed, drivers orbit.
			-- Do not carry unrelated orbital drift into the launch.
			fx0, fy0 = require("src.locations").velocity(stop.locationId,game.universe.clock)
		end
		if staging then
			fx0, fy0 = stop.body:getLinearVelocityFromWorldPoint(x, y)
		elseif not gateApproach then
			-- Final approach is relative to the stop, not the orbital current.
			-- Inside its braking distance the ship is slowing for the stop, and
			-- measured against the current that slow approach can be slower
			-- than the current itself: a stop that doesn't ride it (the
			-- Heaven-Ladder, a surface mine) would drift away for ever.
			local reach = cruise * cruise / (2 * brakeAccel(e) * 0.6) + 150
			local blend = max(0, min(1, (reach * 1.5 - d) / (reach * 0.5)))
			if stop.dock or stop.inspection then blend = max(blend, min(1, 1 - (d - 600) / 1800)) end
			if blend > 0 then
				local dx, dy
				if stop.body.getLinearVelocityFromWorldPoint then dx, dy = stop.body:getLinearVelocityFromWorldPoint(sx, sy)
				elseif stop.driver then dx, dy = stop.driver.body:getLinearVelocity() end
				if dx then fx0, fy0 = fx0 + (dx - fx0) * blend, fy0 + (dy - fy0) * blend end
			end
		end
		local inGravity=w and sqrt((x-w.x)^2+(y-w.y)^2)<w.radius+min(T.surfacePullRange,w.radius*.5)+500
		local climbing=w and ux*(x-w.x)+uy*(y-w.y)>sqrt((x-w.x)^2+(y-w.y)^2)*.4
		-- Down in a gas giant's clouds any heading upward is a climb out of
		-- the crush: the afterburner is for that too, however near the stop.
		-- (A Gila sinking below a cloud city lit it only once the hull was
		-- buckling.)
		local deep=w and w.gas and sqrt((x-w.x)^2+(y-w.y)^2)<w.radius and ux*(x-w.x)+uy*(y-w.y)>0
		-- Round a station there is traffic (and often the player) on the
		-- approach: inside T.aiStationSlowRange of a dock it comes in at no
		-- more than T.aiStationSpeed, with no burner. Braking late from full
		-- burn, it reached the runway at 1,000-1,800 px/s, far too fast to
		-- steer round a ship in its way.
		local nearDock = stop.dock and stop.body and d < T.aiStationSlowRange
		local boosting=not nearDock and (deep or d>T.aiBoostStopMargin*2 and (not inGravity or climbing))
		if nearDock then
			local slow = T.aiStationSpeed + (cruise - T.aiStationSpeed) * max(0, d - T.aiStationSlowRange * .5) / (T.aiStationSlowRange * .5)
			want = min(want, max(T.aiStationSpeed, slow))
		end
		if boosting then
			-- On a long clear leg, cruise near what the hull can really do
			-- rather than a little over the base cruise speed.
			local top=Ship.performance(e).topSpeed
			cruise=max(cruise,min(cruise*T.aiBoostCruise,top*.85))
			want=min(cruise,sqrt(pass*pass+2*sb*.6*max(0,d-150)))
		end
		-- In dense rock it slows to the pace its offline record keeps there
		-- (src/rock_pace.lua): at full cruise it can't turn away in time.
		local rec = e.alifeId and game.universe.npcs[e.alifeId]
		if T.rockPaceOn and rec and rec.ship then
			local RP = require("src.rock_pace")
			want = min(want, RP.here(game, e, rec.ship))
			-- (how fast it's really going, for its offline twins' pace)
			if rec.state == 'travel' and rec.speed and rec.speed > 0 and not wayPace then RP.observe(require('src.fields').holds(game,rec.area) and rec.area or game.fieldId, sqrt(vx * vx + vy * vy) / rec.speed) end
		end
		-- On a record's way it keeps to the record's clock, not its own
		-- cruise and boost: a woken ship got in minutes before its record
		-- (B-094). (The rock still slows it below: that's in the way's time.)
		-- (It may still burn to catch up, when the clock asks for more than
		-- its cruise.)
		if wayPace then want, boosting = min(want, wayPace), boosting and wayPace > (e.npcCruise or ai.cruise or T.traderCruise) end
		if approach then
			-- on its planned way in: the route sets the pace, and it's clear
			-- of the hull by construction
			want, boosting = approach.want, false
			-- ...unless it has slid off it and is carrying into the hull: a
			-- heavy turn-helm hull overshot a bend round Ceres Dock at 450
			-- px/s. Not on the last straight, which ends at the hull.
			local ap = e.dockApproach
			if not (ap and ap.final) then want = min(want, (AI.stationSpeedCap(game, e, x, y, true))) end
		else
			-- slow right down near any station hull, whatever the errand,
			-- measured against that station's own motion (it orbits and
			-- spins: a ship slow against the current was still swept into)
			local cap, near, gap = AI.stationSpeedCap(game, e, x, y)
			want = min(want, cap)
			-- A way round a station turns at each of its points, close to
			-- the hull: slow enough by the corner to make the turn. (Sweeping
			-- police overshot the bend and slid into Providence's hull.)
			if e.aroundLeg then want = min(want, sqrt(T.aiAroundCornerSpeed ^ 2 + brakeAccel(e) * 0.9 * e.aroundLeg)) end
			if near and not staging then
				local k = max(0, min(1, 1 - gap / 1500))
				-- A passing ship follows the station around its orbit. Its spin
				-- moves individual fixtures, not the surrounding flight corridor.
				local svx, svy = near.body:getLinearVelocity()
				fx0, fy0 = fx0 + (svx - fx0) * k, fy0 + (svy - fy0) * k
			end
		end
		local allowSurface=stop.city or stop.surfaceMine and math.abs(wrap(atan2(y,x)-atan2(stop.body:getY(),stop.body:getX())))<.25
		-- On a route planned round the station's real shape the station is
		-- already accounted for: steering round it as well set the two at
		-- odds near a pad (the route in, avoidance out) and the ship
		-- jiggled off the berth for ever. Other ships are still avoided.
		-- A ship going round a station leaves the hull to that way round,
		-- but only while slow enough to follow it: at speed it overshoots a
		-- bend, and with avoidance blind to the hull nothing caught it
		-- (sweeping police met Ceres Dock's pier at 570 px/s that way).
		local passing=e.passingStation
		if passing and passing.body then
			local vx,vy=e.body:getLinearVelocity()
			local svx,svy=passing.body:getLinearVelocityFromWorldPoint(x,y)
			if (vx-svx)^2+(vy-svy)^2>T.aiPassBlindSpeed^2 then passing=nil end
		end
		local ignore=approach and approach.routed and stop or passing
		local wx,wy,detour=Nav.waypoint(game,e,hx,hy,{allowSurface=allowSurface,ignore=ignore})
		-- for the A-Life overlay: where it is actually steering, and for which stop
		e.navAim={x=wx,y=wy,stop=stop.locationId,sx=sx,sy=sy}
		ux,uy=norm(wx-x,wy-y)
		local leg=sqrt((wx-x)^2+(wy-y)^2)
		if detour then want=min(want,sqrt(60^2+brakeAccel(e)*max(0,leg-100))) end
		local mx,my,scale,danger,clear=Nav.steer(game,e,ux,uy,want,fx0,fy0,
			{brake=brakeAccel(e),horizon=ai.horizon,allowSurface=allowSurface,distance=leg,ignore=ignore})
		want=want*scale
		-- on the last straight in it holds the heading for the door or pad
		local facex, facey = mx, my
		if approach and approach.nx then facex, facey = approach.nx, approach.ny end
		AI.driveVelocity(e, fx0 + mx * want, fy0 + my * want, facex, facey, ai.throttle)
		Nav.boost(e,mx,my,want,deep and math.huge or leg,clear,danger,boosting)
	end
	local foe = e.aggressor
	if foe and (foe.dead or foe.removed or foe.dockState) then e.aggressor, foe = nil, nil end
	if foe then
		e.aiAimTarget,e.aiAimTrade=foe,true
		local fx, fy = foe.body:getPosition()
		local fvx, fvy = foe.body:getLinearVelocity()
		local _, _, dist = norm(fx - x, fy - y)
		local slot = e.weapons[1]
		local shotSpeed = (slot and slot.ammo and data.items[slot.ammo].shot.speed) or 3000
		local lead = dist / shotSpeed * ai.accuracy
		it.aimX, it.aimY = fx + (fvx - vx) * lead, fy + (fvy - vy) * lead
		local burstOn, burstOff = ai.burstOn or 1.0, ai.burstOff or 1.4
		e.burstClock = ((e.burstClock or 0) + (e.aiControlDT or dt)) % (burstOn + burstOff)
		it.firePrimary = dist < ai.range and e.burstClock < burstOn
		it.targetDist = dist
	elseif not Ship.turnHelm(e) and e.routeAimX then
		it.aimX, it.aimY = e.routeAimX, e.routeAimY
		it.targetDist = nil
	else
		local a = e.body:getAngle()
		it.aimX, it.aimY = x + cos(a) * 300, y + sin(a) * 300
		it.targetDist = nil
	end
end

AI.trade=trade

-- Out in a system space on a leg of the nav mesh (src/space_flight.lua):
-- along its route, on its own side of it. In the open it cruises and
-- burns when the way is clear; in rock it keeps to the speed it can still
-- dodge at, plans round the rock near it (Nav.waypoint) and never burns.
-- (A crowd of cycler ships burning sideways out of a cleared corridor into
-- the belt is what this is for: one way of flying for every ship here.)
function AI.flyNav(game, e, r)
	local it, ai = e.intent, e.def.ai
	local x, y = e.body:getPosition()
	local tx, ty, safe, rock = require("src.space_flight").steer(game, e, r)
	if not tx then return end
	local cruise = e.egressSpeed or e.npcCruise or ai.cruise or T.traderCruise
	local w = game.space and T.moonOrbitPeriod > 0 and not T.systemSpace[game.space.system].still and 2 * math.pi / T.moonOrbitPeriod or 0
	-- (the wheel's current where it is: the route turns with the moons)
	local fx, fy = -y * w, x * w
	local hx, hy, detour = tx, ty, false
	if rock then
		hx, hy, detour = Nav.waypoint(game, e, tx, ty)
		hx, hy = hx or tx, hy or ty
	end
	local ux, uy, leg = norm(hx - x, hy - y)
	local want = math.min(cruise, safe)
	if rock then
		want = math.min(want, sqrt(60 ^ 2 + brakeAccel(e) * math.max(0, leg - 100)))
		if detour then want = math.min(want, safe * 0.8) end
	end
	e.navAim = { x = hx, y = hy, sx = tx, sy = ty }
	local mx, my, scale, danger, clear = Nav.steer(game, e, ux, uy, want, fx, fy, { brake = brakeAccel(e), horizon = ai.horizon, distance = leg })
	want = want * scale
	AI.driveVelocity(e, fx + mx * want, fy + my * want, mx, my, ai.throttle)
	Nav.boost(e, mx, my, want, leg, clear, danger, not rock)
	it.firePrimary = false
	local a = e.body:getAngle()
	it.aimX, it.aimY = x + cos(a) * 300, y + sin(a) * 300
end

function AI.think(game, e, dt)
	e.recoveryWeapon,e.recoveryTarget=nil,nil
	e.aiFightTarget=nil
	local it = e.intent
	local ai = e.def.ai
	it.firePrimary, it.fireSecondary, it.fireTertiary, it.boost = false, false, false, false
	it.thrust, it.strafe = 0, 0
	local record=e.alifeId and game.universe.npcs[e.alifeId]
	-- a site garrison fights like the enemy it flies as, until its duty ends
	if record and (record.garrison or record.assault) then record=nil end
 if record and Fuel.observe(game.universe,record,game.universe.clock,e)=='stranded' then
  local x,y=e.body:getPosition();local a=e.body:getAngle()
  it.aimX,it.aimY=x+cos(a)*100,y+sin(a)*100
  require("src.distress").stranded(game,e,record,dt)
  return
 end
 if record and e.route and not e.dockState and e.aiDecision~=false then
  -- Upkeep before any role: plan a service visit when one is due; hand the
  -- role its route back once the visit has returned to it.
  local A=require("src.alife");local Upkeep=require("src.upkeep")
  local passed=((e.routeIndex or 1)-2)%#e.route+1
  if record.service and Upkeep.passed(record,passed) then
   if record.state~='idle' then record.index=record.index%#record.route+1 end
   A.bindRoute(game,e,record)
  elseif not record.service then
   local index=record.index
   record.index=e.routeIndex or index
   if Upkeep.plan(record,game.universe.clock,e) then A.bindRoute(game,e,record) else record.index=index end
  end
 end
 local x,y=e.body:getPosition()
 local target
 if record then
  target=e.aiDecision~=false and Security.target(game,e) or Security.hostile(game,e,e.combatTarget) and e.combatTarget or nil
  if target and require('src.npc_access').raiding(record) and not require('src.robbery').consider(game,e,target) then
   if not require('src.robbery').pending(e) then target=nil;e.combatTarget=nil end
  end
  if not target then
   if record.service or record.worldRecovery or record.waitingForHome then
    require('src.npc_actions').pause({u=game.universe,game=game,r=record,e=e,clock=game.universe.clock},'service or recovery')
    return trade(game,e,dt)
   end
   return require('src.npc').thinkWork(game,e,dt,AI)
  end
 else
  if ai.style=='civilian' then return trade(game,e,dt) end
  target=pickTarget(game,e,x,y)
 end
 e.aiCombat=target and not target.dead
 e.aiFightTarget=e.aiCombat and target or nil
 if record and target then require('src.npc_actions').pause({u=game.universe,game=game,r=record,e=e,clock=game.universe.clock},'combat') end
	if target and not target.dead then e.idleTime = 0 end
	if not target or target.dead then
		it.targetDist = nil
		local a = e.body:getAngle()
		it.aimX, it.aimY = x + cos(a) * 100, y + sin(a) * 100
		-- A drone with nothing to fight stays near whoever launched it,
		-- and after T.droneRecall seconds of that, docks back into its hold.
		local o = e.owner
		-- an owner that was removed (docked away, left the area) has a
		-- destroyed body: treat it as gone
		if o and (o.dead or o.removed or o.body:isDestroyed()) then o = nil end
		if e.drone then
			e.idleTime = (e.idleTime or 0) + dt
			if e.idleTime >= T.droneRecall and o and not o.dead then
				local ox, oy = o.body:getPosition()
				local home = 500 + (o.kind == "station" and o.radius or 0)
				if (ox - x) ^ 2 + (oy - y) ^ 2 < home ^ 2 then e.recalled = true end
			end
		end
		if o and not o.dead then
			local ox, oy = o.body:getPosition()
			local mx, my, d = norm(ox - x, oy - y)
			local ovx, ovy = o.body:getLinearVelocity()
			local vx, vy = e.body:getLinearVelocity()
			-- (round a station, out past its rim)
			local keep = 350 + (o.kind == "station" and (o.radius or 0) or 0)
			local want = d > keep and min(T.aiCruise, (d - keep) * 2) or 0
			local sx, sy = steerVelocity(ovx + mx * want, ovy + my * want, vx, vy)
			if d > keep then it.aimX, it.aimY = ox, oy end
			it.thrust, it.strafe = Ship.toLocal(e, sx * 0.8, sy * 0.8)
		end
		if e.siteEnemy or e.siteHunter then AI.siteIdle(game, e, dt, x, y) end
		return
	end

	local vx, vy = e.body:getLinearVelocity()

	-- Bail out: around 10% armor (adjusted by aggression), run for the edge
	-- of the arena, afterburner lit, and leaves (Game:reap lets it go once
	-- it's well outside). It doesn't fire while running.
	if not e.drone and (e.fleeing or e.armor <= e.stats.armor * Personality.breakPoint(record,0.1)) then
		e.fleeing = true
		local tx, ty = Live.pose(game, target)
		local ox, oy, od = norm(x, y)
		if od == 0 then ox, oy = 1, 0 end
		local ax, ay = norm(x - tx, y - ty)
		local mx, my = ox * 0.7 + ax * 0.5, oy * 0.7 + ay * 0.5
		local nmx,nmy,scale,danger,clear=Nav.steer(game,e,mx,my,T.aiCruise*1.5,0,0,{ignore=target,brake=brakeAccel(e)})
		it.aimX, it.aimY = x + nmx * 400, y + nmy * 400
		AI.driveVelocity(e,nmx*T.aiCruise*1.5*scale,nmy*T.aiCruise*1.5*scale,nmx,nmy,1)
		Nav.boost(e,nmx,nmy,T.aiCruise*1.5,math.huge,clear,danger,true)
		it.targetDist = nil
		return
	end

	-- (the target can be in the map beside this one: Live.pose puts it in ours)
	local tx, ty, tvx, tvy = Live.pose(game, target)
	local ux, uy, dist = norm(tx - x, ty - y)

	-- Lead the target using the first weapon's shot speed. Shots inherit the
	-- shooter's velocity, so lead with relative velocity. Low accuracy
	-- under-leads and wobbles more.
	local slot = e.weapons[1]
	local shotSpeed = (slot and slot.ammo and data.items[slot.ammo].shot.speed) or 3000
	local lead = dist / shotSpeed * ai.accuracy
	e.jitterTimer = (e.jitterTimer or 0) - dt
	if e.jitterTimer <= 0 then
		e.jitterTimer = 0.4 + random() * 0.6
		local spread = (1 - ai.accuracy) * 120
		e.jitterX, e.jitterY = (random() * 2 - 1) * spread, (random() * 2 - 1) * spread
	end
	local aimX = tx + (tvx - vx) * lead + (e.jitterX or 0)
	local aimY = ty + (tvy - vy) * lead + (e.jitterY or 0)
	it.targetDist = dist

	-- Self-preservation: a badly damaged ship backs off to well past its
	-- preferred range and fights from there.
	local hurt = e.armor < e.stats.armor * 0.35
	local style = (hurt or ai.style=="civilian") and "kite" or ai.style

	-- Where it wants to go, in world space.
	local r = hurt and ai.range * 1.8 or ai.range
	local mx, my = 0, 0
	e.orbitDir = e.orbitDir or ((random() < 0.5) and -1 or 1)
	if style == "rush" then
		if ai.ram or dist > r then
			mx, my = ux, uy
		else
			mx, my = -uy * e.orbitDir * 0.8, ux * e.orbitDir * 0.8
			if dist < r * 0.6 then mx, my = mx - ux * 0.8, my - uy * 0.8 end
		end
	elseif style == "orbit" then
		local err = max(-1, min(1, (dist - r) / 200))
		mx, my = -uy * e.orbitDir * 0.85 + ux * err, ux * e.orbitDir * 0.85 + uy * err
	elseif style == "kite" then
		local err = max(-1, min(1, (dist - r) / 300))
		mx, my = -uy * e.orbitDir * 0.35 + ux * err, ux * e.orbitDir * 0.35 + uy * err
	end

	-- Don't fly into the target: if it's closing faster than it can stop
	-- before reaching its preferred range, brake by pushing away. Only
	-- ships with ram = true are allowed to plough on in.
	if not ai.ram then
		local closing = (vx - tvx) * ux + (vy - tvy) * uy
		if closing > 0 then
			local s = e.stats
			local brakeForce = max(s.retroThrust, s.sideThrust, s.thrust * 0.5) * T.FORCE_PER_KN * T.thrustScale
			local stopDist = closing * closing / (2 * max(brakeForce / e.body:getMass(), 1))
			if stopDist > dist - r * 0.8 then mx, my = mx - ux * 1.5, my - uy * 1.5 end
		end
	end

	-- Jink: after being hit, or while the target is pointing right at it,
	-- throw in sideways dodges that flip direction every half second or so.
	local ta = target.body:getAngle()
	local aimedAt = (cos(ta) * -ux + sin(ta) * -uy) > 0.97 and dist < 1500
	local recentlyHit = e.lastHitTime and game.time - e.lastHitTime < 1.5
	e.jinkTimer = (e.jinkTimer or 0) - dt
	if e.jinkTimer <= 0 then
		e.jinkTimer = 0.35 + random() * 0.5
		e.jinkDir = (random() < 0.5) and -1 or 1
	end
	if aimedAt or recentlyHit then
		local j = hurt and 1.0 or 0.6
		mx, my = mx - uy * e.jinkDir * j, my + ux * e.jinkDir * j
	end

	-- Steer clear of asteroids and other ships it's about to hit.
	local danger = 0

	if random() < dt * 0.15 then e.orbitDir = -e.orbitDir end

	-- Turn that wish into a velocity relative to the target (so it keeps
	-- pace with a moving one) and steer to match it; avoidance and keeping
	-- apart ask for a little extra speed on top.
	local wl = sqrt(mx * mx + my * my)
	local cruise = (ai.cruise or T.aiCruise) * (hurt and 1.3 or 1)
	if wl > 1 then mx, my = mx / wl * min(wl, 1.6), my / wl * min(wl, 1.6) end
	local routeX,routeY,scale,risk,clear=Nav.steer(game,e,mx,my,cruise*min(wl,1.6),tvx,tvy,
		{ignore=target,brake=brakeAccel(e),horizon=ai.horizon})
	danger=risk
	mx,my=routeX*min(wl,1.6)*scale,routeY*min(wl,1.6)*scale
	local nmx, nmy, ml = norm(steerVelocity(tvx + mx * cruise, tvy + my * cruise, vx, vy))
	-- Turn and burn: a ship with weak side thrusters that needs to get
	-- somewhere other than "toward the target" points its nose that way.
	local weak = e.stats.sideThrust < e.stats.thrust * 0.35
	local relocating = dist > r * 1.5 or dist < r * 0.55
	local along = nmx * ux + nmy * uy
	local burning = weak and ml > 0.2 and (relocating or danger > 0.4) and along < 0.6
	if burning then
		it.aimX, it.aimY = x + nmx * 300, y + nmy * 300
	else
		it.aimX, it.aimY = aimX, aimY
		e.aiAimTarget,e.aiAimJitter=target,true
	end

	-- Avoiding a crash or running hurt: full throttle.
	AI.driveCombatVelocity(e,tvx+mx*cruise,tvy+my*cruise,(danger>.3 or hurt) and 1 or ai.throttle)
	Nav.boost(e,routeX,routeY,cruise,dist,clear,danger,dist>r*2)

	-- Fire in bursts, only when not turning away and roughly facing the
	-- target (turrets don't need to face it).
	local burstOn, burstOff = ai.burstOn or 1.0, ai.burstOff or 1.4
	e.burstClock = ((e.burstClock or random() * (burstOn + burstOff)) + (e.aiControlDT or dt)) % (burstOn + burstOff)
	local a = e.body:getAngle()
	local fx, fy = cos(a), sin(a)
	local ax, ay = norm(aimX - x, aimY - y)
	local facing = e.hull.mount == "turret" or (fx * ax + fy * ay) > 0.95
	it.firePrimary = not burning and e.burstClock < burstOn and facing
	it.fireSecondary = it.firePrimary
	it.fireTertiary = it.firePrimary
end

-- A site ship with nobody to fight (src/wildcats.lua) doesn't sit dead
-- still: it drifts between spots near its post (or where it came in),
-- slowly, round the rocks, settling for a while at each.
function AI.siteIdle(game, e, dt, x, y)
	local it = e.intent
	local r = e.alifeId and game.universe.npcs[e.alifeId]
	local hx, hy
	if r then hx, hy = require("src.wildcats").point(r) end
	if not hx then hx, hy = e.homeX or x, e.homeY or y end
	e.homeX, e.homeY = hx, hy
	e.wanderWait = (e.wanderWait or love.math.random() * 4) - dt
	if not e.wanderX or e.wanderWait <= 0 then
		local a, d = love.math.random() * math.pi * 2, T.siteWander * (0.3 + 0.7 * love.math.random())
		e.wanderX, e.wanderY = hx + cos(a) * d, hy + sin(a) * d
		e.wanderWait = T.siteWanderPause * (0.6 + 0.8 * love.math.random())
	end
	local mx, my, d = norm(e.wanderX - x, e.wanderY - y)
	local vx, vy = e.body:getLinearVelocity()
	if d < 120 then
		-- there: drift to a stop and look about, its sight cone sweeping
		local sx, sy = steerVelocity(0, 0, vx, vy)
		it.thrust, it.strafe = Ship.toLocal(e, sx * 0.5, sy * 0.5)
		e.lookAngle = (e.lookAngle or e.body:getAngle()) + (e.lookTurn or 0.35) * dt
		if love.math.random() < dt * 0.15 then e.lookTurn = -(e.lookTurn or 0.35) end
		it.aimX, it.aimY = x + cos(e.lookAngle) * 400, y + sin(e.lookAngle) * 400
		return
	end
	e.lookAngle = nil
	local want = min(T.siteWanderSpeed, d * 0.5)
	local nmx, nmy, scale = Nav.steer(game, e, mx, my, want, 0, 0, { brake = brakeAccel(e) })
	it.aimX, it.aimY = x + nmx * 400, y + nmy * 400
	AI.driveVelocity(e, nmx * want * scale, nmy * want * scale, nmx, nmy, 0.6)
end

-- A hire keeping station: on its slot off the player's wing (or its hold
-- point), matching the player's velocity once there. False when it
-- should do something else (fight, dock, follow its route).
function AI.wing(game,e,r,dt)
	local target=Security.target(game,e)
	local sx,sy,pvx,pvy,face=Hires.station(game,e,r,target~=nil)
	if not sx then return false end
	-- (broken off from a fight that strayed too far)
	e.combatTarget,e.aiCombat,e.aiFightTarget=nil,false,nil
	local it=e.intent
	it.firePrimary,it.fireSecondary,it.fireTertiary,it.boost=false,false,false,false
	it.thrust,it.strafe=0,0
	local x,y=e.body:getPosition()
	local dx,dy=sx-x,sy-y
	local d=sqrt(dx*dx+dy*dy)
	local want=min(T.hireCatchUp,d*T.hireWingGain)
	local ux,uy=d>1 and dx/d or 0,d>1 and dy/d or 0
	local nmx,nmy,scale=ux,uy,1
	if d>T.hireWingSlack then nmx,nmy,scale=Nav.steer(game,e,ux,uy,want,pvx,pvy,{brake=brakeAccel(e)}) end
	local wvx,wvy=pvx+nmx*want*scale,pvy+nmy*want*scale
	-- (nose along the formation's heading once in its slot, else where it's going)
	local fx,fy
	if face and d<T.hireWingSlack*3 then fx,fy=cos(face),sin(face)
	else local l=sqrt(wvx*wvx+wvy*wvy);fx,fy=l>1 and wvx/l or cos(e.body:getAngle()),l>1 and wvy/l or sin(e.body:getAngle()) end
	AI.driveVelocity(e,wvx,wvy,fx,fy,1)
	-- afterburner to catch up when it's well off its slot: Nav.boost wants
	-- the speed along the way it's going, the player's share included
	if d>T.hireWingSlack*4 then
		-- (its slot moves with the player: Nav.boost's stopping distance is
		-- for a fixed point, so hand it the room left for the speed it has
		-- to lose relative to the player, not all of it)
		local vx,vy=e.body:getLinearVelocity()
		local v,u=vx*nmx+vy*nmy,pvx*nmx+pvy*nmy
		local b=2*max(1,brakeAccel(e))
		local room=d+(max(0,v)^2-max(0,v-u)^2)/b
		Nav.boost(e,nmx,nmy,u+want*scale,room,true,0,true)
	else e.aiBoost=false;it.boost=false end
	it.aimX,it.aimY=x+fx*400,y+fy*400
	it.targetDist=nil
	return true
end

-- A pirate waiting on a robbery demand keeps its guns quiet.
local think=AI.think
AI.plan=think
function AI.think(game,e,dt)
	-- a captain on a call with the player holds its job and keeps station
	-- on the player until the call ends (src/npc_chat.lua)
	if require("src.npc_chat").holding(game,e) then
		local it=e.intent
		it.firePrimary,it.fireSecondary,it.fireTertiary,it.boost=false,false,false,false
		it.thrust,it.strafe=0,0
		local p=game.player
		local px,py=p.body:getPosition();local x,y=e.body:getPosition()
		local pvx,pvy=p.body:getLinearVelocity()
		local dx,dy=px-x,py-y
		local d=math.sqrt(dx*dx+dy*dy)
		-- close in to talking range, else match the player's velocity
		local want=d>T.chatHoldRange and math.min(T.chatHoldSpeed,(d-T.chatHoldRange)*.5) or 0
		local mx,my=d>1 and dx/d or 1,d>1 and dy/d or 0
		AI.driveVelocity(e,pvx+mx*want,pvy+my*want,mx,my,1)
		it.aimX,it.aimY=px,py
		return
	end
	-- the player's hires fly on its wing, or hold where they were told,
	-- whenever they aren't fighting near it (src/hires.lua)
	local hire=e.alifeId and Hires.record(game,e)
	if hire and not e.dockState and AI.wing(game,e,hire,dt) then return end
	if e.asked then require("src.robbery").respond(game,e) end
	if e.asked and require("src.distress").helper(game,e,dt,AI) then return end
	require('src.npc_scheduler').update(game,e,dt,AI,AI.plan)
	local record=e.alifeId and game.universe.npcs[e.alifeId]
	if record and require('src.npc_access').raiding(record) and require("src.robbery").pending(e) then
		local it=e.intent
		it.firePrimary,it.fireSecondary,it.fireTertiary=false,false,false
	end
end

return AI
