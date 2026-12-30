-- Local offline travel: graph edges and elapsed time, never physics bodies.
local L = require('src.locations')
local Fields = require('src.fields')
local G = {}
local pi, cos, sin, sqrt, atan2 = math.pi, math.cos, math.sin, math.sqrt, math.atan2
local function endpoint(id) local k=L.get(id).kind;return k=='moon_gate' or k=='driver' end
-- Legs curve round the area's own body, which for a merged moon is not at
-- its map's middle (Fields.center). Measured from the middle, a leg round
-- Phobos was a straight line through it, on a circle round Mars.
local function center(graph) return Fields.center(graph.area) end
local function delta(a, b) return (b - a + pi) % (2 * pi) - pi end
-- Which way round the planet a leg goes is decided once, when it is first
-- drawn, and kept on the record (A.legTurn): the stations orbit, so the
-- shorter way can switch sides part-way along, and redrawing it each time
-- jumped the ship across the planet, offline and again on waking. Held to
-- that way unless the gap is small (the stop has just moved past it).
local function turned(d, turn)
 if turn and d*turn<0 and math.abs(d)>pi/2 then return d+turn*2*pi end
 return d
end
G.turned=turned
function G.turnOf(graph,edge,clock,origin)
 local x,y
 if origin then x,y=origin.x,origin.y else x,y=G.position(graph,edge.from,clock) end
 local xx,yy=G.position(graph,edge.to,clock)
 local cx,cy=center(graph)
 return delta(atan2(y-cy,x-cx),atan2(yy-cy,xx-cx))<0 and -1 or 1
end

function G.position(graph, id, clock)
 local n = assert(graph.nodes[id], 'unknown travel node ' .. tostring(id))
 return L.position(n.location, clock)
end

