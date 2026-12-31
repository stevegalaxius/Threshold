-- Part of A-Life (src/alife.lua), split out by subject; added with
-- require('src.alife_bodies')(A) in src/alife.lua.
--
-- Bodies from records and back: capture folds a live ship into its record,
-- wake builds a body from a record (route binding, clear spots, orbits).
local L = require('src.locations')
local Graph = require('src.travelgraph')
local Ship = require('src.ship')
local data = require('src.data')
local T = require('src.tuning')
local Hold = require('src.inventory.hold')
local copy = require('src.persistence').copy
local Tasks=require('src.tasks')
local Security=require('src.security')
local Encounters=require('src.encounters')
local Fuel=require('src.reactor_fuel')
local NPC=require('src.npc')
local CT=require('src.npc_cycler')

-- (helpers shared with src/alife.lua and its other parts come in through
-- shared, so each part says exactly which ones it uses)
return function(A, shared)
local graph, edge, arrivalLeg, bypassBuoy, dockingStop, journeyPoint = shared.graph, shared.edge, shared.arrivalLeg, shared.bypassBuoy, shared.dockingStop, shared.journeyPoint
local start = shared.start


local function shipRecord(e)
 local s=Ship.record(e)
 return {hull=s.hull,loadout=copy(s.loadout),armor=s.armor,color=copy(s.color),
  loads=copy(s.loads),
  fuelCharge=s.fuelCharge,fuelInitialized=s.fuelInitialized,
  cargo=copy(s.cargo or e.cargo or {}),hold=s.hold and Hold.serialize(s.hold),
  carried=s.carried and copy(s.carried) or nil}   -- ships on its berths (src/berths.lua)
end
-- End ownership before destroying a body; drawing can run before the next tick.
-- A nil reason only unloads the representation, preserving its live record.
function A.detach(game,e,reason)
 local id=e.alifeId
 if not id then return end
 if game.alifeOnline and game.alifeOnline[id] and game.alifeOnline[id]~=e then return end
 local r=game.universe.npcs and game.universe.npcs[id]
 if r and reason then
  r.state=reason
  Tasks.release(game.universe,r,reason,game.universe.clock)
 end
 if game.alifeOnline and game.alifeOnline[id]==e then game.alifeOnline[id]=nil end
end

