-- Cycler schedule checks (src/cyclers.lua, data/cyclers.lua). Pure
-- arithmetic on the clock, so it runs in a blink; part of the fast suite.
return function()
 local T=require('src.tuning')
 local Fields=require('src.fields')
 local Rep=require('src.reputation')
 local C=require('src.cyclers')
 C.reset()
 local eps=1e-6

 -- Data: every stop is a planet, every owner a faction, every planet served.
 local served={}
 for _,L in ipairs(C.loops()) do
  assert(Rep.FACTIONS[L.def.owner],'cycler loop '..L.id..' has unknown owner '..tostring(L.def.owner))
  for _,stop in ipairs(L.stops) do assert(Fields.orbits[stop],'cycler loop '..L.id..': unknown stop '..stop);served[stop]=true end
 end
 for id in pairs(Fields.orbits) do assert(served[id],'no cycler calls at '..id) end

 -- The ride curve: the floor close in, Earth to Mars about a minute or
 -- two, nothing past the cap.
 assert(math.abs(C.ride(0.5)-T.cyclerRideFloor)<eps)
 local em=C.ride(1.52-1)
 local emFar=C.ride(1.52+1)
 assert(em<=emFar and emFar<120,'Earth to Mars ride out of range: '..emFar)
 assert(C.ride(80)<=T.cyclerRideCap+eps and C.ride(40)>C.ride(20))

 -- The schedule, sampled through two Earth years for every hull.
 local year=T.yearLength
 local passes,rides=0,0
 for _,L in ipairs(C.loops()) do
  assert(L.hulls>=1 and L.hulls<=L.P)
  for i=1,L.n do assert(L.K[i]>=1) end
  for h=1,L.hulls do
   for k=0,199 do
    local t=k*year/100+h*7.31
    local s=C.state(L,h,t)
    if s.phase=='pass' then
     passes=passes+1
     assert(s.arrive<=t+eps and t<s.depart,'hull outside its pass window')
     assert(s.depart-s.arrive>=T.cyclerMinStay-1e-3,('%s hull %d stays %.1f s at %s'):format(L.id,h,s.depart-s.arrive,s.planet))
     assert(math.abs(C.slotTime(L,s.slot)-s.depart)<eps)
     -- just after it leaves, it is riding on from that stop
     local after=C.state(L,h,s.depart+0.01)
     assert(after.phase=='ride' and after.from==s.stop and after.slot==s.slot,'hull did not leave on its slot')
     assert(C.hullLeaving(L,s.stop,s.slot)==h,'slot owned by another hull')
    else
     rides=rides+1
     assert(s.depart<=t+eps and t<s.arrive)
     assert(s.arrive-s.depart>=T.cyclerRideFloor-eps)
     -- riding along to the next stop gets in when the state says
     local arrive,out=C.arrival(L,s.from,s.slot,s.to)
     assert(math.abs(arrive-s.arrive)<eps)
     local there=C.state(L,h,arrive+0.01)
     assert(there.phase=='pass' and there.stop==s.to and there.slot==out)
    end
   end
  end
 end
 assert(passes>0 and rides>0)

 -- Every stop of a full loop has a departure every cadence, by successive hulls.
 local ring=C.loop('ring')
 assert(ring.hulls==ring.P)
 local t,lastHull=1234
 local first=C.nextDeparture(ring,2,t)
 for k=0,5 do
  local d,h=C.nextDeparture(ring,2,first+k*ring.c)
  assert(math.abs(d-(first+k*ring.c))<eps,'ring loop missed a departure from Mars')
  assert(h~=lastHull);lastHull=h
 end
 -- The Pluto run is one hull, so a stop sees it once a lap.
 local pluto=C.loop('outer')
 assert(pluto.hulls==1)
 local d1=C.nextDeparture(pluto,2,0)
 local d2=C.nextDeparture(pluto,2,d1+1)
 assert(math.abs(d2-d1-pluto.P*pluto.c)<eps)
 -- Departures from Providence (Ring Station) on every loop that calls there.
 local list=C.departuresFrom('ring',5000)
 assert(#list>=4)
 for k=2,#list do assert(list[k].depart>=list[k-1].depart) end
 print(('ok  cyclers: %d loops, %d hulls, %d passes and %d rides checked'):format(#C.loops(),
  (function() local n=0 for _,L in ipairs(C.loops()) do n=n+L.hulls end return n end)(),passes,rides))
end
