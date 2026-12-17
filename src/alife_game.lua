-- Part of A-Life (src/alife.lua), split out by subject; added with
-- require('src.alife_game')(A) in src/alife.lua.
--
-- The per-map A-Life tick added to Game: which records to wake or put to
-- sleep, the offline advance for the rest, and arrivals into this map.
local Fields = require('src.fields')
local L = require('src.locations')
local Ship = require('src.ship')
local T = require('src.tuning')
local Cyclers = require('src.cyclers')
local CT = require('src.npc_cycler')
local Hold = require('src.inventory.hold')
local Tasks=require('src.tasks')
local Encounters=require('src.encounters')
local Upkeep=require('src.upkeep')
local Mining=require('src.mining')
local Population=require('src.population')
local NPC=require('src.npc')

-- (helpers shared with src/alife.lua and its other parts come in through
-- shared, so each part says exactly which ones it uses)
return function(A, shared)
local start, takeLocalApproach, bindRoute = shared.start, shared.takeLocalApproach, shared.bindRoute


-- Off a cycler's hull, a ship crosses out into the space only once it's
-- clear of the hull: one handed over beside the station would turn up
-- inside the wheel drawn out there.
local hullRadius={}
local function clearOfHull(game,x,y)
 local id=game.fieldId
 if not Cyclers.isHull(id) then return true end
 local R=hullRadius[id]
 if not R then R=L.stationDefinition('station:'..id).radius or 1500;hullRadius[id]=R end
 R=R+T.cyclerHullClear
 return x*x+y*y>R*R
end