function A.capture(game,e,remote)
 local r=game.universe.npcs and game.universe.npcs[e.alifeId]
 if not r then return end
 if e.dead then r.state='dead'; return end
 if e.removed or not e.body or e.body:isDestroyed() then r.state='escaped'; return end
 local clock=game.universe.clock
 r.savedOnline=nil
 local controlled=e.launch or e.driverTractor
 r.driverState=controlled and {phase=e.launch and 'launch' or 'tractor',
  driver=controlled.driver.locationId,to=controlled.to,t=controlled.t,
  ghost=controlled.ghost,angle=controlled.driver.angle} or nil
 r.cityExit=nil
 if e.dockExit and not remote then
  local exit=e.dockExit;local index=1
  for i,dock in ipairs(exit.station.docks or {exit.station.dock}) do if dock==exit.dock then index=i;break end end
  r.cityExit={station=exit.station.locationId,dock=index,side=exit.side,t=exit.t}
 end
 r.ship=shipRecord(e); r.power=e.power;r.fuelClock=clock
 Fuel.observe(game.universe,r,clock,e)
 -- (on a deadspace lane: the ride's clock says where it is)
 if e.deepShot then r.pose=nil;return end
 if r.garrison or r.assault then
  -- it holds the spot where it was left (a site post, or a hunter's place
  -- in the fight)
  local x,y=e.body:getPosition()
  local g=r.garrison or r.assault
  local cx,cy=require('src.wildcats').frame(r)
  g.x,g.y=x-cx,y-cy;r.pose=nil
  return
 end
 if r.waitingForHome then
  r.state='idle';r.node=r.route[r.index]
  local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
  r.pose=not remote and {x=x,y=y,a=e.body:getAngle(),vx=vx,vy=vy,w=e.body:getAngularVelocity(),clock=clock} or nil
  return
 end
 local action=r.action
 if action and not action.pausedAt and (action.kind=='work' or action.kind=='approach') and not (r.service or r.worldRecovery) then
  local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
  r.pose={x=x,y=y,a=e.body:getAngle(),vx=vx,vy=vy,w=e.body:getAngularVelocity(),clock=clock}
  -- Rebase the remaining approach; becoming remote cannot complete it.
  action.rebase={x=x,y=y};action.origin,action.goal,action.arriveAt=nil,nil,nil
  action.started,action.lastClock,action.lastWork=clock,clock,clock
  return
 end
 if e.alifeCycler or e.alifeAboard then
  -- on a cycler leg (out in the space or aboard): the record keeps its plan
  r.pose,r.offset,r.docking,r.savedOnline=nil,nil,nil,nil
  return
 end
 if e.alifeEgress then
  local x,y=e.body:getPosition(); local vx,vy=e.body:getLinearVelocity()
  local previous=r.transit.departure
  local distance=previous and (previous.distance or 0)+math.sqrt((x-previous.x)^2+(y-previous.y)^2) or 0
  r.transit.speed=r.transit.moon and r.speed or math.max(50,math.sqrt(vx*vx+vy*vy))
  -- (off to catch a cycler: it still gets in when the schedule says)
  if r.transit.kind~='cycler' then
   r.depart=clock-distance/r.transit.speed
   r.arrive=r.depart+r.transit.length/r.transit.speed
  end
  r.transit.departure={x=x,y=y,vx=vx,vy=vy,clock=clock,area=game.fieldId,distance=distance,
   flightHeading=e.egressHeading,cruiseSpeed=e.egressSpeed}
  r.pose,r.offset,r.docking,r.savedOnline=nil,nil,nil,nil
  return
 end
 if e.alifeLane then
  local along,n=game:toLane(e.body:getPosition())
  local p=math.min(.999,((along*e.cruiseDir)+game.lane.half)/game.trip.length)
  local vx,vy=e.body:getLinearVelocity()
  r.transit.speed=r.transit.moon and r.speed or math.max(50,math.sqrt(vx*vx+vy*vy))
  r.transit.departure=nil
  local duration=game.trip.length/r.transit.speed
  r.depart=clock-p*duration; r.arrive=r.depart+duration
  r.laneOffset=n*e.cruiseDir
  r.pose,r.offset,r.docking,r.savedOnline=nil,nil,nil,nil
  if not remote then
   local x,y=e.body:getPosition(); local vx,vy=e.body:getLinearVelocity()
   r.pose={x=x,y=y,a=e.body:getAngle(),vx=vx,vy=vy,w=e.body:getAngularVelocity(),clock=clock,
    lane=game.trip.from..'/'..game.trip.to..'/'..tostring(game.trip.rot)}
  end
  return
 end
 r.index=e.routeIndex or r.index
 r.docking=nil
 local ds=e.dockState
 if ds then
  local index
  for i,id in ipairs(r.route) do if id==ds.station.locationId then index=i; break end end
  if not index then
   -- docked somewhere its route doesn't name (its itinerary changed while
   -- it was on the runway): put the station in as a stop just before the
   -- one it was heading for, rather than crash
   require('src.alife_trace').note(r,clock,'capture','docked at '..tostring(ds.station.locationId)..' outside its route; inserted as a stop')
   index=math.max(1,math.min(r.index or 1,#r.route+1))
   table.insert(r.route,index,ds.station.locationId)
  end
  r.index=index
  r.state='docked'
  r.node=ds.station.locationId
  if ds.done then
   r.untilTime=ds.departAt or clock+math.max(0,(ds.stay or T.alifeStay)-ds.t)
   ds.departAt=r.untilTime
   if remote then r.nextDecisionAt=math.max(r.nextDecisionAt or 0,clock) end
  else r.untilTime=clock+T.alifeStay end
  -- Preserve an in-progress physical docking operation for immediate save/load.
  r.docking={}
  for k,v in pairs(ds) do if type(v)~='table' and type(v)~='userdata' then r.docking[k]=v end end
  r.docking.mooring=copy(ds.mooring)
  r.dockBerth=ds.berth;r.dockPlaced=true
 elseif r.state~='idle' then
  r.state='travel'
  local x,y=e.body:getPosition()
  -- The ship is flying on this map; a record bound here from between regions
  -- can still carry another region's area, so measure the leg on a graph
  -- that actually holds both of its nodes.
  local leg=edge(r)
  local g=e.travelGraph or graph(r.area or game.fieldId)
  if not (g.nodes[leg.from] and g.nodes[leg.to]) then g=graph(game.fieldId) end
  if g.nodes[leg.from] and g.nodes[leg.to] then r.area=g.area end
  local duration,p
  local known=g.nodes[leg.from] and g.nodes[leg.to]
  local SF=require('src.space_flight')
  local way,planet=SF.wayOf(r,leg.from,leg.to)
  if way then
   -- (a leg from a planet to its moon: no one area's graph holds both
   -- ends, but the mesh's way does)
   r.area=L.get(leg.to).area
   -- on the nav mesh's way: how far along it, by its time
   duration=way.time
   p=SF.progress(planet,way,x,y,clock)
  elseif known then
   local a=arrivalLeg(r)
   duration=math.max(.1,Graph.length(g,leg,clock,a)/A.legSpeed(r,leg,clock,g.area))
   p=Graph.project(g,leg,x,y,clock,a)
  else
   -- No local graph holds this leg (a stale cross-region route); hand it
   -- back nearly finished so the offline model takes over the next leg.
   duration,p=1,.99
  end
  -- A ship rounding a buoy it only passes on the way cuts the corner, so
  -- it can be well off this leg and already on the next while the leg
  -- still reads finished. Handed back on this leg, its offset had nothing
  -- left to fade over and the dot jumped back onto the line at once: on
  -- the next leg it goes on from where it is.
  if known and not way and p>=.8 and A.cornerLeg(r,g,x,y,clock,p) then
   leg=edge(r);duration=math.max(.1,Graph.length(g,leg,clock)/A.legSpeed(r,leg,clock,g.area))
   p=Graph.project(g,leg,x,y,clock)
  end
  -- Never advance a destination merely because an online ship is close to it;
  -- actual AI/docking changes routeIndex. Leave a little time for handoff.
  p=math.min(.99,p)
  if r.encounter then r.encounter.progress=p end
  r.depart=clock-p*duration; r.arrive=r.depart+duration
  if known or way then
   local bx,by=journeyPoint(r,p,clock)
   local sx,sy=A.spread(r);r.offset={x=x-bx-sx,y=y-by-sy,progress=p}
  end
 end
 r.pose=nil
 if not remote then
  local x,y=e.body:getPosition(); local vx,vy=e.body:getLinearVelocity()
  r.pose={x=x,y=y,a=e.body:getAngle(),vx=vx,vy=vy,w=e.body:getAngularVelocity(),clock=clock}
 else r.docking=nil end
end

-- Whether a ship captured near the end of its leg (progress p, at x,y) is
-- closer to the next leg, past a buoy it only goes by; if so the record
-- moves on to that leg (true). Not a buoy its job is at, nor one it stops
-- at: those it still has to reach.
function A.cornerLeg(r,g,x,y,clock,p)
 local i=r.index
 local via=L.byId[r.route[i]]
 local nextId=r.route[i+1]
 if not via or via.kind~='buoy' or not nextId or not g.nodes[nextId] or not g.nodes[via.id] then return false end
 if r.service or r.encounter or r.task and (r.task.source==via.id or r.task.target==via.id)
  or r.action and r.action.target and r.action.target.id==via.id or NPC.docksAt(r,via.id) then return false end
 local leg=edge(r)
 local function gap(lg,q)
  local px,py=Graph.point(g,lg,q,clock)
  return (px-x)^2+(py-y)^2
 end
 local onward={from=via.id,to=nextId}
 local q=Graph.project(g,onward,x,y,clock)
 if gap(onward,q)>=gap(leg,p) then return false end
 start(r,clock,i+1)
 return r.state=='travel'
end

-- Which side of a station a ship passing it by keeps to: the outer side
-- when it's going round the planet one way, the inner when going the other.
-- Every pass-through used to aim at the same point beside the station, so
-- traffic both ways (a driver feeding a logistics hub past the primary
-- port) met there head on at cruise speed. nil: not passing through, or no
-- way to tell (the default side).
local function passLane(game,route,k)
 local id=route[k];local nextId=route[k+1]
 if not nextId then return nil end
 local area=L.get(id).area
 local function bearing(node)
  if not node or L.get(node).area~=area then return nil end
  local x,y=L.position(node,game.universe.clock)
  local w=game:wellAt(x,y)
  return math.atan2(y-(w and w.y or 0),x-(w and w.x or 0))
 end
 local to=bearing(nextId);if not to then return nil end
 local from=bearing(route[k-1]) or bearing(id)
 local turn=(to-from+math.pi)%(2*math.pi)-math.pi
 if math.abs(turn)<1e-6 then return nil end
 return turn>0 and 1 or -1
end
A.passLane=passLane

-- Step a spawn point further out along (dx,dy) until no other ship's hull
-- is within reach of it.
local function clearSpot(game,e,x,y,dx,dy)
 local len=math.sqrt(dx*dx+dy*dy);if len<1 then dx,dy,len=1,0,1 end
 dx,dy=dx/len,dy/len
 for _=1,20 do
  local blocked=false
  for _,o in ipairs(game.entities) do
   if o~=e and (o.kind=='ship' or o.kind=='husk' or o.kind=='satellite') and not o.dead and not o.removed and o.body and o.body:isActive() then
    local ox,oy=o.body:getPosition()
    local reach=(o.halfLength or 100)+(e.halfLength or 100)+100
    if (ox-x)^2+(oy-y)^2<reach*reach then blocked=true;break end
   end
  end
  if not blocked then break end
  x,y=x+dx*T.queueGap,y+dy*T.queueGap
 end
 return x,y
end

-- Two stops on the same orbit (a station track) are flown round the
-- orbit, not straight across: a straight leg is a chord that sags inward,
-- and round a ringed giant the track sits in a gap (Saturn's Cassini
-- division), so the chord dives into the dense ring beside it. While the
-- ship is on the track and the stop is far round it, the stop's point is
-- a carrot T.alifeArcStep radians ahead of the ship along the orbit.
local function followOrbit(game,e,stop)
 -- only our own waypoint tables: a real entity's body is Box2D userdata
 -- (and the entity itself is what the ship docks with)
 if not (game.well or game.regions) or type(stop.body)~='table' or not stop.body.getPosition then return end
 local previousTurn
 local get=stop.body.getPosition
 local r=e.alifeRecord
 stop.body.getPosition=function(self,...)
  local tx,ty=get(self,...)
  if not tx or not e.body or e.dead or e.removed then return tx,ty end
  -- (a leg on the nav mesh's way follows that instead: src/ai.lua)
  if e.alifeRecord and e.alifeRecord.navWay then return tx,ty end
  local sx,sy=e.body:getPosition()
  -- (round the well both ship and stop are in: none between a planet and
  -- one of its merged moons, T.mergedMoons, where the ship flies straight)
  local w=game:wellAt(tx,ty)
  if not w or w~=game:wellAt(sx,sy) then return tx,ty end
  local ax,ay,bx,by=sx-w.x,sy-w.y,tx-w.x,ty-w.y
  local rs,rt=math.sqrt(ax*ax+ay*ay),math.sqrt(bx*bx+by*by)
  if rt<1 or math.abs(rs-rt)>rt*T.alifeArcBand then return tx,ty end
  local a,b=math.atan2(ay,ax),math.atan2(by,bx)
  local turn=require("src.local_navigation").orbitTurn(b-a,previousTurn)
  -- (just woken: the way round the offline track was going, not a fresh pick)
  if not previousTurn then turn=Graph.turned(turn,A.stopTurn(r,stop.locationId)) end
  previousTurn=turn
  if math.abs(turn)<=T.alifeArcStep then return tx,ty end
  local step=turn>0 and T.alifeArcStep or -T.alifeArcStep
  local r=rs+(rt-rs)*math.abs(step/turn)
  return w.x+math.cos(a+step)*r,w.y+math.sin(a+step)*r
 end
end

-- A loaded or newly reached leg can also be stale. Rebase only near its
-- departure node, preserving the physical position for the offline track.
function A.refreshBuoy(r,index,clock,x,y)
 if r.state~='travel' or index<2 then return false end
 local via=L.byId[r.route[index]]
 if not via or via.kind~='buoy' or via.area~=r.area then return false end
 local sx,sy=L.position(r.route[index-1],clock)
 if (x-sx)^2+(y-sy)^2>T.queueStart^2*4 or not bypassBuoy(r,index,clock) then return false end
 r.index,r.depart=index,clock
 r.arrive=clock+math.max(.1,Graph.length(graph(r.area),edge(r),clock)/A.legSpeed(r,edge(r),clock))
 local dx,dy=A.spread(r)
 r.offset={x=x-sx-dx,y=y-sy-dy,progress=0}
 require('src.queue').leg(r)
 return true
end

-- A ship waiting outside a full station for a service berth (src/upkeep.lua)
-- is only ever moved on by the offline loop: woken, it hung about outside
-- for good. It wakes on the last moment of its leg in instead, where it is,
-- so the live ship queues for the station's docks like any other arrival.
function A.rejoinBerthLine(r,clock)
 if r.state~='idle' or not r.service or not r.node or r.route[r.index]~=r.node
  or L.get(r.node).kind~='station' then return end
 local x,y=A.point(r,clock)
 r.state='travel';r.waitingBerth=nil;r.taskStatus=nil
 r.depart,r.arrive=clock-60,clock+.6
 r.offset=nil
 local p=(clock-r.depart)/(r.arrive-r.depart)
 local bx,by=A.point(r,clock)
 if x and bx then r.offset={x=x-bx,y=y-by,progress=p} end
end

local function bindRoute(game,e,r)
 A.refreshBuoy(r,r.index,game.universe.clock,e.body:getPosition())
 require('src.queue').invalidate(game)
 e.aiNextPlan,e.aiNextDecision,e.aiLastPlan,e.aiVelocity=nil,nil,nil,nil
 e.routeIndex=r.index; e.route={}
 e.travelGraph=graph(r.area or game.fieldId)   -- a record between regions flies out on this map
 e.taskWorker=r.taskWorker or r.worldRecovery~=nil
 for k,id in ipairs(r.route) do
  local place=L.get(id)
  -- a place with several bodies here: the one where its record's track
  -- leads (L.position), not the one nearest the ship as it wakes, which
  -- could be another and turn the ship round
  local stop=require('src.fields').holds(game,place.area) and game:locationEntity(id,L.position(id,game.universe.clock))
  if stop and place.kind=='station' and not dockingStop(r,id,game.universe) then
   local station=stop
   local lane=passLane(game,r.route,k)
   stop={kind='waypoint',locationId=id,removed=false,inspection=station.city,body={getPosition=function()
    return Security.inspectionPoint(game,station,e,lane)
   end,getLinearVelocityFromWorldPoint=function(_,x,y)
    local _,_,vx,vy=Security.inspectionPoint(game,station,e,lane);return vx,vy
   end}}
  end
  if stop and place.kind=='driver' then
   local driver=stop
   stop={kind='driver',locationId=id,driver=driver,removed=false,body={getPosition=function() return game:driverBreech(driver) end}}
  end
  if not stop then
   stop={kind=place.kind,locationId=id,removed=false,body={getPosition=function() return L.position(id,game.universe.clock) end,
    getLinearVelocityFromWorldPoint=function() return L.velocity(id,game.universe.clock) end}}
   if place.cycler then
    -- (the planet's cycler node is nowhere to fly to: reached where the
    -- ship is, and the trip flies it on to its hull, src/npc_cycler.lua)
    stop.body={getPosition=function() return e.body:getPosition() end,
     getLinearVelocityFromWorldPoint=function() return e.body:getLinearVelocity() end}
   elseif require('src.fields').holds(game,place.area) and place.kind=='moon_gate' then
    stop.body={getPosition=function()
     local x,y=L.position(id,game.universe.clock)
     local radius=math.sqrt(x*x+y*y)
     local factor=1+T.alifeGateExit/radius
     return x*factor,y*factor
    end}
   end
  end
  if place.kind=="driver" then
   for i,node in ipairs(r.route) do if node==id and r.route[i+1] then stop.destination=L.get(r.route[i+1]).area;break end end
  end
  if r.waitingForHome then stop.hold=true;stop.inspection=true end
  followOrbit(game,e,stop)
  e.route[#e.route+1]=stop
 end
end

A.bindRoute=bindRoute

function A.wake(game,r,crossing)
 -- (on a deadspace gate's shot: on no map but its lane's, src/deadspace.lua)
 if (r.gateShot or r.assault and r.assault.hop) and not (r.gateShot and A.laneSample(game,r,game.universe.clock)) then return end
 Fuel.withRecord(r,function() end);r.fuelClock=game.universe.clock
 A.rejoinBerthLine(r,game.universe.clock)
 require('src.dock_room').place(game.universe,r)
 -- (idle at a station with no spot of its own outside it, from an older
 -- save or any path that missed one: never at the station's middle)
 if r.state=='idle' and r.node and r.route[r.index]==r.node and L.get(r.node).kind=='station' and not r.offset then
  require('src.dock_room').holdOutside(game.universe,r,r.node,game.universe.clock)
 end
 local s=r.ship
 local lane=A.laneSample(game,r,game.universe.clock)
 local aboard=CT.aboardSample(game,r,game.universe.clock)
 local space=CT.sample(game,r,game.universe.clock) or aboard
 local chase=not aboard and CT.here(game,r)
 local egress=not space and not chase and A.egressSample(game,r,game.universe.clock)
 local battle=not egress and not lane and not space and Encounters.battlePose(game,r)
 local p=egress or lane or space or battle or A.sample(r,game.universe.clock)
 local exact=r.pose and math.abs(r.pose.clock-game.universe.clock)<.001 and r.pose
 if exact and lane and exact.lane~=game.trip.from..'/'..game.trip.to..'/'..tostring(game.trip.rot) then exact=nil end
 exact=crossing or exact
 -- (nowhere to put it: leave it offline this time round)
 if not p and not exact then return end
 local e=Ship.new(game,{hull=s.hull,loadout=s.loadout,loads=s.loads,cargo=s.cargo,
  hold=s.hold and Hold.deserialize(s.hold,function(id) return data.items[id]~=nil end),
  fuelCharge=s.fuelCharge,fuelInitialized=s.fuelInitialized,power=r.power,
  armor=s.armor,color=copy(s.color),
  enemy=require('src.npc_profile').of(r),x=exact and exact.x or p.x,y=exact and exact.y or p.y,
  angle=exact and exact.a or p.heading})
 e.alifeId=r.id
 e.npcCruise=NPC.cruise(r.ship) -- base cruise: the AI boosts it itself on long legs
 if s.carried then e.carried=copy(s.carried);Ship.updateMass(e) end   -- ships on its berths
 Fuel.observe(game.universe,r,game.universe.clock,e)
 e.alifeRecord=r;e.alifeGame=game
 e.fleeing=r.fleeing
 if aboard then
  -- aboard its cycler: docked at the hull's station, or (just crossed in)
  -- on its way to dock there (A.cyclerDocked)
  e.alifeAboard=aboard.ride;e.intent=Ship.emptyIntent()
  r.transit.departure=nil
  local st=game:locationEntity('station:'..game.fieldId)
  if st then
   e.route={st};e.routeIndex=1
   if not exact then
    -- (in the hull's hangar, or on a berth when it's a long ship:
    -- Game.ridesOutside)
    game:dockInstantly(e,st)
    if e.dockState then e.dockState.stay=math.max(0,aboard.ride.t1-game.universe.clock);e.dockState.departAt=aboard.ride.t1 end
   end
  end
 elseif chase then
  -- on a cycler leg out here (CT.steer, src/ai.lua)
  e.alifeCycler=true;e.alifeEgress=true;e.intent=Ship.emptyIntent()
  r.transit.departure=nil
 elseif egress then
  e.driverProtected=r.transit.kind=='driver' or nil
  e.coasting=e.driverProtected or nil
  e.alifeEgress=true; e.intent=Ship.emptyIntent()
  local entry=r.transit.departure
  e.egressHeading=entry.flightHeading or math.atan2(entry.y,entry.x)
  -- leave the port at base cruise: r.speed (and a transit speed taken from
  -- it) is the boosted long-leg pace, far too fast beside a station
  local base=NPC.cruise(r.ship)
  e.egressSpeed=math.max(math.min(entry.cruiseSpeed or base,base),base*.6)
 elseif lane and lane.deep then
  -- flying a deadspace gate's lane: carried along it, untouchable as you
  -- are in the shot, till it comes out of the end (src/transit_lane.lua)
  e.deepShot=true;e.deepLine=lane.n;e.intent=Ship.emptyIntent()
  for _,f in ipairs(e.body:getFixtures()) do f:setSensor(true) end
 elseif lane then
  e.alifeLane=true; e.cruise=true; e.cruiseDir=lane.dir; e.cruiseOffset=lane.n
  e.cruiseSpeed=(game.trip.moon and r.speed or lane.speed)/T.laneFlow
  if lane.anchor then
   r.depart=game.universe.clock-(lane.along*lane.dir+game.lane.half)/lane.speed
   r.arrive=r.depart+game.trip.length/lane.speed
   r.laneOffset=lane.n*lane.dir
   r.transit.departure=nil
  end
 elseif r.garrison or r.assault then
  require('src.wildcats').woke(game,e,r)
 else
  bindRoute(game,e,r)
  if exact and r.cityExit then
   local exit=r.cityExit;local station=game:locationEntity(exit.station)
   if station and station.city then
    local dock=(station.docks or {station.dock})[exit.dock]
    if dock then e.dockExit={station=station,dock=dock,side=exit.side,t=exit.t} end
   end
  end
  if exact and r.driverState then
   local state=r.driverState
   local g=game:locationEntity(state.driver)
   if g and not g.driverShip then
    local control={driver=g,to=state.to,t=state.t,ghost=state.ghost}
    if state.phase=='launch' then e.launch=control else e.driverTractor=control end
    g.driverShip=e;g.angle=state.angle;e.driverProtected=true
    if state.ghost then e.coasting=true;for _,f in ipairs(e.body:getFixtures()) do f:setSensor(true) end end
   end
  end
 end
 e.power=r.power or e.power
 -- A sampled abstract velocity can be far over cruise: a leftover pose
 -- offset blends out over the last few percent of a leg, and its fade
 -- reads as thousands per second. Waking at that speed fired ships into
 -- whatever was ahead. Wake no faster than the ship flies.
 local vx,vy=exact and exact.vx or p.vx,exact and exact.vy or p.vy
 if not exact then
  local v=math.sqrt(vx*vx+vy*vy);local cap=NPC.cruise(r.ship)*T.alifeWakeSpeed -- base cruise; the AI boosts on long legs itself
  if v>cap then vx,vy=vx/v*cap,vy/v*cap end
 end
 e.body:setLinearVelocity(vx,vy)
 e.body:setAngularVelocity(exact and exact.w or battle and battle.spin or 0)
 table.insert(game.entities,e)
 if r.state=='docked' then
  local st=game:locationEntity(r.route[r.index],p.x,p.y)
  if st and st.kind=='station' and st.def then
   -- (into the berth it took offline, if that's still free: src/dock_room.lua)
   local placement=r.docking or (r.dockBerth and {berth=r.dockBerth}) or nil
   if game:dockInstantly(e,st,placement)==false then
    -- More ships are docked here offline than the station has free berths
    -- for them. dockInstantly leaves each at the dock's entrance, every one
    -- on the same spot: they woke inside each other and broke each other
    -- up. Hold them in line out along the approach instead, one behind
    -- the other.
    st.overflowLine=st.overflowLine or {}
    local n=0
    for other in pairs(st.overflowLine) do
     if other.removed or other.dead or not other.body or other.body:isDestroyed() or other.dockState then st.overflowLine[other]=nil else n=n+1 end
    end
    st.overflowLine[e]=true
    -- (out along the dock's own approach, the way ships fly in: a line
    -- run straight out from the station's middle crossed its rings, and a
    -- ring station's enclosed wheel could hold a woken ship inside it)
    local placement=r.docking or {}
    local dk=placement.dock or (st.docks or {})[placement.dockIndex] or st.dock
    local back=math.max(T.queueStart,e.halfLength+T.npcDockMarker)+T.queueGap*n
    local x,y=game.dockWorld(st,placement.side or 1,dk.x2+e.halfLength+60+back,0,dk)
    e.body:setPosition(x,y);e.body:setLinearVelocity(st.body:getLinearVelocityFromWorldPoint(x,y))
    require('src.alife_trace').note(r,game.universe.clock,'wake','no free berth at '..tostring(r.route[r.index])..', holding in line')
   end
  else
   -- docked at something that isn't a dockable station here (e.g. an
   -- access point resolved to another entity): leave it in open space
   require('src.alife_trace').note(r,game.universe.clock,'wake','docked record at '..tostring(r.route[r.index])..' has no station entity here')
  end
  if e.dockState then
   e.dockState.stay=math.max(0,r.untilTime-game.universe.clock)
   e.dockState.departAt=r.untilTime
   if exact and r.docking and r.docking.berth==e.dockState.berth then
    local dock=e.dockState.dock
    e.dockState=copy(r.docking); e.dockState.station=st;e.dockState.dock=dock
    e.body:setPosition(exact.x,exact.y); e.body:setAngle(exact.a)
    e.body:setActive(e.dockState.phase=='tractor')
   end
   e.dockState.departAt=r.untilTime
  end
 end
 if battle then
  local x,y=e.body:getPosition()
  x,y=Encounters.clearSpot(game,x,y,e.halfLength,r.id,e)
  x,y=require('src.local_navigation').clearWake(game,e,x,y)
  e.body:setPosition(x,y)
 elseif not exact and not lane and r.state=='travel' then
  -- Local graph nodes name the station as a whole. Physical handoff uses
  -- the existing dock/undock transforms rather than spawning inside its hub.
  local leg=edge(r)
  local source=game:locationEntity(leg.from,p.x,p.y)
  local destination=game:locationEntity(leg.to,p.x,p.y)
  local function close(st)
   if not st or st.kind~='station' then return false end
   local x,y=st.body:getPosition()
   return (p.x-x)^2+(p.y-y)^2<((st.radius or st.def.radius or 1000)+e.halfLength)^2
  end
  local function nearDriver(g)
   if not g or g.kind~='driver' then return false end
   local x,y=g.body:getPosition()
   return (p.x-x)^2+(p.y-y)^2<((g.barrel or T.driverBarrel)+(g.radius or T.driverRadius)+e.halfLength)^2
  end
  local g=source and source.kind=='driver' and source
  local fresh=r.driverArrival and game.universe.clock-r.driverArrival<T.npcDriverArrivalTime
  if g and fresh then
   -- off the lane: it wakes where its offline track has it, coming in
   -- over the edge from its origin's bearing (see start())
   r.driverArrival=nil
  elseif nearDriver(source) or nearDriver(destination) then
   -- A driver on the graph is one point, the middle of the gun; the ship
   -- really waits off its breech. Never materialize inside it: come up at
   -- the approach, first in line on the way in, or that far out on the way
   -- off it (a leg that turned round there).
   local d=nearDriver(destination) and destination or source
   local gx,gy=d.body:getPosition()
   local ox,oy
   -- (its own place in line, not always first: a crowd of ships waking
   -- at once all came up on the same spot, welded into each other)
   local Q=require('src.queue')
   local dx,dy
   if d==destination then
    local place=r.queue and Q.place(r,game.universe.clock) or 1
    ox,oy=Q.holdPoint(r,game.universe.clock,r.index,place)
    dx,dy=ox-gx,oy-gy
   else
    local tx,ty=L.position(leg.to,game.universe.clock)
    dx,dy=tx-gx,ty-gy
    local len=math.max(1,math.sqrt(dx*dx+dy*dy))
    ox,oy=gx+dx/len*T.queueStart,gy+dy/len*T.queueStart
   end
   ox,oy=clearSpot(game,e,ox,oy,dx,dy)
   e.body:setPosition(ox,oy)
   local bx,by=game:driverBreech(d)
   e.body:setAngle(math.atan2(by-oy,bx-ox)+(d==source and math.pi or 0))
  elseif close(source) and dockingStop(r,leg.from,game.universe) then
   e.routeIndex=(r.index-2)%#r.route+1
   if game:dockInstantly(e,source) then
    if game:launchBlocker(e) then
     -- Keep the leg already chosen offline, but wait for live clearance.
     e.dockState.resumeDeparture=r.index
     r.state,r.index,r.node,r.untilTime='docked',e.routeIndex,source.locationId,game.universe.clock
    else
     game:undockShip(e)
    end
   else
    e.routeIndex=r.index
   end
  elseif close(destination) and dockingStop(r,leg.to,game.universe) then
   -- A newly visible ship joins the live approach outside the runway.
   -- Starting the tractor here used to bypass the queue and spawn ships
   -- on top of an arrival already under the beam.
   local dock=require('src.ai').approachDock(e,destination)
   local lx,ly=game.dockLocal(destination,1,e.body:getX(),e.body:getY(),dock)
   local side=dock.both and lx<0 and -1 or 1
   local mx,my=require("src.docking").waitPoint(game,e,destination,side,dock,ly*side,true)
   local x,y=game.dockWorld(destination,side,mx,my,dock)
   local ox,oy=game.dockWorld(destination,side,mx+1,my,dock)
   x,y=clearSpot(game,e,x,y,ox-x,oy-y)
   e.body:setPosition(x,y)
   e.body:setAngle(game.dockAngle(destination,side,dock)+math.pi)
   e.body:setLinearVelocity(destination.body:getLinearVelocityFromWorldPoint(x,y))
   e.body:setAngularVelocity(destination.body:getAngularVelocity())
  elseif close(source) or close(destination) then
   -- A pass-through station is not a dock. Materialize at its approach rather
   -- than inside its hull when the coarse leg ends at the station centre.
   local station=close(destination) and destination or source
   local x,y
   if station.city then x,y=L.inspectionPosition(station.locationId,game.universe.clock)
   else x,y=require('src.ai').stopPoint(station,e) end
   -- That approach is one point. Ships waking there together (a teleport
   -- into the area, several just off a cloud city's runway) all came up on
   -- it, welded into a ball: step each one clear, out along its leg.
   local other=station==destination and leg.from or leg.to
   local tx,ty=L.position(other,game.universe.clock)
   x,y=clearSpot(game,e,x,y,tx-x,ty-y)
   e.body:setPosition(x,y)
  end
 end
 -- The offline track knows nothing of rocks or other ships, so wherever
 -- a ship comes up (travelling, working a drill, holding at a waypoint),
 -- step it clear of every solid fixture first. This ran only for ships
 -- mid-leg, so a miner woke inside a drill chunk sitting where its record
 -- said it was working, and the collision spun it like a top. A saved
 -- pose (exact), a lane, a cycler, a port exit or a fight (which has its
 -- own step clear above) places it where it really was.
 if not e.dockState and not e.dockExit and not exact and not lane and not aboard and not chase and not space
  and not egress and not battle and not e.driverProtected and not r.garrison and not r.assault then
  local x,y=e.body:getPosition()
  local nx,ny=require('src.local_navigation').clearWake(game,e,x,y)
  if nx~=x or ny~=y then
   e.body:setPosition(nx,ny)
   e.body:setLinearVelocity(game:flowAt(nx,ny))
  end
 end

 -- The offline track runs straight through stations (it knows nothing of
 -- their shape), so a ship can load in a few px off a hull at full travel
 -- speed with no time to turn: after a teleport into Ceres one met Ceres
 -- Dock's pier at 730 px/s a twentieth of a second after it appeared.
 -- Wake it no faster, against the station, than it could stop in time.
 if not e.dockState and not exact and not e.driverProtected then
  local x,y=e.body:getPosition()
  local AI=require('src.ai')
  local cap,near=AI.stationSpeedCap(game,e,x,y)
  if near and cap<math.huge then
   local svx,svy=near.body:getLinearVelocityFromWorldPoint(x,y)
   local vx,vy=e.body:getLinearVelocity()
   local rx,ry=vx-svx,vy-svy;local v=math.sqrt(rx*rx+ry*ry)
   if v>cap then e.body:setLinearVelocity(svx+rx/v*cap,svy+ry/v*cap) end
  end
 end
 game.alifeOnline[r.id]=e
 if r.warpUntil and game.universe.clock<r.warpUntil then
  local x,y=e.body:getPosition()
  game:addEffect({kind='warp_in',x=x,y=y,r=e.halfLength*2+60,
   t=game.universe.clock-r.spawnedAt,life=r.warpUntil-r.spawnedAt})
 end
 r.pose,r.savedOnline=nil,nil
 return e
end

-- Dead and escaped records stay only while something still points at them
-- (a live fight, a target, a task they own), plus a short linger for
-- history and debug views; then they are dropped so the universe stops growing.
function A.pruneGone(u,clock,online)
 local referenced={}
 for _,r in pairs(u.npcs or {}) do
  if r.state~='dead' and r.state~='escaped' then
   if r.encounter and r.encounter.target then referenced[r.encounter.target]=true end
   if r.targetId then referenced[r.targetId]=true end
  end
 end
 for _,o in pairs(u.tasks and u.tasks.offers or {}) do if o.owner then referenced[o.owner]=true end end
 for id,r in pairs(u.npcs or {}) do
  if (r.state=='dead' or r.state=='escaped') and not (online and online[id]) and not referenced[id] then
   r.goneAt=r.goneAt or clock
   if clock-r.goneAt>=T.alifeGoneLinger then
    -- a pilot who can pay the clone bay waits there for a new ship
    -- (src/clones.lua); a broke one is gone for good
    if r.state=='dead' then require('src.clones').admit(u,r,clock) end
    u.npcs[id]=nil
   end
  end
 end
end

shared.bindRoute = bindRoute

end
