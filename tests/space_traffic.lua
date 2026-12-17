-- NPC traffic between a planet and its moons. With the moons built into
-- the planet's map (T.mergedMoons, T.navMeshLocal) there are no gates: a
-- trip from moon to moon is one leg over the nav mesh. The old model (a
-- system space with buoy chains between separate maps) is kept below for
-- when those flags are off; with today's tuning it doesn't run.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local L=require('src.locations')
 local G=require('src.travelgraph')
 local A=require('src.alife')
 local CT=require('src.npc_cycler')
 local Ship=require('src.ship')
 local T=require('src.tuning')
 local g,b
 if Fields.oneMap('jupiter','io') then
  -- One map on the nav mesh (T.navMeshLocal): Jupiter and its moons are
  -- open space, with no departures between them. A trip from Io to
  -- Callisto is one leg, flown straight over the mesh, never a crossing.
  for _,area in ipairs(Fields.systemBodies('jupiter')) do
   for _,place in ipairs(L.list(area)) do
    assert(not (place.kind=='moon_gate' and place.destination and Fields.oneMap(area,place.destination)),
     'a departure between bodies of one map: '..place.id)
   end
  end
  local io,callisto=L.station('io','trade'),L.station('callisto','trade')
  local path=assert(G.plan(io,callisto,0),'no route Io to Callisto')
  assert(#path==2 and path[1]==io and path[2]==callisto,'Io to Callisto is not one leg: '..table.concat(path,' '))
  local r={id='npc/across',ship={hull=require('src.data').npcProfiles.hauler.hull,loadout={},cargo={}},speed=1200,affiliation='estates',
   route={io,callisto},index=2,fuelClock=0}
  A.start(r,0,2)
  assert(r.state=='travel' and r.area=='callisto' and r.navWay,'Io to Callisto is not a leg on the mesh: '..tostring(r.state))
  local ax,ay=L.position(io,0);local bx,by=L.position(callisto,r.arrive)
  local mx,my=A.journeyPoint(r,.5,r.arrive/2)
  local d=math.sqrt((bx-ax)^2+(by-ay)^2)
  assert(math.sqrt((mx-ax)^2+(my-ay)^2)<d and math.sqrt((mx-bx)^2+(my-by)^2)<d,'halfway from Io to Callisto is off between them')
  g=Game.new({field='jupiter',preview=true})
  g.autosaveOff=true
  b=g.player.body
  print(('ok  system space traffic: no departures in Jupiter\'s map, Io to Callisto one leg of %d points, %.0f s'):format(#r.navWay.pts,r.arrive))
 else
 -- The graph: a link edge to edge along the chain, no lane where no chain runs.
 local lane=assert(G.transit('jupiter/to_io','io/to_jupiter',0),'no way from Jupiter to Io')
 local _,_,_,_,len=Fields.spaceEnds('jupiter','io',0)
 assert(lane.space=='jupiter' and math.abs(lane.length-len)<1,'Jupiter to Io is not the buoy chain')
 for _,area in ipairs(Fields.systemBodies('jupiter')) do
  for _,place in ipairs(L.list(area)) do
   if place.kind=='moon_gate' and not place.oneway and not place.cycler then
    assert(place.space=='jupiter' and Fields.spaceLinked(area,place.destination),
     'departure with no buoy chain: '..place.id)
   end
  end
 end
 assert(not Fields.spaceLinked('io','callisto'),'expected Io and Callisto not to be neighbours')
 local io,callisto=L.station('io','trade'),L.station('callisto','trade')
 local path=table.concat(assert(G.plan(io,callisto,0),'no route Io to Callisto'),' ')
 assert(path:find('io/to_jupiter',1,true) and path:find('jupiter/to_callisto',1,true),
  'Io to Callisto did not go by way of Jupiter: '..path)

 -- Online: out in Jupiter's space, a hauler halfway along the chain to Io.
 g=Game.new({field='jupiter',preview=true})
 g.autosaveOff=true
 b=g.player.body
 local R=g.arenaRadius
 local ix,iy=Fields.bodyCenter('io',g.universe.clock)
 local d=math.sqrt(ix*ix+iy*iy)
 local ux,uy=ix/d,iy/d
 g.player.intent.thrust=0
 b:setPosition(ux*(R+T.spaceHandoff+500),uy*(R+T.spaceHandoff+500))
 b:setLinearVelocity(0,0)
 for _=1,4 do
  g:step(1/120)
  if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
 end
 assert(g.fieldId==Fields.spaceMap('jupiter'),'not out in Jupiter space: '..g.fieldId)
 b=g.player.body
 local r={id='npc/chain',ship=Ship.record(g.player),speed=1200,affiliation='estates',
  route={'jupiter/to_io','io/to_jupiter',io},index=2,fuelClock=g.universe.clock}
 r.ship.cargo={}
 r.ship.fuelCharge=T.reactorFuelEnergy
 g.universe.npcs={[r.id]=r}
 g.alifeOnline={}
 local clock=g.universe.clock
 A.start(r,clock,2)
 assert(r.state=='transit' and r.transit.space=='jupiter','leg to Io is not a system space crossing')
 local duration=r.transit.length/r.transit.speed
 r.depart=clock-0.5*duration;r.arrive=r.depart+duration
 local s=assert(A.spaceSample(g,r,clock),'no place on the chain')
 local function follow(e)
  local x,y=e.body:getPosition()
  local vx,vy=e.body:getLinearVelocity()
  local v=math.max(1,math.sqrt(vx*vx+vy*vy))
  b:setPosition(x-vx/v*2500+vy/v*2500,y-vy/v*2500-vx/v*2500)
  b:setLinearVelocity(vx,vy)
 end
 b:setPosition(s.x+2000,s.y)
 g:alifeVisit(r.id,r,clock,s.x+2000,s.y,0,true)
 local e=assert(g.alifeOnline[r.id],'hauler on the chain not woken near you')
 assert(e.alifeSpace,'woken hauler is not flying the chain')
 local start=clock
 local steps=0
 -- (with Io a region of this map the hauler is woken again here as it
 -- arrives, so the loop ends on the record coming off the chain)
 while g.alifeOnline[r.id] and not (r.state=='travel' and r.area=='io') and steps<120*30 do
  steps=steps+1
  g:step(1/120)
  g.pendingSpace=nil
  g:updateSpaceStaging()
  if not e.removed then follow(e) end
  if steps%6==0 then
   local px,py=b:getPosition()
   g:updateTrafficBodies(g.universe.clock,px,py)
  end
 end
 assert(r.area=='io' and (Fields.mergedMoon('io') or not g.alifeOnline[r.id]),'hauler never reached Io')
 assert(r.state=='travel' and r.area=='io','hauler did not carry on in Io: '..tostring(r.state)..' '..tostring(r.area))
 local took=g.universe.clock-start
 assert(took>duration*0.2 and took<duration*1.5,('hauler took %.1f s for a %.1f s half chain'):format(took,duration/2))
 -- With the moons merged into Jupiter's map (T.mergedMoons) Io is a region
 -- of this map, so the hauler comes back into it here instead of in a side
 -- scene once the bodies are next brought up to date.
 if Fields.mergedMoon('io') then
  assert(g.alifeOnline[r.id],'hauler did not carry on in Io\'s region')
  -- (the test's record is in no universe: its ship goes, as the side
  -- scene it went into would)
  g:remove(g.alifeOnline[r.id],true);g.alifeOnline[r.id]=nil
 else
  local side=g.space.sides.io
  assert(side and side.scene and side.scene.alifeOnline and side.scene.alifeOnline[r.id],'hauler did not cross into Io\'s map')
 end
 print(('ok  system space traffic: chains only, Io to Callisto via Jupiter, hauler flew the chain into Io in %.1f s'):format(took))
 end

 -- Between planets NPCs ride the cyclers (src/cyclers.lua): a route leaves
 -- by one planet's cycler stop and comes in by the other's, and the leg
 -- between them gets in when the schedule says, waits included, with no
 -- fuel burnt on the way. Io (a moon) goes out by way of Jupiter.
 do
  local Cyclers=require('src.cyclers')
  local from,to=L.station('io','trade'),L.station('mars','trade')
  local route=assert(G.plan(from,to,1000),'no route Io to Mars')
  local at
  for i,id in ipairs(route) do if id:match('^mars/cycler_stop') then at=i end end
  assert(at and route[at-1]:match('^jupiter/cycler_stop'),'Io to Mars does not ride the cyclers from Jupiter: '..table.concat(route,' '))
  local clock=1000
  local r={id='npc/cycler',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=clock}
  r.ship.cargo={}
  A.start(r,clock,at)
  local trip=Cyclers.trip('jupiter','mars',clock)
  assert(r.state=='transit' and r.transit.kind=='cycler','the leg between cycler stops is not a cycler trip')
  local plan=assert(r.transit.plan,'a cycler leg has no plan')
  local w=1
  assert(plan[w].kind=='wait' and plan[w+1].kind=='fly' and plan[w+2].kind=='merge' and plan[w+3].kind=='ride' and plan[#plan].kind=='fly' and plan[#plan].home,'a cycler plan is not wait, fly, merge, ride, fly in')
  for i=2,#plan do assert(plan[i].t0>=plan[i-1].t1-1e-6 and plan[i].t1>=plan[i].t0,'cycler plan segments out of order') end
  assert(math.abs(r.arrive-plan[#plan].t1)<1e-6 and r.arrive>=trip.arrive,'a cycler trip does not keep its plan')
  assert(not require('src.reactor_fuel').needsPropulsion(r),'a ship riding a cycler burns fuel')
  print(('ok  cycler traffic: Io to Mars rides from Jupiter, in after %.0f min on %d loop(s)'):format((r.arrive-clock)/60,#trip.legs))

  -- Online, out in Jupiter's space, the whole way from Io's station (no
  -- stop on the way: src/alife.lua start): a ship flies over the mesh to
  -- where its hull's slow stretch starts,
  -- waits, burns along the pass as the hull comes up, catches it and goes
  -- aboard (the record rides on). It never jumps.
  local CT=require('src.npc_cycler')
  local at0
  local function fresh(id,index)
   local c={id=id,ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=index,fuelClock=g.universe.clock}
   c.ship.cargo={};c.ship.fuelCharge=T.reactorFuelEnergy
   c.cyclerFrom=from
   return c
  end
  -- (a start that leaves just enough time to get there)
  local function pick(at,id)
   -- (a departure whose merge isn't far from Io's station)
   local probe
   for _=1,30 do
    local fx,fy=L.position(from,at)
    probe=assert(CT.plan({id=id,speed=1200},'jupiter','mars',at,fx,fy))
    local fly=probe[2].t1-probe[2].t0
    local t0=probe[3].m.ta-fly-3
    -- (the station moves, so check the departure still holds planned
    -- from the moment it leaves)
    if t0>=at and fly<300 then
     local d=fresh(id,at0);A.start(d,t0,at0)
     local again=d.transit and d.transit.plan
     if again and again[3].kind=='merge' and again[4].depart==probe[4].depart then return t0,again end
    end
    at=probe[4].depart+1
   end
   error('no departure from Jupiter with a short way out to its merge')
  end
  at0=at
  local t0,probe=pick(g.universe.clock+5,'npc/catch')
  g.universe.clock=t0
  g:step(1/120);g.pendingSpace=nil
  assert(g.fieldId==Fields.spaceMap('jupiter'),'not out in Jupiter space: '..g.fieldId)
  local c=fresh('npc/catch',at)
  g.universe.npcs={[c.id]=c};g.alifeOnline={}
  A.start(c,g.universe.clock,at)
  local plan=c.transit.plan
  local ride=plan[4]
  assert(plan[3].kind=='merge' and ride.kind=='ride' and ride.depart==probe[4].depart,'not booked on the hull it was meant to catch')
  assert(plan[1].t1-plan[1].t0<4,'a ship leaving just in time waits out by the station')
  local w=assert(CT.sample(g,c,g.universe.clock),'a ship leaving for its cycler has no place in the space')
  local sx,sy=L.position(from,g.universe.clock)
  assert((w.x-sx)^2+(w.y-sy)^2<6000^2,'a ship leaving for its cycler does not start by its station')
  assert(CT.describe(c,g.universe.clock):find('out to'),'monitor line: '..CT.describe(c,g.universe.clock))
  b=g.player.body
  local function watch(e)
   -- keep pace beside it, too far off to be swept aboard yourself
   local x,y=e.body:getPosition()
   local d=math.sqrt(x*x+y*y)
   b=g.player.body
   -- (to its side round the planet: straight out from it, a ship coming
   -- in to a moon's station put you down on the moon)
   b:setPosition(x-y/d*12000,y+x/d*12000);b:setLinearVelocity(0,0)
  end
  local wd=math.sqrt(w.x*w.x+w.y*w.y)
  local ox,oy=w.x+w.x/wd*12000,w.y+w.y/wd*12000
  b:setPosition(ox,oy)
  g:alifeVisit(c.id,c,g.universe.clock,ox,oy,0,true)
  local e=assert(g.alifeOnline[c.id],'ship leaving for its cycler not woken near you')
  assert(e.alifeCycler,'woken ship is not on its cycler leg')
  local steps,lx,ly,lv,jump,waited=0,nil,nil,0,0,false
  local R=Fields.jupiter.radius
  local inside=0
  while g.alifeOnline[c.id] and steps<120*600 do
   steps=steps+1
   g:step(1/120)
   g.pendingSpace=nil
   g:updateSpaceStaging()
   b=g.player.body
   if not e.removed and e.body and not e.body:isDestroyed() then
    local x,y=e.body:getPosition()
    -- (a step moves a ship only as far as its speed carries it: anything
    -- past that, beyond rounding, is a jump)
    local vx,vy=e.body:getLinearVelocity()
    local v=math.sqrt(vx*vx+vy*vy)
    if lx then local d=math.sqrt((x-lx)^2+(y-ly)^2);jump=math.max(jump,d-math.max(v,lv)/120) end
    lx,ly,lv=x,y,v
    if x*x+y*y<(R-T.spaceHandoff)^2 then inside=inside+1 end
    if CT.segment(plan,g.universe.clock).kind=='merge' then waited=true end
    watch(e)
   end
   if steps%6==0 then
    local px,py=b:getPosition()
    g:updateTrafficBodies(g.universe.clock,px,py)
   end
  end
  assert(not g.alifeOnline[c.id],'ship never caught its cycler')
  assert(ride.boarded,'ship left the space without boarding its cycler: '..CT.describe(c,g.universe.clock))
  assert(g.universe.clock<ride.depart,'ship boarded after its hull left')
  assert(jump<1,('ship jumped %.0f px past its speed in a step'):format(jump))
  assert(inside==0,'ship flew back across Jupiter\'s map on the way out')
  assert(waited,'ship never merged onto its hull\'s pass')
  assert(c.state=='transit' and CT.point(c,g.universe.clock).aboard,'boarded ship is not aboard offline')
  assert(CT.describe(c,g.universe.clock):find('aboard'),'monitor line: '..CT.describe(c,g.universe.clock))
  assert(require('src.alife_trace').controller(g,c):find('^cycler: aboard'),'controller: '..require('src.alife_trace').controller(g,c))
  print(('ok  cycler catch: flew out from the station, merged onto the pass and boarded %.1f s into the merge'):format(g.universe.clock-plan[3].m.ta))

  -- Aboard: it crosses into the hull's map beside us and docks at the
  -- hull's station, its record still on its cycler leg.
  local hid=Cyclers.fieldId(ride.loop,ride.hull)
  local hside=g.space.sides[hid]
  local he=hside and hside.scene and hside.scene.alifeOnline and hside.scene.alifeOnline[c.id]
  assert(he,'boarded ship did not cross into the hull\'s map')
  assert(he.alifeAboard,'ship in the hull\'s map is not aboard')
  steps=0
  while not (he.dockState and he.dockState.done) and not he.removed and steps<120*90 do
   steps=steps+1
   g:step(1/120)
   g.pendingSpace=nil
   g:updateSpaceStaging()
   b=g.player.body
   -- (keep by the hull, outside its bubble)
   local hx,hy=Fields.bodyCenter(hid,g.universe.clock)
   local hvx,hvy=Fields.bodyVelocity(hid,g.universe.clock)
   b:setPosition(hx+15000,hy);b:setLinearVelocity(hvx,hvy)
   if steps%240==0 and he.body and not he.body:isDestroyed() then
    local x,y=he.body:getPosition();local vx,vy=he.body:getLinearVelocity()
    local st=he.route and he.route[1]
    local sx,sy=0,0;if st and st.body then sx,sy=st.body:getPosition() end
   end
  end
  assert(he.dockState and he.dockState.done,'ship aboard never docked at the hull\'s station')
  assert(c.state=='transit' and c.transit.kind=='cycler','docking aboard ended the cycler leg')
  print(('ok  cycler aboard: crossed into %s and docked in %.0f s'):format(Fields[hid].name,steps/120))

  -- Missing the pass books the soonest trip from where it is.
  local m=fresh('npc/miss',at)
  A.start(m,g.universe.clock,at)
  local mr=m.transit.plan[4]
  -- (a stand-in ship, still where it waited)
  local mm=m.transit.plan[3].m
  local stub={body={getPosition=function() return mm.x,mm.y end,getLinearVelocity=function() return 0,0 end}}
  assert(CT.check(g,stub,m,mr.depart+1)=='flying','a missed cycler is given up')
  local again
  for _,seg in ipairs(m.transit.plan) do if seg.kind=='ride' then again=seg end end
  assert(again~=mr and again.depart>mr.depart and m.arrive==m.transit.plan[#m.transit.plan].t1,'a missed cycler does not rebook')

  -- The far end, the other way: off the hull in Jupiter space, round to
  -- the cycler stop and into Jupiter's map, on with its next leg there.
  local back=assert(G.plan(L.station('mars','trade'),from,1000),'no route Mars to Io')
  local bi
  for i,id in ipairs(back) do if id:match('^jupiter/cycler_stop') then bi=i end end
  assert(bi and back[bi-1]:match('^mars/cycler_stop'),'Mars to Io does not ride the cyclers to Jupiter')
  local h={id='npc/home',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=back,index=bi,fuelClock=g.universe.clock}
  h.ship.cargo={};h.ship.fuelCharge=T.reactorFuelEnergy
  A.start(h,g.universe.clock,bi)
  local hp=h.transit.plan
  local home=hp[#hp]
  assert(home.home and home.planet=='jupiter','the way in is not to Jupiter')
  -- docked aboard its hull, beside us out in Jupiter space, just before
  -- the hull's at the stretch where it gets off
  local hr=hp[#hp-1]
  local rid=Cyclers.fieldId(hr.loop,hr.hull)
  g.universe.npcs={[h.id]=h};g.alifeOnline={}
  g.universe.clock=home.t0-5
  local function byHull()
   local hx,hy=Fields.bodyCenter(rid,g.universe.clock)
   local hvx,hvy=Fields.bodyVelocity(rid,g.universe.clock)
   b=g.player.body
   b:setPosition(hx+15000,hy);b:setLinearVelocity(hvx,hvy)
  end
  for _=1,4 do g:step(1/120);g.pendingSpace=nil;g:updateSpaceStaging();byHull() end
  assert(g.fieldId==Fields.spaceMap('jupiter'),'not out in Jupiter space: '..g.fieldId)
  local rside=assert(g.space.sides[rid],'the hull\'s map is not beside us')
  local rs=rside.scene
  local sx0,sy0=L.position('station:'..rid,g.universe.clock)
  rs:alifeVisit(h.id,h,g.universe.clock,sx0,sy0,0,true)
  local docked=assert(rs.alifeOnline[h.id],'ship riding the hull not woken aboard')
  assert(docked.alifeAboard and docked.dockState and docked.dockState.done and docked.dockState.berth,'ship riding the hull is not docked on a berth')
  assert(CT.sample(g,h,g.universe.clock)==nil,'ship docked aboard is also out in the space')
  steps=0
  local left,he=false,nil
  -- (watching from beside it: nothing out there to kill you, the test is
  -- of the ship)
  g.player.invulnerable=true
  while h.state=='transit' and steps<120*400 do
   steps=steps+1
   g:step(1/120)
   g.pendingSpace=nil
   g:updateSpaceStaging()
   he=g.alifeOnline[h.id]
   if he and not he.removed and he.body and not he.body:isDestroyed() then
    left=true;watch(he)
   else byHull() end
   if steps%6==0 then
    local px,py=g.player.body:getPosition()
    g:updateTrafficBodies(g.universe.clock,px,py)
   end
  end
  assert(left,'ship never came out of the hull\'s map into the space')
  -- (on the mesh it flies straight on to Io: Fields.oneMap)
  assert(h.state=='travel' and (h.area=='jupiter' or Fields.oneMap('jupiter','io') and h.area=='io'),'ship off its cycler did not carry on in Jupiter: '..tostring(h.state)..' '..tostring(h.area))
  -- (with Jupiter's map built round the space, T.mergedPlanetSpace, it's
  -- the map we're in)
  local side=g.space.sides.jupiter
  local js=Fields.merged('jupiter') and g or side and side.scene
  assert(js and js.alifeOnline and js.alifeOnline[h.id],'ship off its cycler did not cross into Jupiter\'s map')
  print(('ok  cycler arrival: undocked aboard, out of the hull, on toward Io and into Jupiter\'s map in %.0f s'):format(steps/120))

  -- Docked with a cycler to catch, a ship stays docked until it's time to
  -- go and meet the hull, and gets out to the pass with little to spare.
  local N=require('src.npc')
  local jroute=assert(G.plan(L.station('jupiter','trade'),L.station('mars','trade'),g.universe.clock),'no route Jupiter to Mars')
  -- (straight out: a jobless record would stop at every station on the way)
  for i=#jroute-1,2,-1 do if L.byId[jroute[i]].kind=='station' then table.remove(jroute,i) end end
  local d=fresh('npc/dock',1)
  d.route={jroute[1],jroute[1]};d.state='docked';d.node=jroute[1]
  local at=g.universe.clock
  local leave=CT.hold(d,jroute,at)
  for _=1,40 do if leave then break end;at=at+30;leave=CT.hold(d,jroute,at) end
  assert(leave,'never long enough to wait docked for a cycler')
  assert(N.go(d,jroute,at,{u=g.universe,r=d,clock=at,wasDocked=true}),'docked ship with a cycler to catch refused')
  assert(d.state=='docked' and d.untilTime==leave and leave>at,'a ship with a cycler to catch did not stay docked')
  local line=require('src.alife_trace').controller(g,d)
  assert(line:find('^cycler: docked until'),'controller: '..line)
  local went=N.go(d,jroute,leave,{u=g.universe,r=d,clock=leave,wasDocked=true})
  assert(went and d.state=='travel','a ship did not leave when its cycler was due: '..tostring(went)..' '..tostring(d.state)..' '..tostring(d.untilTime-leave)..' '..table.concat(jroute,' '))
  for _=1,40 do
   if d.state=='transit' then break end
   N.advance(d,d.arrive,g.universe,g)
  end
  assert(d.state=='transit' and d.transit.kind=='cycler','a ship leaving for its cycler never reached the stop')
  local dw=d.transit.plan[1]
  assert(dw.t1-dw.t0<T.cyclerHoldMargin*3+10,('a ship that waited docked still waits %.0f s out in space'):format(dw.t1-dw.t0))
  print(('ok  cycler hold: docked %.0f s at %s (Jupiter), then %.0f s spare out by the station'):format(leave-at,L.byId[jroute[1]].name,dw.t1-dw.t0))

  -- A departure with every berth booked passes ships on to the next.
  local keep=CT.universe;CT.universe=g.universe
  local p1=assert(CT.plan({id='npc/full',speed=1200},'jupiter','mars',g.universe.clock))
  local r1=CT.firstRide(p1)
  g.universe.cyclerBookings={[('%s:%d:%.0f'):format(r1.loop,r1.hull,r1.depart)]=CT.berths(r1.loop)}
  local r2=CT.firstRide(assert(CT.plan({id='npc/full',speed=1200},'jupiter','mars',g.universe.clock)))
  assert(not (r2.loop==r1.loop and r2.hull==r1.hull and r2.depart==r1.depart),'a full departure was booked')
  g.universe.cyclerBookings=nil;CT.universe=keep
  print(('ok  cycler berths: %d to a departure, a full one passed over'):format(CT.berths(r1.loop)))
 end
end
