-- Residential stations and passenger contracts.
--
-- A residential station (place.residential, authored in src/world_layout.lua)
-- does two things, independently of anything else it does:
--
--   * It posts passenger contracts along its authored routes: commutes to
--     workplaces (and back), and visits to other residential stations. How
--     many are open at once is a rule on its population, not a simulation
--     of people: no residents, salaries or schedules are kept.
--   * It is a preferred home for idle ships. They park in its berths like
--     at any home, and leave when work turns up (src/npc.lua).
--
-- A contract is an ordinary offer on the shared task board (src/tasks.lua),
-- kind 'passenger': players take it from the Jobs tab
-- (src/player_contracts.lua), NPCs choose it through their usual work
-- preferences. The party rides one to a climate cell, so climate space
-- decides who may take it; comfort and useful speed decide the fare, which
-- locks when the contract is accepted.
local Tasks=require('src.tasks')
local Fields=require('src.fields')
local L=require('src.locations')
local G=require('src.travelgraph')
local T=require('src.tuning')
local data=require('src.data')
local Transport=require('src.transport')
local P={item='passengers',vip='vip'}

-- Configuration ----------------------------------------------------------------
function P.config(id)
 local place=id and L.byId[L.canonical(id)]
 return place and place.residential
end
function P.stations()
 local out={}
 for id,place in pairs(L.byId) do
  if place.kind=='station' and place.residential and not place.accessOf then out[#out+1]=id end
 end
 table.sort(out)
 return out
end
-- Open contracts this many at once at most: the demand rule.
function P.cap(id)
 local c=P.config(id);if not c then return 0 end
 return math.max(1,math.min(T.passengerMaxOutstanding,math.floor((c.population or 0)/T.passengerResidentsPerContract+.5)))
end
function P.state(u)
 u.passengers=u.passengers or {next={},seed=7919,posted=0,expired=0,delivered=0,fares=0}
 return u.passengers
end
-- Contracts a residential station's demand has out: posted, accepted, or
-- aboard a ship. A delivered or expired one no longer counts.
function P.outstanding(u,home)
 local n=0
 for _,o in pairs(Tasks.state(u).offers) do
  if o.kind=='passenger' and o.home==home then n=n+1 end
 end
 return n
end
function P.offers(u,filter)
 local out={}
 for _,o in pairs(Tasks.state(u).offers) do
  if o.kind=='passenger' and (not filter or filter(o)) then out[#out+1]=o end
 end
 table.sort(out,function(a,b)return a.id<b.id end)
 return out
end

-- Seats, comfort and speed ------------------------------------------------------
-- A ship's climate spaces, best seats first: { cells, comfort }.
function P.seats(ship)
 local hull=ship and data.hulls[ship.hull];if not hull then return {} end
 local out={}
 for _,c in ipairs(hull.compartments or {}) do
  if c.kind=='climate' then out[#out+1]={cells=(c[1] or c.w)*(c[2] or c.h),comfort=c.comfort or T.passengerHoldComfort} end
 end
 for _,id in pairs(ship.loadout or {}) do
  local m=id and data.modules[id]
  if m and m.climate then out[#out+1]={cells=m.hold or 0,comfort=m.comfort or T.passengerPodComfort} end
 end
 table.sort(out,function(a,b)return a.comfort>b.comfort end)
 return out
end
function P.seatCount(ship)
 local n=0;for _,s in ipairs(P.seats(ship)) do n=n+s.cells end
 return n
end
-- The party's average comfort, seated best-first (0..1); nil if it can't sit.
function P.comfort(ship,party)
 local left,sum=party,0
 for _,s in ipairs(P.seats(ship)) do
  local n=math.min(left,s.cells);sum=sum+n*s.comfort;left=left-n
  if left<=0 then break end
 end
 if left>0 or party<=0 then return nil end
 return math.max(0,math.min(1,sum/party))
end
local function routeAU(o,clock)
 if o.routeAU then return o.routeAU end
 local route=Transport.route(o.source,o.target,clock) or {}
 local au=0
 for i=2,#route do
  local a,b=L.byId[route[i-1]],L.byId[route[i]]
  if (a.kind=='driver' and b.kind=='driver' or a.cycler and b.cycler) and a.area~=b.area then au=au+Fields.distance(a.area,b.area,clock) end
 end
 o.routeAU=math.floor(au*100+.5)/100
 return o.routeAU
end
P.routeAU=routeAU
-- The journey's two parts, measured along the route when the contract is
-- posted: o.flown, the pixels flown under the ship's own power (local
-- legs and moon lanes), and o.fixed, the seconds no engine can shorten
-- (waiting for and riding a cycler, riding a mass driver's lane, docking
-- at each end). A faster ship shortens only the flown part.
local function measure(o,clock)
 if o.flown then return o end
 local N=require('src.npc')
 local route=Transport.route(o.source,o.target,clock) or {}
 local flown,fixed=0,2*T.passengerDockSeconds
 for i=2,#route do
  local a,b=L.byId[route[i-1]],L.byId[route[i]]
  if a and b then
   if a.area==b.area or Fields.oneMap(a.area,b.area) then
    local ax,ay=L.position(a.id,clock);local bx,by=L.position(b.id,clock)
    flown=flown+math.sqrt((ax-bx)^2+(ay-by)^2)
   else
    -- (the cycler is caught after the flying so far, at reference speed)
    local lane=G.transit(a.id,b.id,clock+fixed+flown/N.referenceTravel())
    if lane and lane.kind=='cycler' then fixed=fixed+lane.duration
    elseif lane and lane.kind=='driver' then fixed=fixed+lane.length/math.max(1,T.laneFlow or 6000)
    elseif lane then flown=flown+(lane.length or 0) end
   end
  end
 end
 o.flown,o.fixed=math.floor(flown+.5),math.floor(fixed+.5)
 return o
end
P.measure=measure
local function legs(o)
 if not o.flown then measure(o,o.posted or 0) end
 return (o.flown or 0)/require('src.npc').referenceTravel(),o.fixed or 0
end
-- Speed incentive share (0..1): how much faster than the reference hull
-- this ship really travels (src/npc.lua N.travelSpeed, against the
-- reference hull): full share at T.passengerSpeedRange faster, times the
-- share of the journey that speed can shorten.
function P.speed(o,ship)
 local N=require('src.npc')
 local k=math.max(0,math.min(1,(N.travelSpeed(ship)/N.referenceTravel()-1)/T.passengerSpeedRange))
 local flown,fixed=legs(o)
 return k*flown/math.max(1,flown+fixed)
end
-- Expected seconds for this ship: flown legs scale with its travel speed.
function P.journey(o,ship)
 local N=require('src.npc')
 local flown,fixed=legs(o)
 return flown*N.referenceTravel()/math.max(1,N.travelSpeed(ship))+fixed
end
-- The reference ship's journey in minutes, as the fare counts it.
function P.minutes(o)
 local flown,fixed=legs(o)
 return (flown+fixed)/60
end
function P.baseFare(o)
 -- paid for the passengers' time aboard, so a long trip between planets
 -- is worth flying (up to a cap: a long cycler wait isn't a windfall),
 -- and for the distance, as freight is
 local minutes=math.min(T.passengerFareMinutesCap,P.minutes(o))
 return (o.party or 0)*(T.passengerFareBase+T.passengerFarePerMinute*minutes+T.passengerFarePerAU*(o.routeAU or 0))*(o.fareMult or 1)
end
-- What this ship would be paid for the contract: the base fare (party x
-- route) with the comfort premium and speed incentive on top, each bounded.
-- nil if the party can't sit aboard.
function P.fare(o,ship)
 local comfort=P.comfort(ship,o.party or 0)
 if not comfort then return nil end
 local base=P.baseFare(o)
 local comfortShare=T.passengerComfortMax*comfort
 local speedShare=T.passengerSpeedMax*P.speed(o,ship)
 local total=math.floor(base*(1+comfortShare+speedShare)+.5)
 return total,{base=math.floor(base+.5),comfort=comfort,comfortShare=comfortShare,speedShare=speedShare}
end
-- The most any ship could earn (for the offer's conditions line).
function P.maxFare(o) return math.floor(P.baseFare(o)*(1+T.passengerComfortMax+T.passengerSpeedMax)+.5) end
-- Lock the fare on accepting: refitting afterwards changes nothing.
function P.lock(t,ship)
 if t.fare then return t.fare end
 local fare,detail=P.fare(t,ship)
 if not fare then return nil end
 t.fare,t.fareDetail=fare,detail
 return fare
end

-- The destination closed to this ship mid-trip: put the party down at the
-- nearest residential station it can dock at instead, for part of the fare.
-- Returns a route, or nil when there is none (the caller releases the job,
-- which disembarks the party).
function P.divert(u,r,t,node,clock)
 if t.phase~='delivery' or t.diverted or t.notable then return end
 local Access=require('src.npc_access')
 local x,y=L.position(node,clock)
 local best,route,bestD
 for _,id in ipairs(P.stations()) do
  if id~=t.target and Access.canStop(r,id,u) and require('src.dock_room').capacity(id,r.ship.hull)>0 then
   local px,py=L.position(id,clock)
   local d=(px-x)^2+(py-y)^2
   if not bestD or d<bestD then
    local path=id==node and {node} or Transport.route(node,id,clock)
    if path then best,route,bestD=id,path,d end
   end
  end
 end
 if not best then return end
 local fare=P.lock(t,r.ship) or 0
 t.fare=math.floor(fare*T.passengerDivertShare+.5)
 -- a broken trip costs standing at the destination's faction, half a failure
 Transport.answer(u,r,t.target,-(1-T.passengerDivertShare))
 t.originalTarget,t.target,t.diverted=t.target,best,true
 return route
end

-- A notable's ride (src/notables.lua): one seat, item 'vip', a fare
-- several times a commuter's, and a comfort floor. Not part of any
-- station's demand cap.
function P.postVIP(u,n,source,target,clock)
 if not Transport.route(source,target,clock) then return end
 local NT=require('data.notables').T
 local o={kind='passenger',source=source,target=target,purpose='vip',party=1,item=P.vip,amount=1,
  notable=n.id,vipName=n.name,faction=n.faction,fareMult=NT.fareMult,comfortMin=NT.comfortMin,standingMin=NT.standingMin,
  timeLimit=NT.deadline,lapseStanding=NT.lapseStanding,deadline=clock+NT.expiry+NT.deadline,
  requires={capabilities={'climate'}},posted=clock,expires=clock+NT.expiry}
 routeAU(o,clock);measure(o,clock)
 return Tasks.post(u,o)
end

-- Generation -------------------------------------------------------------------
local function random(st)
 st.seed=(st.seed*48271)%2147483647
 return st.seed/2147483647
end
local function hash(s)
 local h=0;for i=1,#s do h=(h*31+s:byte(i))%1000003 end
 return h
end
-- Small parties are more usual than large ones, but a full cabin is
-- common enough to matter.
local function party(st)
 local x=random(st)
 return math.max(1,math.min(T.passengerMaxParty,1+math.floor(x^T.passengerPartySkew*T.passengerMaxParty)))
end
function P.post(u,home,clock)
 local st=P.state(u);local c=P.config(home)
 local routes={};local total=0
 for _,route in ipairs(c.routes or {}) do
  if L.byId[route.to] and route.to~=home then routes[#routes+1]=route;total=total+(route.weight or 1) end
 end
 if total<=0 then return end
 local pick=random(st)*total;local route=routes[#routes]
 for _,x in ipairs(routes) do pick=pick-(x.weight or 1);if pick<0 then route=x;break end end
 local source,target=home,route.to
 -- commuters going home: the return half of the traffic
 if route.kind=='work' and random(st)<T.passengerReturnShare then source,target=route.to,home end
 if not Transport.route(source,target,clock) then return end
 local n=party(st)
 local o={kind='passenger',source=source,target=target,home=home,purpose=route.kind or 'visit',
  party=n,item=P.item,amount=n,requires={capabilities={'climate'}},
  posted=clock,expires=clock+T.passengerExpiry}
 routeAU(o,clock);measure(o,clock)
 o=Tasks.post(u,o)
 st.posted=st.posted+1
 return o
end
-- Expire stale offers and post new ones, one station step at a time.
function P.update(u,clock)
 local st=P.state(u)
 for id,o in pairs(Tasks.state(u).offers) do
  if o.kind=='passenger' and o.state=='available' and (o.expires or math.huge)<=clock then
   Tasks.state(u).offers[id]=nil;st.expired=st.expired+1
  end
 end
 for _,id in ipairs(P.stations()) do
  -- (staggered: each station's first post lands at its own point in the interval)
  st.next[id]=st.next[id] or clock+T.passengerInterval*((hash(id)%1000)/1000)
  if clock>=st.next[id] then
   st.next[id]=clock+T.passengerInterval
   -- at its cap, a contract nobody has wanted for a while makes way for a
   -- fresh one: unwanted offers shouldn't hold the station's demand
   if P.outstanding(u,id)>=P.cap(id) then
    local stale
    for _,o in pairs(Tasks.state(u).offers) do
     if o.kind=='passenger' and o.home==id and o.state=='available' and not o.notable and clock-(o.posted or clock)>=T.passengerStale
      and (not stale or o.posted<stale.posted or o.posted==stale.posted and o.id<stale.id) then stale=o end
    end
    if stale then Tasks.state(u).offers[stale.id]=nil;st.expired=st.expired+1 end
   end
   if P.outstanding(u,id)<P.cap(id) then P.post(u,id,clock) end
  end
 end
end

-- The task -----------------------------------------------------------------------
local reach,reachAt={},nil
local function reachable(a,b,clock)
 if not reachAt or clock<reachAt or clock-reachAt>600 then reach,reachAt={},clock end
 local key=a..'|'..b
 if reach[key]==nil then reach[key]=Transport.route(a,b,clock)~=nil or a==b end
 return reach[key]
end
local function seated(r,t) return (r.ship.cargo or {})[t and t.item or P.item] or 0 end
-- Seat the party aboard (in the climate grid; src/inventory/hold.lua).
function P.board(u,r,t)
 local item=t.item or P.item
 if Transport.room(r,item,t.party)<t.party then return false end
 Transport.carry(r,item,t.party)
 local o=Tasks.state(u).offers[t.id];if o then o.loaded=true end
 t.phase='delivery'
 return true
end
local function disembark(r,n,t)
 n=math.min(n,seated(r,t))
 if n>0 then Transport.carry(r,t and t.item or P.item,-n) end
end
Tasks.register('passenger',{
 requires={capabilities={'climate'}},
 plan=function(t,station,clock)
  if t.phase=='pickup' then return G.itinerary(station,t.source,clock) end
  return Transport.route(station,t.target,clock)
 end,
 eligible=function(u,r,o,station,clock)
  -- work elsewhere means flying there empty first, as for freight
  if station~=o.source and (r.task or not L.byId[station]) then return false end
  if not (L.byId[o.source] and L.byId[o.target]) then return false end
  local comfort=P.comfort(r.ship,o.party)
  return Transport.room(r,o.item or P.item,o.party)>=o.party and comfort~=nil and comfort>=(o.comfortMin or 0)
 end,
 feasible=function(u,r,o,station,clock)
  return (station==o.source or reachable(station,o.source,clock)) and reachable(o.source,o.target,clock)
 end,
 score=function(u,r,o,station,clock)
  -- credits per second of the whole job, the run to the pickup included
  local fare=P.fare(o,r.ship) or 0
  local seconds=P.journey(o,r.ship)+(station~=o.source and 180 or 0)
  local p=require('src.personality').ensure(r)
  return fare/math.max(1,seconds)*100*(0.5+(p.ambition or .5))
 end,
 prepare=function(u,r,t,station,clock)
  if not P.lock(t,r.ship) then return false end
  if Transport.room(r,t.item or P.item,t.party)<t.party then return false end
  t.phase='pickup'
  if station==t.source then return P.board(u,r,t) end
  return true
 end,
 complete=function(u,r,t,station,clock)
  if t.settled then return true end
  if t.phase=='pickup' then
   if station~=t.source then return false end
   if not P.board(u,r,t) then Tasks.release(u,r,'no seats for the party',clock) end
   return false
  end
  if station~=t.target then return false end
  if seated(r,t)<t.party then Tasks.release(u,r,'passengers missing',clock);return false end
  disembark(r,t.party,t)
  local fare=t.fare or P.lock(t,r.ship) or 0
  r.credits=(r.credits or 0)+fare
  r.passengerEarnings=(r.passengerEarnings or 0)+fare
  r.lastDestination=station;r.lastOrigin=t.source
  local st=P.state(u);st.delivered=st.delivered+1;st.fares=st.fares+fare
  require('src.simulation_history').note(u,'passengers_delivered',clock,L.byId[station].area,{r.id},
   {taskId=t.id,source=t.source,target=t.target,home=t.home,party=t.party,routeAU=t.routeAU,fare=fare,detail=t.fareDetail},station)
  Tasks.state(u).offers[t.id]=nil
  t.settled=true
  if t.notable then require('src.notables').delivered(u,t,r,station) end
  return true
 end,
 -- A contract given up with the party aboard ends there: they get off,
 -- unpaid, and the demand it held is free again.
 release=function(u,r,t,reason,clock)
  if t.phase~='delivery' then return end
  if r.ship then disembark(r,t.party,t) end
  -- a notable put down mid-run stays where the carrier is (the player's
  -- own contract settles that in src/player_contracts.lua)
  if t.notable and not r.player and not t.settled then require('src.notables').leftAt(u,t.notable,L.canonical(r.node or t.source)) end
  if not t.settled and r.state~='dead' and r.state~='escaped' then Transport.answer(u,r,t.target,-1) end
  Tasks.state(u).offers[t.id]=nil
 end,
})

-- Why an NPC can't take this contract (nil if it can), for the inspector.
function P.whyNot(u,r,o,station)
 local Work,Access=require('src.work_preferences'),require('src.npc_access')
 if not r.ship then return 'no ship' end
 if (Work.weight(r,'passenger') or 0)<=0 then return 'work profile '..tostring(r.workProfile)..' takes no passengers' end
 local caps=Access.capabilities(r)
 if not caps.climate then return 'no climate hold' end
 if not Access.eligible(r,o,caps) then return 'not allowed on this route' end
 local seats=P.seatCount(r.ship)
 if seats<o.party then return ('party of %d, only %d climate seats'):format(o.party,seats) end
 if Transport.room(r,P.item,o.party)<o.party then return 'climate hold not empty enough' end
 if r.task then return 'busy with '..r.task.kind end
 if o.state~='available' then return 'already taken' end
 station=station or r.node or r.station
 if station and station~=o.source and not L.byId[station] then return 'not at a station' end
 return nil
end

-- Residential homes ----------------------------------------------------------------
-- Ships that live here, parked in its berths like at any home. `homes` is
-- how many the station takes before new ships look elsewhere for a home
-- (src/npc_home.lua); berths still decide who can actually dock.
function P.residents(u,id)
 local list={}
 for _,r in pairs(u.npcs or {}) do
  if r.homeStation==id and r.state~='dead' and r.state~='escaped' then list[#list+1]=r end
 end
 table.sort(list,function(a,b)return a.id<b.id end)
 return list
end
function P.homes(id) local c=P.config(id);return c and c.homes or 0 end
-- Passenger-side state for debug views.
function P.status(r)
 local t=r.task
 if not t and P.config(r.homeStation) and r.node==r.homeStation then
  return r.waitingHomeBerth and 'waiting for a home berth' or (r.state=='docked' and 'parked at residential home' or nil)
 end
 if t and t.kind=='passenger' then
  return t.phase=='delivery' and ('carrying %d passengers'):format(t.party or 0) or 'travelling to pickup'
 end
end
return P
