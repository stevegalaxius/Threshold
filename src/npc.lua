local Live=require('src.live_ships')
-- One NPC AI. Every persistent ship (trader, pirate, patrol, salvager, miner)
-- runs this same loop:
--
--   travel -> arrive (dock or hold) -> stay -> decide -> travel ...
--
-- A job only answers "what next from here?" (`next`) and "is this stop the
-- end of my leg, and do I dock there?" (`docks`). Movement, docking, repair,
-- refuelling, upkeep visits, speed and the stuck-guard are shared, so every
-- job behaves the same way between decisions.
local L=require('src.locations')
local G=require('src.travelgraph')
local Fields=require('src.fields')
local T=require('src.tuning')
local data=require('src.data')
local Repairs=require('src.npc_repair')
local Supplies=require('src.supplies')
local Trace=require('src.alife_trace')
local Tasks=require('src.tasks')
local Actions=require('src.npc_actions')
local Access=require('src.npc_access')
local N={}
local deps={}
function N.install(d) for k,v in pairs(d) do deps[k]=v end end

-- One decision controller. Task handlers supply execution hooks, not AI loops.
local searches=setmetatable({},{__mode='k'})
-- Physical dwell and job-search throttling have independent saved clocks.
-- Board searches made and turned away for want of allowance (the economy
-- model reports them: many turned away means the A-Life waits on the board).
function N.searchStats(u) local b=searches[u];return b and b.used or 0,b and b.denied or 0 end
function N.readyAt(r) return math.max(r.untilTime or 0,r.nextDecisionAt or 0) end
local function defer(u,r,at,seconds)
 r.untilTime=r.untilTime or at
 r.nextDecisionAt=math.max(at,u.clock or at)+seconds
end
N.controller={name='npc',
 docks=function(r,id)
  local t=r.task
  return not t or L.canonical(id)==L.canonical(t.phase=='pickup' and t.source or t.recoveryStop or t.target)
 end,
 complete=function(c)
  local node=L.canonical(c.node)
  local task=c.r.task
  if task and task.recoveryStop==node and not c.e and c.r.state=='idle'
   and require('src.dock_room').room(c.u,c.r,node) then N.beginDocked(c.r,node,c.clock,c.u) end
  Tasks.arrive(c.u,c.r,task and task.kind=='ship_delivery' and c.node or node,c.clock,c.game)
  -- just loaded at the pickup: fill the spare hold with more jobs on the way
  local t=c.r.task
  if t and t.phase=='delivery' and t.source==node then require('src.npc_agenda').extend(c.u,c.r,node,c.clock) end
 end,
 next=function(c)
  local u,r,node,clock=c.u,c.r,L.canonical(c.node),c.clock
  local work=N.work(r)
  if work and work.continue then
   local plan=work.continue(c)
   if plan then return plan end
  end
  if (r.nextTaskAt or 0)>clock then return {wait=r.nextTaskAt-clock} end
  -- squad ships take their work from the squad, not the board (src/squads.lua)
  if r.squad and not r.task then
   local plan=require('src.squads').plan(c)
   if plan then return plan end
  end
  if not r.task then
   -- The board search allowance is counted in game time: T.taskChoosePerTick
   -- searches per T.alifeLocalTick, however the clock is stepped. Live play
   -- steps once a frame and gets one a step (reading the whole board is the
   -- longest thing a record does, and two in one step was a step you could
   -- see); a coarse step (the fast soak, the economy capture) gets the
   -- searches its seconds are worth, not one for the whole universe.
   local now=u.clock or clock
   local rate=T.taskChoosePerTick/T.alifeLocalTick
   local budget=searches[u]
   if not budget then budget={at=now,credit=T.taskChoosePerTick,step=0,used=0,denied=0};searches[u]=budget end
   if budget.at~=now then
    local dt=math.max(0,now-budget.at)
    budget.credit=math.min(math.max(T.taskChoosePerTick,dt*rate),budget.credit+dt*rate)
    budget.at=now;budget.step=0;budget.stepMax=math.max(1,math.floor(dt*rate))
   end
   if budget.credit<1 or budget.step>=(budget.stepMax or 1) then budget.denied=budget.denied+1;return {wait=T.alifeLocalTick} end
   budget.credit=budget.credit-1;budget.step=budget.step+1;budget.used=budget.used+1
  end
  local task=Tasks.choose(u,r,node,clock)
  if not task then return end
  -- loaded here: fill the spare hold with more jobs on the way
  if task.phase=='delivery' and node==task.source then require('src.npc_agenda').extend(u,r,node,clock) end
  r.taskWorker=true;r.nextTaskAt=nil
  local target=task.phase=='pickup' and task.source or task.recoveryStop or task.target
  local allowed=Access.canStop(r,target,u)
  if task.phase=='pickup' and not Access.canStop(r,task.target,u) then allowed=false end
  local route=allowed and Tasks.plan(r,task.kind=='ship_delivery' and c.node or node,clock)
  if not route and task.kind=='transport' and task.phase=='delivery' then
   if allowed and task.recoveryStop==node then return {wait=T.freightStallTime} end
   local Transport=require('src.transport')
   local source=Transport.returnStation(task)
   local mode=Transport.recoveryMode(u,task,source,clock)
   if mode=='return' and not (task.recoveryTried and task.recoveryTried[source])
    and Access.canDock(r,source,u)
    and require('src.dock_room').capacity(source,r.ship.hull)>0 then
    route=Transport.route(node,source,clock)
    if route then task.recoveryStop=source end
   end
   if not route and not allowed then
    local place=L.byId[node]
    local x,y=L.position(node,clock)
    for _,stop in ipairs(Transport.recoveryStops(u,r,task,place.area,x,y,clock)) do
     if stop.station~=node then
      route=Transport.route(node,stop.station,clock)
      if route then task.recoveryStop=stop.station;break end
     end
    end
   end
   if not route and c.wasDocked and Access.canDock(r,node,u) and Transport.recoveryMode(u,task,node,clock) then
    task.recoveryStop=node
    Transport.unloadRecovery(u,r,task,node,clock)
    return {wait=T.alifeLocalTick}
   end
   if not route and (not allowed or Transport.embargoed(task)) then
    if Transport.hasPrepaid(task) then Transport.cancelPrepaid(u,r,task,'delivery blocked',clock)
    else Tasks.release(u,r,'delivery blocked',clock) end
    r.taskStatus=nil
    return {wait=T.alifeLocalTick}
   end
  end
  if not route and task.kind=='passenger' and task.phase=='delivery' and not allowed then
   route=require('src.passengers').divert(u,r,task,node,clock)
   if route and #route<=1 then Tasks.arrive(u,r,node,clock,c.game);return {wait=T.alifeLocalTick} end
   if route then r.taskStatus='diverting passengers to a residential station'
   else Tasks.release(u,r,'destination closed',clock);return {wait=T.alifeLocalTick} end
  end
  if not route then
   if task.phase=='delivery' and (task.kind=='transport' or task.kind=='ship_delivery') then
    r.taskStatus=allowed and 'waiting for a freight route' or 'waiting for docking access'
    return {wait=T.freightStallTime}
   end
   Tasks.release(u,r,allowed and 'no route' or 'docking access denied',clock)
   return
  end
  return {route=route,wait=task.duration,dock=task.dock}
 end,

}

