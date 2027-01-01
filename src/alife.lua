-- Persistent station traders and planet/moon itineraries. Records own identity; bodies
-- are temporary representations. Remote travel advances timers, never positions.
local Fields = require('src.fields')
local L = require('src.locations')
local Graph = require('src.travelgraph')
local Ship = require('src.ship')
local Stats = require('src.stats')
local data = require('src.data')
local T = require('src.tuning')
local Cyclers = require('src.cyclers')
local CT = require('src.npc_cycler')
local Trace = require('src.alife_trace')
local Hold = require('src.inventory.hold')
local copy = require('src.persistence').copy
local Tasks=require('src.tasks')
local Transport=require('src.transport')
require('src.passengers')   -- registers the passenger task kind
local Security=require('src.security')
local Piracy=require("src.piracy")
local Repairs=require('src.npc_repair')
local Supplies=require('src.supplies')
local Encounters=require('src.encounters')
local Upkeep=require('src.upkeep')
local Fuel=require('src.reactor_fuel')
local Mining=require('src.mining')
local Salvager=require('src.salvager')
require('src.sat_jobs') -- satellite refuel and launch work on the task board
require('src.offline_loot') -- register recovery targets/operations before any job requests them
local Population=require('src.population')
local Homes=require('src.npc_home')
local Reconcile=require('src.world_reconcile')
local NPC=require('src.npc')
local A = {}
-- Each NPC keeps its own small offset from the shared track, so two ships on
-- the same leg at the same time (or holding at the same buoy) aren't drawn on
-- top of each other on the map, and don't wake up inside each other.
function A.spread(r)
 local id=tostring(r.id or '')
 local n=tonumber(id:match('%d+$')) or 0
 for i=1,#id do n=n+id:byte(i)*i*7 end
 -- the golden angle: consecutive ids land far apart round the circle
 local a=n*2.399963;local d=T.npcSpread*(.4+.6*((n*.618034)%1))
 return math.cos(a)*d,math.sin(a)*d
end
local graphs = {}
local function graph(area)
 if not graphs[area] or graphs[area].version~=Fields[area].navigationVersion then graphs[area]=Graph.build(area) end
 return graphs[area]
