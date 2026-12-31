-- An NPC's cycler trip, step by step (docs/world/cyclers.md, stage 4).
--
-- A ship bound for another planet waits docked at its station until its
-- hull is nearly due (CT.hold, from src/npc.lua's go), then leaves by its
-- planet's cycler stop (a gate on the map's edge) and, out in the planet's
-- system space:
--
--   fly    from the stop round the map to a point on the hull's pass,
--          ahead of the hull, getting there just as the hull's slow
--          stretch begins (wait: any time left over, held there)
--   merge  along the pass from there, speeding up evenly, so the hull
--          comes up behind it as it reaches the hull's speed: they meet
--          with nothing between their speeds, and it's aboard
--   ride   aboard the hull, to the slow stretch where it gets off
--   fly    from there round the map to that planet's cycler stop (or,
--          changing loops, on to the next hull's pass: fly, merge, ride)
--
-- The trip is a list of these segments with times, worked out once when
-- the leg starts and kept on the record (r.transit.plan). Offline the
-- record is wherever its segment puts it at the clock; online the ship
-- flies the same thing for real (the online section at the end of this
-- file: CT.steer, CT.check), and when it
-- boards early, or misses its hull, the plan is changed to match (design
-- rule 2). Each ship merges a little to one side and from its own
-- distance (CT.offsets), so ships catching one hull don't all meet it in
-- one spot. Positions are in the planet's system space (planet at 0, 0,
-- the same frame as the planet's own map).
local T=require('src.tuning')
local Fields=require('src.fields')
local L=require('src.locations')
local Cyclers=require('src.cyclers')
local CT={}
local sqrt,atan2,cos,sin,abs,ceil,min,max=math.sqrt,math.atan2,math.cos,math.sin,math.abs,math.ceil,math.min,math.max
local floor=math.floor

local function wrap(a) return (a+math.pi)%(2*math.pi)-math.pi end

-- Where a planet's cycler stop is, in its system space.
function CT.stop(planet,clock,nx,ny)
 local x,y=L.position(Cyclers.stopNear(planet,nx,ny,clock),clock)
 return x,y
end