-- Speed -----------------------------------------------------------------------
-- One cruise speed for every NPC. The ship only nudges it (±15%), by how
-- its thrust-to-mass compares with the reference hull's, so a pirate, a
-- hauler and a salvager crossing the same region take about the same time.
local reference
local function agility(hull,loadout)
 local s=require('src.stats').compute(hull,loadout or hull.loadout)
 return (s.thrust or 0)/math.max(1,s.mass or 1)
end
function N.cruise(ship)
 local hull=ship and data.hulls[ship.hull]
 if not hull then return T.npcCruise end
 if not reference then
  local ref=data.hulls[T.npcCruiseReferenceHull]
  reference=ref and agility(ref) or 0
 end
 if reference<=0 then return T.npcCruise end
 local factor=math.max(1-T.npcCruiseSpread,math.min(1+T.npcCruiseSpread,agility(hull,ship.loadout)/reference))
 return T.npcCruise*factor
end
-- The speed an NPC actually covers a long leg at. On screen the trader AI
-- lights the burner on long clear legs and cruises at up to
-- T.aiBoostCruise x cruise, capped at 85% of the hull's top speed
-- (src/ai.lua). The off-map simulation must move ships at that same pace,
-- or a faster hull (or a higher cruise) never shortens a trip off screen.
function N.travelSpeed(ship)
 local cruise=N.cruise(ship)
 local hull=ship and data.hulls[ship.hull]
 if not hull or not hull.drag or hull.drag<=0 then return cruise end
 local s=require('src.stats').compute(hull,ship.loadout or hull.loadout)
 local thrust=math.max(s.thrust or 0,(s.sideThrust or 0)*T.sideScale)*T.FORCE_PER_KN*T.thrustScale
 local k=hull.drag*T.dragScale
 if k<=0 then return cruise end
 local top=math.sqrt(thrust/k)
 return math.max(cruise,math.min(cruise*T.aiBoostCruise,top*.85))