-- (all of it round 0, 0: G.point works from the body's centre)
function G.interpolate(x,y,xx,yy,progress,incoming,outgoing,way)
 -- The coarse route goes around the planet instead of cutting across it.
 local r, rr = sqrt(x*x+y*y), sqrt(xx*xx+yy*yy)
 local turn = progress
 -- Finish turning early: the final approach to a fixed gate is radial,
 -- rather than a spiral that reaches the boundary almost sideways.
 if outgoing then
  turn = 1 - (1-progress)^3
 elseif incoming then
  turn = progress^3
 end
 local a = atan2(y,x) + turned(delta(atan2(y,x), atan2(yy,xx)),way)*turn
 r = r + (rr-r)*progress
 return cos(a)*r, sin(a)*r
end

local function legOrigin(graph,edge,clock,origin)
 if origin then return origin.x,origin.y,false end
 local x,y=G.position(graph,edge.from,clock)
 return x,y,endpoint(edge.from)
end

function G.point(graph,edge,progress,clock,origin,way)
 local x,y,fromEnd=legOrigin(graph,edge,clock,origin)
 local xx,yy=G.position(graph,edge.to,clock)
 local cx,cy=center(graph)
 local px,py=G.interpolate(x-cx,y-cy,xx-cx,yy-cy,progress,fromEnd,endpoint(edge.to),way)
 return px+cx,py+cy
end

-- Out from (or in toward) the body of `area`.
function G.withSpread(x,y,progress,spread,area)
 local cx,cy=Fields.center(area)
 local dx,dy=x-cx,y-cy
 local radius=math.sqrt(dx*dx+dy*dy)
 if radius>0 then
  local across=(spread or 0)*math.sin(math.pi*progress)
  x,y=x+dx/radius*across,y+dy/radius*across
 end
 return x,y
end

-- Connectivity is authored in fields.lua; physical positions never add links.
-- Built graphs are kept per area until its navigation version changes:
-- route planning used to rebuild the area's graph on every call.
local built={}
function G.build(area)
 local f = assert(Fields[area], 'unknown area')
 local g=built[area]
 if g and g.version==f.navigationVersion then return g end
 g=G.fresh(area);built[area]=g
 return g
end
function G.fresh(area)
 local f = assert(Fields[area], 'unknown area')
 local graph = {area=area, version=f.navigationVersion, nodes={}, edges={}, destinations={}, order={}}
 for _,place in ipairs(L.list(area)) do
  graph.nodes[place.id]={location=place.id,links={},owner=place.owner,
   market=place.marketId,danger=place.danger,capacity=place.capacity}
  graph.order[#graph.order+1]=place.id
  graph.destinations[place.id]={place.id}
 end
 -- A station's extra access points (accessOf) are more ways to reach it:
 -- a route to the station may end, or start, at any of them.
 for _,place in ipairs(L.list(area)) do
  if place.accessOf and graph.destinations[place.accessOf] then
   table.insert(graph.destinations[place.accessOf],place.id)
  end
 end
 for _,pair in ipairs(f.travelLinks or {}) do
  local a,b=pair[1],pair[2]
  assert(graph.nodes[a] and graph.nodes[b], 'travel link has unknown endpoint')
  graph.edges[#graph.edges+1]={from=a,to=b}
  table.insert(graph.nodes[a].links,{from=a,to=b})
  table.insert(graph.nodes[b].links,{from=b,to=a})
 end
 return graph
end

-- Existing region connections: the two authored ends of a moon highway.
function G.transit(from,to,clock)
 local a,b=L.get(from),L.get(to)
 -- between two planets' cycler stops: the soonest trip on the cyclers
 -- from now (src/cyclers.lua), the wait for each departure included
 if a.cycler and b.cycler then
  if a.area==b.area then return nil end
  clock=clock or 0
  local trip=require('src.cyclers').trip(a.area,b.area,clock)
  if not trip then return nil end
  return {kind='cycler',from=a.area,to=b.area,fromId=a.id,toId=b.id,trip=trip,arrive=trip.arrive,duration=trip.arrive-clock,
   au=Fields.distance(a.area,b.area,clock)}
 end
 if a.kind=='driver' and b.kind=='driver' and a.area~=b.area then
  return {kind='driver',from=a.area,to=b.area,length=Fields.laneLength(Fields.distance(a.area,b.area,clock or 0))}
 end
 -- (a planet and its moons are one map on the nav mesh: no lanes or
 -- buoy-chain legs between them, Fields.oneMap)
 return nil
end

-- Shared inter-region itinerary: inside a planet's map straight over the
-- nav mesh, between planets the cyclers.
-- Planning a route walks every node's line of sight, and the economy asks
-- for every station pair each tick: that burst was a multi-second stall.
-- Answers are reused for a minute of game time (corridors rotate slowly),
-- and each caller gets its own copy to change.
local plans,plansAt={},nil
G.planned=0
local plan
function G.plan(source,target,clock,exact) return plan(source,target,clock,exact) end
-- A route a ship is about to fly, planned now rather than taken from the
-- cache: a cached answer can be up to 105 seconds old, and in that time the
-- buoys and stations have moved round, so the ship bent toward where a node
-- used to be (or took a node that's since fallen behind it). The cache stays
-- for the many what-if questions (economy, job feasibility); flying uses this.
function G.live(source,target,clock,exact) return plan(source,target,clock,exact,true) end
-- exact keeps physical endpoints (e.g. a particular home anchor); ordinary
-- trade destinations can still use any access point of the shared station.
-- (each answer keeps for 75 to 105 seconds, a different while for each pair:
-- when they were all dropped together every minute, the next step that
-- asked anything planned the whole map again at once. Now and then the
-- ones nobody has asked for since are swept out.)
local planTurn=0
-- With the background thread (src/worker.lua) an answer past 45 seconds old
-- is still given, and a fresh one asked of the thread to take its place:
-- pairs that are asked about again and again (the economy's, every minute)
-- are then never planned on the main thread after the first time.
local function navigationVersion(id)
 local place=L.byId[id];local f=place and Fields[place.area]
 return f and f.navigationVersion or 0
end
function G.versionOf(source,target) return navigationVersion(source)..':'..navigationVersion(target) end
local staleMap=false
function G.itinerary(source,target,clock,exact)
 clock=clock or 0
 if not plansAt or clock<plansAt then plans,plansAt={},clock end
 if clock-plansAt>300 then
  for k,entry in pairs(plans) do if clock>entry.fresh then plans[k]=nil end end
  plansAt=clock
 end
 local key=source..'|'..target..(exact and '|exact' or '')
 local entry=plans[key]
 if not entry or clock>entry.fresh or clock<entry.at then
  planTurn=(planTurn+7)%31
  entry={at=clock,soft=clock+45,fresh=clock+75+planTurn,path=plan(source,target,clock,exact) or false}
  plans[key]=entry
 elseif clock>entry.soft and not entry.asked and not staleMap then
  local Worker=require('src.worker')
  if Worker.active("route") then
   entry.asked=true
   local table_=plans
   Worker.ask('route',{source,target,clock,exact or false,G.versionOf(source,target)},function(path)
    -- (the thread's map isn't this one: plan here from now on)
    if path=='stale' then staleMap=true;return end
    if plans~=table_ then return end
    planTurn=(planTurn+7)%31
    plans[key]={at=clock,soft=clock+45,fresh=clock+75+planTurn,path=path}
   end)
  end
 end
 local hit=entry.path
 if not hit then return nil end
 local copy={};for i,id in ipairs(hit) do copy[i]=id end
 return copy
end
plan=function(source,target,clock,exact,live)
 local function sub(a,b) if live then return plan(a,b,clock,exact,true) end return G.itinerary(a,b,clock,exact) end
 G.planned=G.planned+1   -- (work done, for whoever is rationing it: src/economy.lua)
 local a,b=L.byId[source],L.byId[target]
 if not a or not b then return nil end
 if source==target then return {source} end
 local function join(left,right)
  if not left or not right then return end
  for _,id in ipairs(right) do left[#left+1]=id end
  return left
 end
 -- a planet and its moons in one map on the nav mesh: straight there
 -- (src/space_flight.lua flies it), no gates between
 if Fields.oneMap(a.area,b.area) then return {source,target} end
 -- and between two places of one such map that ships fly to over the
 -- mesh: straight there too, with no buoys to fly by on the way
 if a.area==b.area and G.meshPair(source,target) then return {source,target} end
 if a.area~=b.area then
  -- (a moon in its planet's map on the mesh leaves as the planet does: it
  -- flies straight to the planet's cycler stop, say, and on from there)
  local function open(area) local m=Fields.mapOf(area);return Fields.oneMap(area,m) and m or area end
  local aa,bb=open(a.area),open(b.area)
  -- Between planets: the cyclers, from one planet's cycler node to the
  -- other's (G.transit plans the trip itself when the ship gets there).
  -- Nobody flies to those nodes: the trip starts from the place before
  -- the first and ends at the place after the second (src/alife.lua).
  local Cy=require('src.cyclers')
  local fa,fb=Fields[aa].cyclerStopId,Fields[bb].cyclerStopId
  if fa and fb and not Cy.trip(aa,bb,clock or 0) then fa=nil end
  if fa and fb then
   -- (straight on the nav mesh, where the planet's map is open to it: no
   -- buoys or stops to fly by on the way; a planet in a map of its own
   -- still goes by its own graph to and from its cycler node)
   local left=Fields.merged(aa) and (source==fa and {fa} or {source,fa}) or sub(source,fa)
   local right=Fields.merged(bb) and (target==fb and {fb} or {fb,target}) or sub(fb,target)
   return join(left,right)
  end
  -- (Planet maps have no mass drivers now, so this finds none; it is the
  -- skeleton of the planet lanes, kept for a later non-cycler way between
  -- planets. Extra drivers share the interplanetary connection, but keep
  -- separate approaches and queues: each end by its local travel cost.)
  local function driver(area,node,outbound)
   local best,cost
   for _,id in ipairs(Fields[area].driverIds or {}) do
    local path=G.route(G.build(area),outbound and node or id,outbound and id or node,clock,nil,exact)
    if path and (not cost or path.duration<cost) then best,cost=id,path.duration end
   end
   return best
  end
  local from,to=driver(aa,source,true),driver(bb,target,false)
  if not from or not to then return end
  return join(sub(source,from),sub(to,target))
 end
 local path=G.route(G.build(a.area),source,target,clock,nil,exact)
 if not path then return end
 local route={source}
 for _,leg in ipairs(path.legs) do route[#route+1]=leg.edge.to end
 return route
end

function G.wreckPoint(w,clock)
 if w.worldPosition then return w.worldPosition.x,w.worldPosition.y end
 local graph=G.build(w.area)
 -- A wreck on the lane to a site keeps that lane's gate in its record, but
 -- the gate goes when the site closes: leave the wreck at the end that is
 -- still on the map instead of failing on the missing one.
 local from,to=graph.nodes[w.from],graph.nodes[w.to]
 if not (from and to) then
  local keep=from and w.from or to and w.to
  if keep then return G.position(graph,keep,clock) end
  return 0,0
 end
 return G.point(graph,{from=w.from,to=w.to},w.progress,clock)
end

local function lengthBetween(area,x,y,xx,yy,fromEnd,toEnd)
 local cx,cy=Fields.center(area)
 x,y,xx,yy=x-cx,y-cy,xx-cx,yy-cy
 if fromEnd or toEnd then
  -- Integrate speed along the polar curve without sampling NPC positions:
  -- remote simulation only needs a duration, not a flight-path pose.
  local r,rr=sqrt(x*x+y*y),sqrt(xx*xx+yy*yy)
  local angle=delta(atan2(y,x),atan2(yy,xx))
  local length=0
  for i=1,64 do
   local p=(i-.5)/64
   local turnRate=3*(toEnd and (1-p)^2 or p^2)
   length=length+sqrt((rr-r)^2+((r+(rr-r)*p)*angle*turnRate)^2)/64
  end
  return length
 end
 local r,rr=sqrt(x*x+y*y),sqrt(xx*xx+yy*yy)
 local arc=delta(atan2(y,x),atan2(yy,xx))*(r+rr)/2
 return sqrt((rr-r)^2+arc^2)
end
G.lengthBetween=lengthBetween

function G.length(graph,edge,clock,origin)
 local x,y,fromEnd=legOrigin(graph,edge,clock,origin)
 local xx,yy=G.position(graph,edge.to,clock)
 return lengthBetween(graph.area,x,y,xx,yy,fromEnd,endpoint(edge.to))
end

-- Where everything in an area is at one instant, worked out once and shared
-- by every route planned there at that instant. A plan asks where each node
-- is for every node it passes, and a burst of plans (the economy's pairs, a
-- trader weighing jobs) all ask at the same clock: placing every node again
-- for each was most of what planning cost. Neighbours, corridor attachments
-- and leg lengths are filled in as they're first asked for.
local function snapshot(graph,clock)
 local s=graph.snap
 if s and s.clock==clock then return s end
 s={clock=clock,x={},y={},angle={},centre={},neighbours={},length={}}
 local cx,cy=center(graph)
 for _,id in ipairs(graph.order) do
  local x,y=G.position(graph,id,clock)
  s.x[id],s.y[id]=x,y
  x,y=x-cx,y-cy
  s.angle[id]=atan2(y,x)
  s.centre[id]=x*x+y*y<(Fields[graph.area].radius*.1)^2
 end
 if not graph.ends then
  -- (what kind of node each is never changes while the graph stands)
  graph.ends,graph.ladder={},{}
  for _,id in ipairs(graph.order) do graph.ends[id]=endpoint(id) end
  for _,a in ipairs(Fields[graph.area].ladderIds or {}) do graph.ladder[a]=true end
 end
 graph.snap=s
 return s
end
local function legLength(graph,s,edge)
 local from=s.length[edge.from];if not from then from={};s.length[edge.from]=from end
 local n=from[edge.to]
 if not n then
  n=lengthBetween(graph.area,s.x[edge.from],s.y[edge.from],s.x[edge.to],s.y[edge.to],graph.ends[edge.from],graph.ends[edge.to])
  from[edge.to]=n
 end
 return n
end

-- Recover progress on the ship's existing journey, without changing topology.
function G.project(graph,edge,x,y,clock,origin,way)
 local ax,ay,fromEnd=legOrigin(graph,edge,clock,origin)
 local bx,by=G.position(graph,edge.to,clock)
 local cx,cy=center(graph)
 ax,ay,bx,by,x,y=ax-cx,ay-cy,bx-cx,by-cy,x-cx,y-cy
 local radial=fromEnd or endpoint(edge.to)
 local angle=turned(delta(atan2(ay,ax),atan2(by,bx)),way)
 local p
 local ar,br=sqrt(ax*ax+ay*ay),sqrt(bx*bx+by*by)
 if radial and math.abs(br-ar)>1 then
  p=(sqrt(x*x+y*y)-ar)/(br-ar)
 elseif math.abs(angle)>.001 then
  p=turned(delta(atan2(ay,ax),atan2(y,x)),way)/angle
 else
  local dx,dy=bx-ax,by-ay
  p=((x-ax)*dx+(y-ay)*dy)/math.max(dx*dx+dy*dy,1)
 end
 return math.max(0,math.min(1,p))
end

-- Line of sight: besides its authored links, a node can fly straight to any
-- other node whose bearing (where both are now) is within T.directLinkAngle.
-- Flights follow the planet's curve, so they never cross it. Gates and mass
-- drivers are endpoints: a ship may leave or arrive by one from any node in
-- sight of it (plus its authored approaches), but never passes through one
-- on the way somewhere else (G.route). Ladder anchors never link to each
-- other (the cables run between them).
-- Endpoints used to join the corridor at only their single nearest node, so
-- every route in or out was forced through that one buoy or station even
-- when it lay behind the ship: it flew out to it and doubled back.
-- (the list is shared between plans at the same instant: read it, don't change it)
function G.neighbours(graph,id,clock)
 local s=snapshot(graph,clock)
 local result=s.neighbours[id]
 if result then return result end
 local links=graph.nodes[id].links
 local T=require('src.tuning')
 local ladder,ends=graph.ladder,graph.ends
 local angle=s.angle[id]
 local seen={}
 result={}
 for _,edge in ipairs(links) do result[#result+1]=edge;seen[edge.to]=true end
 for _,other in ipairs(graph.order) do
  if other~=id and not seen[other] and not (ladder[id] and ladder[other]) then
   -- (a place at the centre, a little moon's surface station, has no real
   -- bearing: a straight line from or to it never wraps round the planet,
   -- so it is in sight of everything. Judged by bearing, Phobos and Deimos
   -- buoys flew round another buoy to reach their station.)
   if math.abs(delta(angle,s.angle[other]))<=T.directLinkAngle or s.centre[id] or s.centre[other] then
    result[#result+1]={from=id,to=other,direct=true}
   end
  end
 end
 s.neighbours[id]=result
 return result
end

-- Whether a leg between two places is flown over the system nav mesh
-- (src/space_flight.lua SF.way): both in one planet's map open to it, and
-- neither a mass driver, a cycler stop or gate, a cloud city or the
-- Heaven-Ladder's anchors in the planet's pull, which keep their own ways.
local function meshPlace(p)
 return p and p.kind~='driver' and p.kind~='moon_gate' and not p.cycler and not p.radial
  and not (p.motion and p.motion.type=='cloud')
end
function G.meshPair(from,to)
 local a,b=L.byId[from],L.byId[to]
 if not (meshPlace(a) and meshPlace(b)) then return end
 local SF=require('src.space_flight')
 local planet=SF.meshPlanet(a.area)
 if planet and planet==SF.meshPlanet(b.area) then return planet end
end
-- How long a leg over the mesh takes at speed, leaving at clock: the mesh's
-- flying time for a plain ship at its cruise, scaled to the speed. Kept per
-- pair for T.navPlanKeep s of game time (the stations move slowly on their
-- orbits), so the many what-if plans (the economy's, upkeep's) cost one
-- search per pair, not one per question.
local meshTimes,meshTimesAt={},nil
function G.meshTime(from,to,clock,speed)
 local planet=G.meshPair(from,to)
 if not planet then return end
 clock=clock or 0
 local T=require('src.tuning')
 if not meshTimesAt or clock<meshTimesAt or clock-meshTimesAt>T.navPlanKeep then meshTimes,meshTimesAt={},clock end
 local key=from..'>'..to
 local t=meshTimes[key]
 if not t then
  local SF,SN=require('src.space_flight'),require('src.space_nav')
  local ax,ay=L.position(from,clock)
  local bx,by=L.position(to,clock)
  local w=SF.way(planet,ax,ay,bx,by,nil,nil,clock)
  -- (no way on the mesh: straight, at cruise)
  t=w and w.time*SN.profile(nil).cruise or sqrt((bx-ax)^2+(by-ay)^2)
  meshTimes[key]=t
 end
 return t/(speed or 600)
end

local function searchRoute(graph,from,to,clock,speed,exact,nearest)
 assert(speed==nil or speed>0,'travel speed must be positive')
 local starts=graph.destinations[from]
 local goals=nearest and to or graph.destinations[to]
 if exact and starts and goals then starts,goals={from},{to} end
 if not starts or not goals then return nil,'destination is outside this local graph' end
 -- In a map open to the nav mesh the travel graph asks the mesh: one
 -- leg straight there, as long as the mesh says (the nearest of several
 -- goals, for a range estimate).
 if G.meshPair(starts[1],goals[1]) then
  local best,bs,bg
  for _,a in ipairs(starts) do for _,b in ipairs(goals) do
   local d=G.meshTime(a,b,clock,speed)
   if d and (not best or d<best) then best,bs,bg=d,a,b end
  end end
  if best then
   if nearest then return best end
   local leg=bs~=bg and {{edge={from=bs,to=bg,direct=true},duration=best}} or {}
   return {from=from,to=to,start=bs,finish=bg,legs=leg,duration=best,plannedAt=clock}
  end
 end
 local s=snapshot(graph,clock)
 local ends=graph.ends
 local through=false
 ::search::
 local dist,prev,done={}, {}, {}
 for _,id in ipairs(starts) do dist[id]=0 end
 local goalSet={}; for _,id in ipairs(goals) do goalSet[id]=true end
 local finish
 while true do
  local best, cost=nil,math.huge
  for _,id in ipairs(graph.order) do
   if not done[id] and dist[id] and dist[id]<cost then best,cost=id,dist[id] end
  end
  if not best then
   -- Two opposite buoys and nothing else (Neptune, Pluto) can only reach each
   -- other round by the mass driver: let an endpoint be passed only then.
   if not through then through=true;goto search end
   return nil,'no route'
  end
  if goalSet[best] then finish=best; break end
  done[best]=true
  for _,edge in ipairs(G.neighbours(graph,best,clock)) do
   -- Gates and drivers are endpoints, never shortcuts between other nodes.
   -- and drill sites are places to work, not waypoints to fly by (nor are
   -- forward bases and deadspace gates out in a system space: places to go,
   -- not a way round)
   if (through or not (ends[edge.to] or L.get(edge.to).kind=='mining_site' or L.get(edge.to).sat or L.get(edge.to).gate) or goalSet[edge.to])
    -- the Heaven-Ladder's anchors sit in the planet's pull: only ships
    -- bound for the ladder go there, never as a shortcut across Mars
    and (not L.get(edge.to).radial or goalSet[edge.to]) then
    local nextCost=cost+legLength(graph,s,edge)/(speed or 600)
    if not dist[edge.to] or nextCost<dist[edge.to] then
     dist[edge.to]=nextCost
     if not nearest then prev[edge.to]={edge=edge,duration=nextCost-cost} end
    end
   end
  end
 end
 if nearest then return dist[finish] end
 local legs,at={},finish
 while prev[at] do table.insert(legs,1,prev[at]); at=prev[at].edge.from end
 return {from=from,to=to,start=at,finish=finish,legs=legs,duration=dist[finish],plannedAt=clock,through=through or nil}
end

function G.route(graph,from,to,clock,speed,exact)
 return searchRoute(graph,from,to,clock,speed,exact)
end

-- A single search to the first reachable destination, for range estimates.
function G.nearestDuration(graph,from,destinations,clock,speed)
 local goals={}
 for _,to in ipairs(destinations) do
  for _,id in ipairs(graph.destinations[to] or {}) do goals[#goals+1]=id end
 end
 if #goals==0 then return end
 return searchRoute(graph,from,goals,clock,speed,false,true)
end

local function samplePoint(graph,route,elapsed,clock)
 elapsed=math.max(0,elapsed)
 for _,leg in ipairs(route.legs) do
  if elapsed<leg.duration then
   local p=elapsed/leg.duration
   local x,y=G.point(graph,leg.edge,p,clock)
   return x,y,false,leg.edge,p
  end
  elapsed=elapsed-leg.duration
 end
 local x,y=G.position(graph,route.finish,clock)
 return x,y,true,nil,1
end

function G.sample(graph,route,elapsed,clock)
 local x,y,arrived,edge,p=samplePoint(graph,route,elapsed,clock)
 local xx,yy=samplePoint(graph,route,elapsed+.02,clock+.02)
 local vx,vy=(xx-x)/.02,(yy-y)/.02
 return {x=x,y=y,heading=atan2(vy,vx),vx=vx,vy=vy,arrived=arrived,edge=edge,progress=p}
end

return G
