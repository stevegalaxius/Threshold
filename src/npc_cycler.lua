-- An NPC's cycler trip, step by step (docs/world/cyclers.md, stage 4).
--
-- A ship bound for another planet leaves by its planet's cycler stop (a
-- gate on the map's edge) and then, out in the planet's system space:
--
--   fly   from the stop round the map to where its hull's slow stretch
--         starts (the pass is the hull's, src/cyclers.lua)
--   wait  there until the hull comes up
--   ride  aboard the hull, from the slow stretch here to the slow stretch
--         at the planet it gets off at
--   fly   from there round the map to that planet's cycler stop
--         (or, changing loops, to where the next hull's slow stretch starts,
--         and wait and ride again)
--
-- The trip is a list of these segments with times, worked out once when
-- the leg starts and kept on the record (r.transit.plan). Offline the
-- record is wherever its segment puts it at the clock; online the ship
-- flies the same thing for real (src/alife.lua, A.cycler*), and when it
-- boards early, or misses its hull, the plan is changed to match (design
-- rule 2). Positions are in the planet's system space (planet at 0, 0,
-- the same frame as the planet's own map).
local T=require('src.tuning')
local Fields=require('src.fields')
local L=require('src.locations')
local Cyclers=require('src.cyclers')
local CT={}
local sqrt,atan2,cos,sin,abs,ceil=math.sqrt,math.atan2,math.cos,math.sin,math.abs,math.ceil

local function wrap(a) return (a+math.pi)%(2*math.pi)-math.pi end

-- Where a planet's cycler stop is, in its system space.
function CT.stop(planet,clock)
 local x,y=L.position(Fields[planet].cyclerStopId,clock)
 return x,y
end

-- A way from a to b in a planet's space that keeps R or more from the
-- planet (outside its map): straight if that clears, otherwise out to R,
-- round, and on. A flat list {x1,y1,x2,y2,...} so it saves as it is.
local function around(ax,ay,bx,by,R)
 local pts={ax,ay}
 -- nearest the planet the straight line comes
 local dx,dy=bx-ax,by-ay
 local len2=math.max(1,dx*dx+dy*dy)
 local u=math.max(0,math.min(1,-(ax*dx+ay*dy)/len2))
 local cx,cy=ax+dx*u,ay+dy*u
 if cx*cx+cy*cy>=R*R then pts[3],pts[4]=bx,by;return pts end
 local a0,a1=atan2(ay,ax),atan2(by,bx)
 local da=wrap(a1-a0)
 local n=math.max(1,ceil(abs(da)/.35))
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
local function length(pts)
 local d=0
 for i=3,#pts,2 do d=d+sqrt((pts[i]-pts[i-2])^2+(pts[i+1]-pts[i-1])^2) end
 return d
end
-- The point a distance s along a way, and the way's direction there.
local function along(pts,s)
 for i=3,#pts,2 do
  local dx,dy=pts[i]-pts[i-2],pts[i+1]-pts[i-1]
  local d=sqrt(dx*dx+dy*dy)
  if s<=d or i>=#pts-1 then
   local f=d>0 and math.max(0,math.min(1,s/d)) or 1
   return pts[i-2]+dx*f,pts[i-1]+dy*f,d>0 and dx/d or 0,d>0 and dy/d or 0
  end
  s=s-d
 end
 return pts[1],pts[2],0,0
end
CT.along=along

-- A hull's pass at the stop a leg boards at: when its slow stretch starts
-- (meet) and where, and when it leaves (the last chance to catch it).
function CT.pass(loop,hull,depart)
 local Lp=Cyclers.loop(loop)
 local st=Cyclers.state(Lp,hull,depart-.5)
 local slow=math.min(T.cyclerSlowTime,(st.depart-st.arrive)*.6)
 local meet=(st.arrive+st.depart)/2-slow/2
 local x,y=Cyclers.passPoint(Lp,hull,meet,st)
 return {meet=meet,x=x,y=y,depart=st.depart,arrive=st.arrive,planet=st.planet,st=st}
end

-- Plan a trip from planet `from` to planet `to`, leaving (x, y) in from's
-- space (its cycler stop if not given) at clock, flying at speed. Returns
-- the segments, or nil when the cyclers don't join them.
function CT.plan(from,to,clock,speed,x,y)
 speed=math.max(100,speed or 1000)
 if not x then x,y=CT.stop(from,clock) end
 local segs={}
 local planet,t=from,clock
 for _=1,8 do
  local leg,pass,way
  local after=t
  for _=1,40 do
   local trip=Cyclers.trip(planet,to,after)
   leg=trip and trip.legs[1]
   if not leg then return nil end
   pass=CT.pass(leg.loop,leg.hull,leg.depart)
   way=around(x,y,pass.x,pass.y,Fields[planet].radius+T.cyclerStopClear)
   -- there with time to get up to speed before the hull comes by
   if t+length(way)/speed<=pass.meet-T.cyclerBurnLead then break end
   after=leg.depart+1;leg=nil
  end
  if not leg then return nil end
  local reach=t+length(way)/speed
  segs[#segs+1]={kind='fly',planet=planet,t0=t,t1=reach,pts=way}
  segs[#segs+1]={kind='wait',planet=planet,t0=reach,t1=pass.meet,x=pass.x,y=pass.y}
  -- off at the slow stretch where it's getting off
  local Lp=Cyclers.loop(leg.loop)
  local st=Cyclers.state(Lp,leg.hull,leg.arrive+.5)
  local slow=math.min(T.cyclerSlowTime,(st.depart-st.arrive)*.6)
  local off=(st.arrive+st.depart)/2-slow/2
  segs[#segs+1]={kind='ride',planet=planet,to=st.planet,loop=leg.loop,hull=leg.hull,depart=leg.depart,
   t0=pass.meet,t1=off,meet=pass.meet,wx=pass.x,wy=pass.y}
  planet,t=st.planet,off
  x,y=Cyclers.passPoint(Lp,leg.hull,off,st)
  if planet==to then
   local sx,sy=CT.stop(to,off)
   way=around(x,y,sx,sy,Fields[to].radius+T.cyclerStopClear)
   segs[#segs+1]={kind='fly',planet=to,t0=off,t1=off+length(way)/speed,pts=way,home=true}
   return segs
  end
 end
end

-- The plan of a record's cycler leg (made now for one from before plans).
function CT.of(r)
 local t=r and r.state=='transit' and r.transit
 if not t or t.kind~='cycler' then return end
 if not t.plan then
  t.plan=CT.plan(t.from,t.to,r.depart or 0,r.speed)
  if t.plan then r.arrive=t.plan[#t.plan].t1 end
 end
 return t.plan,t
end

-- Start a record's cycler leg: plan it and set when it gets in.
function CT.start(r,lane,clock)
 lane.plan=CT.plan(lane.from,lane.to,clock,r.speed)
 r.arrive=lane.plan and lane.plan[#lane.plan].t1 or lane.arrive
 if lane.plan then
  local ride=lane.plan[3]
  require('src.alife_trace').note(r,clock,'cycler',('booked %s from %s, in at %s at %.0f'):format(
   CT.hullName(ride.loop,ride.hull),CT.name(lane.from),CT.name(lane.to),r.arrive))
 end
end

-- The segment a plan is in at clock, and its index.
function CT.segment(plan,clock)
 for i,s in ipairs(plan) do if clock<s.t1 then return s,i end end
 return plan[#plan],#plan
end

-- Where a record on a cycler leg is at clock: {planet, x, y, vx, vy, seg}
-- in that planet's space, or nil while it's riding between stops.
function CT.point(r,clock)
 local plan=CT.of(r)
 if not plan then return end
 local s=CT.segment(plan,clock)
 if s.kind=='fly' then
  local len=length(s.pts)
  local f=math.max(0,math.min(1,(clock-s.t0)/math.max(.01,s.t1-s.t0)))
  local x,y,ux,uy=along(s.pts,f*len)
  local v=f<1 and len/math.max(.01,s.t1-s.t0) or 0
  return {planet=s.planet,x=x,y=y,vx=ux*v,vy=uy*v,heading=atan2(uy,ux),seg=s}
 elseif s.kind=='wait' then
  return {planet=s.planet,x=s.x,y=s.y,vx=0,vy=0,heading=0,seg=s}
 end
 local x,y,vx,vy,planet=Cyclers.at(Cyclers.fieldId(s.loop,s.hull),clock)
 if x then return {planet=planet,x=x,y=y,vx=vx,vy=vy,heading=atan2(vy,vx),seg=s,aboard=true} end
end

-- The plan from here when a ship has missed its hull (or is replanned
-- from where it is): keeps the segments behind it.
function CT.replan(r,clock,x,y)
 local plan,t=CT.of(r)
 local s,i=CT.segment(plan,clock)
 local more=CT.plan(s.planet,t.to,clock,r.speed,x,y)
 if not more then return false end
 local out={}
 for k=1,i-1 do out[#out+1]=plan[k] end
 for _,seg in ipairs(more) do out[#out+1]=seg end
 t.plan=out;r.arrive=out[#out].t1;t.arrive=r.arrive
 return true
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
 t=math.max(0,t)
 return ('%d:%02d'):format(math.floor(t/60),math.floor(t%60))
end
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
 elseif s.kind=='wait' then
  return ('waiting in %s space for %s (%s)'):format(CT.name(s.planet),CT.hullName(nextRide.loop,nextRide.hull),clockText(s.t1-clock))
 elseif s.home then
  return ('off the cycler, flying in to %s (%s)'):format(CT.name(s.planet),clockText(s.t1-clock))
 end
 return ('flying out to catch %s in %s space'):format(CT.hullName(nextRide.loop,nextRide.hull),CT.name(s.planet))
end

return CT