end
-- The reference hull's travel speed: the pace the fixed trip estimates
-- (passenger journey times) were written for.
local refTravel
function N.referenceTravel()
 if not refTravel then
  local ref=data.hulls[T.npcCruiseReferenceHull]
  refTravel=ref and N.travelSpeed({hull=T.npcCruiseReferenceHull}) or T.npcCruise
 end
 return refTravel
end
-- The live ship's cruise, for onscreen steering.
function N.liveCruise(e)
 return e.npcCruise or (e.alifeRecord and e.alifeRecord.speed) or (e.def and e.def.ai and e.def.ai.cruise) or T.npcCruise
end
-- Approaching something to work it (a pickup, a wreck, a container): slow in.
function N.approach(e,d,stand)
 return math.min(N.liveCruise(e),math.max(20,(d-(stand or 0))*.6))
end

-- Active work supplies execution hooks; a ship's identity does not select them.
function N.work(r) return r and r.task and Tasks.definitions[r.task.kind] end
function N.context(game,r,clock,e,dt,AI,u)
 return {game=game,u=u or game.universe,r=r,clock=clock,e=e,dt=dt,AI=AI}
end
function N.runActions(ctx)
 if ctx.r.task then ctx.r.stuckSince=nil;ctx.r.waitingHomeBerth=nil end
 local current=ctx.r.action
 if current and current.pausedAt and ctx.r.state=='docked' and Actions.definitions[current.kind].positioning then
  Actions.cancel(ctx,'replan work after docking');current=nil
 end
 if current and Actions.definitions[current.kind].route and current.fromJob then return Actions.step(ctx) end
 if current and not Actions.definitions[current.kind].route
  and not (current.kind=='hold' and not current.fromJob and ctx.decide~=false) then
  local fromJob=current.fromJob
  local handled=Actions.step(ctx)
  return fromJob or handled and ctx.r.action~=nil
 end
 -- a detour for rare ore it passes, whatever the job (src/prospect.lua)
 if ctx.e and ctx.decide~=false then
  local spec=require('src.prospect').nextAction(ctx)
  if spec then
   local a=Actions.request(ctx,spec);a.fromJob=true;a.prospect=true
   Actions.step(ctx);return true
  end
 end
 local work=N.work(ctx.r)
 if work and work.nextAction and ctx.decide~=false then
  local spec=work.nextAction(ctx)
  if spec then
   local a=Actions.request(ctx,spec);a.fromJob=true
   Actions.step(ctx);return true
  end
 end
 -- thinkWork refreshes ordinary live routes and steps them below. Offline
 -- advancement and departure decisions still process their action here.
 if ctx.r.action and ctx.dt==nil then Actions.step(ctx) end
 return false
