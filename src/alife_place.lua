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
 -- a record with no area of its own (between areas, or one that no longer
 -- exists) is drawn on the graph of where its leg is going
 local g=Fields[r.area or ''] and graph(r.area) or graph(L.get(leg.to).area)
 -- A leg that crosses regions (a stale route) is drawn on the graph that
 -- holds both ends, or at its destination, instead of crashing.
 if not (g.nodes[leg.from] and g.nodes[leg.to]) then
  g=graph(L.get(leg.to).area)
  if not (g.nodes[leg.from] and g.nodes[leg.to]) then
   local x,y=L.position(leg.to,clock);return Graph.withSpread(x,y,p,r.spread)
  end
 end
 local origin=arrivalLeg(r)
 local x,y=Graph.point(g,leg,p,clock,origin,A.legTurn(r,g,leg,clock,origin))
 return Graph.withSpread(x,y,p,r.spread)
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
  if a.area==b.area then t=t+Graph.length(graph(a.area),{from=path[i-1],to=path[i]},clock)/speed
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
      local duration=math.max(.1,Graph.length(graph(r.area),edge(r),clock)/r.speed)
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
function A.trackPoint(r,clock)
 if r.garrison or r.assault then return require('src.wildcats').point(r) end
 local ax,ay=require('src.npc_actions').position(r,clock)
 if ax then return ax,ay end
 if r.state=='transit' then return nil end
 if r.state=='docked' then return L.position(r.route[r.index],clock) end
 if r.state=='idle' then
  local x,y=L.inspectionPosition(r.route[r.index],clock)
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
  if q.turnX and (q.turnX-nx)^2+(q.turnY-ny)^2<=hold then return q.turnX,q.turnY end
  if clock>=r.arrive or (x-nx)^2+(y-ny)^2<=hold then return hx,hy end
  return x,y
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
    local ex,ey=L.position(id,clock);safe=math.min(safe,math.sqrt(ex*ex+ey*ey))
   end
  end
 end
 safe=math.max(safe,R+300)
 local d=math.sqrt(x*x+y*y)
 if d>=safe then return x,y end
 if d<1 then return safe,0 end
 return x/d*safe,y/d*safe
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
 if not entry or game.lane or entry.area~=game.fieldId then return end
 local elapsed=math.max(0,clock-entry.clock)
 return {x=entry.x+entry.vx*elapsed,y=entry.y+entry.vy*elapsed,
  vx=entry.vx,vy=entry.vy,heading=math.atan2(entry.vy,entry.vx)}
end
function A.laneSample(game,r,clock)
 local dir=A.laneDirection(game,r)
 if not dir then return end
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

-- Out in a system space (src/system_space.lua), a ship between two bodies
-- flies the buoy chain between their maps' edges. These place it on that
-- chain from its leg's clock, the online twin of the offline timer: the
-- wheel is rigid, so the chain's length never changes, only where it is.
function A.spaceDirection(game,r)
 local t=r.state=='transit' and r.transit
 return t and t.space and game.space and game.space.system==t.space or nil
end
-- (each ship keeps to its own side of the chain, so the two ways pass)
local function spaceSide(r) return 700+math.abs(r.spread or 0) end
function A.spaceSample(game,r,clock)
 if not A.spaceDirection(game,r) then return end
 return A.spacePoint(r,clock)
end
-- (the same, for anyone: the system map draws it from anywhere)
function A.spacePoint(r,clock)
 local t=r.state=='transit' and r.transit
 if not t or not t.space then return end
 local ax,ay,bx,by,len=Fields.spaceEnds(t.from,t.to,clock)
 local f=math.max(0,math.min(1,(legClock(r,clock)-r.depart)/math.max(.01,r.arrive-r.depart)))
 local ux,uy=(bx-ax)/len,(by-ay)/len
 local n=spaceSide(r)
 local x,y=ax+(bx-ax)*f-uy*n,ay+(by-ay)*f+ux*n
 local speed=t.speed or r.speed
 local w=T.moonOrbitPeriod>0 and 2*math.pi/T.moonOrbitPeriod or 0
 return {x=x,y=y,vx=ux*speed-y*w,vy=uy*speed+x*w,heading=math.atan2(uy,ux),f=f,speed=speed}
end
-- How far along its chain a ship at (x, y) is (0 to 1).
function A.spaceProgress(r,x,y,clock)
 local t=r.transit
 local ax,ay,bx,by,len=Fields.spaceEnds(t.from,t.to,clock)
 return math.max(0,math.min(1,((x-ax)*(bx-ax)+(y-ay)*(by-ay))/(len*len)))