-- A way from a to b in a planet's space that keeps R or more from the
-- planet (outside its map): straight if that clears, otherwise out to R,
-- round, and on. A flat list {x1,y1,x2,y2,...} so it saves as it is.
local function around(ax,ay,bx,by,R,cx0,cy0)
 -- (round a circle centred elsewhere: the same, shifted)
 if cx0 then
  local pts=around(ax-cx0,ay-cy0,bx-cx0,by-cy0,R)
  for i=1,#pts,2 do pts[i],pts[i+1]=pts[i]+cx0,pts[i+1]+cy0 end
  return pts
 end
 local pts={ax,ay}
 -- nearest the planet the straight line comes
 local dx,dy=bx-ax,by-ay
 local len2=max(1,dx*dx+dy*dy)
 local u=max(0,min(1,-(ax*dx+ay*dy)/len2))
 local cx,cy=ax+dx*u,ay+dy*u
 if cx*cx+cy*cy>=R*R then pts[3],pts[4]=bx,by;return pts end
 local a0,a1=atan2(ay,ax),atan2(by,bx)
 local da=wrap(a1-a0)
 local n=max(1,ceil(abs(da)/.35))
 -- (points a little further out, so the chords between them keep R)
 local Rp=R/cos(abs(da)/n/2)
 if ax*ax+ay*ay<Rp*Rp then pts[#pts+1]=cos(a0)*Rp;pts[#pts+1]=sin(a0)*Rp end
 for i=1,n-1 do
  local a=a0+da*i/n
  pts[#pts+1]=cos(a)*Rp;pts[#pts+1]=sin(a)*Rp
 end
 if bx*bx+by*by<Rp*Rp then pts[#pts+1]=cos(a1)*Rp;pts[#pts+1]=sin(a1)*Rp end
 pts[#pts+1],pts[#pts+2]=bx,by
 return pts
end
local function length(pts,from)
 local d=0
 for i=(from or 3),#pts,2 do d=d+sqrt((pts[i]-pts[i-2])^2+(pts[i+1]-pts[i-1])^2) end
 return d
end
CT.length=length
-- The point a distance s along a way, and the way's direction there.
local function along(pts,s)
 for i=3,#pts,2 do
  local dx,dy=pts[i]-pts[i-2],pts[i+1]-pts[i-1]
  local d=sqrt(dx*dx+dy*dy)
  if s<=d or i>=#pts-1 then
   local f=d>0 and max(0,min(1,s/d)) or 1
   return pts[i-2]+dx*f,pts[i-1]+dy*f,d>0 and dx/d or 0,d>0 and dy/d or 0
  end
  s=s-d
 end
 return pts[1],pts[2],0,0
end
CT.along=along

-- A way shifted to one side by `lane` px, easing out over the first
-- cyclerWayRamp px and back in over the last, so it still starts and ends
-- where it did. Ships leaving one stop for one hull all had the same way
-- out and flew it nose to tail, each in the exhaust of the one ahead and
-- ramming it when it slowed: each now has a lane of its own (by id, so
-- online and offline agree). Kept outside `clear` px of the planet.
local function spreadWay(pts,lane,clear)
 local len=length(pts)
 if lane==0 or len<1 then return pts end
 local ramp=min(T.cyclerWayRamp,len/3)
 local n=max(2,ceil(len/T.cyclerWayStep))
 local out={}
 for k=0,n do
  local d=len*k/n
  local x,y,ux,uy=along(pts,d)
  local f=min(1,d/ramp,(len-d)/ramp)
  f=f*f*(3-2*f)
  x,y=x-uy*lane*f,y+ux*lane*f
  local r=sqrt(x*x+y*y)
  if clear and r<clear and r>1 and k>0 and k<n then x,y=x/r*clear,y/r*clear end
  out[#out+1]=x;out[#out+1]=y
 end
 return out
end
CT.spreadWay=spreadWay
-- A way's points to a tenth of a px, in place. Plans are saved with every
-- NPC record, and full-precision doubles for each point made those
-- most of a save file; a tenth of a px is far below anything a ship flies.
local function snapWay(pts)
 for i=1,#pts do pts[i]=floor(pts[i]*10+.5)/10 end
 return pts
end
-- Which way a way sets off (a unit vector), judged over its first stretch.
local function heading(pts)
 local x,y=along(pts,min(T.cyclerWayRamp,length(pts)))
 local dx,dy=x-pts[1],y-pts[2]
 local d=sqrt(dx*dx+dy*dy)
 if d<1 then return 1,0 end
 return dx/d,dy/d
end

-- How fast a record's ship crosses open space on a cycler leg.
function CT.flySpeed(r) return max(T.cyclerFlySpeed,r and r.speed or 0) end

-- A way from a to b across a planet's space on the nav mesh
-- (src/space_nav.lua, docs/world/space-nav.md): through the corridors where
-- they serve, round the rock or through its thinner parts where they don't,
-- as the ship's own handling weighs it. The way is laid at t0 (the mesh is
-- in the wheel's frame; the belts, where the rock is, hold still). Its ends
-- on a map's edge (a cycler stop) step out past the edge first, so the
-- mesh can join them. Carries .time, the mesh's time for it (rock slows
-- it); nil when the mesh has no way, and the caller falls back.
-- Searches kept by their ends in the wheel frame (to the nearest
-- T.cyclerWayCacheStep) and the ship's profile, for the mesh's current
-- version: ships setting off from one stop for one hull ask for nearly the
-- same way, and a plan can ask the same pair more than once (B-095).
local wayCache,wayCacheN={},0
local function cachedPath(SN,planet,m,wsx,wsy,wex,wey,p)
 local q=T.cyclerWayCacheStep
 local key=planet..':'..tostring(SN.versionOf(planet))..':'..p.key..':'..floor(wsx/q+.5)..':'..floor(wsy/q+.5)..':'..floor(wex/q+.5)..':'..floor(wey/q+.5)
 local c=wayCache[key]
 if c then return c.path,c.time end
 local path,time=SN.path(m,wsx,wsy,wex,wey,p)
 if wayCacheN>=T.cyclerWayCacheSize then wayCache,wayCacheN={},0 end
 wayCache[key]={path=path or false,time=time}
 wayCacheN=wayCacheN+1
 return path,time
end
local function navWay(planet,ax,ay,bx,by,t0,speed,r)
 local SN=require('src.space_nav')
 local m=SN.mesh(planet)
 if not m then return end
 local pad=T.navBubblePad+500
 local R=Fields[planet].radius
 local function out(x,y)
  local d=sqrt(x*x+y*y)
  if d>1 and d<R+pad then return x/d*(R+pad),y/d*(R+pad) end
  return x,y
 end
 local sx,sy=out(ax,ay)
 local ex,ey=out(bx,by)
 local wsx,wsy=SN.toWheel(planet,sx,sy,t0)
 local wex,wey=SN.toWheel(planet,ex,ey,t0)
 local p=SN.profile(r and r.ship,speed,r and r.navCaution)
 local path,time=cachedPath(SN,planet,m,wsx,wsy,wex,wey,p)
 if not path or time==math.huge then return end
 local pts={ax,ay}
 local function add(x,y)
  if (pts[#pts-1]-x)^2+(pts[#pts]-y)^2>1 then pts[#pts+1]=x;pts[#pts+1]=y end
 end
 add(sx,sy)
 for _,q in ipairs(path) do add(SN.toSpace(planet,q[1],q[2],t0)) end
 add(bx,by)
 if #pts<4 then pts[3],pts[4]=bx,by end
 -- (the steps out and in at the ends at cruise; the rest at the mesh's pace)
 pts.time=time+(sqrt((sx-ax)^2+(sy-ay)^2)+sqrt((bx-ex)^2+(by-ey)^2))/speed
 return pts
end
CT.navWay=navWay
-- The way out to a merge (or between two points, inward) a ship flies:
-- on the mesh, spread to its own lane.
local function wayOut(planet,ax,ay,bx,by,t,speed,r,lane)
 local clear=Fields[planet].radius+T.cyclerStopClear
 local w=navWay(planet,ax,ay,bx,by,t,speed,r)
 if w then
  local s=spreadWay(w,lane,clear*.5)
  s.time=w.time
  return s
 end
 -- (no way on the mesh: round the planet, the one thing it can't cross)
 return spreadWay(around(ax,ay,bx,by,clear),lane,clear*.5)
end
local function wayIn(planet,ax,ay,bx,by,t,speed,r)
 local w=navWay(planet,ax,ay,bx,by,t,speed,r)
 if w then return w end
 return around(ax,ay,bx,by,Fields[planet].radius+T.cyclerStopClear)
end

-- Each ship's own place in a merge: how far to one side of the pass
-- (inside the bubble either way) and how much longer its run is. By id,
-- so it's the same every time.
function CT.offsets(r)
 local id=tostring(r and r.id or '')
 local n=tonumber(id:match('%d+$')) or 0
 for i=1,#id do n=n+id:byte(i)*i*7 end
 local side=((n*.618034)%1)*2-1
 local run=(n*.414214)%1
 local lane=((n*.754878)%1)*2-1
 return side*T.cyclerMergeSide,run*T.cyclerMergeSpread,lane*T.cyclerWaySpread
end

-- How long to allow for flying a way out to a merge: at its speed, with
-- room for turning, speeding up and slowing to a stop at the far end
-- (a long way out to the edge of a big space falls well behind the
-- straight sum otherwise).
local function flyTime(way,speed) return (way.time or length(way)/speed)*1.15+T.cyclerFlySettle end
-- How much earlier than it needs to each ship sets off, by id (so online
-- and offline agree): a crowd timed to one hull all left the stop in the
-- same second and jammed into the corridor together, ramming and
-- scorching each other. Spread over cyclerDepartSpread s, each flies its
-- way at the pace that gets it there on time (followWay's due), so the
-- early ones go a little slower and the crowd strings out along the way.
function CT.lead(r)
 local id=tostring(r and r.id or '')
 local n=0
 for i=1,#id do n=n+id:byte(i)*(i+3)*31 end
 return ((n*.569840)%1)*T.cyclerDepartSpread
end
local function departTime(way,speed,r) return flyTime(way,speed)+CT.lead(r) end
local function wayTime(way,speed) return way.time or length(way)/speed end

-- A hull's pass at the stop a leg boards at, and one ship's merge onto
-- it: the hull's slow stretch begins at s0; the ship is at A (its run
-- ahead of the hull) at ta, speeds up evenly along the pass, and meets
-- the hull at tm at its speed v.
function CT.merge(loop,hull,depart,side,extra)
 local Lp=Cyclers.loop(loop)
 local st=Cyclers.state(Lp,hull,depart-.5)
 local s0,s1=Cyclers.window(st)
 local slow=s1-s0
 local _,_,vx,vy=Cyclers.passPoint(Lp,hull,s0+slow/2,st)
 local v=max(1,sqrt(vx*vx+vy*vy))
 -- (the run has to fit in the slow stretch)
 local D=min(T.cyclerMergeRun+(extra or 0),v*max(1,slow-1)/2)
 local Tm=2*D/v
 -- (as late in the window as it can: that's nearest the planet)
 local ta=max(s0+.5,s1-Tm-12)
 local m={loop=loop,hull=hull,depart=st.depart,planet=st.planet,ta=ta,tm=ta+Tm,v=v,D=D,side=side or 0}
 m.tA=m.tm-D/v
 m.x,m.y=CT.mergePoint(m,ta)
 return m
end
-- Where a ship merging is at t, and its velocity: along the pass (to one
-- side), speeding up evenly from A to the hull's speed at tm.
function CT.mergePoint(m,t)
 local Lp=Cyclers.loop(m.loop)
 local st=Cyclers.state(Lp,m.hull,m.depart-.5)
 local Tm=m.tm-m.ta
 local u=max(0,min(Tm,t-m.ta))
 local a=m.v/max(.01,Tm)
 -- (cyclerMergeLead ahead of the hull, not on it: the ship meets the
 -- hull's bubble with their speeds matched and crosses into its map there,
 -- well clear of the hull itself, which is solid out here)
 local tau=m.tA+a*u*u/2/m.v+T.cyclerMergeLead/m.v
 local x,y,vx,vy=Cyclers.passPoint(Lp,m.hull,min(tau,st.depart),st)
 local s=max(1,sqrt(vx*vx+vy*vy))
 local tx,ty=vx/s,vy/s
 x,y=x-ty*m.side,y+tx*m.side
 return x,y,tx*a*u,ty*a*u,tx,ty
end

-- Berths per departure (data/cyclers.lua: berths, default 12). A ship's
-- plan books a berth on each hull it rides (CT.start) and gives it back
-- if it misses (CT.replan); a full departure is passed over for the next.
-- A ride books every leg it's aboard for, not only the one it boards on:
-- counting only who got on at each stop let ships riding on through a stop
-- and ships boarding there overfill the hull's berths together.
-- The bookings live in the universe (CT.universe, set with the A-Life's).
CT.universe=nil
local function bookingKey(loop,hull,depart) return ('%s:%d:%.0f'):format(loop,hull,depart) end
function CT.berths(loop) return Cyclers.loop(loop).def.berths or 12 end
function CT.booked(loop,hull,depart)
 local b=CT.universe and CT.universe.cyclerBookings
 return b and b[bookingKey(loop,hull,depart)] or 0
end
-- The departures (one per leg) a ride leaving at depart and getting in at
-- arrive is aboard for.
function CT.legs(loop,hull,depart,arrive)
 local Lp=Cyclers.loop(loop)
 local out={depart}
 local d=depart
 for _=1,Lp.n do
  local st=Cyclers.state(Lp,hull,d+.5)
  local nxt=Cyclers.state(Lp,hull,st.arrive+.5).depart
  if not nxt or nxt>=arrive or nxt<=d then break end
  out[#out+1]=nxt;d=nxt
 end
 return out
end
-- How full the fullest leg of a ride is.
function CT.fullest(loop,hull,depart,arrive)
 local most=0
 for _,d in ipairs(CT.legs(loop,hull,depart,arrive)) do most=max(most,CT.booked(loop,hull,d)) end
 return most
end
local function book(plan,n,clock)
 local u=CT.universe
 if not u or not plan then return end
 local b=u.cyclerBookings or {};u.cyclerBookings=b
 for _,s in ipairs(plan) do
  if s.kind=='ride' and not s.booked==(n>0) then
   -- (a ride booked before legs were kept booked its first leg only)
   local legs=n>0 and CT.legs(s.loop,s.hull,s.depart,s.t1) or s.legs or {s.depart}
   for _,d in ipairs(legs) do
    local k=bookingKey(s.loop,s.hull,d)
    b[k]=math.max(0,(b[k] or 0)+n)
    if b[k]==0 then b[k]=nil end
   end
   s.booked=n>0 or nil
   s.legs=n>0 and legs or nil
  end
 end
 -- (departures long gone are forgotten)
 if clock and (u.cyclerBookingsPruned or 0)<clock-600 then
  u.cyclerBookingsPruned=clock
  for k in pairs(b) do
   local depart=tonumber(k:match(':([%d%.%-]+)$'))
   if depart and depart<clock-600 then b[k]=nil end
  end
 end
end
CT.book=book

-- Plan a trip for record r from planet `from` to planet `to`, leaving
-- (x, y) in from's space (its cycler stop if not given) at clock. Returns
-- the segments, or nil when the cyclers don't join them. prefer
-- ({loop, hull, depart}) is a hull already chosen for the first hop (the
-- one a docked ship waited for): earlier departures are passed over so the
-- plan doesn't change its mind, and later ones are still tried if it's
-- missed.
function CT.plan(r,from,to,clock,x,y,toId,prefer)
 -- (a hold saved before it kept its departure has no depart: plan afresh
 -- rather than fail on it)
 if prefer and not prefer.depart then prefer=nil end
 local speed=CT.flySpeed(r)
 local side,extra,lane=CT.offsets(r)
 -- (from the stop nearest the first hull's boarding point, unless given)
 local fromStop=not x
 local segs={}
 local planet,t=from,clock
 for _=1,8 do
  local leg,m,way
  local after=t
  for _=1,40 do
   local trip=Cyclers.trip(planet,to,after)
   leg=trip and trip.legs[1]
   if not leg then return nil end
   if prefer and planet==from and leg.depart<prefer.depart-.5
    and not (leg.loop==prefer.loop and leg.hull==prefer.hull) then
    after=leg.depart+1;leg=nil
    goto continue
   end
   m=CT.merge(leg.loop,leg.hull,leg.depart,side,extra)
   if fromStop then x,y=CT.stop(planet,clock,m.x,m.y) end
   -- there before the hull's slow stretch begins, with a berth free.
   -- (a hull it can't reach even straight there at full speed, or with no
   -- berth, is passed over before the mesh search: a plan tried up to 40
   -- hulls, a search each, and stalled a frame by up to 40 ms, B-095. No
   -- way is quicker than straight at the fastest pace, so the hull picked
   -- is the same)
   local soonest={time=sqrt((m.x-x)^2+(m.y-y)^2)/max(speed,floor(speed/50+.5)*50)}
   if t+departTime(soonest,speed,r)<=m.ta and CT.fullest(leg.loop,leg.hull,leg.depart,leg.arrive)<CT.berths(leg.loop) then
    way=wayOut(planet,x,y,m.x,m.y,t,speed,r,lane)
    if t+departTime(way,speed,r)<=m.ta then break end
   end
   after=leg.depart+1;leg=nil
   ::continue::
  end
  if not leg then return nil end
  -- Any time to spare is waited out where the ship is (at the stop, or
  -- where it got off its last hull), then it flies out to arrive just as
  -- the hull's slow stretch begins: nobody sits on an empty pass waiting
  -- for a hull that isn't in sight. (A ship docked at a station waits
  -- there instead: CT.hold.)
  local go=m.ta-departTime(way,speed,r)
  -- (changing loops, it waits where it got off: there's no stop to
  -- gather at)
  do
   local ox,oy,f=CT.waitOffset(r,go-t,heading(way))
   if ox~=0 or oy~=0 then
    local w2=wayOut(planet,x+ox,y+oy,m.x,m.y,t,speed,r,lane)
    local go2=m.ta-departTime(w2,speed,r)
    if go2>=t then way,go=w2,go2 else ox,oy=0,0 end
   end
   segs[#segs+1]={kind='wait',planet=planet,t0=t,t1=go,x=x,y=y,ox=ox,oy=oy}
   segs[#segs+1]={kind='fly',planet=planet,t0=go,t1=m.ta,pts=snapWay(way)}
  end
  segs[#segs+1]={kind='merge',planet=planet,t0=m.ta,t1=m.tm,m=m}
  -- off at the slow stretch where it's getting off
  local Lp=Cyclers.loop(leg.loop)
  local st=Cyclers.state(Lp,leg.hull,leg.arrive+.5)
   local _,off=Cyclers.window(st);off=off-1
  segs[#segs+1]={kind='ride',planet=planet,to=st.planet,loop=leg.loop,hull=leg.hull,depart=leg.depart,t0=m.tm,t1=off}
  planet,t=st.planet,off
  local hvx,hvy
  x,y,hvx,hvy=Cyclers.passPoint(Lp,leg.hull,off,st)
  if planet==to then
   -- (to the stop the route goes on from, when it names one)
   local sx,sy
   if toId and L.byId[toId] then sx,sy=L.position(toId,off) else sx,sy=CT.stop(to,off,x,y) end
   -- off the hull to its side, the stop's side, cyclerMergeLead out: the
   -- hull is solid in the space, so the way in can't start inside it
   local hv=sqrt(hvx*hvx+hvy*hvy)
   if hv>1 then
    local nx,ny=-hvy/hv,hvx/hv
    if nx*(sx-x)+ny*(sy-y)<0 then nx,ny=-nx,-ny end
    x,y=x+nx*T.cyclerMergeLead,y+ny*T.cyclerMergeLead
   end
   way=snapWay(wayIn(to,x,y,sx,sy,off,speed,r))
   -- (station: straight on to the place after the far node, not through
   -- the map's edge)
   segs[#segs+1]={kind='fly',planet=to,t0=off,t1=off+wayTime(way,speed),pts=way,home=true,
    station=toId and L.byId[toId] and not L.byId[toId].cycler or nil}
   return segs
  end
 end
end

-- The plan of a record's cycler leg (made now for one from before plans).
-- Does a saved plan still fit the schedule? A save from before a schedule
-- change can name hulls that no longer run, or departures they no longer
-- make. Checked once per plan a run.
local checked=setmetatable({},{__mode='k'})
local function current(plan)
 if checked[plan] then return true end
 for _,s in ipairs(plan) do
  if s.kind=='ride' or s.kind=='merge' then
   local loop,hull,depart=s.loop or s.m and s.m.loop,s.hull or s.m and s.m.hull,s.depart or s.m and s.m.depart
   local L=loop and Cyclers.loop(loop)
   if not L or not hull or hull<1 or hull>L.hulls or not depart then return false end
   local st=Cyclers.state(L,hull,depart-.01)
   if st.phase~='pass' or abs(st.depart-depart)>.5 then return false end
  end
 end
 checked[plan]=true
 return true
end
function CT.of(r)
 local t=r and r.state=='transit' and r.transit
 if not t or t.kind~='cycler' then return end
 -- (a plan is kept unless it's gone or no longer fits the schedule: one
 -- cut short or rebuilt from mid-trip by CT.replan is still the plan)
 if not t.plan or not CT.firstRide(t.plan) or not current(t.plan) then
  -- (made once and kept, booked like any other, so every reader after
  -- this gets the same plan; an unbooked rebuild let several ships pick
  -- one full hull and stack on its pass)
  local x,y,toId=CT.fromAt(t,r.depart or 0)
  t.plan=CT.plan(r,t.from,t.to,r.depart or 0,x,y,toId)
  if t.plan then
   r.arrive=t.plan[#t.plan].t1
   book(t.plan,1,r.depart or 0)
   require('src.alife_trace').note(r,r.depart or 0,'cycler','plan rebuilt (missing or out of date)')
  end
 end
 return t.plan,t
end

function CT.firstRide(plan)
 for _,s in ipairs(plan) do if s.kind=='ride' then return s end end
end
-- Start a record's cycler leg: plan it and set when it gets in.
-- The ship is at the stop its route flew it to, so the leg starts there,
-- and ends at the stop the route goes on from; picking afresh could name
-- another stop and jump the ship across the planet.
function CT.fromAt(lane,clock)
 -- (where the ship really was, online, as it set out)
 if lane.fromX then return lane.fromX,lane.fromY,lane.toId end
 local id=lane.fromId
 if not (id and L.byId[id]) then return end
 local x,y=L.position(id,clock)
 local p=L.byId[id]
 if p.kind=='station' then
  -- off a station, from just clear of it (away from the planet), not
  -- from inside it
  local def=L.stationDefinition(id)
  local R=(def and def.radius or T.stationRadiusDefault)+T.cyclerHullClear
  local d=sqrt(x*x+y*y)
  -- (a station at the map's middle, Providence's own: out to one side)
  if d>1 then x,y=x+x/d*R,y+y/d*R else x,y=x+R,y end
 end
 return x,y,lane.toId
end
function CT.start(r,lane,clock,prefer)
 local x,y,toId=CT.fromAt(lane,clock)
 lane.plan=CT.plan(r,lane.from,lane.to,clock,x,y,toId,prefer)
 book(lane.plan,1,clock)
 r.arrive=lane.plan and lane.plan[#lane.plan].t1 or lane.arrive
 if lane.plan then
  local ride=CT.firstRide(lane.plan)
  require('src.alife_trace').note(r,clock,'cycler',('booked %s from %s, in at %s at %.0f'):format(
   CT.hullName(ride.loop,ride.hull),CT.name(lane.from),CT.name(lane.to),r.arrive))
 end
end

-- How long a ship docked at a station (or idle out at a drill or a buoy),
-- about to fly a route that leaves by a cycler stop, should stay where it
-- is: until it's time to go and meet its hull, rather than wait out at the
-- stop. Returns the time to leave, or nil to go now.
function CT.hold(r,route,at)
 local first=route and L.byId[route[1]]
 if not first or first.cycler then return end
 local k
 for i=1,#route-1 do
  local a,b=L.byId[route[i]],L.byId[route[i+1]]
  -- (from a moon too: its way to the planet's stop is part of the estimate)
  if not a then return end
  if a.cycler and b and b.cycler then k=i;break end
 end
 if not k then return end
 local prefix={}
 for i=1,k do prefix[i]=route[i] end
 local travel=require('src.alife').pathTime(prefix,at,max(100,r.speed or 1000))
 -- (planned from the place before the cycler node, where the trip sets
 -- out from: src/alife.lua start)
 local fx,fy
 if k>1 then fx,fy=CT.fromAt({fromId=route[k-1]},at+travel) end
 -- A rule, not a plan (B-095): the first hull it can reach with a berth
 -- free, its flight out to it reckoned round the planet's map (straight
 -- through it came up a minute short for a hull on the far side, and the
 -- ship missed it) and stretched by cyclerHoldDetour for the rock. Planning the whole trip
 -- here, the far planet's way in too, was the largest part of the sim's
 -- slow steps; CT.start plans it properly when the ship sets off.
 local planet,to=L.byId[route[k]].area,L.byId[route[k+1]].area
 local t=at+travel
 local speed=CT.flySpeed(r)
 local side,extra=CT.offsets(r)
 local spare,ride
 local after=t
 for _=1,40 do
  local trip=Cyclers.trip(planet,to,after)
  local leg=trip and trip.legs[1]
  if not leg then return end
  local m=CT.merge(leg.loop,leg.hull,leg.depart,side,extra)
  local x,y=fx,fy
  if not x then x,y=CT.stop(planet,t,m.x,m.y) end
  local way=around(x,y,m.x,m.y,Fields[planet].radius+T.cyclerStopClear)
  local go=m.ta-departTime({time=length(way)/speed*T.cyclerHoldDetour},speed,r)
  if go>=t and CT.fullest(leg.loop,leg.hull,leg.depart,leg.arrive)<CT.berths(leg.loop) then
   spare,ride=go-t,{loop=leg.loop,hull=leg.hull,depart=leg.depart}
   break
  end
  after=leg.depart+1
 end
 if not spare then return end
 -- (leaving early by the margin, and more on a longer way to the stop:
 -- the stations move, so the estimate drifts. Any wait longer than that
 -- is spent docked, not out at the stop.)
 -- Each ship also leaves up to cyclerHoldStagger s earlier still, by id:
 -- everyone booked on one hull otherwise undocked in the same second, flew
 -- to the stop in a line and came out of the map on top of each other.
 local id=tostring(r.id or '');local n=0
 for i=1,#id do n=n+id:byte(i)*i*13 end
 local early=T.cyclerHoldMargin+travel*.25+((n*.381966)%1)*T.cyclerHoldStagger
 if spare<early+5 then return end
 return at+spare-early,ride
end

-- The segment a plan is in at clock, and its index.
function CT.segment(plan,clock)
 for i,s in ipairs(plan) do if clock<s.t1 then return s,i end end
 return plan[#plan],#plan
end

-- Where a record on a cycler leg is at clock: {planet, x, y, vx, vy, seg}
-- in that planet's space, or nil while it's riding between stops.
-- Where a ship waiting out a wait segment holds. Every ship waiting at a
-- stop had the same spot, so they sat in one heap on top of each other
-- (Ceres's cycler stop, with miners waiting minutes there), and easing
-- back in to it to fly on gathered them again just as they all left: each
-- eases out to a place of its own round the spot (the segment's ox, oy:
-- by id, so offline and online agree) and flies on from there.
-- (ux, uy), the way out's heading, isn't used: abreast of it, ships easing
-- out sideways from the one spot burned across each other, and a ring
-- round the spot did better in the crowd test (tests/cycler_crowd.lua).
-- Returns the offset and how much of it a short wait leaves time for.
function CT.waitOffset(r,dur,ux,uy)
 local id=tostring(r and r.id or '')
 local n=0
 for i=1,#id do n=n+id:byte(i)*i*7 end
 local a=n*2.399963;local d=T.cyclerWaitSpread*sqrt(.15+.85*((n*.618034)%1))
 local f=min(1,dur*T.cyclerWaitRate/d)
 return math.cos(a)*d*f,math.sin(a)*d*f,f
end
function CT.waitPoint(r,s,clock)
 local ox,oy=s.ox,s.oy
 local ease=max(1,min(T.cyclerWaitEase,s.t1-s.t0))
 local f=max(0,min(1,(clock-s.t0)/ease))
 local df=f<1 and clock>s.t0 and 1/ease or 0
 if not ox then
  -- (a plan made before waits kept their place, as in an older save: its
  -- way out starts at the spot itself, so it takes a place all the same,
  -- by id, and eases back in to the spot just before it flies. Sat on
  -- the spot instead, every ship waiting there woke on top of the others.)
  ox,oy=CT.waitOffset(r,(s.t1-s.t0)/2)
  local back=max(0,min(1,(s.t1-clock)/ease))
  if back<f then f,df=back,clock<s.t1 and -1/ease or 0 end
 end
 -- (quick off the spot and easing in to its place: ships come out to the
 -- stop one after another, and one still sat on it gets run into)
 local g,dg=1-(1-f)^3,3*(1-f)^2*df
 return s.x+ox*g,s.y+oy*g,ox*dg,oy*dg
end

function CT.point(r,clock)
 local plan=CT.of(r)
 if not plan then return end
 local s=CT.segment(plan,clock)
 if s.kind=='fly' then
  local len=length(s.pts)
  local f=max(0,min(1,(clock-s.t0)/max(.01,s.t1-s.t0)))
  local x,y,ux,uy=along(s.pts,f*len)
  local v=f<1 and len/max(.01,s.t1-s.t0) or 0
  return {planet=s.planet,x=x,y=y,vx=ux*v,vy=uy*v,heading=atan2(uy,ux),seg=s}
 elseif s.kind=='wait' then
  local x,y,vx,vy=CT.waitPoint(r,s,clock)
  return {planet=s.planet,x=x,y=y,vx=vx,vy=vy,heading=0,seg=s}
 elseif s.kind=='merge' then
  local x,y,vx,vy,tx,ty=CT.mergePoint(s.m,clock)
  return {planet=s.planet,x=x,y=y,vx=vx,vy=vy,heading=atan2(ty,tx),seg=s}
 end
 local x,y,vx,vy,planet=Cyclers.at(Cyclers.fieldId(s.loop,s.hull),clock)
 if x then return {planet=planet,x=x,y=y,vx=vx,vy=vy,heading=atan2(vy,vx),seg=s,aboard=true} end
end

-- The plan from here when a ship has missed its hull: keeps the segments
-- behind it.
function CT.replan(r,clock,x,y)
 local plan,t=CT.of(r)
 local s,i=CT.segment(plan,clock)
 local more=CT.plan(r,s.planet,t.to,clock,x,y)
 if not more then return false end
 local out,dropped={},{}
 for k=1,i-1 do out[#out+1]=plan[k] end
 for k=i,#plan do dropped[#dropped+1]=plan[k] end
 book(dropped,-1,clock);book(more,1,clock)
 for _,seg in ipairs(more) do out[#out+1]=seg end
 t.plan=out;r.arrive=out[#out].t1;t.arrive=r.arrive
 return true
end

-- The place a ship on a cycler trip was bound for is gone (a base lost,
-- Sat.syncNodes): its way in, off the hull or from where it is on it now,
-- goes to station toId instead.
function CT.redirect(r,clock,toId)
 local t=r.transit
 t.toId=toId
 local plan=t.plan
 local s=plan and plan[#plan]
 if not (s and s.kind=='fly' and s.home) then return end
 local at,x,y=s.t0,s.pts[1],s.pts[2]
 if clock>at then local w=CT.point(r,clock);at,x,y=clock,w.x,w.y end
 local bx,by=L.position(toId,at)
 local speed=CT.flySpeed(r)
 local way=snapWay(wayIn(t.to,x,y,bx,by,at,speed,r))
 s.t0,s.t1,s.pts,s.station=at,at+wayTime(way,speed),way,true
 r.arrive=s.t1;t.arrive=r.arrive
end

-- A ship boarded its hull at clock (online, maybe before the plan said).
function CT.boarded(plan,i,clock)
 local s=plan[i]
 s.boarded=true
 if clock<s.t0 then
  s.t0=clock
  for k=i-1,1,-1 do
   if plan[k].t1>clock then plan[k].t1=clock end
   if plan[k].t0>clock then plan[k].t0=clock end
  end
 end
end

function CT.name(planet) return Fields[planet] and Fields[planet].name or planet end
function CT.hullName(loop,hull)
 local f=Fields[Cyclers.fieldId(loop,hull)]
 return f and f.name or loop..' '..hull
end
local function clockText(t)
 t=max(0,t)
 return ('%d:%02d'):format(math.floor(t/60),math.floor(t%60))
end
CT.clockText=clockText
-- What a record on a cycler leg is doing, in a few words (the A-Life
-- inspector and its controller line).
function CT.describe(r,clock)
 local plan,t=CT.of(r)
 if not plan then return 'cycler to '..CT.name(t and t.to or '?') end
 local s,i=CT.segment(plan,clock)
 local nextRide
 for k=i,#plan do if plan[k].kind=='ride' then nextRide=plan[k];break end end
 if s.kind=='ride' then
  local st=Cyclers.state(Cyclers.loop(s.loop),s.hull,clock)
  local where=st.phase=='pass' and 'passing '..CT.name(st.planet) or 'riding to '..CT.name(Cyclers.loop(s.loop).stops[st.to])
  return ('aboard %s, %s, off at %s in %s'):format(CT.hullName(s.loop,s.hull),where,CT.name(s.to),clockText(s.t1-clock))
 elseif s.kind=='merge' then
  return ('matching speed with %s in %s space'):format(CT.hullName(nextRide.loop,nextRide.hull),CT.name(s.planet))
 elseif s.kind=='wait' then
  return ('waiting to fly out to %s in %s space (%s)'):format(CT.hullName(nextRide.loop,nextRide.hull),CT.name(s.planet),clockText(s.t1-clock))
 elseif s.home then
  return ('off the cycler, flying in to %s (%s)'):format(CT.name(s.planet),clockText(s.t1-clock))
 elseif s.toStop then
  return ('flying to %s\'s cycler stop to wait for %s'):format(CT.name(s.planet),CT.hullName(nextRide.loop,nextRide.hull))
 end
 return ('flying out to meet %s in %s space'):format(CT.hullName(nextRide.loop,nextRide.hull),CT.name(s.planet))
end


-- Online: the same plan flown for real (moved here from src/alife.lua so
-- both twins sit in one file). Out in the system space of the planet its plan has it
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
function CT.here(game,r)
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
function CT.sample(game,r,clock)
 local p=r and r.state=='transit' and r.transit and r.transit.kind=='cycler' and CT.point(r,clock)
 if p and not p.aboard and game.space and p.planet==game.space.system then return CT.clearOfHull(game,p,clock) end
end
-- A ship woken out in the space never inside a passing hull's wheel (the
-- hull isn't solid there, but a ship sat in it looks wrong): one whose plan
-- has it on the hull (an old plan starts the way in at the hull's middle)
-- is moved out to the hull's side, cyclerMergeLead out.
function CT.clearOfHull(game,p,clock)
 for _,id in ipairs(Cyclers.passing(game.space.system,clock)) do
  local hx,hy,hvx,hvy=Cyclers.at(id,clock)
  if hx then
   hx,hy=Fields.bodyCenter(id,clock)
   local dx,dy=p.x-hx,p.y-hy
   local R=(L.stationDefinition('station:'..id).radius or T.stationRadiusDefault)+T.cyclerHullClear
   if dx*dx+dy*dy<R*R then
    local hv=max(1,sqrt(hvx*hvx+hvy*hvy))
    local nx,ny=-hvy/hv,hvx/hv
    if nx*dx+ny*dy<0 then nx,ny=-nx,-ny end
    p.x,p.y=hx+nx*T.cyclerMergeLead,hy+ny*T.cyclerMergeLead
   end
  end
 end
 return p
end
-- The ride a record is on aboard this game's hull map (its station is
-- where it is), if any.
function CT.aboard(game,r,clock)
 local plan=CT.of(r)
 if not plan or not Cyclers.isHull(game.fieldId) then return end
 clock=clock or game.universe.clock
 local s=CT.segment(plan,clock)
 if s.kind=='ride' and clock>=s.t0 and Cyclers.fieldId(s.loop,s.hull)==game.fieldId then return s end
end
function CT.aboardSample(game,r,clock)
 if not (r and r.state=='transit' and r.transit and r.transit.kind=='cycler') then return end
 local s=CT.aboard(game,r,clock)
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
 while k<#pts-1 and (pts[k]-x)^2+(pts[k+1]-y)^2<T.cyclerWayReach^2 do k=k+2 end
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
local function steer(game,e)
 local r=e.alifeRecord
 local s,i,plan=CT.here(game,r)
 if not s then return end
 local clock=game.universe.clock
 local x,y=e.body:getPosition()
 local speed=math.max(CT.flySpeed(r),e.npcCruise or 600)
 if s.kind=='fly' and s.home then return followWay(e,s,x,y,speed,not s.station) end
 local ride,k=cyclerTarget(plan,i)
 local m=ride and plan[k-1] and plan[k-1].m
 if not m then return end
 if s.kind=='fly' then
  local vx,vy=followWay(e,s,x,y,speed,false,s.t1-T.cyclerFlySettle,clock)
  -- (easing out from among the ships still waiting round the stop, at a
  -- crawl, before speeding up: one leaving at its full pace rammed the
  -- ones it passed)
  -- (only out of a crowd that waited there: one straight off a station's
  -- runway is already clear, and a crawl near a moon left it to its pull)
  local prev=plan[i-1]
  if prev and prev.kind=='wait' and prev.t1-prev.t0>T.cyclerCrowdWait then
   local d0=math.sqrt((x-s.pts[1])^2+(y-s.pts[2])^2)
   local v=math.sqrt(vx*vx+vy*vy)
   local cap=T.cyclerDepartCrawl+math.max(0,d0-T.cyclerWaitSpread*1.5)*.5
   if v>cap then vx,vy=vx/v*cap,vy/v*cap end
  end
  return vx,vy
 end
 if s.kind=='wait' then
  -- holding where it is until it's time to fly out (drifting back to
  -- the spot if pushed)
  local wx,wy=CT.waitPoint(r,s,clock)
  local dx,dy=wx-x,wy-y
  local d=math.sqrt(dx*dx+dy*dy)
  -- (gently, with its spot's own drift: a crowd easing out from one
  -- point burns straight back at the ships behind, and a hard burn's
  -- exhaust reaches far enough to wreck them)
  local _,_,wvx,wvy=CT.waitPoint(r,s,clock)
  if d<200 then return wvx,wvy,0,0,true end
  local v=math.min(T.cyclerWaitPull,d*.5)
  return wvx+dx/d*v,wvy+dy/d*v,0,0,true
 end
 local tx,ty,tvx,tvy,cap
 if clock<m.ta then
  tx,ty,tvx,tvy=m.x,m.y,0,0
  cap=math.min(speed,math.sqrt((m.x-x)^2+(m.y-y)^2)*.5)
 elseif clock<m.tm then
  tx,ty,tvx,tvy=CT.mergePoint(m,clock)
  cap=T.cyclerBoardSpeed*.5
 else
  -- past the meet and not aboard yet: with the hull, closing in on the
  -- spot ahead of it where the merge ends (never the hull itself)
  tx,ty,tvx,tvy=Cyclers.at(Cyclers.fieldId(m.loop,m.hull),clock)
  if not tx then return end
  local hv=math.sqrt(tvx*tvx+tvy*tvy)
  if hv>1 then tx,ty=tx+tvx/hv*T.cyclerMergeLead,ty+tvy/hv*T.cyclerMergeLead end
  cap=T.cyclerBoardSpeed*.5
 end
 local dx,dy=tx-x,ty-y
 local d=math.sqrt(dx*dx+dy*dy)
 -- (well off the merge, a ship woken late or knocked aside: it closes at
 -- up to its own speed, easing in, rather than falling ever further behind)
 if d>T.cyclerMergeSlack then cap=math.max(cap,math.min(speed,(d-T.cyclerMergeSlack)*.5)) end
 local pull=math.min(cap,d*.8)
 -- (and the hull's pace, which the ship's own steering round traffic
 -- works relative to: src/ai.lua)
 return tvx+(d>1 and dx/d*pull or 0),tvy+(d>1 and dy/d*pull or 0),tvx,tvy
end
CT.steer=steer
-- Each check of a ship on a cycler leg: 'flying' (on its way),
-- 'boarded' (aboard its hull: the ship goes, the record rides on),
-- 'arrived' (into the planet's map at the far end) or 'gone' (its plan has
-- nothing for it in this space).
function CT.check(game,e,r,clock)
 local plan=CT.of(r)
 if not plan or not game.space then return 'gone' end
 local s,i=CT.segment(plan,clock)
 if s.planet~=game.space.system or s.kind=='ride' and s.boarded then return 'gone' end
 local x,y=e.body:getPosition()
 if s.kind=='fly' and s.home then
  local R=Fields[s.planet].radius-T.spaceHandoff
  if x*x+y*y<R*R then return 'arrived' end
  -- (one bound for a place out past the planet's own map, a moon's
  -- station on the mesh, say: in once it's close)
  local n=#s.pts
  if s.station and (x-s.pts[n-1])^2+(y-s.pts[n])^2<T.cyclerArriveNear^2 then return 'arrived' end
  return 'flying'
 end
 local ride,k=cyclerTarget(plan,i)
 if not ride then return 'gone' end
 if clock>=ride.depart then
  -- missed it: the soonest trip from here
  local name=CT.hullName(ride.loop,ride.hull)
  if not CT.replan(r,clock,x,y) then return 'gone' end
  require('src.alife_trace').note(r,clock,'cycler','missed '..name..', booked again')
  e.cyclerWaySeg=nil
  return 'flying'
 end
 local id=Cyclers.fieldId(ride.loop,ride.hull)
 if Cyclers.at(id,clock) then
  local hx,hy=Fields.bodyCenter(id,clock)
  if (x-hx)^2+(y-hy)^2<(Fields[id].radius-T.spaceHandoff)^2 and Cyclers.boardable(id,clock,e.body:getLinearVelocity()) then
   CT.boarded(plan,k,clock)
   require('src.alife_trace').note(r,clock,'cycler','boarded '..CT.hullName(ride.loop,ride.hull)..' at '..CT.name(ride.planet))
   return 'boarded'
  end
 end
 return 'flying'
end

return CT