end
function N.routeAction(ctx)
 local r=ctx.r;local target=r.route and r.route[#r.route]
 if not target then return end
 local kind=r.state=='idle' and not r.waitingHomeBerth and 'hold' or N.docksAt(r,target,ctx.u) and 'dock' or 'travel'
 Actions.request(ctx,{kind=kind,target={provider='location',id=target},untilTime=N.readyAt(r)})
end
-- The offline model progresses by leg deadlines. Watch live legs using
-- distance to the current stop and the time actually spent trying to fly.
function N.recoverFreight(ctx)
 local e,r,clock=ctx.e,ctx.r,ctx.clock
 local task=r.task
 if not task or task.kind~='transport' or r.state~='travel' or r.encounter or not e.route then return end
 if r.action and not Actions.definitions[r.action.kind].route then return end
 local index=e.routeIndex or 1
 local stop=e.route[index]
 local place=stop and not stop.removed and L.byId[stop.locationId]
 if not place or not require('src.fields').holds(ctx.game,place.area) then return end
 local x,y=e.body:getPosition()
 local sx,sy=ctx.AI.stopPoint(stop,e)
 local distance=math.sqrt((sx-x)^2+(sy-y)^2)
 local watch=task.freightRecovery
 if not watch or watch.stop~=stop.locationId or watch.phase~=task.phase
  or watch.index~=index or distance<watch.distance-T.freightProgressDistance then
  task.freightRecovery={stop=stop.locationId,index=index,phase=task.phase,distance=distance,at=clock,elapsed=0}
  if not task.recoveryStop then r.taskStatus=nil end
  return
 end
 local elapsed=clock-watch.at
 watch.at=clock
 if elapsed<=0 or elapsed>2*T.npcDecisionInterval or require('src.queue').holding(ctx.game,e,stop)
  or e.dockApproach and e.dockApproach.stop==stop and e.dockApproach.crossing then return end
 watch.elapsed=watch.elapsed+elapsed
 local limit=task.phase=='delivery' and watch.retried and 2*T.freightStallTime or T.freightStallTime
 if watch.elapsed<limit then return end
 watch.elapsed=0
 if task.phase=='pickup' and watch.retried then
  Tasks.release(ctx.u,r,'pickup stalled',clock)
  Trace.note(r,clock,'freight','released an uncollected shipment after a stalled retry')
  local nextTask=r.task
  local target=nextTask and (nextTask.phase=='pickup' and nextTask.source or nextTask.recoveryStop or nextTask.target)
  if not target then
   local best=math.huge
   for _,id in ipairs(L.stations(place.area)) do
    if L.canonical(id)~=L.canonical(task.source) and Access.canDock(r,id,ctx.u) then
     local px,py=L.position(id,clock)
     local d=(px-x)^2+(py-y)^2
     if d<best then target,best=id,d end
    end
   end
  end
  if target then N.travel(ctx.game,r,target,clock) end
  return
 end
 if task.phase=='delivery' and watch.retried then
  local Transport=require('src.transport')
  if task.recoveryStop then
   task.recoveryTried=task.recoveryTried or {}
   task.recoveryTried[task.recoveryStop]=true
  else
   local fence=not task.recoveryTried and Transport.freightFence(ctx.u,r,task,stop.locationId,clock,e.cargo or {})
   if fence and N.travel(ctx.game,r,fence,clock,'fence') then
    Transport.abscond(ctx.u,r,task,fence,clock)
    N.routeAction(ctx)
    require('src.alife').bindRoute(ctx.game,e,r)
    Trace.note(r,clock,'freight','absconded with freight')
    return
   end
  end
  local source=Transport.returnStation(task)
  local options=Transport.recoveryStops(ctx.u,r,task,place.area,x,y,clock)
  if (not task.recoveryTried or not task.recoveryTried[source])
   and Transport.recoveryMode(ctx.u,task,source,clock)=='return'
   and Access.canDock(r,source,ctx.u)
   and require('src.dock_room').capacity(source,r.ship.hull)>0 then
   table.insert(options,1,{station=source,mode='return'})
  end
  local attempted={}
  for _,option in ipairs(options) do
   task.recoveryStop=option.station
   local planned=not attempted[option.station] and N.travel(ctx.game,r,option.station,clock)
   attempted[option.station]=true
   if planned then
    task.freightRecovery=nil
    e.dockApproach,e.detour,e.pathAsk,e.navigation=nil,nil,nil,nil
    r.taskStatus=option.mode=='return' and 'returning undelivered freight' or 'transferring stalled freight'
    Trace.note(r,clock,'freight',r.taskStatus)
    return
   end
  end
  task.recoveryStop=nil
  -- Nowhere to deliver and nowhere to return: a prepaid load is cancelled
  -- (buyer refunded, cargo removed) rather than retried forever.
  if Transport.hasPrepaid(task) and not Access.canStop(r,task.target,ctx.u) then
   Transport.cancelPrepaid(ctx.u,r,task,'delivery blocked',clock)
   Trace.note(r,clock,'freight','cancelled prepaid freight: no delivery or return possible')
   return
  end
 end
 watch.retried=true
 e.dockApproach,e.detour,e.pathAsk,e.navigation=nil,nil,nil,nil
 local target=task.phase=='pickup' and task.source or task.recoveryStop or task.target
 local replanned=N.travel(ctx.game,r,target,clock)
 r.taskStatus=replanned and 'retrying stalled freight route' or 'waiting for a freight route'
 Trace.note(r,clock,'freight',r.taskStatus)
 -- A replan may itself change the waypoint. Give it a fresh baseline,
 -- without recording the change as progress made by the ship.
 local nextIndex=e.routeIndex or 1
 local nextStop=e.route and e.route[nextIndex]
 if nextStop then
  local nx,ny=ctx.AI.stopPoint(nextStop,e)
  watch.stop,watch.index,watch.distance=nextStop.locationId,nextIndex,math.sqrt((nx-x)^2+(ny-y)^2)
 end
end

function N.thinkWork(game,e,dt,AI)
 local r=game.universe.npcs[e.alifeId];if not r then return false end
 e.tractorTarget=nil;e.intent.tractor=false
 local ctx=N.context(game,r,game.universe.clock,e,dt,AI)
 ctx.decide=e.aiDecision
 -- (a ship that has just crossed into its cycler's map flies in and docks
 -- there as plain traffic: its record is on its cycler leg, with no job
 -- here to think about)
 if e.alifeEgress or e.alifeAboard or e.driverTractor or e.launch or e.dockState then
  Actions.pause(ctx,'controlled transit');AI.trade(game,e,dt);return true
 end
 if ctx.decide~=false and not e.dockExit then
  local stop=e.route and e.route[e.routeIndex or 1]
  local place=stop and L.byId[stop.locationId]
  if place and place.kind=='station' then
   if stop.kind=='station' and not Access.canStop(r,place.id,ctx.u) then
    e.dockApproach=nil
    require('src.queue').dropDock(r,ctx.u)
    require('src.alife').bindRoute(game,e,r)
   elseif stop.kind=='waypoint' and N.docksAt(r,place.id,ctx.u) then
    require('src.alife').bindRoute(game,e,r)
   end
  end
  N.recoverFreight(ctx)
 end
 if r.action and r.action.completed then Actions.step(ctx) end
 local work=N.work(r)
 if work and work.before and ctx.decide~=false then work.before(ctx) end
 if N.runActions(ctx) then return true end
 if ctx.decide~=false then N.updateOnline(game,e) end
 N.routeAction(ctx)
 return Actions.step(ctx)
end

-- Docking ---------------------------------------------------------------------
-- Does the ship stop (dock) at `id`? Shared rules first, then the job's.
function N.docksAt(r,id,u)
 if not Access.canStop(r,id,u) then return false end
 if r.worldRecovery then return id==r.worldRecovery.target end
 if r.service then return require('src.upkeep').isStation(r,id) end
 local action=r.action
 if action and action.target and (action.kind=='dock' or action.kind=='travel') and L.canonical(action.target.id)==L.canonical(id) then
  return action.kind=='dock'
 end
 local work=N.work(r)
 if work and work.docks then return work.docks(r,id) and L.get(id).kind=='station' end
 local j=N.controller
 if j and j.docks then return j.docks(r,id) and L.get(id).kind=='station' end
 return false
end

-- Arrive at the end of a leg: dock at a station the job wants, otherwise hold
-- position. Docking always repairs and restocks, whatever the job.
local function visitStay(r,node)
 if r.service then return T.alifeStay end
 local work=N.work(r);local j=N.controller
 return (work and work.stay and work.stay(r,node)) or (j and j.stay and j.stay(r,node)) or T.alifeStay
end
function N.beginDocked(r,node,at,u,minimum)
 if not Access.canStop(r,node,u) then return false end
 require('src.crew_fatigue').settle(r,at)
 r.state='docked';r.node=node;r.area=L.get(node).area;r.nextDecisionAt=nil;r.waitingHomeBerth=nil;r.waitingBerth=nil;r.dockedAt=at
 if L.get(node).kind=='station' then r.dockBerth=require('src.dock_room').offlineBerth(u,r,node);r.dockPlaced=true end
 require('src.prospect').sell(u,r,node)
 require('src.transport').sellOwned(u,r,node)
 Repairs.begin(r,node,at,minimum or visitStay(r,node),u)
 return true
end
function N.arrive(r,node,at,u,game)
 require('src.crew_fatigue').settle(r,at)
 r.offset,r.pose=nil,nil
 -- offline, a leg through a belt sometimes turns up rare ore
 if not Live.awake(game,r.id) and r.area then require('src.prospect').offlineFind(u,r,r.area) end
 r.node=node;r.area=L.get(node).area;r.transit=nil
 r.route={node,node};r.index=1
 r.nextDecisionAt=nil
 local allowed=Access.canStop(r,node,u)
 local stay=allowed and visitStay(r,node) or 0
 -- (a station with no place left for this hull: it holds off outside for
 -- the visit instead of docking on top of the ships already there)
 if L.get(node).kind=='station' and N.docksAt(r,node,u) and require('src.dock_room').room(u,r,node) then
  N.beginDocked(r,node,at,u,stay)
  Supplies.docked(r,node,u)
  if not r.task and r.homeStation==node then r.taskStatus='idle at home' end
 else
  r.state='idle';r.untilTime=at+stay
  if L.get(node).kind=='station' then require('src.dock_room').holdOutside(u,r,node,at) end
  if allowed and not r.task and r.homeStation==node then r.waitingHomeBerth=true;r.taskStatus='waiting for home parking' end
 end
 if r.action and (r.action.kind=='travel' or r.action.kind=='dock') then
  local ctx={u=u or {},game=game,r=r,clock=at}
  if allowed then Actions.complete(ctx) else Actions.cancel(ctx,'docking access denied') end
 end
end

-- Leave along `route` (a node list starting where the ship is).
local function go(r,route,at,ctx)
 if not route or #route==0 then return false end
 ctx=ctx or {u={},r=r,clock=at}
 -- a cycler to catch: wait docked here until it's time to go and meet
 -- the hull, rather than out in space (src/npc_cycler.lua)
 -- (once: a hold that's run out goes, even if the estimate has moved)
 if r.cyclerHold and at>=r.cyclerHold.leave then
  -- (the hull it waited for is the one it goes to catch: CT.start reads
  -- this rather than picking again, which could choose another)
  r.cyclerPick={loop=r.cyclerHold.loop,hull=r.cyclerHold.hull,depart=r.cyclerHold.depart}
  r.cyclerHold=nil
 elseif (ctx.wasDocked or r.state=='docked') and ctx.u and ctx.u.npcs and route[1]==(r.node or route[1])
  and Access.canStop(r,route[1],ctx.u) then
  local CT=require('src.npc_cycler')
  local leave,ride=CT.hold(r,route,at)
  if leave then
   r.state='docked';r.node=route[1];r.untilTime=leave;r.nextDecisionAt=nil
   r.taskStatus='docked until its cycler is due'
   r.cyclerHold={loop=ride.loop,hull=ride.hull,depart=ride.depart,leave=leave}
   require('src.alife_trace').note(r,at,'cycler','docked until '..CT.hullName(ride.loop,ride.hull)..' is due')
   return true
  end
 elseif r.state=='idle' and ctx.u and ctx.u.npcs and route[1]==(r.node or route[1])
  and L.get(route[1]).kind~='station' then
  -- the same out at a drill or a buoy (a miner done at its rock): it
  -- stays where it is until it's time to go, rather than fly straight to
  -- the stop and sit there for minutes with every other ship waiting
  local CT=require('src.npc_cycler')
  local leave,ride=CT.hold(r,route,at)
  if leave then
   r.node=route[1];r.untilTime=leave;r.nextDecisionAt=nil
   r.taskStatus='waiting here until its cycler is due'
   r.cyclerHold={loop=ride.loop,hull=ride.hull,depart=ride.depart,leave=leave}
   require('src.alife_trace').note(r,at,'cycler','waiting here until '..CT.hullName(ride.loop,ride.hull)..' is due')
   return true
  end
 end
 local x,y=Actions.actorPosition(ctx)
 if not ctx.startingAction then Actions.cancel(ctx,'new route') end
 r.nextDecisionAt=nil
 if #route==1 then route={route[1],route[1]} end
 r.route=route;r.index=1;r.offset=nil;r.pose=nil
 deps.start(r,at,2)
 if x and L.get(route[1]).area==r.area then
  local bx,by=L.position(route[1],at);r.offset={x=x-bx,y=y-by,progress=0}
 end
 if not ctx.startingAction then N.routeAction(ctx) end
 return true
end
N.go=go

-- Route action start: configure the existing graph/berthing kernel without
-- recursively requesting another action. New jobs can request travel/dock.
function N.beginRoute(ctx,action)
 local r=ctx.r;local target=action.target.id
 if not L.byId[target] or action.kind=='dock' and not Access.canStop(r,target,ctx.u) then return false end
 if r.route and r.route[#r.route]==target and (r.state=='travel' or r.state=='transit') then return true end
 local moving=r.state=='travel' or r.state=='transit'
 if moving then
  -- on or turn round, whichever is the shorter way (src/alife.lua)
  local x,y;if ctx.e and ctx.e.body and not ctx.e.body:isDestroyed() then x,y=ctx.e.body:getPosition() end
  if not require('src.alife').redirect(r,target,ctx.clock,x,y) then return false end
 else
  local from=r.node or r.route[r.index]
  local route=G.live(from,target,ctx.clock);if not route then return false end
  ctx.startingAction=true;go(r,route,ctx.clock,ctx);ctx.startingAction=nil
 end
 if ctx.e then require('src.alife').bindRoute(ctx.game,ctx.e,r) end
 return true
end

function N.travel(game,r,target,clock,purpose)
 local allowed
 if purpose then allowed=Access.canDock(r,target,game.universe,purpose)
 else allowed=Access.canStop(r,target,game.universe) end
 if not allowed then return false end
 local ctx=N.context(game,r,clock,Live.here(game,r.id))
 if ctx.e then require('src.alife').capture(game,ctx.e,false) end
 if r.state=='travel' then
  local x,y;if ctx.e and ctx.e.body and not ctx.e.body:isDestroyed() then x,y=ctx.e.body:getPosition() end
  if not require('src.alife').redirect(r,target,clock,x,y) then return false end
  Actions.cancel(ctx,'new destination')
  N.routeAction(ctx)
 else
  local route=G.live(r.node or r.route[r.index],target,clock)
  if not route then return false end
  go(r,route,clock,ctx)
 end
 if ctx.e then require('src.alife').bindRoute(game,ctx.e,r) end
 return true
end

-- Idle ships have a persistent base rather than an endless local circuit.
local function returnHome(r,node,at,ctx)
 -- a wildcat's home is its site, never an NPC home station
 if r.wildcat then
  return ctx.game and ctx.game.universe and require('src.wildcats').goHome(ctx.game,r,'no prey') or false
 end
 local home=require('src.npc_home').get(r,ctx.u)
 if not home or home==node or not Access.canDock(r,home,ctx.u) then return false end
 local route=G.live(node,home,at,true)
 if not route then r.taskStatus='waiting for a route home';return false end
 Trace.note(r,at,'npc','no work at '..node..' -> returning home to '..home)
 r.taskStatus='returning home';r.waitingHomeBerth=nil
 r.stuckSince=nil
 return go(r,route,at,ctx)
end
local function idleState(u,r,node)
 return L.get(node).kind=='station' and N.docksAt(r,node,u)
  and require('src.dock_room').room(u,r,node) and 'docked' or 'idle'
end

-- Decide what to do next, standing at `node` at time `at`. Returns true when
-- the ship has started moving (or was given something to wait for).
function N.decide(u,r,node,at,game)
 if at<N.readyAt(r) then return false end
 if require('src.alife').goneBase(r,at) then return true end
 -- (fatigue first, while the record still says how it spent the time)
 require('src.crew_fatigue').settle(r,at)
 r.nextDecisionAt=nil
 local j=N.controller;if not j then return false end
 local ctx=N.context(game or {universe=u},r,at,Live.here(game,r.id),nil,nil,u)
 ctx.node=node
 ctx.wasDocked=r.state=='docked'
 if ctx.e then ctx.AI=require('src.ai') end
 if N.runActions(ctx) then return true end
 if j.complete then j.complete(ctx) end
 if r.state=='docked' and Access.canStop(r,node,u) then Supplies.docked(r,node,u) end
 -- Upkeep (fuel, repair, supplies) comes before work, from any state.
 -- A hub satellite nearby serves fuel and supplies on the spot.
 if require('src.sat_jobs').hubVisit(ctx) then return true end
 local Upkeep=require('src.upkeep')
 if r.state=='docked' then r.state='idle';r.node=node end
 if Upkeep.plan(r,at,nil,u) then return true end
 -- between jobs at home: swap into a spare hull, or buy one (src/npc_assets.lua)
 if require('src.npc_assets').consider(ctx) then return true end
 -- a raider home from a fence run (rested, refitted, nothing to do) goes out
 -- hunting again: only a new launch was ever sent out, so two-thirds of the
 -- pirates sat at their bases for good, broke
 if not r.task and not r.piracy and not r.wildcat and r.populationGroup=='pirate'
  and r.homeStation and L.canonical(node)==L.canonical(r.homeStation) and game then
  local hunt=require('src.security').huntingGround(u,node,at)
  if hunt and require('src.piracy').deploy(game,r,node,hunt) then r.stuckSince=nil;return true end
 end
 local plan=j.next(ctx)
 if plan and plan.route then
  r.stuckSince=nil;r.waitingHomeBerth=nil
  if #plan.route<=1 or (#plan.route==2 and plan.route[1]==plan.route[2]) then
   -- work right here: hold (or stay docked) for its duration
   if not (plan.dock and L.get(node).kind=='station' and N.beginDocked(r,node,at,u,plan.wait or T.alifeStay)) then r.state='idle';r.untilTime=at+(plan.wait or T.patrolInspect) end
   r.node=node;r.route={node,node};r.index=1
   return true
  end
  return go(r,plan.route,at,ctx)
 end
 if plan and plan.wait then
  defer(u,r,at,plan.wait)
  r.state=idleState(u,r,node)
  return true
 end
 -- Existing work keeps ownership; only genuinely jobless ships go home.
 r.stuckSince=r.stuckSince or at
 if not r.task then
  local home=require('src.npc_home').get(r,u)
  if at-r.stuckSince>=T.npcIdleHomeDelay and returnHome(r,node,at,ctx) then return true end
  r.waitingHomeBerth=home==node and not require('src.dock_room').room(u,r,node) or nil
  if home==node then r.taskStatus=r.waitingHomeBerth and 'waiting for home parking' or 'idle at home' end
 end
 r.state=idleState(u,r,node)
 defer(u,r,at,j.retry or 10)
 return false
end

-- The offline loop: complete every event up to `clock`.
function N.advance(r,clock,u,game)
 if r.state=='dead' or r.state=='escaped' then return end
 if r.encounter then Actions.pause({u=u,r=r,clock=clock},'combat');return end
 local ctx={u=u,game=game or {universe=u},r=r,clock=clock}
 local work=N.work(r)
 if work and work.before then work.before(ctx) end
 for _=1,128 do
  if not r.worldRecovery and N.runActions(ctx) then return end
  if r.state=='travel' or r.state=='transit' then
   -- (a ship queued at a driver or a dock waits its turn at the end of the leg)
   local at=require('src.queue').due(r,u)
   if clock<at then return end
   if r.index<#r.route and not N.docksAt(r,r.route[r.index],u) then deps.start(r,at,r.index+1)
   else N.arrive(r,r.route[r.index],at,u,game) end
  elseif r.state=='docked' or r.state=='idle' then
   local node=r.node or r.route[r.index]
   if r.state=='docked' and Access.canStop(r,node,u) then Repairs.advance(r,clock,node,u) end
   require('src.reactor_fuel').observe(u,r,clock)
   if r.state=='docked' and not Access.canStop(r,node,u) then r.untilTime,r.nextDecisionAt=clock,nil end
   if clock<N.readyAt(r) then return end
   local at=N.readyAt(r)
   if r.worldRecovery then require('src.world_reconcile').resume(u,r,at) end
   if not N.decide(u,r,node,at,game) then return end
   if r.state~='travel' and r.state~='transit' and (r.untilTime or 0)<=at then return end
  else return end
 end
end

-- Online: a live ship docked at `station` asks to leave. The same decision
-- the offline loop makes; the live ship then follows the record's new route.
function N.departOnline(game,e,station)
 local r=game.universe.npcs[e.alifeId]
 if not Access.canStop(r,station.locationId,game.universe) then
  r.untilTime,r.nextDecisionAt=game.universe.clock,nil
 end
 if game.universe.clock<N.readyAt(r) then return false end
 local A=require('src.alife')
 A.capture(game,e,false)
 local node=station.locationId
 if r.worldRecovery then require('src.world_reconcile').resume(game.universe,r,game.universe.clock) end
 r.state='docked';r.node=node
 N.decide(game.universe,r,node,game.universe.clock,game)
 -- deliveries, sales and loot unloading changed the hold: keep the live ship in step
 e.cargo=require('src.persistence').copy(r.ship.cargo)
 if e.hold and r.ship.hold then e.hold=require('src.inventory.hold').deserialize(r.ship.hold,function(id) return data.items[id]~=nil end)
 elseif e.hold then require('src.inventory.hold').sync(e.hold,e.cargo) end
 require('src.ship').updateMass(e)
 -- work right off this station that it doesn't dock for (a satellite job
 -- whose hauler loads here and flies out to the satellite): it holds
 -- outside, so it leaves now rather than sitting docked until its stay
 -- runs out
 local holdsOutside=r.state=='idle' and not N.docksAt(r,node,game.universe)
 if r.state~='travel' and r.state~='transit' and not holdsOutside then r.state='docked';return false end
 e.npcDeparture=true
 return true
end

-- Online: the live ship has reached the last stop of its route without
-- docking (a buoy, an inspection point). Same arrival as offline.
function N.holdOnline(game,e,node)
 local r=game.universe.npcs[e.alifeId]
 local A=require('src.alife')
 A.capture(game,e,false)
 N.arrive(r,node,game.universe.clock,game.universe,game)
 A.bindRoute(game,e,r)
end

-- Online: a live ship holding position whose stay is over.
function N.updateOnline(game,e)
 local r=game.universe.npcs[e.alifeId]
 if not r or r.state~='idle' or r.encounter or game.universe.clock<N.readyAt(r) then return end
 local A=require('src.alife')
 A.capture(game,e,false)
 r.ship.armor=e.armor;r.ship.cargo=require('src.persistence').copy(e.cargo)
 if e.hold then r.ship.hold=require('src.inventory.hold').serialize(e.hold) end
 N.decide(game.universe,r,r.node,game.universe.clock,game)
 A.bindRoute(game,e,r)
end
return N