end
-- Which way a ship flying the chain steers: at a point a little further
-- along its side of the chain, and at the end into the map it's bound for.
function A.spaceHeading(game,e)
 local r=e.alifeRecord
 local t=r and r.state=='transit' and r.transit
 if not t or not t.space then return end
 local x,y=e.body:getPosition()
 local clock=game.universe.clock
 local ax,ay,bx,by,len=Fields.spaceEnds(t.from,t.to,clock)
 local ux,uy=(bx-ax)/len,(by-ay)/len
 local f=math.min(1,A.spaceProgress(r,x,y,clock)+6000/len)
 local n=spaceSide(r)
 local tx,ty=ax+(bx-ax)*f-uy*n,ay+(by-ay)*f+ux*n
 if f>=1 then tx,ty=bx+ux*3000,by+uy*3000 end
 return math.atan2(ty-y,tx-x)
end
-- A ship flying the chain has reached the map it's bound for.
function A.spaceArrived(e,r,clock)
 local t=r and r.state=='transit' and r.transit
 if not t or not t.space then return end
 local x,y=e.body:getPosition()
 local cx,cy=Fields.bodyCenter(t.to,clock)
 return (x-cx)^2+(y-cy)^2<(Fields[t.to].radius-T.spaceHandoff)^2
end
-- Where a crossing ship goes next: the lane it's on, or the system space
-- (where a ship off to catch a cycler goes too).
function A.crossingTarget(game,r)
 local t=r and r.transit
 if t and t.space then return game:trafficNeighbour('space_'..t.space,r) end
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

-- Cycler legs online (src/npc_cycler.lua has the plan: fly out, merge,
-- ride, fly in). Out in the system space of the planet its plan has it
-- at, a ship flies the plan for real: round the planet's map onto the
-- hull's pass ahead of it, then along the pass speeding up as the hull
-- comes up behind, and crosses in once it's inside the bubble and within
-- T.cyclerBoardSpeed. Then the ship goes and the record rides on. Off at
-- the far end it flies round to the cycler stop and into the planet's
-- map. A ship still outside when its hull leaves books again from where
-- it is.
local function cyclerTarget(plan,i)
 for k=i,#plan do if plan[k].kind=='ride' then return plan[k],k end end
end
-- The cycler segment a record has out in this game's space, if any.
function A.cyclerHere(game,r)
 local plan=CT.of(r)
 if not plan or not game.space then return end
 local clock=game.universe.clock
 local s,i=CT.segment(plan,clock)
 if s.planet~=game.space.system then return end
 if s.kind=='ride' and (s.boarded or clock>=s.depart) then return end
 return s,i,plan
end
-- Where a record on a cycler leg is out in this game's space (nil while
-- it's aboard).
function A.cyclerSample(game,r,clock)
 local p=r and r.state=='transit' and r.transit and r.transit.kind=='cycler' and CT.point(r,clock)
 if p and not p.aboard and game.space and p.planet==game.space.system then return p end
end
-- The ride a record is on aboard this game's hull map (its station is
-- where it is), if any.
function A.cyclerAboard(game,r,clock)
 local plan=CT.of(r)
 if not plan or not Cyclers.isHull(game.fieldId) then return end
 clock=clock or game.universe.clock
 local s=CT.segment(plan,clock)
 if s.kind=='ride' and clock>=s.t0 and Cyclers.fieldId(s.loop,s.hull)==game.fieldId then return s end
end
function A.cyclerAboardSample(game,r,clock)
 if not (r and r.state=='transit' and r.transit and r.transit.kind=='cycler') then return end
 local s=A.cyclerAboard(game,r,clock)
 if not s then return end
 local x,y=L.position('station:'..game.fieldId,clock)
 return {x=x,y=y,vx=0,vy=0,heading=0,ride=s}
end
-- Along a way (src/npc_cycler.lua): at the next point, and at the last on
-- through it (into a map), or timed to get there at `due`, easing in.
local function followWay(e,s,x,y,speed,through,due,clock)
 local pts=s.pts
 if e.cyclerWaySeg~=s then
  -- first look at this stretch: aim at the end of the piece of the way the
  -- ship is on, not the way's first point. A ship woken partway along
  -- (the offline twin had it out there) would otherwise turn round and fly
  -- back to the start.
  local best,bd=3,math.huge
  for j=3,#pts-1,2 do
   local ax,ay,bx,by=pts[j-2],pts[j-1],pts[j],pts[j+1]
   local vx,vy=bx-ax,by-ay
   local t=math.max(0,math.min(1,((x-ax)*vx+(y-ay)*vy)/math.max(1e-9,vx*vx+vy*vy)))
   local d=(ax+vx*t-x)^2+(ay+vy*t-y)^2
   if d<bd then best,bd=j,d end
  end
  e.cyclerWaySeg,e.cyclerWay=s,best
 end
 local k=e.cyclerWay
 while k<#pts-1 and (pts[k]-x)^2+(pts[k+1]-y)^2<1500^2 do k=k+2 end
 e.cyclerWay=k
 local last=k>=#pts-1
 local tx,ty=pts[k],pts[k+1]
 if through and last then
  -- the stop on the map's edge: on through it, into the map
  local d=math.sqrt(tx*tx+ty*ty);tx,ty=tx/d*(d-3000),ty/d*(d-3000)
 end
 local dx,dy=tx-x,ty-y
 local d=math.sqrt(dx*dx+dy*dy)
 local v=speed
 if due then
  -- no sooner than it has to: the rest of the way in the time left
  local rest=d+CT.length(pts,k+2)
  v=math.min(speed,math.max(300,rest/math.max(1,due-clock)*1.1))
 end
 if last and not through then v=math.min(v,d*.5) end
 return d>1 and dx/d*v or 0,d>1 and dy/d*v or 0
