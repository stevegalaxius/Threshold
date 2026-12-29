local Live=require('src.live_ships')
-- Queues at chokepoints: a mass driver an NPC is about to fire from, and a
-- station dock it is about to dock at. One beam serves one ship at a time
-- (a station serves as many at once as it has docks), so a ship arriving
-- while it's busy waits its turn in a numbered holding spot lined up behind
-- the approach, instead of piling onto the breech or the runway.
--
-- Turns are booked when the leg towards the chokepoint starts, from the time
-- the ship will get there: universe.queues[node] is a list of bookings
-- {start, finish, id}. The record keeps its own: r.queue = {key, ready,
-- service}. Offline, the ship finishes its leg at r.arrive and then waits
-- until r.queue.ready. Live approaches instead admit ships by actual
-- availability and arrival order, including when their ETA bookings expired.
local L=require('src.locations')
local T=require('src.tuning')
local Q={universe=nil,docks={}}
local liveQueues=setmetatable({},{__mode='k'})
function Q.invalidate(game) liveQueues[game]=nil end
local function liveCache(game)
 local cache=liveQueues[game]
 if not cache or cache.clock~=game.universe.clock then
  cache={clock=game.universe.clock,lines={},ships={}}
  for _,e in ipairs(game.entities) do
   if e.kind=='ship' then cache.ships[#cache.ships+1]=e end
  end
  liveQueues[game]=cache
 end
 return cache
end

local function state()
 local u=Q.universe;if not u then return nil end
 u.queues=u.queues or {}
 return u.queues
end

-- The chokepoint the leg ending at route[index] leads into, if any:
-- returns its key, kind and how many it serves at once.
function Q.chokepoint(r,index)
 local id=r.route and r.route[index];local place=id and L.byId[id]
 if not place then return end
 if place.kind=='driver' then
  local nextId=r.route[index+1]
  -- a service visit's route ends back at the driver the role was heading
  -- for: what comes after it is in the route the visit saved
  local saved=not nextId and r.service and r.service.saved
  if saved and saved.route and saved.route[saved.index]==id then nextId=saved.route[saved.index+1] end
  local nextPlace=nextId and L.byId[nextId]
  if nextPlace and nextPlace.area~=place.area then return id,'driver',1 end
  return
 end
 if place.kind=='station' and require('src.npc').docksAt(r,id,Q.universe) then
  -- A ship that will park on an exterior berth has its own way in and
  -- never waits for a runway: the offline twin of the live line, which
  -- leaves berth-bound ships out (liveLine below). Offline there are no
  -- free-berth counts to read, so this goes by the hull: one too wide for
  -- every doorway makes for a berth. Nor does anyone queue at a cycler: it
  -- leaves on time, and a ship that finds the door busy takes a berth.
  local okDef,sdef=pcall(L.stationDefinition,id)
  if okDef and sdef and sdef.berths and #sdef.berths>0 and r.ship then
   local hull=require('src.data').hulls[r.ship.hull]
   local width=0
   if hull then for i=2,#hull.shape,2 do width=math.max(width,math.abs(hull.shape[i])) end end
   local door=false
   for _,d in ipairs(sdef.docks or {}) do if width+10<=(d.hw or 0) then door=true end end
   if place.cycler or not door then return end
  end
  local key=id
  if Q.docks[key] then return key,'dock',Q.docks[key] end
  -- Access points are separate physical dock queues.
  local ok,def=pcall(L.stationDefinition,id)
  local docks=ok and def and def.docks and #def.docks or 1
  Q.docks[key]=math.max(1,docks)
  return key,'dock',Q.docks[key]
 end
end

-- Book the earliest turn at `key` at or after `at` while fewer than
-- `capacity` other bookings overlap it. Returns its start.
local function book(key,id,at,service,capacity)
 local qs=state();if not qs then return at end
 local list=qs[key] or {};qs[key]=list
 -- forget finished turns, and this ship's own old booking
 for i=#list,1,-1 do local b=list[i];if b.finish<at-600 or b.id==id then table.remove(list,i) end end
 local candidates={at}
 for _,b in ipairs(list) do if b.finish>at then candidates[#candidates+1]=b.finish end end
 table.sort(candidates)
 for _,t in ipairs(candidates) do
  local busy=0
  for _,b in ipairs(list) do if b.start<t+service and b.finish>t then busy=busy+1 end end
  if busy<capacity then
   list[#list+1]={start=t,finish=t+service,id=id}
   return t
  end
 end
 return at
end

-- A leg has just started towards route[r.index] arriving at r.arrive: book
-- its turn if that's a chokepoint. (Clears any old booking otherwise.)
function Q.leg(r)
 local key,kind,capacity=Q.chokepoint(r,r.index)
 if not key then r.queue=nil;return end
 local service=T.queueService[kind]
 local ready=book(key,r.id,r.arrive,service,capacity)
 r.queue={key=key,kind=kind,ready=ready,at=r.arrive,service=service,capacity=capacity}
end

-- Something outside the line (the player) has the chokepoint: nobody's turn
-- comes while it does. Every turn not yet started slides back by dt, and the
-- ships holding those turns with it, so they stay in line where they are.
function Q.hold(key,dt,clock)
 local qs=state();local list=qs and qs[key]
 if not list then return end
 local npcs=Q.universe.npcs or {}
 for _,b in ipairs(list) do
  if b.finish>clock then
   if b.start<clock then b.start=clock end
   b.start,b.finish=b.start+dt,b.finish+dt
   local r=npcs[b.id]
   if r and r.queue and r.queue.key==key then r.queue.ready=b.start end
  end
 end
end

-- When the ship's turn comes: the end of its leg, or later if it's queued.
function Q.dropDock(r,u)
 local q=r.queue
 if not q or q.kind~='dock' then return end
 local list=u and u.queues and u.queues[q.key]
 for i=list and #list or 0,1,-1 do
  if list[i].id==r.id then table.remove(list,i) end
 end
 r.queue=nil
end

function Q.due(r,u)
 local q=r.queue
 if q and q.kind=='dock' and not require('src.npc_access').canStop(r,q.key,u or Q.universe) then
  Q.dropDock(r,u or Q.universe)
  return r.arrive
 end
 return q and q.ready>r.arrive and q.ready or r.arrive
end

-- Still waiting for its turn at the chokepoint its route is on.
function Q.waiting(r,clock,game)
 local e,scene=Live.find(game,r.id)
 if e then
  return not not Q.holding(scene,e,e.route and e.route[e.routeIndex or 1])
 end
 local q=r.queue
 -- (a turn that came free on time is no wait at all)
 return q and q.ready>(q.at or 0)+.5 and r.route and r.route[r.index] and r.route[r.index]==q.key and clock<q.ready
end

-- Compare projected motion in the station frame over the next four
-- seconds. Test closing traffic from every route, including other anchors.
function Q.crossing(game,e,station,aimX,aimY,speed)
 local x,y=e.body:getPosition()
 local dx,dy=aimX-x,aimY-y
 local distance=math.sqrt(dx*dx+dy*dy)
 if distance<1 then return false end
 local horizon=math.min(4,distance/math.max(1,speed))
 local vx,vy=dx/distance*speed,dy/distance*speed
 for _,other in ipairs(liveCache(game).ships) do
  if other~=e and not other.dead and not other.removed and other.body:isActive() then
   local ox,oy=other.body:getPosition()
   local rx,ry=ox-x,oy-y
   local clearance=e.halfLength+other.halfLength+60
   local ovx,ovy=other.body:getLinearVelocity()
   local sx,sy=station.body:getLinearVelocityFromWorldPoint(ox,oy)
   local rvx,rvy=ovx-sx-vx,ovy-sy-vy
   local closing=-(rx*rvx+ry*rvy)
   if closing>0 then
    local t=math.min(horizon,closing/(rvx*rvx+rvy*rvy))
    if (rx+rvx*t)^2+(ry+rvy*t)^2<clearance^2 then return true end
   end
  end
 end
 return false
end

-- Live docks serve the ships actually nearby, not future reservations.
-- Keep arrival order for each runway; another runway can admit independently.
function Q.dockBusy(game,st,dock,e)
 for _,other in ipairs(liveCache(game).ships) do
  if other~=e and other.kind=='ship' and not other.dead and not other.removed then
   local ds=other.dockState
   local exit=other.dockExit
   -- (a ship the beam is settling straight onto an exterior berth is on
   -- that berth's own lane, not the runway)
   if ds and ds.station==st and (ds.dock or st.dock)==dock and not ds.done and not ds.berth
    or exit and exit.station==st and exit.dock==dock then return true end
  end
 end
 return false
end

local function liveLine(game,e,stop,dock)
 local AI=require('src.ai')
 local driver=stop.kind=='driver' and stop.driver
 dock=not driver and (dock or AI.approachDock(e,stop))
 local clock=game.universe.clock
 local cache=liveCache(game)
 local resource=driver or dock
 local line=cache.lines[resource]
 if not line then
  line={};cache.lines[resource]=line
  for id,other in pairs(game.alifeOnline or {}) do
   local r=game.universe.npcs[id];local q=r and r.queue
   local target=other.route and other.route[other.routeIndex or 1]
   if (not driver or q and q.kind=='driver' and q.key==stop.locationId)
    and not other.dead and not other.removed and not other.dockState and not other.dockExit
    and not other.driverTractor and not other.launch
    and (target==stop or driver and target and target.driver==driver) then
    local sx,sy=AI.stopPoint(target,other);local x,y=other.body:getPosition()
    -- Joining takes being within reach of the chokepoint; staying in line
    -- doesn't. Fifth in line and on hold their spots (Q.holdPoint) were past
    -- that reach, so a ship that got there dropped out of the line, flew
    -- back in to rejoin at the end, was sent out to its spot again, and
    -- shuttled back and forth through the line for ever.
    -- Measured from where the line actually starts: a big hull pushes the
    -- first spot out past queueStart (see the lineStart in src/ai.lua), and
    -- at Olympus that put the spots outside this reach. A ship sent to its
    -- spot left the line, came back in, was sent out again, and the whole
    -- line shuttled on the boundary in a knot.
    local base=T.queueStart
    if stop.kind=='station' and stop.body and stop.body.getFixtures then
     base=math.max(base,AI.hullRadius(stop)+(other.halfLength or 100)+T.npcDockMarker+T.dockWaitSpread)
    end
    local reach=base+T.queueGap*4
    local booking=q and q.key==stop.locationId and q
    local entered=booking and booking.entered or other.queueStop==stop and other.queueEntered
    if entered then reach=base+T.queueGap*(#cache.ships+4)+T.queueGap end
    -- A ship bound for an exterior berth has its own way in and never uses
    -- the runway: it isn't in this line. (It was: at Providence (Providence)
    -- three ships for the door held for ever behind one stuck on a berth.)
    local berthBound=not driver and require('src.docking').berthBound(game,other,stop,dock)
    if berthBound then
    elseif (x-sx)^2+(y-sy)^2<=reach^2 then
     entered=entered or clock
     if booking then booking.entered=entered else other.queueStop,other.queueEntered=stop,entered end
     if driver or AI.approachDock(other,stop)==dock then line[#line+1]={e=other,at=entered,id=id} end
    elseif booking then booking.entered=nil
    elseif other.queueStop==stop then other.queueStop,other.queueEntered=nil,nil end
   end
  end
  table.sort(line,function(a,b) return a.at<b.at or a.at==b.at and a.id<b.id end)
 end
 local occupant=driver and driver.driverShip
 local busy=driver and occupant and occupant~=e and not occupant.dead and not occupant.removed
 if not driver then busy=Q.dockBusy(game,stop,dock,e) end
 local place=0
 for _,candidate in ipairs(line) do
  local other=candidate.e
  -- Capture or removal can happen after the line was built this tick.
  if not other.dead and not other.removed and not other.dockState and not other.dockExit
   and not other.driverTractor and not other.launch then
   place=place+1
   if other==e then return busy or place>1,place,nil,busy end
  end
 end
 return false,1,place,busy
end

-- A ship can use an empty runway while the leader is still flying in.
-- Keep order within each line and only switch to a runway with less traffic.
local function shorterRunway(game,e,stop,place,busy)
 local docks=stop.docks
 if not docks or #docks<2 or not e.approach or e.approach.stop~=stop then return end
 if place~=(busy and 1 or 2) then return end
 local mine=e.approach.dock
 local ahead=place-1+(busy and 1 or 0)
 local best,bestLoad
 for _,d in ipairs(docks) do
  if d~=mine and (busy or game:fitsDock(e,d)) then
   local _,_,count,otherBusy=liveLine(game,e,stop,d)
   local load=(count or 0)+(otherBusy and 1 or 0)
   if (busy or load==0) and load<ahead and (not bestLoad or load<bestLoad) then best,bestLoad=d,load end
  end
 end
 if best then
  e.approach.dock=best
  -- The next ship to ask this tick must see that the runway now has a leader.
  local lines=liveCache(game).lines
  lines[mine],lines[best]=nil,nil
  return true
 end
end

-- Online: is the live ship e holding for its turn at route stop `stop`?
function Q.holding(game,e,stop,rebalance)
 local r=e.alifeId and game.universe.npcs[e.alifeId]
 local q=r and r.queue
 if r and stop and (stop.dock or q and q.kind=='driver' and stop.driver and stop.locationId==q.key) then
  local waiting,place,_,busy=liveLine(game,e,stop)
  if waiting and rebalance and shorterRunway(game,e,stop,place,busy) then return r,place,busy end
  return waiting and r or nil,place,busy
 end
 return q and q.ready>(q.at or 0)+.5 and stop and stop.locationId and stop.locationId==q.key and game.universe.clock<q.ready and r or nil
end

-- Its place in line: 1 is next in, 2 behind that, and so on.
local startCache=setmetatable({},{__mode='k'})
local function lineStarts(list,key,clock)
 local c=startCache[list]
 if c and c.clock==clock and c.n==#list and c.universe==Q.universe then return c.starts end
 local npcs=Q.universe and Q.universe.npcs or {}
 local starts={byId={}}
 for _,b in ipairs(list) do
  local o=npcs[b.id]
  if b.finish>clock and o and o.queue and o.queue.key==key then
   starts[#starts+1]=b
   local own=starts.byId[b.id] or {};own[#own+1]=b.start;starts.byId[b.id]=own
  end
 end
 table.sort(starts,function(a,b) return a.start<b.start end)
 startCache[list]={clock=clock,n=#list,universe=Q.universe,starts=starts}
 return starts
end
function Q.place(r,clock,game)
 local e,scene=Live.find(game,r.id)
 if e then
  local _,place=Q.holding(scene,e,e.route and e.route[e.routeIndex or 1]);return place or 1
 end
 local q=r.queue;if not q then return 1 end
 local qs=state();local list=qs and qs[q.key] or {}
 -- only ships actually still lined up here count as ahead. The lined-up
 -- starts are sorted once per key and clock (every record in the line asks,
 -- which went quadratic in a long line), then counted by binary search.
 local starts=lineStarts(list,q.key,clock)
 local lo,hi=1,#starts
 while lo<=hi do local mid=math.floor((lo+hi)/2);if starts[mid].start<q.ready then lo=mid+1 else hi=mid-1 end end
 local ahead=lo-1
 for _,start in ipairs(starts.byId[r.id] or {}) do if start<q.ready then ahead=ahead-1 end end
 return math.floor(ahead/(q.capacity or 1))+1
end

-- Where it holds: back along the way it came, T.queueStart from the
-- chokepoint for the first in line and T.queueGap further for each behind.
-- start (optional): how far out the line begins, at least T.queueStart. A
-- big station's hull reached past queueStart, so the first ship in line
-- held with its hull in the station's.
-- A ship's own fixed spread, two numbers in [-1, 1] from its id: the same
-- every frame, and consecutive ids far apart (the golden ratio).
function Q.spreadOf(id)
 id=tostring(id or '')
 local n=tonumber(id:match('%d+$')) or 0
 for i=1,#id do n=n+id:byte(i)*i*7 end
 return ((n*.618034)%1)*2-1,((n*.754878+.5)%1)*2-1
end

-- Each ship holds a little to one side of the line, by its own spread:
-- ships with the same place in two lines (two runways, or two routes in
-- from the same way) held on the very same spot, nudged each other while
-- they waited, and a bump between strangers could start a fight.
function Q.holdPoint(r,clock,index,place,start)
 index=index or r.index
 local id=r.route[index]
 local x,y=L.position(id,clock)
 -- (the planet, or the merged moon the stop is at)
 local cx,cy=require('src.fields').center(L.get(id).area)
 local from=r.route[index-1]
 local fx,fy
 if from and L.byId[from] and L.byId[from].area==L.byId[id].area then fx,fy=L.position(from,clock) end
 local dx,dy
 if fx and (fx-x)^2+(fy-y)^2>1 then dx,dy=fx-x,fy-y else dx,dy=x-cx,y-cy end -- else: straight out from the planet
 local d=math.sqrt(dx*dx+dy*dy);if d<1 then dx,dy,d=1,0,1 end
 local back=math.max(T.queueStart,start or 0)+T.queueGap*((place or Q.place(r,clock))-1)
 -- The planet sits at cx, cy. A line back towards a stop round the far
 -- side ran down into it (a port on the surface, like Olympus, with a long
 -- line), so a line that would end closer in than the stop goes straight
 -- out from the planet instead.
 local hx,hy=x+dx/d*back,y+dy/d*back
 if (hx-cx)^2+(hy-cy)^2<(x-cx)^2+(y-cy)^2 then
  dx,dy=x-cx,y-cy;d=math.sqrt(dx*dx+dy*dy);if d<1 then dx,dy,d=1,0,1 end
 end
 local _,side=Q.spreadOf(r.id)
 local across=side*T.queueGap*T.queueSpread
 return x+dx/d*back-dy/d*across,y+dy/d*back+dx/d*across
end

-- Cloud cities (Jupiter, Uranus) sit down in the clouds with a tunnel open
-- at both ends. A line back along the way in ran across the city, through
-- the gravity band or into the planet, so their lines work differently:
-- two rows along an arc above the band, one running out from each end of
-- the tunnel, first in line nearest the city. A ship keeps the end it
-- picked when it joined; it drops in when its turn comes.
function Q.cityHoldPoint(game,e,stop,place)
 local w=game.well
 local AI=require('src.ai')
 local cx,cy=stop.body:getPosition()
 local ca=math.atan2(cy-w.y,cx-w.x)
 local x,y=e.body:getPosition()
 local hold=e.cityHold
 if not hold or hold.stop~=stop then
  local off=(math.atan2(y-w.y,x-w.x)-ca+math.pi)%(2*math.pi)-math.pi
  hold={stop=stop,side=off<0 and -1 or 1};e.cityHold=hold
 end
 local a,b=Q.spreadOf(e.alifeId)
 local R=w.radius+T.surfacePullRange+1000+(a*.5+.5)*T.dockWaitSpread*.5
 local along=AI.hullRadius(stop)+(e.halfLength or 100)+T.npcDockMarker
  +T.queueGap*((place or 1)-1)+b*T.queueGap*T.queueSpread*.5
 local ang=ca+hold.side*along/R
 return w.x+math.cos(ang)*R,w.y+math.sin(ang)*R
end

function Q.label(r,clock,game)
 if not Q.waiting(r,clock,game) then return end
 local n=Q.place(r,clock,game)
 local suffix=n==1 and 'st' or n==2 and 'nd' or n==3 and 'rd' or 'th'
 local place=L.byId[r.route[r.index]]
 local text=('queued %d%s for %s'):format(n,suffix,place and place.name or r.route[r.index])
 local live=Live.awake(game,r.id)
 return live and text or text..(' (%.0fs)'):format(r.queue.ready-clock)
end
return Q
