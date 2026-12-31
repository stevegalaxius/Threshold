-- Part of A-Life (src/alife.lua), split out by subject; added with
-- require('src.alife_place')(A) in src/alife.lua.
--
-- Where a record is without a body: points on its track, lane, system
-- space and cycler samples, and steering a woken cycler ship along its plan.
local Fields = require('src.fields')
local L = require('src.locations')
local Graph = require('src.travelgraph')
local T = require('src.tuning')
local Cyclers = require('src.cyclers')
local CT = require('src.npc_cycler')
local Trace = require('src.alife_trace')
local Hold = require('src.inventory.hold')

-- (helpers shared with src/alife.lua and its other parts come in through
-- shared, so each part says exactly which ones it uses)
return function(A, shared)
local graph, edge, legClock, progress, arrivalLeg = shared.graph, shared.edge, shared.legClock, shared.progress, shared.arrivalLeg


local function journeyPoint(r,p,clock)
 -- A per-ship offset spreads traffic across the corridor without adding nodes.
 -- Keep it in the record so repeated sampling and save/load never reshuffle it.
 if r.spread==nil then r.spread=(love.math.random()*2-1)*T.alifeSpread end
 local leg=edge(r)
 -- on the nav mesh's way (src/space_flight.lua): along it
 -- by time, and drawn in toward where its stop has got to since the way
 -- was planned
 local SF=require('src.space_flight')
 local way,planet=SF.wayOf(r,leg.from,leg.to)
 if way then
  -- (on its own side of the way, as the live ship flies it: not the
  -- graph's spread out from the planet, which takes no account of which
  -- way a ship is going)
  local x,y=SF.sampleWay(planet,way,r,p,clock)
  -- (the way ends where the stop is due to be as the leg ends; a leg whose
  -- end has moved since, re-timed, is drawn in to where it's now due)
  -- (the way's end is in the mesh's wheel frame: where it is in the space
  -- as the leg ends)
  local e=way.pts[#way.pts]
  local ex,ey=require('src.space_nav').toSpace(planet,e[1],e[2],r.arrive or clock)
  local tx,ty=L.position(leg.to,r.arrive or clock)
  return x+(tx-ex)*p,y+(ty-ey)*p
 end
 -- a record with no area of its own (between areas, or one that no longer
 -- exists) is drawn on the graph of where its leg is going
 local g=Fields[r.area or ''] and graph(r.area) or graph(L.get(leg.to).area)
 -- A leg that crosses regions (a stale route) is drawn on the graph that
 -- holds both ends, or at its destination, instead of crashing.
 if not (g.nodes[leg.from] and g.nodes[leg.to]) then
  g=graph(L.get(leg.to).area)
  if not (g.nodes[leg.from] and g.nodes[leg.to]) then
   local x,y=L.position(leg.to,clock);return Graph.withSpread(x,y,p,r.spread,g.area)
  end
 end
 local origin=arrivalLeg(r)
 local x,y=Graph.point(g,leg,p,clock,origin,A.legTurn(r,g,leg,clock,origin))
 return Graph.withSpread(x,y,p,r.spread,g.area)
end
A.journeyPoint=journeyPoint

-- Which way round the planet a record's leg goes (1 or -1), decided the
-- first time the leg is drawn and kept on the record, so the offline track
-- and the woken ship agree (see travelgraph's turned). Nil for a leg other
-- than the record's own, or with no graph to work it out on.
function A.legTurn(r,g,leg,clock,origin)
 local t=r and r.legTurn
 if t and t.from==leg.from and t.to==leg.to then return t.dir end
 if not r or not g or r.state~='travel' then return end
 local own=r.route and edge(r)
 if not own or own.from~=leg.from or own.to~=leg.to then return end
 if not (g.nodes[leg.from] and g.nodes[leg.to]) then return end
 r.legTurn={from=leg.from,to=leg.to,dir=Graph.turnOf(g,leg,r.depart or clock,origin)}
 return r.legTurn.dir
end
-- The way round a live ship should keep to for its stop, if its record has
-- settled one for the leg it's on.
function A.stopTurn(r,stopId)
 local t=r and r.legTurn
 local own=t and r.route and r.state=='travel' and edge(r)
 if own and own.to==stopId and t.from==own.from and t.to==own.to then return t.dir end
end

-- Rough flight time along a node list, for comparing two ways to one place.
local function pathTime(path,clock,speed)
 local t=0
 for i=2,#(path or {}) do
  local a,b=L.get(path[i-1]),L.get(path[i])
  -- (to and from a planet's cycler node takes no time: the trip itself
  -- flies from the place before it, src/alife.lua start)
  if (a.cycler and true or false)~=(b.cycler and true or false) then
  elseif Fields.oneMap(a.area,b.area) then
   local ax,ay=L.position(a.id,clock);local bx,by=L.position(b.id,clock)
   t=t+math.sqrt((ax-bx)^2+(ay-by)^2)/speed
  elseif a.area==b.area then t=t+Graph.length(graph(a.area),{from=path[i-1],to=path[i]},clock)/speed
  else
   local lane=Graph.transit(path[i-1],path[i],clock)
   t=t+(lane and (lane.duration or (lane.length or 0)/speed) or 0)
  end
 end
 return t
end
A.pathTime=pathTime

-- Send a ship that is part-way along a leg somewhere new. It used to always
-- finish the leg first, so a ship re-tasked just after leaving a station or
-- buoy flew on to the node ahead of it and then doubled back past where it
-- started. Now it goes on or turns round, whichever reaches `target` first;
-- `x,y` is where it is now (the live ship), or its track point offline.
-- Returns false (route untouched) when there is no way to `target`.
function A.redirect(r,target,clock,x,y)
 local leg=edge(r);local prev,dest=leg.from,leg.to
 local onward=Graph.live(dest,target,clock)
 local back
 local a,b=L.byId[prev],L.byId[dest]
 -- (a leg into or off a crossing is no place to turn round)
 if r.state=='travel' and not r.encounter and a and b and a.area==r.area and b.area==r.area
  and a.kind~='driver' and a.kind~='moon_gate' and b.kind~='driver' and b.kind~='moon_gate' then
  back=Graph.live(prev,target,clock)
 end
 if not onward and not back then return false end
 local p=progress(r,clock);local span=math.max(.01,r.arrive-r.depart);local speed=r.speed or 600
 if back and (not onward or p*span+pathTime(back,clock,speed)<(1-p)*span+pathTime(onward,clock,speed)) then
  if not x then x,y=A.trackPoint(r,clock) end
  r.route={dest};for _,id in ipairs(back) do r.route[#r.route+1]=id end;r.index=2
  local q=math.min(.99,1-p)
  local duration=math.max(.1,Graph.length(graph(r.area),{from=dest,to=prev},clock)/speed)
  r.depart=clock-q*duration;r.arrive=r.depart+duration
  r.pose=nil;r.offset=nil;r.legTurn=nil
  if x then local bx,by=journeyPoint(r,q,clock);r.offset={x=x-bx,y=y-by,progress=q} end
 else
  r.route={prev};for _,id in ipairs(onward) do r.route[#r.route+1]=id end;r.index=2
 end
 require('src.queue').leg(r)
 -- (where it turned round: a ship already inside the line waits there)
 if r.queue and x and r.route[1]==dest then r.queue.turnX,r.queue.turnY=x,y end
 return true
end

-- Repair already-saved moon itineraries too. Rebase the same ship's current
-- leg at its existing position rather than retaining a stale driver detour.
function A.repairMoonRoutes(game)
 local function strip(route,index)
  local result,map={},{}
  local changed=false
  for i,id in ipairs(route) do
   if L.get(id).kind~='driver' then result[#result+1]=id; map[i]=#result
   else changed=true end
  end
  if not changed then return route,index,false end
  local nextIndex=index or 1
  while not map[nextIndex] do nextIndex=nextIndex%#route+1 end
  return result,map[nextIndex],true
 end
 for _,r in pairs(game.universe.npcs) do
  if r.state=='transit' and not r.transit.speed then
   local clock=game.universe.clock
   local p=progress(r,clock)
   r.transit.speed=r.speed
   local duration=r.transit.length/r.speed
   r.depart=clock-p*duration; r.arrive=r.depart+duration
  end
  if r.tripRoute and not r.taskWorker then
   r.tripRoute=strip(r.tripRoute)
   if r.onRoundTrip then
    local route,index,changed=strip(r.route,r.index)
    if changed then
     local clock=game.universe.clock
     local x,y
     if r.state=='travel' then
      if r.pose and math.abs(r.pose.clock-clock)<.001 then x,y=r.pose.x,r.pose.y
      else x,y=A.point(r,clock) end
     end
     r.route,r.index=route,index
     if x then
      local duration=math.max(.1,Graph.length(graph(r.area),edge(r),clock)/A.legSpeed(r,edge(r),clock))
      local p=math.min(.99,Graph.project(graph(r.area),edge(r),x,y,clock))
      r.depart=clock-p*duration; r.arrive=r.depart+duration
      local bx,by=journeyPoint(r,p,clock)
      local sx,sy=A.spread(r);r.offset={x=x-bx-sx,y=y-by-sy,progress=p}
     end
    end
   end
  end
 end
end

function A.point(r,clock)
 local pose=r.encounter and r.encounter.pose
 if pose then return pose.x,pose.y end
 local x,y=A.trackPoint(r,clock)
 if not x or r.garrison or r.assault or r.state=='docked' or (r.action and (r.action.kind=='work' or r.action.kind=='approach')) then return x,y end
 local sx,sy=A.spread(r)
 return x+sx,y+sy
end
-- A record out past its planet map's edge (flying to or from a forward base
-- in the system space, src/satellites.lua): the space's to wake, not the
-- map's. The planet is the space's origin, so the point is the same in both.
function A.pastEdge(r,clock,margin)
 if r.state=='transit' or r.state=='dead' or r.state=='escaped' then return end
 local F=Fields[r.area]
 if not F or not F.radius or not T.systemSpace[r.area] then return end
 local x,y=A.point(r,clock)
 local R=F.radius-(margin or 0)
 if x and x*x+y*y>R*R then return x,y end
end
-- A ship waiting its turn flies to its place in line, and up the line as
-- the ships ahead go in, at its own pace: the place it should be jumped
-- (a leg that ended short of the line snapped it to its hold point, and a
-- place that moved up snapped it forward a whole gap, B-077). Kept on the
-- line's own record, so it starts where the ship was when it joined.
local function glide(q,r,tx,ty,clock)
 local g=q.glide
 if not g or clock<g.t then
  q.glide={x=tx,y=ty,t=clock}
  return tx,ty
 end
 local dx,dy=tx-g.x,ty-g.y
 local d=math.sqrt(dx*dx+dy*dy)
 local step=math.max(T.queueGlideSpeed,(r.speed or 0)*T.queueGlidePace)*(clock-g.t)
 if d<=step then g.x,g.y=tx,ty else g.x,g.y=g.x+dx/d*step,g.y+dy/d*step end
 g.t=clock
 return g.x,g.y
end
function A.trackPoint(r,clock)
 if r.garrison or r.assault then return require('src.wildcats').point(r) end
 local ax,ay=require('src.npc_actions').position(r,clock)
 if ax then return ax,ay end
 if r.state=='transit' then return nil end
 if r.state=='docked' then
  -- (at its own berth, where it will be when it wakes)
  if r.node==r.route[r.index] and L.get(r.node).kind=='station' then return require('src.dock_room').berthPoint(r.node,r.dockBerth,clock) end
  return L.position(r.route[r.index],clock)
 end
 if r.state=='idle' then
  -- (an idle record can be between routes: then where it last was, or
  -- nowhere to place it)
  local at=r.route and r.route[r.index] or r.node
  if not at or not L.byId[at] then return nil end
  local x,y=L.inspectionPosition(at,clock)
  return x+(r.offset and r.offset.x or 0),y+(r.offset and r.offset.y or 0)
 end
 -- through with the leg and waiting its turn at a driver or a dock: in line
 -- (it stops there on the way in, once it gets that close)
 local Q=require('src.queue')
 local p=progress(r,clock)
 if Q.waiting(r,clock) then
  local hx,hy=Q.holdPoint(r,clock)
  local nx,ny=L.position(r.route[r.index],clock)
  local x,y=journeyPoint(r,p,clock)
  if r.offset then
   -- same faded offset as the moving case, so the line check uses where
   -- the ship actually is
   local fade=math.max(0,math.min(1,(1-p)/math.max(.001,1-r.offset.progress)))
   x,y=x+r.offset.x*fade,y+r.offset.y*fade
  end
  local hold=(hx-nx)^2+(hy-ny)^2
  -- a ship that turned round already inside the line (just out of the
  -- station) waits where it turned, instead of jumping out to the line
  local q=r.queue
  local tx,ty=x,y
  if q.turnX and (q.turnX-nx)^2+(q.turnY-ny)^2<=hold then tx,ty=q.turnX,q.turnY
  elseif clock>=r.arrive or (x-nx)^2+(y-ny)^2<=hold then tx,ty=hx,hy end
  return glide(q,r,tx,ty,clock)
 end
 local x,y=journeyPoint(r,p,clock)
 if r.offset then
  -- clamped: an offset taken at the very end of a leg (progress 1) would
  -- otherwise multiply up to 1000x before the leg's next sample
  local fade=math.max(0,math.min(1,(1-p)/math.max(.001,1-r.offset.progress)))
  x,y=x+r.offset.x*fade,y+r.offset.y*fade
  -- an offset blended in a straight line can cut through the planet (an
  -- arrival from the far side, a pose taken low down by the Heaven-Ladder):
  -- keep it above the surface, or it wakes inside the rock and dies
  x,y=A.aboveSurface(r,x,y,clock)
 end
 return x,y
end
-- Hold a point out of the planet and its pull band, but no higher than the
-- leg's own ends (a Heaven-Ladder anchor sits down in the band).
function A.aboveSurface(r,x,y,clock)
 local f=Fields[r.area or '']
 local R=f and f.planetR
 if not R or R<=0 then return x,y end
 local safe=R+math.min(T.surfacePullRange,R*.5)+500
 local leg=r.route and edge(r)
 if leg then
  for _,id in ipairs({leg.from,leg.to}) do
   local place=L.byId[id]
   if place and place.area==r.area then
    local ex,ey=L.localPosition(id,clock);safe=math.min(safe,math.sqrt(ex*ex+ey*ey))
   end
  end
 end
 safe=math.max(safe,R+300)
 -- (measured round the body: a merged moon's sits off its map's middle)
 local cx,cy=Fields.center(r.area)
 x,y=x-cx,y-cy
 local d=math.sqrt(x*x+y*y)
 if d>=safe then return x+cx,y+cy end
 if d<1 then return safe+cx,cy end
 return x/d*safe+cx,y/d*safe+cy
end
function A.sample(r,clock)
 local x,y=A.point(r,clock)
 local xx,yy=A.point(r,clock+.02)
 -- (a record with no place in its map, here or a moment on, e.g. one
 -- caught mid-change of leg: no motion to read, and the caller's pose,
 -- if it has one, is used)
 if not x then return nil end
 if not xx then xx,yy=x,y end
 local vx,vy=(xx-x)/.02,(yy-y)/.02
 return {x=x,y=y,vx=vx,vy=vy,heading=math.atan2(vy,vx)}
end

function A.laneDirection(game,r)
 -- (fired through a deadspace gate: down that gate's lane, src/deadspace.lua)
 local shot=r.gateShot
 if shot then
  if game.lane and game.trip and shot.from==game.trip.from and shot.to==game.trip.to then return 1 end
  return
 end
 if not game.lane or not game.trip or r.state~='transit' then return end
 local trip,t=game.trip,r.transit
 if t.from==trip.from and t.to==trip.to then return 1 end
 if t.from==trip.to and t.to==trip.from then return -1 end
end
function A.shotBlocked(game,e)
 local vx,vy=e.body:getLinearVelocity()
 local s=math.sqrt(vx*vx+vy*vy)
 if s<1 then return false end
 local x,y=e.body:getPosition()
 return game:solidAhead(x,y,vx/s,vy/s)<s*.8+2000
end
function A.egressSample(game,r,clock)
 local entry=r.state=='transit' and r.transit.departure
 if not entry or game.lane or not require('src.fields').holds(game,entry.area) then return end
 local elapsed=math.max(0,clock-entry.clock)
 return {x=entry.x+entry.vx*elapsed,y=entry.y+entry.vy*elapsed,
  vx=entry.vx,vy=entry.vy,heading=math.atan2(entry.vy,entry.vx)}
end
function A.laneSample(game,r,clock)
 local dir=A.laneDirection(game,r)
 if not dir then return end
 if r.gateShot then
  -- on a deadspace gate's lane: as far along it as the lane has carried it
  -- since it came in (src/deadspace.lua), on its own line
  local t=clock-r.gateShot.depart
  if t<0 then return end
  local along,speed=require('src.deadspace').laneAlong(t,game.trip.length,game.trip.shot)
  if along>=game.trip.length-400 then return end
  along=along-game.lane.half
  local n=r.gateShot.n or 0
  local x,y=game:fromLane(along,n)
  local a=game:laneHeading(along)
  return {x=x,y=y,vx=math.cos(a)*speed,vy=math.sin(a)*speed,heading=a,n=n,dir=1,speed=speed,along=along,deep=true}
 end
 local speed=r.transit.speed or r.speed
 clock=legClock(r,clock)
 local fraction=math.min(1,(clock-r.depart)/math.max(.01,r.arrive-r.depart))
 local along=(-game.lane.half+fraction*game.trip.length)*dir
 local n=(r.laneOffset or -math.min(T.laneWidth*.65,math.max(T.laneMedian+200,500+math.abs(r.spread or 0))))*dir
 local entry=r.transit.departure
 local anchor=entry and dir==1 and game.trip.origin and game.trip.originScene
  and game.trip.originScene.fieldId==entry.area
 if anchor then
  local s0,n0=game:toLane(entry.x+game.trip.origin.x,entry.y+game.trip.origin.y)
  -- Headway since entry, excluding time the leg clock was held for lack of power.
  along=s0+math.max(0,clock-r.depart-(entry.distance or 0)/speed)*speed
  n=n0
 end
 local x,y=game:fromLane(along,n)
 local a=game:laneHeading(along)+(dir==-1 and math.pi or 0)
 return {x=x,y=y,vx=anchor and entry.vx or math.cos(a)*speed,
  vy=anchor and entry.vy or math.sin(a)*speed,heading=a,n=n,dir=dir,speed=speed,along=along,anchor=anchor}
end

-- Where a crossing ship goes next: the lane it's on, or the system space
-- a ship off to catch a cycler goes out into.
function A.crossingTarget(game,r)
 local t=r and r.transit
 if t and t.kind=='cycler' then
  -- off a hull's station, out into the space it's passing through
  if Cyclers.isHull(game.fieldId) then
   local planet=Fields.systemOf(game.fieldId)
   if not planet then return end
   return game:trafficNeighbour('space_'..planet)
  end
  return game:trafficNeighbour('space_'..t.from,r)
 end
 return game:trafficNeighbour('lane',r)
end


shared.journeyPoint = journeyPoint

end
