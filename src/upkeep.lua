-- Upkeep: the one needs layer every persistent NPC runs before its role.
--
-- Roles (trader, courier, patrol, pirate, salvager, miner, and whatever comes
-- next) only describe their duties. Upkeep watches the needs every ship has
-- (reactor fuel, hull, ammunition, and the crew's rest: src/crew_fatigue.lua) and, when one is due, takes the ship over
-- with a service visit: out to the nearest station in the region that can
-- serve it, dock, refit, and back to the node the role was heading to. Then it
-- hands the untouched role state back as if the ship had just arrived there.
-- Roles never see the visit, and the visit never looks at roles.
--
-- The record's r.service is the only state: { station, need, saved = {route,
-- index} }. Offline (U.advance) and online (alife.lua's hooks) both read it.
local T=require('src.tuning')
local L=require('src.locations')
local Graph=require('src.travelgraph')
local Fuel=require('src.reactor_fuel')
local Repairs=require('src.npc_repair')
local Supplies=require('src.supplies')
local Access=require('src.npc_access')
local copy=require('src.persistence').copy
local U={}
local deps={}
-- alife.lua passes its travel primitives (start, graph) once at load.
function U.install(d) for k,v in pairs(d) do deps[k]=v end end

-- The most pressing need, or nil. e: the live entity, when online.
function U.need(r,e)
 local fuel=Fuel.condition(r,e)
 if fuel~='normal' and fuel~='stranded' then return 'fuel' end
 if Repairs.needs(r,e and e.armor,e and e.stats.armor) then return 'repair' end
 if Supplies.needs(r,e) then return 'supplies' end
 if require('src.crew_fatigue').needs(r) then return 'rest' end
 return nil
end
local function serves(need,station)
 if need=='repair' then return Repairs.supports(station) end
 if need=='rest' then return require('src.crew_fatigue').serves(station) end
 return Supplies.supports(station)
end
U.serves=serves
local function canDock(r,e,id,clock,u)
 if not Access.canDock(r,id,u) then return false end
 if r.serviceRejected and (r.serviceRejected[L.canonical(id)] or 0)>clock then return false end
 local game=e and e.alifeGame
 local st=game and game:locationEntity(id,e.body:getPosition())
 if not st or st.kind~='station' then return true end
 local interior=game:hangarFit(st,e.hull.id,e)
 if interior then
  for _,dock in ipairs(st.docks or {st.dock}) do if game:fitsDock(e,dock) then return true end end
 end
 return game:freeBerth(st,e)~=nil
end

function U.active(r) return r and r.service~=nil end
function U.isStation(r,id) return r.service~=nil and L.canonical(id)==r.service.station end

-- Regions next door: this region's moons and the planet it orbits. A region
-- with no station of its own (Neptune) services at one of these.
local function neighbours(area)
 local Fields=require('src.fields');local out={}
 if Fields.moons[area] then out[#out+1]=Fields.moons[area].parent end
 for moon,m in pairs(Fields.moons) do if m.parent==area then out[#out+1]=moon end end
 table.sort(out)
 return out
end
-- The nearest serving station in a neighbouring region, by the in-region
-- time to the gate that leads there, and the node lists out and back.
-- Returns station, {out=,back=,duration=} or nil.
function U.neighbourStop(area,at,clock,ok,speed,exposure)
 local g=deps.graph(area)
 local best,station,trip,risk
 for _,other in ipairs(neighbours(area)) do
  for _,id in ipairs(L.stations(other)) do
   if ok(id) then
    local go=Graph.itinerary(at,id,clock);local ret=go and Graph.itinerary(id,at,clock)
    if ret then
     -- in-region part: up to the first node outside this region
     local exit=at
     for _,n in ipairs(go) do if L.get(n).area~=area then break end exit=n end
     local leg=exit==at and {duration=0} or Graph.route(g,at,exit,clock,speed or 700)
     local d=leg and leg.duration or math.huge
     local hazard=exposure and exposure(id) or 0
     if not best or hazard<risk or hazard==risk and d<best then
      best,station,trip,risk=d,id,{out=go,back=ret,duration=d},hazard
     end
    end
   end
  end
 end
 return station,trip
end

-- The nearest outpost station of the planet r is round (its own region's
-- outposts in a planet's one map, flown straight over the nav mesh) that
-- ok accepts, if it is quicker to reach from at than `than` seconds.
-- Returns station, node list out, node list back.
function U.outpostStop(r,at,clock,than,ok)
 local Fields=require('src.fields')
 local planet=Fields.moons[r.area] and Fields.moons[r.area].outpost and Fields.moons[r.area].parent or r.area
 local best,station
 for _,m in ipairs(Fields.moonsOf(planet)) do
  if Fields.moons[m].outpost and m~=r.area then
   for _,id in ipairs(L.stations(m)) do
    if ok(id) then
     local d=Graph.meshTime(at,id,clock,r.speed)
     if d and (not than or d<than) and (not best or d<best) then best,station=d,id end
    end
   end
  end
 end
 if not station then return end
 local go=Graph.itinerary(at,station,clock);local ret=go and Graph.itinerary(station,at,clock)
 if not ret then return end
 return station,go,ret,best
end

-- Fuel by route: the fixed "low" mark can be less than the trip to the
-- nearest fuel stop in a big region (the gas giants), so also go when what's
-- left wouldn't cover the rest of this leg plus that trip, with a margin.
-- Never when the tank is already as full as a refill would make it.
function U.shortOfFuel(r,e,g,at,clock,u)
 local ship=e or r.ship
 local hull=e and e.hull or require('src.data').hulls[ship.hull]
 if not hull then return false end
 local s=e and e.stats or require('src.stats').fitted(hull,ship.loadout)
 if (s.powerOut or 0)<=0 then return false end
 local have=Fuel.remaining(ship)
 local full=(Supplies.targets(r,e)[Fuel.item()] or 0)*T.reactorFuelEnergy
 if have>=full then return false end
 local stops,best={}
 for _,id in ipairs(L.stations(r.area)) do
  if Supplies.supports(id) and Access.canDock(r,id,u) then
   if id==L.canonical(at) then best=0;break end
   stops[#stops+1]=id
  end
 end
 best=best or Graph.nearestDuration(g,at,stops,clock,r.speed)
 -- (an outpost nearer than the region's stations: that's the stop)
 local _,_,_,near=U.outpostStop(r,at,clock,best,function(id) return Supplies.supports(id) and Access.canDock(r,id,u) end)
 best=near or best
 if not best then
  local _,trip=U.neighbourStop(r.area,at,clock,function(id) return Supplies.supports(id) and Access.canDock(r,id,u) end,r.speed)
  if not trip then return false end
  -- the far side of the gate is unknown here: count the gate trip twice
  best=trip.duration*2
 end
 local leg=r.state=='travel' and math.max(0,(r.arrive or clock)-clock) or 0
 local burn=math.min(s.powerOut,math.max(0,s.powerDraw)*T.idleDrain+math.max(1,s.powerNet*(1-T.thrustRecharge)))
 return have<burn*((leg+best)*T.npcFuelRangeMargin+T.npcFuelRangeSlack)
end

-- Plan a visit if one is due. Only while travelling within a region, and
-- never mid-fight or during a reconciliation.
function U.plan(r,clock,e,u)
 -- wildcats patch up and rearm at their site, never at a station (src/wildcats.lua)
 if r.wildcat and not r.wildcat.fencing then return false end
 u=u or e and e.alifeGame and e.alifeGame.universe or Supplies.universe
 if r.service or not (r.state=='travel' or r.state=='idle') or not r.area or not r.route or not r.route[r.index] then return false end
 if r.state=='idle' and not r.node then return false end
 if r.encounter or r.worldRecovery or r.waitingForHome or r.driverState then return false end
 if (r.nextServiceAt or 0)>clock then return false end
 local idle=r.state=='idle'
 local at=idle and r.node or r.route[r.index]
 -- (a forward base's node can be gone: src/alife.lua goneBase sends it home)
 if not L.byId[at] or L.byId[at].area~=r.area then return false end
 -- the leg under way must be a plain in-region one
 local prev=not idle and r.route[r.index-1]
 if not idle and (not prev or not L.byId[prev] or L.byId[prev].area~=r.area) then return false end
 local g=deps.graph(r.area)
 require('src.crew_fatigue').settle(r,clock)
 local need=U.need(r,e)
 if not need and (r.fuelRangeCheckAt or 0)<=clock then
  r.fuelRangeCheckAt=clock+T.npcFuelRangeCheck
  if U.shortOfFuel(r,e,g,at,clock,u) then need='fuel' end
 end
 if not need then return false end
 -- a hub satellite nearer than any station: take it at the next node
 -- instead of booking a station visit (src/sat_jobs.lua)
 if need~='repair' and need~='rest' and not idle and require('src.sat_jobs').holdForHub(r,clock,e) then return false end
 local best,out,back,station
 for _,id in ipairs(L.stations(r.area)) do
  if serves(need,id) and canDock(r,e,id,clock,u) then
   local go=id==L.canonical(at) and {legs={},duration=0} or Graph.route(g,at,id,clock,r.speed)
   local ret=go and (#go.legs==0 and {legs={}} or Graph.route(g,id,at,clock,r.speed))
   -- (shore leave weighs the price and home as well as the trip)
   local score=ret and (need=='rest' and require('src.crew_fatigue').cost(u,r,id,go.duration) or go.duration)
   if ret and (not best or score<best) then best,out,back,station=score,go,ret,id end
  end
 end
 local trip -- node lists out and back, for a stop in a neighbouring region
 -- Fuel can't wait: an outpost of this planet (Fields.outposts) nearer than
 -- any station in the region is the stop, out on the long legs where
 -- the planet's own stations are far behind.
 if need=='fuel' then
  local id,go,ret=U.outpostStop(r,at,clock,best,function(id) return serves(need,id) and canDock(r,e,id,clock,u) end)
  if id then station,trip,out=id,{out=go,back=ret},nil end
 end
 if not out and not trip then
  station,trip=U.neighbourStop(r.area,at,clock,function(id) return serves(need,id) and canDock(r,e,id,clock,u) end,r.speed,
   function(id) return Access.travelRisk(r,at,id,u) end)
  if not station then r.nextServiceAt=clock+T.npcFuelStopRetry
   require('src.alife_trace').note(r,clock,'upkeep','needs '..need..', no station in or next to '..r.area..' can serve it');return false end
 end
 local route={idle and at or prev,at}
 if idle then route={at} end
 -- Heading out of the region (into a mass driver or a moon gate): the
 -- crossing is no place to turn round. Offline that put the ship's leg to
 -- the station starting at the driver itself, so it woke inside the gun.
 -- It turns round where it is instead, back by the node it left, and the
 -- visit's last leg brings it to the crossing again.
 local nextStop=not idle and r.route[r.index+1]
 local crossing=not idle and (L.get(at).kind=='driver' or L.get(at).kind=='moon_gate' or nextStop and L.get(nextStop).area~=r.area)
 if crossing and not trip then
  local go=L.canonical(prev)==station and {legs={}} or Graph.route(g,prev,station,clock,r.speed)
  local ret=go and Graph.route(g,station,at,clock,r.speed)
  if go and ret then out,back=go,ret;route={at,prev} else crossing=false end
 elseif crossing then crossing=false
 elseif not idle and not trip and L.get(prev).kind~='driver' and L.get(prev).kind~='moon_gate' and L.canonical(station)~=L.canonical(at) then
  -- (never when the station is the stop it's flying to anyway: the way
  -- back and on again can't beat flying on, and a plan's time a little
  -- under the leg's own turned a ship round just out of its station)
  -- Not far off the node it left, with the station behind it: turn round
  -- there too, instead of flying on to `at` first and doubling back.
  local span=math.max(.01,r.arrive-r.depart);local p=math.max(0,math.min(1,(clock-r.depart)/span))
  local go=L.canonical(prev)==station and {legs={},duration=0} or Graph.route(g,prev,station,clock,r.speed)
  if go and p*span+go.duration<(1-p)*span+out.duration then
   out,route,crossing=go,{at,prev},true
  end
 end
 -- Rejoin the role's route where it's quickest from the station, not
 -- always at `at`: when the way on lies past the station, coming back to
 -- `at` first flew the ship back over ground it was about to cover again.
 local rejoin=r.index
 if not idle and not trip then
  local saved=r.route;local along=0;local best
  for k=r.index,#saved do
   local id=saved[k]
   if L.get(id).area~=r.area then break end
   if k>r.index then
    local kind=L.get(saved[k-1]).kind
    if kind=='driver' or kind=='moon_gate' then break end
    along=along+Graph.length(g,{from=saved[k-1],to=id},clock)/r.speed
   end
   local ret=k==r.index and back or (L.canonical(id)==station and {legs={},duration=0} or Graph.route(g,station,id,clock,r.speed))
   local d=ret and (ret.duration or 0)
   if d and (not best or d-along<best) then best,back,rejoin=d-along,ret,k end
  end
 end
 if trip then
  for i=2,#trip.out do route[#route+1]=trip.out[i] end
  for i=2,#trip.back do route[#route+1]=trip.back[i] end
 else
  for _,leg in ipairs(out.legs) do route[#route+1]=leg.edge.to end
  for _,leg in ipairs(back.legs) do route[#route+1]=leg.edge.to end
 end
 -- where the ship is now, on the leg it's leaving (before the route changes)
 local here
 if crossing then
  here={}
  if e and e.body and not e.body:isDestroyed() then here.x,here.y=e.body:getPosition()
  else here.x,here.y=require('src.alife').trackPoint(r,clock) end
 end
 r.service={station=L.canonical(station),need=need,saved={route=copy(r.route),index=rejoin,
  idle=idle or nil,node=idle and r.node or nil,untilTime=idle and r.untilTime or nil}}
 r.route=route
 -- the job's work in hand (cutting a rock, mining a spot) is dropped: the
 -- job picks it up again after the stop, and the inspector shouldn't show it
 if r.action and r.action.kind=='work' and r.action.fromJob then
  require('src.npc_actions').cancel({u=u,r=r,e=e,clock=clock,game=e and e.alifeGame},'service stop');r.taskStatus=nil
 end
 require('src.alife_trace').note(r,clock,'upkeep','needs '..need..' -> service visit at '..station)
 if crossing then
  -- the leg under way becomes crossing -> the node it left, picked up at the
  -- ship's present spot (online, the live ship just flies to the new stop)
  local A=require('src.alife')
  local x,y=here.x,here.y
  r.index=2
  local leg={from=at,to=prev}
  local duration=math.max(.1,Graph.length(g,leg,clock)/r.speed)
  local p=math.min(.99,Graph.project(g,leg,x,y,clock))
  r.depart=clock-p*duration;r.arrive=r.depart+duration
  local bx,by=A.journeyPoint(r,p,clock)
  r.offset={x=x-bx,y=y-by,progress=p};r.pose=nil
  require('src.queue').leg(r)
 elseif not idle then r.index=2;require('src.queue').leg(r)   -- the leg under way is kept: same depart, same arrive; it books the service dock
 elseif #route==1 then r.index=1;r.state='docked';Repairs.begin(r,at,clock,T.alifeStay,u)
 else r.index=1;deps.start(r,clock,2) end
 return true
end

-- Back at the node the role was heading to: restore its route as though the
-- ship had just arrived there at `at`.
function U.finish(r,at)
 local s=r.service;if not s then return end
 require('src.crew_fatigue').settle(r,at)
 r.route=s.saved.route;r.index=s.saved.index;r.service=nil
 require('src.alife_trace').note(r,at,'upkeep','service done at '..s.station..(U.need(r) and (', still needs '..U.need(r)) or '')..' -> back to role')
 if s.saved.idle then
  r.state='idle';r.node=s.saved.node;r.untilTime=math.max(s.saved.untilTime or at,at)
 else r.state='travel';r.depart=at;r.arrive=at end
 if U.need(r) then r.nextServiceAt=at+T.npcFuelStopRetry end
end

-- Offline: advance an active visit through elapsed events. Returns true when
-- upkeep owned this update (the role must not run).
function U.fuelReady(r,e)
 local condition=Fuel.condition(r,e)
 return condition~='stranded' and condition~='empty' and (not r.service or r.service.need~='fuel' or condition=='normal')
end
function U.advance(r,clock,u)
 if not r.service then return false end
 if r.encounter then return true end
 for _=1,64 do
  if r.state=='travel' or r.state=='transit' then
   local at=require('src.queue').due(r,u)
   if clock<at then return true end
   r.offset,r.pose=nil,nil
   if U.isStation(r,r.route[r.index]) and not r.serviced and Access.canDock(r,r.route[r.index],u) then
    r.node=r.route[r.index]
    -- (a station with no place left for this hull: it waits outside for
    -- one rather than dock on top of the ships already there, as N.arrive
    -- does; service calls docked regardless and overfilled Ceres Dock)
    if require('src.dock_room').room(u,r,r.node) then
     r.state='docked';Repairs.begin(r,r.node,at,T.alifeStay,u)
    else
     r.state='idle';r.untilTime=at+T.serviceBerthRetry;r.taskStatus='waiting for a berth'
     r.service.berthWaitSince=at
     require('src.dock_room').holdOutside(u,r,r.node,at)
    end
   elseif r.index>=#r.route then
    r.serviced=nil;U.finish(r,at);return false
   else deps.start(r,at,r.index+1) end
  elseif r.state=='idle' and r.node and r.node==r.route[r.index] and U.isStation(r,r.node) then
   -- waiting outside the service station for a place (above)
   if clock<(r.untilTime or 0) then return true end
   local at=r.untilTime or clock
   -- (no place for long, or none allowed: on without the service here;
   -- the need stays and is planned again from wherever it goes next)
   if not Access.canDock(r,r.node,u) or at-(r.service.berthWaitSince or at)>=T.serviceBerthGiveUp then
    r.serviced=true;r.state='travel';r.waitingBerth=nil;r.taskStatus=nil
    if r.index>=#r.route then r.serviced=nil;U.finish(r,at);return false end
    deps.start(r,at,r.index+1)
   elseif require('src.dock_room').room(u,r,r.node) then
    r.state='docked';r.taskStatus=nil;r.offset=nil;r.waitingBerth=nil;Repairs.begin(r,r.node,at,T.alifeStay,u)
   else r.untilTime=at+T.serviceBerthRetry end
  elseif r.state=='docked' then
   if Access.canDock(r,r.node,u) then
    Repairs.advance(r,clock,r.node,u)
    Fuel.observe(u,r,clock)
    if clock<r.untilTime then return true end
    if not U.fuelReady(r) then r.service.waitingFuel=true;return true end
   else r.untilTime=clock end
   if r.service.waitingFuel then r.untilTime=clock end
   r.service.waitingFuel=nil
   r.serviced=true
   if r.index>=#r.route then r.serviced=nil;U.finish(r,r.untilTime);return false end
   deps.start(r,r.untilTime,r.index+1)
  else return true end
 end
 return true
end

-- Online: called when the live ship has just passed route stop `passed`.
-- Returns true when the role's route has been handed back.
function U.passed(r,passed)
 if not r.service or passed<#r.route then return false end
 r.serviced=nil
 U.finish(r,0)
 return true
end

-- Online dock at the service station: leave once the need is met (or the
-- station has done what it can).
function U.canDepart(game,e,r)
 if not Access.canDock(r,r.service.station,game.universe) then return true end
 -- Repairs can extend this deadline in either representation. Completing a
 -- visit otherwise follows the same saved clock as U.advance, without an
 -- additional live-only timeout that restarts when the body is recreated.
 if not U.fuelReady(r,e) then r.service.waitingFuel=true;return false end
 if r.service.waitingFuel then
  r.untilTime=game.universe.clock;r.service.waitingFuel=nil
  if e.dockState then e.dockState.departAt=r.untilTime end
 end
 return game.universe.clock>=(r.untilTime or 0)
end

-- A rejected tractor allocation must not send the ship through the same
-- unusable dock indefinitely. Preserve the job and choose another service stop.
function U.rejected(game,e,station)
 local r=e.alifeRecord
 if not r or not U.isStation(r,station.locationId) then return false end
 local saved=copy(r.service.saved);local clock=game.universe.clock
 r.serviceRejected=r.serviceRejected or {}
 r.serviceRejected[L.canonical(station.locationId)]=clock+T.npcFuelStopRetry
 r.service,r.serviced,r.nextServiceAt=nil,nil,nil
 r.state='idle';r.node=station.locationId;r.route={r.node,r.node};r.index=1;r.untilTime=clock
 require('src.alife_trace').note(r,clock,'upkeep','docking unavailable at '..station.locationId..' -> reconsider service stop')
 U.plan(r,clock,e,game.universe)
 if r.service then r.service.saved=saved
 else
  r.route=saved.route;r.index=saved.index;r.node=saved.node
  r.state=saved.idle and 'idle' or 'travel';r.untilTime=clock;r.depart=clock;r.arrive=clock
 end
 require('src.alife').bindRoute(game,e,r)
 return true
end

function U.label(r)
 local s=r.service;if not s then return nil end
 local place=L.byId[s.station]
 if s.need=='rest' and r.rest and r.state=='docked' then return require('src.crew_fatigue').label(r) end
 local what=s.need=='fuel' and 'refuel' or s.need=='repair' and 'repair' or s.need=='rest' and 'take shore leave' or 'resupply'
 return ('heading to %s at %s'):format(what,place and place.name or s.station)
end
return U
