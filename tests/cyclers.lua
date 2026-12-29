-- Cycler schedule checks (src/cyclers.lua, data/cyclers.lua). Pure
-- arithmetic on the clock, so it runs in a blink; part of the fast suite.
return function()
 local T=require('src.tuning')
 local Fields=require('src.fields')
 local Rep=require('src.reputation')
 local C=require('src.cyclers')
 C.reset()
 local eps=1e-6
 local function finite(n) return type(n)=='number' and n==n and n~=math.huge and n~=-math.huge end

 -- Data: every stop is a planet, every owner a faction, every planet served.
 local served={}
 for _,L in ipairs(C.loops()) do
  assert(Rep.FACTIONS[L.def.owner],'cycler loop '..L.id..' has unknown owner '..tostring(L.def.owner))
  for _,stop in ipairs(L.stops) do assert(Fields.orbits[stop],'cycler loop '..L.id..': unknown stop '..stop);served[stop]=true end
 end
 for id in pairs(Fields.orbits) do assert(served[id],'no cycler calls at '..id) end

 -- The ride curve: the floor close in, nothing past the cap, never shorter
 -- for a longer ride, and no step where the tail takes over. (How long a
 -- ride takes is tuning's to say, not this test's.)
 assert(math.abs(C.ride(0.5)-T.cyclerRideFloor)<eps)
 assert(C.ride(80)<=T.cyclerRideCap+eps)
 local last=0
 for au=0,T.cyclerRideCapAU+5,.05 do
  local t=C.ride(au)
  assert(t>=last-eps,('a ride of %.2f AU is shorter than a nearer one'):format(au))
  last=t
 end
 local tail=T.cyclerRideTailAU
 assert(math.abs(C.ride(tail+1e-4)-C.ride(tail-1e-4))<.01,'the ride curve steps where the tail takes over')

 -- The schedule, sampled through two Earth years for every hull.
 local year=T.yearLength
 local passes,rides=0,0
 for _,L in ipairs(C.loops()) do
  assert(L.hulls>=1)
  for h=1,L.hulls do
   for k=0,199 do
    local t=k*year/100+h*7.31
    local s=C.state(L,h,t)
    if s.phase=='pass' then
     passes=passes+1
     assert(s.arrive<=t+eps and t<s.depart,'hull outside its pass window')
     assert(math.abs(s.depart-s.arrive-C.passTime(s.planet))<1e-3,('%s hull %d stays %.1f s at %s'):format(L.id,h,s.depart-s.arrive,s.planet))
     -- just after it leaves, it is riding on from that stop
     local after=C.state(L,h,s.depart+0.01)
     assert(after.phase=='ride' and after.from==s.stop and after.slot==s.slot,'hull did not leave on its slot')
    else
     rides=rides+1
     assert(s.depart<=t+eps and t<s.arrive)
     assert(s.arrive-s.depart>=T.cyclerDeepMin-eps)
     -- riding along to the next stop gets in when the state says
     local arrive,out=C.arrival(L,h,s.slot,s.to)
     assert(math.abs(arrive-s.arrive)<eps)
     local there=C.state(L,h,arrive+0.01)
     assert(there.phase=='pass' and there.stop==s.to and there.slot==out)
    end
   end
  end
 end
 assert(passes>0 and rides>0)

 -- Successive departures from a stop come from different hulls, about a
 -- cadence apart; a leg lasts its own ride, pass included, so Mars to
 -- Ceres is a short hop and the Pluto run's one hull calls once a lap.
 local works=C.loop('works')
 local t,lastHull=1234
 for k=1,6 do
  local d,h=C.nextDeparture(works,1,t)
  assert(d and d>=t and h~=lastHull,'works loop missed a departure from Mars')
  lastHull,t=h,d+1
 end
 local st=C.state(works,1,5000)
 local legMax=0
 for _,L in ipairs({works}) do for h=1,L.hulls do for k=0,400 do
  local s=C.state(L,h,k*13.71)
  if s.phase=='ride' and L.stops[s.from]=='mars' then legMax=math.max(legMax,s.arrive-s.depart+C.passTime('belt')) end
 end end end
 -- (the pass is part of the ride, unless the ride's shorter than a pass)
 assert(legMax>0 and legMax<math.max(C.ride(1.52+2.77),C.passTime('belt')+T.cyclerDeepMin)+1,('Mars to Ceres leg longer than its ride: %.1f vs %.1f, pass %.1f'):format(legMax,C.ride(1.52+2.77),C.passTime('belt')))
 local pluto=C.loop('outer')
 assert(pluto.hulls==1)
 local d1=C.nextDeparture(pluto,2,0)
 local d2=C.nextDeparture(pluto,2,d1+1)
 assert(d2-d1>pluto.n*C.passTime('pluto'))
 -- Departures from Providence (Ring Station) on every loop that calls there.
 local list=C.departuresFrom('ring',5000)
 assert(#list>=4)
 for k=2,#list do assert(list[k].depart>=list[k-1].depart) end
 -- Trips: every planet reaches every other, legs chain up (each leaves
 -- after the last gets in, with time to change), and none is beaten by
 -- simply riding a single loop that joins the two.
 local planets={};for id in pairs(Fields.orbits) do planets[#planets+1]=id end
 table.sort(planets)
 local worst,worstPair,trips=0,nil,0
 for _,t0 in ipairs({1000,2500,5100}) do
  for _,a in ipairs(planets) do
   for _,b in ipairs(planets) do
    if a~=b then
     local trip=assert(C.trip(a,b,t0),'no cycler trip from '..a..' to '..b)
     trips=trips+1
     local at,where=t0,a
     for n,leg in ipairs(trip.legs) do
      local L=C.loop(leg.loop)
      assert(L.stops[leg.from]==where,'trip leg starts somewhere else')
      assert(leg.depart>=at+(n>1 and T.cyclerTransfer or 0)-eps,'trip leg leaves before the last gets in')
      assert(math.abs(C.arrival(L,leg.hull,leg.slot,leg.to)-leg.arrive)<eps)
      at,where=leg.arrive,L.stops[leg.to]
     end
     assert(where==b and math.abs(at-trip.arrive)<eps,'trip ends somewhere else')
     for _,stop in ipairs(C.stopsAt(a)) do
      local L=stop.loop
      if L.index[b] then
       local d,h,s=C.nextDeparture(L,stop.index,t0)
       assert(trip.arrive<=C.arrival(L,h,s,L.index[b])+eps,'a trip from '..a..' to '..b..' slower than riding the '..L.id..' loop')
      end
     end
     if trip.arrive-t0>worst then worst,worstPair=trip.arrive-t0,a..' to '..b end
    end
   end
  end
 end
 print(('ok  cyclers: %d trips planned, longest %s (%.0f min)'):format(trips,worstPair,worst/60))
 -- Passes: every hull's path through its planet's space keeps clear of
 -- the planet's map, moves smoothly, and slows to boarding speed in the
 -- middle of its stay (or flies straight past a belt stop).
 local checked,fastest,blocked,worstGap,worstAt,moved,bigTurn=0,0,0,math.huge,nil,0,0
 local seen={}
 for _,L in ipairs(C.loops()) do
  for h=1,L.hulls do
   for k=0,79 do
    local t=k*year/40+h*13.7
    local st=C.state(L,h,t)
    if st.phase=='pass' then
     local stay=st.depart-st.arrive
     local near=math.huge
     local lx,ly
     for q=0,40 do
      local tt=st.arrive+stay*q/40
      local x,y,vx,vy=C.passPoint(L,h,tt,st)
      assert(finite(x) and finite(y) and finite(vx) and finite(vy),'pass point not a number')
      near=math.min(near,math.sqrt(x*x+y*y))
      fastest=math.max(fastest,math.sqrt(vx*vx+vy*vy))
      if lx then assert(math.sqrt((x-lx)^2+(y-ly)^2)<stay/40*200000,'cycler jumped along its pass') end
      lx,ly=x,y
     end
     assert(near>Fields[st.planet].radius+T.cyclerPassGap*0.5,('%s hull %d passes through %s\'s map (%.0f px)'):format(L.id,h,st.planet,near))
     local w0,w1=C.window(st)
     local _,_,vx,vy=C.passPoint(L,h,(w0+w1)/2,st)
     local mid=math.sqrt(vx*vx+vy*vy)
     assert(mid<=T.cyclerSlowSpeed*1.05,('%s hull %d too fast to catch at %s: %.0f px/s'):format(L.id,h,st.planet,mid))
     -- and keeps its bubble clear of every other bubble in the space
     local m,turn,reach=C.passMargin(L,h,nil,st)
     if m<0 then blocked=blocked+1 end
     if turn~=0 or reach~=1 then moved=moved+1 end
     bigTurn=math.max(bigTurn,math.abs(turn))
     if m<worstGap then worstGap,worstAt=m,L.id..' at '..st.planet end
     checked=checked+1
     seen[L.id..' at '..st.planet]=true
    end
   end
  end
 end
 -- (sampled across two years, every stop of every loop has a pass checked:
 -- a loop or stop that never shows up is a hole in the check, not a pass)
 for _,L in ipairs(C.loops()) do
  for _,stop in ipairs(L.stops) do assert(seen[L.id..' at '..stop],'no pass checked for '..L.id..' at '..stop) end
 end
 assert(blocked==0,('%d cycler passes run into another bubble (worst %.0f px, %s)'):format(blocked,worstGap,tostring(worstAt)))
 print(('    cycler passes clear of moons and quarries: %d of %d moved to clear them, swung round up to %.1f rad'):format(moved,checked,bigTurn))
 print(('ok  cyclers: %d loops, %d hulls, %d passes and %d rides checked, %d pass paths (fastest %.0f px/s)'):format(#C.loops(),
  (function() local n=0 for _,L in ipairs(C.loops()) do n=n+L.hulls end return n end)(),passes,rides,checked,fastest))

 -- What the hulls look like: every loop's design has room for the ships it
 -- books when three in four are long haulers (a bit over half the ships there
 -- are, so a heavy load): those on the berths, the rest inside. It fits its map with room to be met ahead of it, and has main and braking
 -- bells. The nose never jumps or whips (ships are moored to it), it flies
 -- nose first while ships board, and it burns only when it should.
 local turnMax=0
 local long,small,most,least
 for id,h in pairs(require('src.data').hulls) do
  local l=h.parts and h.class~='drone' and require('src.game').shipDimensions(id) or 0
  if l>(most or 0) then long,most=id,l end
  if l<=T.cyclerHangarLength and l>(least or 0) then small,least=id,l end
 end
 for _,L in ipairs(C.loops()) do
  local def=assert(require('src.data').stations[L.def.layout or 'cycler_cruciform'],L.id..': no such layout')
  local books,berths=L.def.berths or 12,#def.berths
  local function inside(hull) return require('src.dock_room').capacity('station:'..L.fieldIds[1],hull)-berths end
  local longs=math.ceil(books*.75)
  local over=math.max(0,longs-berths)
  local smalls=math.max(0,books-longs-math.max(0,berths-longs))
  local full=over/math.max(1e-9,inside(long))+smalls/math.max(1e-9,inside(small))
  print(('    %-14s %2d berths, hangar for %d %s or %d %s, books %d'):format(L.id,berths,inside(small),small,inside(long),long,books))
  assert(full<=1,('%s: no room for the %d ships it books'):format(L.id,books))
  assert(def.radius+T.cyclerHullClear<=T.cyclerMergeLead,L.id..': ships would meet it inside its hull')
  local bells={}
  for _,p in ipairs(def.parts) do if p.role then bells[p.role]=true;assert(require('src.cycler_look').mouth(p)) end end
  -- (a loop that names no layout is waiting for its design, on the plain cross)
  assert(not L.def.layout or bells.engine and bells.retro,L.id..': no engine bells')
  local id=L.fieldIds[1]
  local t,last=0,nil
  while t<3000 do
   local a=C.course(id,t)
   if last then
    local d=math.abs((a-last+math.pi)%(2*math.pi)-math.pi)/.5
    assert(d<.25,('%s whips round at %.2f rad/s at %.0f'):format(id,d,t));turnMax=math.max(turnMax,d)
   end
   last=a
   local main,braking=C.engines(id,t)
   assert(main>=0 and main<=1 and braking>=0 and braking<=1)
   local st=C.state(L,1,t)
   if st.phase=='pass' then
    local w0,w1=C.window(st)
    if t>w0+1 and t<w1-1 then
     local _,_,vx,vy=C.passPoint(L,1,t,st)
     assert(math.cos(a-math.atan2(vy,vx))>.999,id..' is not flying nose first while ships board')
     assert(main==0,id..' burns its main engines while ships board')
    end
    if t>st.depart-2 then assert(main>.99,id..' leaves without its engines') end
   end
   t=t+.5
  end
 end
 print(('ok  cycler hulls: nose first to board, turning at most %.2f rad/s'):format(turnMax))
end