end
-- Which way and how fast a ship on a cycler leg wants to go: along its
-- way out, then the merge (CT.mergePoint: where the plan has it and how
-- fast, pulled back to that when it's off), then with the hull until it's
-- aboard; or along its way in to the stop at the far end.
function A.cyclerSteer(game,e)
 local r=e.alifeRecord
 local s,i,plan=A.cyclerHere(game,r)
 if not s then return end
 local clock=game.universe.clock
 local x,y=e.body:getPosition()
 local speed=math.max(CT.flySpeed(r),e.npcCruise or 600)
 if s.kind=='fly' and s.home then return followWay(e,s,x,y,speed,true) end
 local ride,k=cyclerTarget(plan,i)
 local m=ride and plan[k-1] and plan[k-1].m
 if not m then return end
 if s.kind=='fly' then return followWay(e,s,x,y,speed,false,s.t1-T.cyclerFlySettle,clock) end
 if s.kind=='wait' then
  -- holding where it is until it's time to fly out (drifting back to
  -- the spot if pushed)
  local dx,dy=s.x-x,s.y-y
  local d=math.sqrt(dx*dx+dy*dy)
  if d<200 then return 0,0 end
  local v=math.min(speed,d*.5)
  return dx/d*v,dy/d*v
 end
 local tx,ty,tvx,tvy,cap
 if clock<m.ta then
  tx,ty,tvx,tvy=m.x,m.y,0,0
  cap=math.min(speed,math.sqrt((m.x-x)^2+(m.y-y)^2)*.5)
 elseif clock<m.tm then
  tx,ty,tvx,tvy=CT.mergePoint(m,clock)
  cap=T.cyclerBoardSpeed*.5
 else
  -- past the meet and not aboard yet: with the hull, closing in
  tx,ty,tvx,tvy=Cyclers.at(Cyclers.fieldId(m.loop,m.hull),clock)
  if not tx then return end
  cap=T.cyclerBoardSpeed*.5
 end
 local dx,dy=tx-x,ty-y
 local d=math.sqrt(dx*dx+dy*dy)
 local pull=math.min(cap,d*.8)
 return tvx+(d>1 and dx/d*pull or 0),tvy+(d>1 and dy/d*pull or 0)
end
-- Each check of a ship on a cycler leg: 'flying' (on its way),
-- 'boarded' (aboard its hull: the ship goes, the record rides on),
-- 'arrived' (into the planet's map at the far end) or 'gone' (its plan has
-- nothing for it in this space).
function A.cyclerCheck(game,e,r,clock)
 local plan=CT.of(r)
 if not plan or not game.space then return 'gone' end
 local s,i=CT.segment(plan,clock)
 if s.planet~=game.space.system or s.kind=='ride' and s.boarded then return 'gone' end
 local x,y=e.body:getPosition()
 if s.kind=='fly' and s.home then
  local R=Fields[s.planet].radius-T.spaceHandoff
  return x*x+y*y<R*R and 'arrived' or 'flying'
 end
 local ride,k=cyclerTarget(plan,i)
 if not ride then return 'gone' end
 if clock>=ride.depart then
  -- missed it: the soonest trip from here
  local name=CT.hullName(ride.loop,ride.hull)
  if not CT.replan(r,clock,x,y) then return 'gone' end
  Trace.note(r,clock,'cycler','missed '..name..', booked again')
  e.cyclerWaySeg=nil
  return 'flying'
 end
 local id=Cyclers.fieldId(ride.loop,ride.hull)
 if Cyclers.at(id,clock) then
  local hx,hy=Fields.bodyCenter(id,clock)
  if (x-hx)^2+(y-hy)^2<(Fields[id].radius-T.spaceHandoff)^2 and Cyclers.boardable(id,clock,e.body:getLinearVelocity()) then
   CT.boarded(plan,k,clock)
   Trace.note(r,clock,'cycler','boarded '..CT.hullName(ride.loop,ride.hull)..' at '..CT.name(ride.planet))
   return 'boarded'
  end
 end
 return 'flying'
end

shared.journeyPoint = journeyPoint

end