function A.install(Game)
 function Game:traderCanDepart(e,station)
  -- docked aboard a cycler: off when it's at the stop it gets off at
  if e.alifeAboard then return self.universe.clock>=e.alifeAboard.t1 end
  local serviced=self.universe.npcs[e.alifeId]
  if serviced and serviced.service and Upkeep.isStation(serviced,station.locationId) then
   if not Upkeep.canDepart(self,e,serviced) then
    serviced.nextDecisionAt=self.universe.clock+T.alifeLocalTick
    return false
   end
   -- The visit is done here: hand the route back now and plan the next
   -- leg like any departure (its job may start right here). Ending it on
   -- undock instead never fired: undocking wraps the live route index to
   -- 1 first, so the ship flew its service leg again and redocked here,
   -- 'heading to repair' for ever.
   A.capture(self,e,false);e.serviceDockedAt=nil
   serviced.index=#serviced.route;Upkeep.passed(serviced,#serviced.route)
   -- still docked here, now as itself
   serviced.state='docked';serviced.node=station.locationId;serviced.untilTime=self.universe.clock;serviced.nextDecisionAt=nil
  end
  local r=self.universe.npcs[e.alifeId]
  if not r then return true end
  return NPC.departOnline(self,e,station)
 end
 function Game:traderUndocked(e,station)
  if e.alifeAboard then
   -- off the cycler: out of the hull's map toward the planet, into the
   -- space, where its plan takes it on (CT.steer)
   e.alifeAboard=nil;e.route=nil;e.alifeEgress=true;e.intent=Ship.emptyIntent()
   -- (straight out from the hull's middle, not across it toward the
   -- planet: it crosses out into the space only once clear of the hull,
   -- clearOfHull)
   local x,y=e.body:getPosition()
   e.egressHeading=math.atan2(y,x);e.egressSpeed=e.npcCruise
   return
  end
  if e.serviceDeparture then
   e.serviceDeparture,e.serviceDockedAt=nil,nil
   local r=self.universe.npcs[e.alifeId];A.capture(self,e,false)
   if r.index>=#r.route then Upkeep.passed(r,#r.route) end
   start(r,self.universe.clock,r.index%#r.route+1);bindRoute(self,e,r);return
  end
  local r=self.universe.npcs[e.alifeId]
  if e.npcDeparture then
   -- the record left when the ship asked to undock: its leg starts now
   e.npcDeparture=nil
   if r.state=='travel' or r.state=='transit' then start(r,self.universe.clock,r.index) end
  end
  bindRoute(self,e,r)
 end
 -- Drones an online ship has out are entities of their own, not in any
 -- record: a save, or the ship leaving the map, lost them (the launch had
 -- already taken them from the hold). Count them back into its record:
 -- for a save only the record (the live drones fly on), when detaching
 -- into the hold itself, and the drones go.
 local function stowDrones(game,e,r,detach)
  local Hold=require('src.inventory.hold')
  for _,d in ipairs(game.entities) do
   if d.drone and d.owner==e and d.itemId and not d.dead and not d.removed then
    local wear=d.stats and d.stats.armor>0 and 1-d.armor/d.stats.armor or 0
    local s={id=d.itemId,n=1,wear=wear>0.005 and wear or nil}
    local ship=r.ship
    if ship.hold then
     local h=Hold.deserialize(ship.hold)
     local placed=Hold.placeStack(h,s)
     if not placed then
      -- (no free cell: onto a stack of the same drones)
      for _,g in ipairs(h.grids) do for _,st in ipairs(g.stacks) do
       if not placed and st.id==d.itemId and not st.inner then st.n=st.n+1;placed=true end end end
     end
     if placed then ship.hold=Hold.serialize(h);ship.cargo=Hold.totals(h) end
    else ship.cargo=ship.cargo or {};ship.cargo[d.itemId]=(ship.cargo[d.itemId] or 0)+1 end
    if detach then d.recalled=true end
   end
  end
 end
 function Game:captureALife(detach,retain)
  local ships={}
  for _,e in pairs(self.alifeOnline or {}) do
   A.capture(self,e,detach or retain)
   ships[#ships+1]=e
  end
  Encounters.captureFights(self,ships)
  for _,e in ipairs(ships) do
   local id=e.alifeId
   local r=self.universe.npcs and self.universe.npcs[id]
   if r and r.ship and not e.dead and not e.removed then stowDrones(self,e,r,detach or retain) end
   if not detach and not retain and r then
    r.savedOnline=true
    local foe=e.aiFightTarget or e.combatTarget or e.aggressor
    r.liveFight=not r.encounter and foe and foe.isPlayer and not foe.dead
     and {target='player',clock=self.universe.clock} or nil
   end
   if detach then
    if not e.removed then self:remove(e,true) end
    self.alifeOnline[id]=nil
   end
  end
  if detach and self.alifeActiveArea==self.fieldId then
   for _,r in pairs(self.universe.npcs or {}) do
    if self:holds(r.area) then r.pose,r.docking,r.savedOnline=nil,nil,nil end
   end
   self.alifeActiveArea=nil
  end
 end

 -- Give remote records stable phases across the remote update interval.
 local function remoteDue(game,id,r,slot)
  local phase=game.alifeRemotePhases[r]
  if not phase then
   phase=0
   for i=1,#id do phase=(phase*31+id:byte(i))%65521 end
   game.alifeRemotePhases[r]=phase
  end
  return slot%game.alifeRemoteSlots==phase%game.alifeRemoteSlots
 end
 -- One record's offline visit (see updateALife).
 function Game:alifeVisit(id,r,clock,px,py,remote,force)
   -- (a record the map ahead has woken is that map's: src/transit.lua)
   if not self.alifeOnline[id] and not (self.sideOwns and self:sideOwns(id)) then
    local localArea=self:holds(r.area) and not self.lane
    if localArea then require('src.dock_room').place(self.universe,r) end
    -- (one of this planet's out past its map, at a base in the space)
    local outside=self.space and self.space.system==r.area
    -- (one coming in through a gate is this map's too: visited only every
    -- remote tick, it turned up seconds of flight inside the boundary)
    local inbound=r.state=='transit' and r.transit and r.transit.to==self.fieldId and not self.lane
    if localArea or outside and A.pastEdge(r,clock) or inbound or A.laneDirection(self,r) or A.spaceDirection(self,r) or CT.sample(self,r,clock) or force or remoteDue(self,id,r,remote) then A.advance(r,clock,self.universe,self) end
    local incoming=takeLocalApproach(self,r,clock,px,py)
    if incoming then A.wake(self,r,incoming);return end
    local lane=A.laneSample(self,r,clock) or A.spaceSample(self,r,clock) or CT.sample(self,r,clock) or CT.aboardSample(self,r,clock)
    local egress=A.egressSample(self,r,clock)
    localArea=self:holds(r.area) and not self.lane
    -- out past the map's edge it wakes in the space, not here
    local out=outside and A.pastEdge(r,clock)
    if localArea and T.systemSpace[self.fieldId] and A.pastEdge(r,clock) then localArea=false end
    if px and (egress or lane or (localArea or out) and r.state~='dead' and r.state~='escaped' and r.state~='transit') then
     local x,y
     if egress then x,y=egress.x,egress.y elseif lane then x,y=lane.x,lane.y else x,y=A.point(r,clock) end
     local threshold=r.savedOnline and r.pose and math.abs(r.pose.clock-clock)<.001 and T.alifeFar or T.alifeNear
     -- Existing records must become physical when nearby, even on-screen
     -- (for example after teleporting). Population handles new spawn placement.
     if (x-px)^2+(y-py)^2<threshold^2 then A.wake(self,r) end
    end
   end
 end
 -- When a record of this map is next due to change leg, set off or come in
 -- (nil: nothing on a clock).
 local function dueAt(r)
  if r.state=='travel' or r.state=='transit' then
   local q=r.queue
   return q and q.ready>(r.arrive or 0) and q.ready or r.arrive
  elseif r.state=='docked' or r.state=='idle' then return NPC.readyAt(r) end
 end
 -- Records of this map that are due are visited on the step they fall due,
 -- not when the sweep next comes round to them. Left to the sweep, a ship
 -- sat at the end of its leg (or in its berth) for up to a tick and then,
 -- its events replayed at their own times, its dot jumped a tick's flight
 -- along: a kilometre or two at every buoy, station and departure, and
 -- several from a gate, whose arrivals were only visited every remote tick.
 function Game:alifeDueStep(clock)
  local ids=self.alifeDueIds
  if not ids or self.lane then return end
  local records=self.universe.npcs or {}
  local skip=self.alifeDueSkip
  local px,py
  if self.player and not self.player.dead and self.player.body and not self.player.body:isDestroyed() then px,py=self.player.body:getPosition() end
  for i=1,#ids do
   local id=ids[i];local r=records[id]
   if r and not self.alifeOnline[id] then
    local due=dueAt(r)
    if due and clock>=due and skip[id]~=due then
     self:alifeVisit(id,r,clock,px,py,self.alifeRemoteSlot or 0,false)
     -- (still due after the visit, held up by something off the clock:
     -- left to the sweep rather than visited again every step)
     if not self.alifeOnline[id] and dueAt(r)==due then skip[id]=due end
    end
   end
  end
 end
 function Game:alifeSweepStep(count)
  local sweep=self.alifeSweep
  if not sweep then return end
  local records=self.universe.npcs or {}
  local clock=self.universe.clock
  local px,py
  if self.player and not self.player.dead and self.player.body and not self.player.body:isDestroyed() then px,py=self.player.body:getPosition() end
  local ids,n=sweep.ids,0
  -- A visit owns its state changes until it returns. Carry remaining visits
  -- forward if one uses the sweep's share of the frame.
  local deadline=not sweep.force and T.wallClockBudgets and love.timer.getTime()+T.alifeSweepBudget
  while sweep.i<=#ids and n<count do
   local id=ids[sweep.i];sweep.i=sweep.i+1
   local r=records[id]
   if r then
    n=n+1
    self:alifeVisit(id,r,clock,px,py,sweep.remote,sweep.force)
    if deadline and love.timer.getTime()>=deadline then break end
   end
  end
  if sweep.i>#ids then self.alifeSweep=nil end
 end
 function Game:updateALife(force,sample)
  if self.preview then return end
  self.alifeActiveArea=self.fieldId
  self.alifeOnline=self.alifeOnline or {}
  -- (this map's rock, for how fast records here fly through it)
  if self.rockPaceBuilt~=self.fieldId then self.rockPaceBuilt=self.fieldId;require('src.rock_pace').build(self) end
  local clock=self.universe.clock
  if not force and clock<(self.alifeNext or 0) then
   local started=sample and love.timer.getTime()
   if self.alifeSweep then self:alifeSweepStep(self.alifeSweep.per) end
   self:alifeDueStep(clock)
   if sample then sample.npc_sweep=(love.timer.getTime()-started)*1000;started=love.timer.getTime() end
   -- the economy's minute update, a piece a step (src/economy.lua)
   if not self.sideScene then require('src.economy').pump(self.universe) end
   if sample then sample.economy_pump=(love.timer.getTime()-started)*1000;started=love.timer.getTime() end
   -- shared background work, a little a step (src/director.lua)
   if not self.sideScene then require('src.director').update(self.universe);require('src.satellites').tick(self.universe);require('src.stalls').tick(self.universe,self);require('src.berth_rent').tick(self.universe,self);require('src.stakes').tick(self.universe) end
   if sample then sample.station_maintenance=(love.timer.getTime()-started)*1000 end
   -- the rest of this tick's chores, one a step
   if self.alifeStage then self:alifeChore(clock,false,sample) end
   return
  end
  self.alifeNext=clock+T.alifeLocalTick
  -- The tick's chores, in this order: the drills, arrivals, the board and
  -- the arbiter, the economy and quests, then the ships and records
  -- themselves. All in the one step they made it a long one twice a second
  -- (and longer whenever two of them had real work at once), so each takes
  -- a step of its own, the tick's step first. (force: all now.)
  self.alifeStage=1
  if force then while self.alifeStage do self:alifeChore(clock,true) end
  else self:alifeChore(clock,false,sample) end
 end
 local function cross(game,target,e,r,dx,dy)
  local x,y=e.body:getPosition()
  local vx,vy=e.body:getLinearVelocity()
  -- into or out of a moving moon map in a system space: into its frame
  local clock=game.universe.clock
  if target.space and not game.space then
   local bx,by=Fields.bodyVelocity(game.fieldId,clock);vx,vy=vx+bx,vy+by
  elseif game.space and not target.space then
   local bx,by=Fields.bodyVelocity(target.fieldId,clock);vx,vy=vx-bx,vy-by
  end
  local pose={x=x+dx,y=y+dy,a=e.body:getAngle(),vx=vx,vy=vy,w=e.body:getAngularVelocity()}
  if target.lane then
   local along,n=target:toLane(pose.x,pose.y)
   local dir=A.laneDirection(target,r)
   r.depart=game.universe.clock-(along*dir+target.lane.half)/r.transit.speed
   r.arrive=r.depart+r.transit.length/r.transit.speed
   r.transit.departure=nil
   r.laneOffset=n*dir
  end
  game:remove(e,true)
  A.wake(target,r,pose)
 end
 -- A ship of a planet's crossing its map's edge, on a leg to or from a
 -- forward base out in the system space (A.pastEdge): out of the map past
 -- its edge, back into it a little inside (so it doesn't flicker across).
 local function baseCrossing(game,e,r,x,y)
  if e.alifeEgress or e.alifeSpace or e.alifeCycler or e.alifeLane or r.state=='transit' then return end
  -- (a hire flying with the player crosses when the player does: src/hires.lua)
  if r.escort then return end
  local F=Fields[r.area]
  if not F or not F.radius or not T.systemSpace[r.area] then return end
  -- (the space is built round the planet's map: nothing to cross into)
  if game.space and game.space.core then return end
  local d2=x*x+y*y
  if game.space then return game.space.system==r.area and d2<(F.radius-T.spaceHandoff)^2 end
  return require('src.fields').holds(game,r.area) and not game.lane and d2>F.radius^2
 end
 function Game:updateTrafficBodies(clock,px,py)
  local records=self.universe.npcs or {}
  local unload={}
  local visible=px and Encounters.visibleFights(self,px,py) or {}
  for id,e in pairs(self.alifeOnline) do
   local x,y
   if not e.removed and e.body and not e.body:isDestroyed() then x,y=e.body:getPosition()
   else e.removed=true end
   local target,dx,dy
   if x and not e.dead and e.alifeEgress and not e.alifeSpace and not e.alifeCycler and not (e.driverProtected and A.shotBlocked(self,e))
    and clearOfHull(self,x,y) then
    target,dx,dy=A.crossingTarget(self,records[id])
   end
   -- A ship taken off its cycler leg while it flies it (hired on the way
   -- out to its hull: src/hires.lua settles its record where it is) flies
   -- on as an ordinary ship. Left marked, the check found no plan, called
   -- it gone and took the ship away the moment it was hired.
   local rec=records[id]
   if e.alifeCycler and not (rec and rec.state=='transit' and rec.transit and rec.transit.kind=='cycler') then
    e.alifeCycler,e.alifeEgress,e.cyclerWaySeg,e.cyclerWay=nil,nil,nil,nil
   end
   local caught=x and not e.dead and e.alifeCycler and CT.check(self,e,records[id],clock)
   local hullScene,hdx,hdy
   if caught=='boarded' then
    local s=CT.segment(records[id].transit.plan,clock)
    hullScene,hdx,hdy=self:trafficNeighbour(Cyclers.fieldId(s.loop,s.hull))
   end
   if hullScene then
    -- into the hull's map beside us, on to dock at its station
    A.capture(self,e,true)
    cross(self,hullScene,e,records[id],hdx,hdy)
   elseif caught=='boarded' or caught=='gone' then
    -- aboard its cycler (or nothing left for it here): the ship goes,
    -- the record rides on
    A.capture(self,e,true)
    self:remove(e,true);self.alifeOnline[id]=nil
   elseif caught=='arrived' then
    -- off the cycler and into the planet's map: on with its next leg
    -- there, crossing into that map if it's alive beside us
    A.capture(self,e,true)
    local r=records[id]
    local target,dx,dy=self:trafficNeighbour(r.transit.to)
    -- (on from where the ship is: off the cycler it flew toward the place
    -- after the far node, src/alife.lua start)
    start(r,clock,r.index%#r.route+1,x,y)
    if target and target:holds(r.area) then cross(self,target,e,r,dx,dy)
    else self:remove(e,true); self.alifeOnline[id]=nil end
   elseif e.dead then
    -- Normal reap must still produce the wreck and death effects.
    A.capture(self,e,false)
    self.alifeOnline[id]=nil
   elseif e.removed then
    A.capture(self,e,false)
    self:remove(e,true)
    self.alifeOnline[id]=nil
   elseif e.alifeSpace and A.spaceArrived(e,records[id],clock) then
    -- off the buoy chain into the map it was bound for: on with its next
    -- leg there, crossing into that map if it's alive beside us
    A.capture(self,e,true)
    local r=records[id]
    local nextIndex=r.index%#r.route+1
    local target,dx,dy=self:trafficNeighbour(r.transit.to)
    start(r,clock,nextIndex)
    if target and target:holds(r.area) then cross(self,target,e,r,dx,dy)
    else self:remove(e,true); self.alifeOnline[id]=nil end
   elseif e.alifeSpace and not (records[id] and A.spaceDirection(self,records[id])) then
    -- its record left the chain under it (redirected): the record has
    -- already moved on, so the ship just goes
    self:remove(e,true); self.alifeOnline[id]=nil
   elseif e.alifeLane and select(1,self:toLane(e.body:getPosition()))*e.cruiseDir>=self.lane.half then
    A.capture(self,e,true)
    local r=records[id]
    local nextIndex=r.index%#r.route+1
    local target,dx,dy=self:trafficNeighbour(L.get(r.route[nextIndex]).area)
    start(r,clock,nextIndex,target and x+dx,target and y+dy)
    if target and target:holds(r.area) then cross(self,target,e,r,dx,dy)
    else self:remove(e,true); self.alifeOnline[id]=nil end
   elseif e.alifeDepart then
    local vx,vy=e.body:getLinearVelocity()
    A.capture(self,e,true)
    local r=records[id]
    -- (off to the cyclers, its trip sets out from where the ship is)
    local nx=L.get(r.route[r.index%#r.route+1])
    if nx and nx.cycler then start(r,clock,r.index%#r.route+1,x,y)
    else start(r,clock,r.index%#r.route+1) end
    if not r.transit then
     -- the record's next leg isn't the crossing the ship reached (its
     -- itinerary changed under it): hand it to the record, which has
     -- already started that leg
     self:remove(e,true);self.alifeOnline[id]=nil
    else
    e.alifeDepart=nil; e.alifeEgress=true; e.route=nil
    -- (off to catch a cycler: out here it flies its plan, CT.steer)
    if r.transit.kind=='cycler' then e.alifeCycler=true end
    e.egressHeading=e.driverProtected and math.atan2(vy,vx) or math.atan2(y,x); e.egressSpeed=e.driverProtected and r.transit.speed or e.npcCruise
    e.intent=Ship.emptyIntent()
    A.capture(self,e,true)
    end
   elseif target then
    A.capture(self,e,true)
    cross(self,target,e,records[id],dx,dy)
   elseif x and not e.dead and records[id] and baseCrossing(self,e,records[id],x,y) then
    -- out past the planet map's edge to a forward base, or back in: into
    -- the map beside us if it's live, else on as a record
    local r=records[id]
    A.capture(self,e,true)
    local into=self.space and r.area or 'space_'..r.area
    local scene,ddx,ddy=self:trafficNeighbour(into)
    if scene then cross(self,scene,e,r,ddx,ddy)
    else self:remove(e,true);self.alifeOnline[id]=nil end
   elseif e.alifeEgress and e.driverProtected and A.shotBlocked(self,e) then
    -- A driver shot whose bearing points back across the map: the ghosted
    -- ship would coast straight into the planet (and die on it). Cut it to
    -- its crossing here, as the player's shot is cut, with no leftover
    -- departure line for the map to wake it on again.
    A.capture(self,e,true)
    if records[id] and records[id].transit then records[id].transit.departure=nil end
    self:remove(e,true);self.alifeOnline[id]=nil
   elseif not e.driverTractor and not e.launch
    and (not px or (x-px)^2+(y-py)^2>T.alifeFar^2 and not visible[e])
    -- (the player's hires stay awake on its map however far behind:
    -- they're flying to catch it up, src/hires.lua)
    and not (px and records[id] and records[id].squad and require('src.squads').hiredBy(self.universe,records[id])) then
    A.capture(self,e,false)
    unload[#unload+1]=e
   end
  end
  Encounters.captureFights(self,unload)
  for _,e in ipairs(unload) do
   local id=e.alifeId
   local r=records[id]
   if r and r.ship then stowDrones(self,e,r,true) end
   if not e.removed then self:remove(e,true) end
   self.alifeOnline[id]=nil
  end
 end
 function Game:alifeChore(clock,force,sample)
  local stage=self.alifeStage
  self.alifeStage=stage<7 and stage+1 or nil
  if sample then sample.alife_stage=stage end
  if stage==7 then require("src.simulation_history").update(self);return end
  if stage==6 then
   local px,py
   if self.player and not self.player.dead then px,py=self.player.body:getPosition() end
   Encounters.syncOnline(self)
   require('src.squads').update(self,clock)
   require('src.wildcats').tick(self,clock)
   require('src.wreck_haul').tick(self,clock)
   Encounters.materialize(self,px,py,clock)
   return
  end
  if stage==1 then Mining.update(self) return end
  if stage==2 then Population.update(self,clock) return end
  if stage==3 then
   Tasks.clean(self.universe,clock)
   require('src.supplies').universe=self.universe
   require('src.queue').universe=self.universe
   CT.universe=self.universe
   require('src.arbiter').update(self.universe,clock)
   require('src.passengers').update(self.universe,clock)
   require('src.notables').update(self.universe,clock)
   require('src.player_contracts').expire(self.universe,clock)
   require('src.sites').tick(self,clock)
   return
  end
  if stage==4 then
   -- (spread over the next steps, unless everything is wanted now)
   require('src.crisis').update(self.universe,clock)
   if force or self.sideScene then require('src.economy').update(self.universe,clock)
   else require('src.economy').spread(self.universe,clock) end
   self.universe.playerDocked=require('src.player_contracts').station(self)
   require('src.quests').update(self.universe,clock,self);require('src.quests').watch(self,clock)
   require('src.news').update(self.universe,clock,self)
   return
  end
  local records=self.universe.npcs or {}
  A.pruneGone(self.universe,clock,self.alifeOnline)
  local px,py
  if self.player and not self.player.dead then px,py=self.player.body:getPosition() end
  self:updateTrafficBodies(clock,px,py)
  Encounters.update(self,clock)
  -- Every offline record is visited once per tick: advanced along its
  -- track, and woken if it has come near. Hundreds of records all at once
  -- made one step in every 60 a long one, a visible hitch, so the visits
  -- are spread over the steps until the next tick. (force: all now.)
  self.alifeRemotePhases=self.alifeRemotePhases or setmetatable({},{__mode="k"})
  self.alifeRemoteSlots=math.max(1,math.floor(T.alifeRemoteTick/T.alifeLocalTick+.5))
  local sweep=self.alifeSweep
  if sweep then
   if not force then return end -- the regular step handler drains any backlog
   self.alifeSweep=nil -- a forced sweep visits the current records below
  end
  local ids={}
  for id in pairs(records) do ids[#ids+1]=id end
  -- (this map's records, and those coming in, for alifeDueStep)
  local due={}
  for _,id in ipairs(ids) do
   local r=records[id]
   if self:holds(r.area) or r.state=='transit' and r.transit and self:holds(r.transit.to) then due[#due+1]=id end
  end
  self.alifeDueIds,self.alifeDueSkip=due,{}
  self.alifeRemoteSlot=(self.alifeRemoteSlot or 0)+1
  -- Leave room in the tick for slices interrupted by the time budget.
  local per=math.max(1,math.ceil(#ids*T.alifeSweepStep/(T.alifeLocalTick*.75)))
  self.alifeSweep={ids=ids,i=1,remote=self.alifeRemoteSlot,force=force,per=force and math.huge or per}
  self:alifeSweepStep(self.alifeSweep.per)
 end
end

end