end
local function edge(r)
 return {from=r.route[(r.index-2)%#r.route+1],to=r.route[r.index]}
end
-- Fuel shifts the leg clock only when the record advances. Between updates,
-- an unpowered ship must not be drawn ahead of where it will be pulled back.
local function legClock(r,clock)
 if (r.fuelStatus=='stranded' or r.fuelStatus=='empty') and r.fuelClock then return math.min(clock,r.fuelClock) end
 return clock
end
A.legClock=legClock
local function progress(r,clock)
 if r.encounter then return r.encounter.progress end
 clock=legClock(r,clock)
 return math.max(0,math.min(1,(clock-r.depart)/math.max(.01,r.arrive-r.depart)))
end
-- Recheck a transit buoy at departure. Orbiting nodes may have moved
-- substantially since a multi-region itinerary was drawn up.
-- How fast a record flies a leg in its area: its speed, slowed by the rock
-- along the way (src/rock_pace.lua), as its ship is when woken.
local function legSpeed(r,leg,clock,area)
 area=area or r.area
 local a,b=L.byId[leg.from],L.byId[leg.to]
 if not T.rockPaceOn or not (area and a and b and a.area==area and b.area==area) then return r.speed end
 local ax,ay=L.position(leg.from,clock);local bx,by=L.position(leg.to,clock)
 return require('src.rock_pace').leg(area,r.ship,r.speed,ax,ay,bx,by)
end
A.legSpeed=legSpeed
local function bypassBuoy(r,index,clock)
 local route=r.route
 if not route or index<2 or index~=#route-1 or r.service or r.encounter then return false end
 local from,via,to=L.get(route[index-1]),L.get(route[index]),L.get(route[index+1])
 if via.kind~='buoy' or from.area~=via.area or to.area~=via.area or from.id==to.id
  or (r.task and (r.task.source==via.id or r.task.target==via.id))
  or to.kind~='station' or not NPC.docksAt(r,to.id) then return false end
 local g=graph(via.area)
 local onward={from=via.id,to=to.id}
 local viaLength=Graph.length(g,{from=from.id,to=via.id},clock)+Graph.length(g,onward,clock)
 for _,link in ipairs(Graph.neighbours(g,from.id,clock)) do
  if link.to==to.id and Graph.length(g,link,clock)<viaLength*.9 then
   r.route={unpack(route)}
   table.remove(r.route,index)
   return true
  end
 end
 return false
end
local function driverEntry(r,origin,area,clock)
 local ax,ay=Fields.orbitPos(area,clock);local bx,by=Fields.orbitPos(origin,clock)
 local b=math.atan2(by-ay,bx-ax)
 local edge=(Fields[area].radius or 10000)+T.npcArrivalBeyondEdge
 -- side by side across the bearing, not all on one line
 -- (by id: many NPCs have no spread of their own, and they all came in
 -- on one spot, inside each other)
 local id=tostring(r.id or '');local n=tonumber(id:match('%d+$')) or 0
 for i=1,#id do n=n+id:byte(i)*i*7 end
 local across=(((n*.618034)%1)*2-1)*T.npcArrivalWidth/2
 local depth=((n*.414214)%1)*T.npcArrivalWidth/2
 edge=edge+depth
 local ex,ey=math.cos(b)*edge-math.sin(b)*across,math.sin(b)*edge+math.cos(b)*across
 return ex,ey,b
end

-- An inbound shot enters on the origin planet's bearing. The destination
-- driver identifies the connection, but is physically elsewhere on this map.
local function arrivalLeg(r,leg)
 local a=r and r.arrivalLeg
 if not a or r.state~='travel' then return end
 local from=leg and leg.from or r.route[(r.index-2)%#r.route+1]
 local to=leg and leg.to or r.route[r.index]
 if a.from==from and a.to==to then return a end
end
A.arrivalLeg=arrivalLeg
local function flyFromEntry(r,x,y,clock)
 local i=r.index
 local goal=i
 while goal<#r.route and L.get(r.route[goal]).kind=='buoy' do
  local id=r.route[goal]
  if r.service or r.task and (r.task.source==id or r.task.target==id)
   or r.action and r.action.target and r.action.target.id==id then break end
  goal=goal+1
 end
 local dest=L.get(r.route[goal])
 if goal>i and dest.area==r.area and dest.kind=='station' and NPC.docksAt(r,dest.id) then
  local tx,ty=L.position(dest.id,clock)
  local bx,by=L.position(r.route[i],clock)
  local via=Graph.lengthBetween(r.area,x,y,bx,by)
  for j=i+1,goal do via=via+Graph.length(graph(r.area),{from=r.route[j-1],to=r.route[j]},clock) end
  if Graph.lengthBetween(r.area,x,y,tx,ty)<via then
   r.route={unpack(r.route)}
   for _=i,goal-1 do table.remove(r.route,i) end
  end
 end
 local leg=edge(r)
 local tx,ty=L.position(leg.to,clock)
 local sx,sy=A.spread(r)
 r.arrivalLeg={from=leg.from,to=leg.to,x=x-sx,y=y-sy}
 r.offset=nil
 r.depart=clock
 local kind=L.get(leg.to).kind
 local distance=Graph.lengthBetween(r.area,x,y,tx,ty,false,kind=="moon_gate" or kind=="driver")
 r.arrive=clock+math.max(.1,distance/r.speed)
end

-- A forward base on the ship's route or under it was lost (out of fuel, or
-- shot down) and its node went with it. Sat.syncNodes sends home the ships
-- it sees then, but not one mid-lane, or one whose base had no node in the
-- space: those found the missing node later and crashed. Back to its
-- planet's trade station, its job dropped. True if it was sent home.
local function goneBase(r,clock)
 local function gone(id) return type(id)=='string' and id:find('/base/',1,true) and not L.byId[id] end
 local stale=gone(r.node)
 for _,id in ipairs(r.route or {}) do if gone(id) then stale=true;break end end
 if not stale then return false end
 if r.task then Tasks.release(Supplies.universe,r,'forward base gone',clock) end
 local home=L.station(r.area,'trade') or (L.stations(r.area) or {})[1]
 if not home then return false end
 r.node,r.route,r.index,r.action,r.state,r.transit,r.service=home,{home},1,nil,'idle',nil,nil
 return true
end
A.goneBase=goneBase

local function start(r,clock,index,entryX,entryY)
 require('src.crew_fatigue').settle(r,clock)
 r.arrivalLeg,r.driverArrival,r.cyclerHold,r.legTurn=nil,nil,nil,nil
 r.navWay=nil
 r.waitingBerth=nil;r.dockBerth=nil;r.dockPlaced=nil
 r.dockSupplies=nil
 r.nextDecisionAt=nil
 if r.state~='transit' then bypassBuoy(r,index,clock) end
 r.index=index; r.depart=clock
 local leg=edge(r)
 if goneBase(r,clock) then return end
 local from,to=L.get(leg.from),L.get(leg.to)
 local inbound=r.state=='transit' and r.transit and r.transit.kind=='driver' and r.transit.to==to.area and r.transit
 if from.area~=to.area and not Fields.oneMap(from.area,to.area) then
  local lane=Graph.transit(leg.from,leg.to,clock)
  if not lane then
   -- Two nodes in different regions with no direct lane between them (a
   -- one-way route wrapping round to its start, say). Route there properly
   -- through the gates and drivers instead of crashing.
   local path=Graph.live(leg.from,leg.to,clock)
   assert(path and #path>1,'invalid inter-region journey '..tostring(leg.from)..' -> '..tostring(leg.to))
   print(('A-Life: %s rerouted %s -> %s'):format(tostring(r.id),leg.from,leg.to))
   r.route=path;r.onRoundTrip=nil;r.tripRoute=nil
   return start(r,clock,2)
  end
  r.state='transit'; r.area=nil; r.transit=lane
  lane.speed=lane.kind=='driver' and T.laneFlow or r.speed
  -- (a cycler trip gets in when its plan says, waits and all:
  -- src/npc_cycler.lua)
  if lane.kind=='cycler' then
   -- (from the place the ship was at before the planet's cycler node, to
   -- the place after the far one: nobody flies to the nodes themselves)
   if r.cyclerFrom and L.byId[r.cyclerFrom] then lane.fromId=r.cyclerFrom end
   if entryX then lane.fromX,lane.fromY=entryX,entryY end
   local after=r.route[(index%#r.route)+1]
   local p=after and L.byId[after]
   if p and not p.cycler and Fields.oneMap(p.area,lane.to) then lane.toId=after end
   CT.start(r,lane,clock,r.cyclerPick);r.cyclerPick=nil;r.cyclerFrom=nil
  else r.arrive=clock+lane.length/lane.speed end
 else
  -- just off a mass driver's lane: wakes come in along its rail (below)
  r.driverArrival=(inbound and from.kind=='driver') and clock or nil
  r.state='travel'; r.area=to.area; r.transit=nil
  r.navWay=nil
  r.cyclerFrom=nil
  -- in a map open to the nav mesh (src/space_flight.lua): the mesh's way round
  -- the planet and its moons, its time the leg's (src/space_flight.lua)
  local SF=require('src.space_flight')
  if to.cycler and not from.cycler then
   -- On to the cyclers: the trip itself flies the ship from here to its
   -- hull (src/npc_cycler.lua), so this leg to the planet's cycler node
   -- takes no time and goes nowhere.
   r.cyclerFrom=leg.from
   r.arrive=clock
   r.offset,r.pose,r.docking,r.savedOnline=nil,nil,nil,nil
   if r.state=='travel' then require('src.queue').leg(r) else r.queue=nil end
   r.driverState,r.cityExit=nil,nil
   return
  end
  if from.cycler and not to.cycler then
   -- Off the cyclers: the trip flew the ship to (or toward) the place
   -- after the far node; on from wherever it is.
   local ex,ey=entryX,entryY
   if not ex then ex,ey=L.position(leg.to,clock) end
   r.offset,r.pose,r.docking,r.savedOnline=nil,nil,nil,nil
   flyFromEntry(r,ex,ey,clock)
   if r.state=='travel' then require('src.queue').leg(r) else r.queue=nil end
   r.driverState,r.cityExit=nil,nil
   return
  end
  local planet=not r.driverArrival and from.kind~='driver' and to.kind~='driver' and not (from.motion and from.motion.type=='cloud') and not (to.motion and to.motion.type=='cloud') and SF.meshPlanet(to.area)
  local way
  if planet then
   local ax,ay=L.position(leg.from,clock)
   -- (off a station, from just clear of it: a way from its middle had a
   -- ship woken partway out of Providence's big wheel inside its rings)
   if from.kind=='station' then ax,ay=CT.fromAt({fromId=leg.from},clock) end
   local bx,by=L.position(leg.to,clock)
   -- (searched on the route thread, B-095: with one, the leg is timed
   -- the old way below for now, and takes the way and its time when the
   -- answer comes, if it's still on this leg)
   local inline,wait=true,{from=leg.from,to=leg.to,depart=r.depart}
   SF.waiting[r]=nil
   SF.wayAsync(planet,ax,ay,bx,by,r,leg.to,clock,function(w)
    if inline then way=w or false;return end
    if SF.waiting[r]~=wait then return end
    SF.waiting[r]=nil
    if not w or r.state~='travel' or r.depart~=wait.depart or r.navWay then return end
    w.from,w.to=wait.from,wait.to
    r.navWay=w
    r.arrive=wait.depart+w.time
    -- (its turn at the chokepoint rebooked for the new time: a booking
    -- replaces the ship's own old one)
    require('src.queue').leg(r)
   end)
   inline=false
   if way==nil then SF.waiting[r]=wait end
  end
  if way then
   way.from,way.to=leg.from,leg.to
   r.navWay=way
   r.arrive=clock+way.time
  elseif from.area~=to.area then
   -- (between a planet and its moon with no way on the mesh: straight)
   local ax,ay=L.position(leg.from,clock)
   local bx,by=L.position(leg.to,clock)
   r.arrive=clock+math.max(.1,math.sqrt((bx-ax)^2+(by-ay)^2)/r.speed)
  else
  r.arrive=clock+math.max(.1,Graph.length(graph(r.area),leg,clock)/legSpeed(r,leg,clock))
  end
 end
 r.offset,r.pose,r.docking,r.savedOnline=nil,nil,nil,nil
 if r.driverArrival then
  local ex,ey=entryX,entryY
  if not ex then ex,ey=driverEntry(r,inbound.from,to.area,clock) end
  flyFromEntry(r,ex,ey,clock)
 end
 if r.state=='travel' then require('src.queue').leg(r) else r.queue=nil end
 r.driverState,r.cityExit=nil,nil
end

-- With the destination loaded, the final coast is visible outside its boundary.
-- Join the following local leg at the sampled position and preserve its ETA.
local function takeLocalApproach(game,r,clock,px,py)
 local t=r.transit
 if not px or r.state~='transit' or not t or t.to~=game.fieldId then return end
 local remaining=r.arrive-clock
 if remaining<=0 then return end
 local speed=t.kind=='driver' and NPC.cruise(r.ship) or r.speed
 local x,y,b
 if t.kind=='driver' then
  x,y,b=driverEntry(r,t.from,t.to,r.arrive)
 else
  x,y,b=L.position(r.route[r.index],clock)
 end
 x,y=x+math.cos(b)*speed*remaining,y+math.sin(b)*speed*remaining
 if (x-px)^2+(y-py)^2>T.alifeNear^2 then return end
 local nextIndex=r.index%#r.route+1
 if not require('src.fields').holds(game,L.get(r.route[nextIndex]).area) or game:trafficNeighbour("lane",r) then return end
 start(r,clock,nextIndex,x,y)
 if not r.arrivalLeg then
  r.arrive=r.arrive+remaining
  local bx,by=L.position(edge(r).from,clock)
  local sx,sy=A.spread(r)
  r.offset={x=x-bx-sx,y=y-by-sy,progress=0}
 end
 return {x=x,y=y,a=b+math.pi,vx=-math.cos(b)*speed,vy=-math.sin(b)*speed,w=0}
end
A.start=start
Upkeep.install({start=start,graph=graph})
NPC.install({start=start,graph=graph})

local function roundTrip(home,to,clock,homeStation)
 local a,b=homeStation or L.station(home,'trade'),L.station(to,'trade')
 if not a or not b then return end
 local out,back=home..'/to_'..to,to..'/to_'..home
 if not L.byId[out] or not L.byId[back] then return end
 local route={a}
 local function walk(area,from,dest)
  local path=Graph.route(graph(area),from,dest,clock)
  if not path then return false end
  for _,leg in ipairs(path.legs) do route[#route+1]=leg.edge.to end
  return true
 end
 if not walk(home,a,out) then return end
 route[#route+1]=back
 if not walk(to,back,b) or not walk(to,b,back) then return end
 route[#route+1]=out
 if not walk(home,out,a) then return end
 table.remove(route) -- The home station is already the first node of the loop.
 return route
end
A.roundTrip=roundTrip

local function neighbours(area)
 local result={}
 local moon=Fields.moons[area]
 if moon and L.station(moon.parent,'trade') then result[#result+1]=moon.parent end
 for _,id in ipairs(Fields.moonsOf(area)) do
  if L.station(id,'trade') then result[#result+1]=id end
 end
 return result
end

function A.createTrader(game,area,i,group)
 local u,f=game.universe,Fields[area]
 local def=data.npcProfiles.hauler; local hull=data.hulls[def.hull]
 local id=require('src.clones').nextId(game)
 local loadout=copy(def.loadout or hull.loadout)
 local stats=Stats.compute(hull,loadout)
 local r={id=id,area=area,home=area,aiProfile='hauler',
  route=copy(f.traderRoute),
  spread=(love.math.random()*2-1)*T.alifeSpread,
  ship={hull=def.hull,loadout=loadout,cargo=copy(def.cargo or {}),armor=stats.armor}}
 if game.arrivalShip then r.ship=copy(game.arrivalShip) end
 r.speed=NPC.travelSpeed(r.ship)
 require('src.npc_templates').apply(r,group or 'hauler',area)
 require('src.personality').ensure(r)
 Homes.choose(u,r)
 -- Every trader works the dispatch board (transport jobs to other regions,
 -- and Mars's ore runs from Phobos and Deimos). The old fixed local circuit
 -- is only the route it starts docked on.
 r.taskWorker=true
 start(r,u.clock,i%#r.route+1)
 u.npcs[id]=r
 return r
end

local function N_beginDocked(r,station,clock,u)
 NPC.beginDocked(r,station,clock,u,0)
end
function A.seed(game)
 local u=game.universe
 require('src.supplies').universe=u
 require('src.queue').universe=u
 CT.universe=u
 u.npcs=u.npcs or {}; u.npcAreas=u.npcAreas or {}; u.nextNpcId=u.nextNpcId or 0
 Reconcile.prepare(game,start)
 -- All populations exist before visiting their regions. Do not refill departed
 -- or dead traders when an area is loaded.
 -- The fleet is a fixed size (T.fleet, src/arbiter.lua): a new world starts
 -- with every area's share, and a save from before (or from a smaller
 -- T.fleet) is topped up to it once. After that, losses are replaced by
 -- arrivals buying ships off the lots, as before.
 u.fleetSeeded=u.fleetSeeded or {}
 -- Count an area's haulers by home, not by where they are now: free agents
 -- roam, and counting only those present topped every area back up on each
 -- load while its own ships were away (the fleet grew by ~100 per load).
 local function count(area)
  local n=0
  for _,r in pairs(u.npcs) do
   if r.populationGroup=='hauler' and r.home==area and r.state~='dead' and r.state~='escaped' then n=n+1 end
  end
  return n
 end
 for _,area in ipairs(Fields.list) do
  local f=Fields[area]
  local fresh=f.alifeTraders and L.station(area,'trade') and not u.npcAreas[area]
  local topUp=f.alifeTraders and L.station(area,'trade') and not f.instance and not f.transit and (u.fleetSeeded[area] or 0)<T.fleet.hauler
  if fresh or topUp then
   local want=f.alifeTraders+require('src.arbiter').extraTraders(area)
   local from=fresh and 1 or count(area)+1
   u.npcAreas[area]=true;u.fleetSeeded[area]=T.fleet.hauler
   for i=from,want do
    -- a hull and fit picked the way an arrival's is, not every one a Mule
    local ship,policy=require('src.npc_ship_supply').seed(u,area,'hauler')
    game.arrivalShip=ship
    local r=A.createTrader(game,area,i)
    game.arrivalShip=nil
    require('src.npc_ship_supply').settle(r,policy)
    local elapsed=(r.arrive-r.depart)*i/(want+1)
    r.depart,r.arrive=r.depart-elapsed,r.arrive-elapsed
    if r.taskWorker then -- start docked, where work is handed out
     -- At its home station if that has a place for the hull, else at any
     -- station here that does (not just the trade ones: the belt has one,
     -- Ceres Dock, and every hauler in the belt started there, overfilling
     -- it). With no place anywhere it stays out on the leg it was started
     -- on, flying, rather than waiting outside a full station.
     local Room=require('src.dock_room')
     local stations=L.stations(area)
     local station
     if r.homeStation and L.byId[r.homeStation] and L.byId[r.homeStation].area==area
      and NPC.docksAt(r,r.homeStation,u) and Room.room(u,r,r.homeStation) then station=r.homeStation end
     for k=0,#stations-1 do
      if station then break end
      local s=stations[(i-1+k)%#stations+1]
      if NPC.docksAt(r,s,u) and Room.room(u,r,s) then station=s end
     end
     if station then
      r.onRoundTrip=nil;r.tripDestination=nil;r.tripRoute=nil
      r.route={station,station};r.index=1;r.node=station
      r.offset,r.pose=nil,nil
      N_beginDocked(r,station,u.clock,u)
      r.untilTime=u.clock+i*2
     end
    end
   end
  end
 end
 -- Every trader works the task board, joining it at its next docking stop
 -- (a round trip under way finishes first).
 for _,r in pairs(u.npcs) do
  if r.mobile and not r.piracy then r.taskWorker=true end
 end
 -- Records without a home take the area they start in (new seeds too), and
 -- every T.alifeMoonEvery-th gets a moon itinerary from a home docking stop.
 local legacy={}
 for _,r in pairs(u.npcs) do
  if not r.home then r.home=r.area; legacy[#legacy+1]=r end
 end
 table.sort(legacy,function(a,b) return a.id<b.id end)
 for i,r in ipairs(legacy) do
  local destinations=neighbours(r.home)
  if i%T.alifeMoonEvery==0 and #destinations>0 then
   r.tripDestination=destinations[(i/T.alifeMoonEvery-1)%#destinations+1]
   r.tripRoute=roundTrip(r.home,r.tripDestination,u.clock)
  end
 end
 if not game.preview then
  Transport.seed(u)
  -- Upgrade one existing local trader per eligible planet, without moving it
  -- or changing its flight profile. Work starts at its next docking stop.
  for _,area in ipairs(Fields.list) do
   if area~='mars' and Fields[area].cyclerStopId and L.station(area,'trade') then
    local worker
    for _,r in pairs(u.npcs) do
     if r.mobile and r.home==area and not r.onRoundTrip and not r.tripDestination
      and r.state~='dead' and r.state~='escaped' and (not worker or r.id<worker.id) then worker=r end
    end
    if worker then worker.taskWorker=true end
   end
  end
  Security.seed(game,start)
  Mining.seed(game)
  Salvager.seed(game)
  for _,r in pairs(u.npcs) do
   require('src.npc_templates').migrate(r) -- job, network, cartel signing
   require('src.personality').ensure(r)
   if not r.ship.fuelInitialized then Fuel.withRecord(r,function() end);r.fuelClock=u.clock end
   require('src.npc_profile').migrate(r)
   -- every NPC flies at the shared cruise speed, nudged by its own ship
   if not r.garrison then r.speed=NPC.travelSpeed(r.ship) end
  end
  Homes.seed(u)
  require('src.npc_assets').seedBases(u)
  Population.schedule(game,u.clock)
  A.repairMoonRoutes(game)
  for _,r in pairs(u.npcs) do
   if r.state=='travel' and r.driverArrival and not arrivalLeg(r) and not r.encounter
    and L.get(edge(r).from).kind=='driver' then
    local x,y=A.point(r,u.clock)
    if r.pose and math.abs(r.pose.clock-u.clock)<.001 then x,y=r.pose.x,r.pose.y end
    flyFromEntry(r,x,y,u.clock)
    require('src.queue').leg(r)
   end
  end
 end
end

local dockingStop=NPC.docksAt

function A.advance(r,clock,u,game)
 local fuelStatus=Fuel.advance(r,clock,u)
 if fuelStatus=='stranded' then require('src.npc_actions').pause({u=u,game=game,r=r,clock=clock},'fuel') end
 if fuelStatus=='stranded' and require('src.distress').advance(game,r,clock) then fuelStatus=r.fuelStatus end
 if fuelStatus=='stranded' and Fuel.needsPropulsion(r) then return end
 if r.waitingForHome then return end
 if r.state=='dead' or r.state=='escaped' then return end
 if goneBase(r,clock) then return end
 if (r.wildcat or r.assault) and require('src.wildcats').advance(r,clock,u,game) then return end
 -- Upkeep comes before every job: a due service visit owns the ship.
 if not r.service then Upkeep.plan(r,clock,nil,u) end
 if r.service then require('src.npc_actions').pause({u=u,game=game,r=r,clock=clock},'service') end
 if r.service and Upkeep.advance(r,clock,u) then return end
 local result=NPC.advance(r,clock,u,game)
 Fuel.observe(u,r,clock)
 return result
end
require('src.ship_delivery')   -- ship haulers: their population and task
require('src.wreck_haul')      -- whole wrecks to the salvage yards on berths
-- Faction couriers: freight in the faction's own hulls, kept apart from its police.
Population.register('courier',{
 target=function(f,area)
  local owner=require('src.npc_access').owner(area)
  -- (every faction has couriers; its own service hulls where it has them)
  local Rep=require('src.reputation')
  -- (the cartel's haulers are the ones homed at its stations)
  return f.alifeSecurity and owner and owner~=Rep.CARTEL and L.station(area,'trade') and T.couriersPerSystem or 0
 end,
 -- couriers roam like traders: the whole fleet stays within the sum of targets
 budget=function()
  local n=0
  for _,area in ipairs(Fields.list) do n=n+Population.target(area,'courier') end
  return n
 end,
 nodes=function(game,area)
  local f=Fields[area]
  return #f.buoyIds>0 and f.buoyIds or f.stationIds
 end,
 create=function(game,area,node,clock)
  local r=A.createTrader(game,area,game.universe.nextNpcId+1,'courier')
  local owner=r.affiliation
  if owner then r.label=owner:sub(1,1):upper()..owner:sub(2)..' Logistics' end
  return r
 end,
})
-- Faction technicians: a small crew per held system that has
-- communications satellites, keeping the faction's satellites running (src/sat_jobs.lua).
Population.register('technician',{
 target=function(f,area)
  local owner=require('src.npc_access').owner(area)
  if not (owner and owner~=require('src.reputation').CARTEL and L.station(area,'trade')) then return 0 end
  return require('src.data').satellites[area] and T.techniciansPerSystem or 0
 end,
 nodes=function(game,area)
  local f=Fields[area]
  return #f.buoyIds>0 and f.buoyIds or f.stationIds
 end,
 create=function(game,area,node,clock)
  local r=A.createTrader(game,area,game.universe.nextNpcId+1,'technician')
  local owner=r.affiliation
  if owner then r.label=owner:sub(1,1):upper()..owner:sub(2)..' Technician' end
  return r
 end,
})
-- A-Life's other parts, by subject (each file says what it holds). shared
-- carries the local helpers they use; a part can add its own for the next.
local shared={legSpeed=legSpeed,graph=graph,edge=edge,legClock=legClock,progress=progress,arrivalLeg=arrivalLeg,bypassBuoy=bypassBuoy,dockingStop=dockingStop,start=start,takeLocalApproach=takeLocalApproach}
require('src.alife_place')(A,shared)
require('src.alife_bodies')(A,shared)
require('src.alife_game')(A,shared)

local function berths(area) return require('src.ship_delivery').berthsWanted(area) end
Population.register('hauler',{
 -- the area's base, plus whatever the arbiter says its open hauls need,
 -- plus a ship-delivery hauler where a shipyard sells new ships
 target=function(f,area)
  local n=L.station(area,'trade') and f.alifeTraders and f.alifeTraders+require('src.arbiter').extraTraders(area) or 0
  return n+berths(area)
 end,
 -- the whole fleet stays within the areas' bases plus the arbiter's extras,
 -- however the free agents have spread out
 budget=function()
  local n=0
  for _,area in ipairs(Fields.list) do
   local f=Fields[area]
   if not f.instance and not f.transit and L.station(area,'trade') and f.alifeTraders then n=n+f.alifeTraders+require('src.arbiter').extraTraders(area) end
   if not f.instance and not f.transit then n=n+berths(area) end
  end
  return n
 end,
 -- the next arrival flies a berth hull while the area is short of one
 purchase=function(game,area)
  local Templates=require('src.npc_templates')
  if berths(area)>require('src.ship_delivery').berthHaulers(game.universe,area) then
   game.arrivalBerths=true;return Templates.berthPurchase
  end
  game.arrivalBerths=nil;return Templates.purchase('hauler')
 end,
 nodes=function(game,area)
  local f=Fields[area]
  return #f.buoyIds>0 and f.buoyIds or f.stationIds
 end,
 create=function(game,area,node,clock)
  local u=game.universe
  local r=A.createTrader(game,area,u.nextNpcId+1)
  if game.arrivalBerths then r.workProfile='ship_hauler';game.arrivalBerths=nil end
  -- Keep one dispatch worker available when its previous ship was lost.
  if area~='mars' and Fields[area].driverId then
   local dispatch=false
   for _,other in pairs(u.npcs) do
    if other~=r and other.home==area and other.taskWorker and other.state~='dead' and other.state~='escaped' then dispatch=true;break end
   end
   if not dispatch then
    r.taskWorker=true;r.onRoundTrip,r.tripDestination,r.tripRoute=nil,nil,nil
    r.route=copy(Fields[area].traderRoute);start(r,clock,1)
   end
  end
  return r
 end,
})
return A
