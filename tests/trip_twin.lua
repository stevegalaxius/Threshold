-- Online and offline twins of the same trip (design rule 2): a record left
-- offline and the same record woken and flown by the AI must end up in the
-- same place, going the same way. The two drifting apart is what turned
-- ships round when they woke near the player (B: flipping on wake).
return function()
 local Game,Ship=require('src.game'),require('src.ship')
 local A,L,G=require('src.alife'),require('src.locations'),require('src.travelgraph')
 local T=require('src.tuning')
 local CT=require('src.npc_cycler')
 local game=Game.new({preview=true})
 game.autosaveOff=true
 local u=game.universe
 local hull=Ship.new(game,{hull='intaki_wisp'});local ship=Ship.record(hull);hull.body:destroy()
 ship.fuelCharge=T.reactorFuelEnergy;ship.fuelInitialized=true
 local legs=TWIN_LEGS or {
  {'station:earth_1','station:earth_5'},{'station:earth_5','station:earth_1'},
  {'station:earth_1','station:earth_3'},{'station:earth_3','station:earth_1'},
 }
 local secs=20
 for n,leg in ipairs(legs) do
  local clock=u.clock
  local speed=require('src.npc').travelSpeed(ship)
  local span=G.length(G.build('earth'),{from=leg[1],to=leg[2]},clock)/speed
  local r={id='npc/twin'..n,ship=ship,area='earth',home='earth',state='travel',
   route={leg[1],leg[2]},index=2,depart=clock-.3*span,speed=speed,spread=0,fuelClock=clock}
  r.arrive=r.depart+span
  u.npcs[r.id]=r
  local x0,y0=A.point(r,clock)
  local x1,y1=A.point(r,clock+secs)
  local e=assert(A.wake(game,r),'twin did not wake')
  game.alifeOnline[r.id]=e
  for _=1,secs*120 do
   if e.removed or e.dead then break end
   game:step(1/120)
  end
  local ex,ey=e.body:getPosition()
  local ox,oy=x1-x0,y1-y0
  local dot=(ex-x0)*ox+(ey-y0)*oy
  local miss=math.sqrt((ex-x1)^2+(ey-y1)^2)
  print(('    twin %s>%s: offline moved %.0f, online %.0f apart from it'):format(leg[1],leg[2],math.sqrt(ox*ox+oy*oy),miss))
  assert(dot>0,'online ship flew the other way from its offline track on '..leg[1]..' > '..leg[2])
  -- (how far apart the twins drift is printed, not judged: the AI flies,
  -- the record follows a curve, and folding back below re-anchors the
  -- record on the ship. What matters is that the woken ship is still on
  -- its way: ahead of where it woke, and short of where it's going.)
  local dx,dy=L.position(leg[2],u.clock);dx,dy=dx-x0,dy-y0
  local along=((ex-x0)*dx+(ey-y0)*dy)/(dx*dx+dy*dy)
  assert(along>0 and along<1,('online ship is not on its way on %s > %s (%.2f of the way)'):format(leg[1],leg[2],along))
  -- and back: folded offline where it is, the track carries on from there
  A.capture(game,e,false);game:remove(e,true);game.alifeOnline[r.id]=nil
  local fx,fy=A.point(r,u.clock)
  assert(fx and (fx-ex)^2+(fy-ey)^2<1,'folded record jumped off the live ship on '..leg[1]..' > '..leg[2])
  u.npcs[r.id]=nil
 end
 print('ok  online/offline twins: same trip, same way, close together')

 -- The same check on the legs that leave a planet's map or cross it: over
 -- the nav mesh to a moon built into it (a buoy chain in system space when
 -- the moons are maps of their own), and out from a cycler stop to the
 -- hull's pass. Each has its own offline sample (A.laneSample,
 -- A.spaceSample, CT.sample); the woken ship must follow it.
 local Fields=require('src.fields')
 local function twin(scene,r,sample,secs,label,each)
  local clock=scene.universe.clock
  local s0=assert(sample(clock),label..': no offline place to start from')
  local s1=assert(sample(clock+secs),label..': no offline place to end at')
  local e=scene.alifeOnline[r.id] or assert(A.wake(scene,r),label..': twin did not wake')
  scene.alifeOnline[r.id]=e
  for _=1,secs*120 do
   if e.removed or e.dead then break end
   if each then each(e) else scene:step(1/120) end
  end
  assert(not e.removed and not e.dead,label..': the woken twin left before the check')
  local ex,ey=e.body:getPosition()
  local ox,oy=s1.x-s0.x,s1.y-s0.y
  local moved=math.sqrt(ox*ox+oy*oy)
  local miss=math.sqrt((ex-s1.x)^2+(ey-s1.y)^2)
  print(('    twin %s: offline moved %.0f, online %.0f apart from it (online moved %.0f)'):format(label,moved,miss,math.sqrt((ex-s0.x)^2+(ey-s0.y)^2)))
  assert((ex-s0.x)*ox+(ey-s0.y)*oy>0,'online ship flew the other way from its offline track on '..label)
  assert(miss<math.max(400,moved*.25),'online ship ended far from its offline track on '..label)
  return e
 end

 -- Jupiter to Io: on the nav mesh (T.navMeshLocal, today's tuning) one
 -- leg straight across Jupiter's map from its station to Io's, a third of
 -- the way; with the moons in maps of their own, a buoy chain in system
 -- space, halfway along
 if Fields.oneMap('jupiter','io') then
  local g=Game.new({field='jupiter',preview=true})
  g.autosaveOff=true
  -- (from a station in orbit: a cloud city's legs keep their own way)
  local from,io
  for _,id in ipairs(L.stations('jupiter')) do if not from and L.get(id).motion.type~='cloud' then from=id end end
  io=L.station('io','trade')
  local r={id='npc/twin_mesh',ship=Ship.record(g.player),speed=1200,affiliation='estates',
   route={from,io},fuelClock=g.universe.clock}
  r.ship.cargo={};r.ship.fuelCharge=T.reactorFuelEnergy
  -- (at the hull's own speed, as a real record goes)
  r.speed=require('src.npc').travelSpeed(r.ship)
  g.universe.npcs={[r.id]=r};g.alifeOnline={}
  A.start(r,g.universe.clock,2)
  assert(r.state=='travel' and r.navWay,'Jupiter to Io is not a leg on the mesh')
  local span=r.arrive-r.depart
  r.depart=g.universe.clock-.3*span;r.arrive=r.depart+span
  local function at(t) local x,y=A.point(r,t);return x and {x=x,y=y} end
  local s=at(g.universe.clock)
  g.player.body:setPosition(s.x+2000,s.y)
  g:alifeVisit(r.id,r,g.universe.clock,s.x+2000,s.y,0,true)
  assert(g.alifeOnline[r.id],'mesh twin not woken')
  twin(g,r,at,8,'mesh jupiter>io',function(e)
   g:step(1/120)
   local x,y=e.body:getPosition();g.player.body:setPosition(x+2000,y);g.player.body:setLinearVelocity(e.body:getLinearVelocity())
  end)
 else
 do
  local g=Game.new({field='jupiter',preview=true})
  g.autosaveOff=true
  local b=g.player.body
  local ix,iy=Fields.bodyCenter('io',g.universe.clock)
  local d=math.sqrt(ix*ix+iy*iy)
  b:setPosition(ix/d*(g.arenaRadius+T.spaceHandoff+500),iy/d*(g.arenaRadius+T.spaceHandoff+500))
  b:setLinearVelocity(0,0);g.player.intent.thrust=0
  for _=1,4 do
   g:step(1/120)
   if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
  end
  assert(g.fieldId==require('src.fields').spaceMap('jupiter'),'not out in Jupiter space for the chain twin')
  local io=L.station('io','trade')
  local r={id='npc/twin_chain',ship=Ship.record(g.player),speed=1200,affiliation='estates',
   route={'jupiter/to_io','io/to_jupiter',io},fuelClock=g.universe.clock}
  r.ship.cargo={};r.ship.fuelCharge=T.reactorFuelEnergy
  g.universe.npcs={[r.id]=r};g.alifeOnline={}
  A.start(r,g.universe.clock,2)
  local span=r.transit.length/r.transit.speed
  r.depart=g.universe.clock-.4*span;r.arrive=r.depart+span
  local s=A.spaceSample(g,r,g.universe.clock)
  g.player.body:setPosition(s.x+2000,s.y)
  g:alifeVisit(r.id,r,g.universe.clock,s.x+2000,s.y,0,true)
  assert(g.alifeOnline[r.id],'chain twin not woken')
  twin(g,r,function(t) return A.spaceSample(g,r,t) end,8,'chain jupiter>io',function(e)
   g:step(1/120);g.pendingSpace=nil
   local x,y=e.body:getPosition();g.player.body:setPosition(x+2000,y);g.player.body:setLinearVelocity(e.body:getLinearVelocity())
  end)
 end
 end

 -- out from a cycler stop: Jupiter to Mars, flying from the stop to the pass
 do
  local CT=require('src.npc_cycler')
  local g=Game.new({field='jupiter',preview=true})
  g.autosaveOff=true
  local from,to=L.station('io','trade'),L.station('mars','trade')
  local route=assert(G.plan(from,to,1000),'no route Io to Mars')
  local at
  for i,id in ipairs(route) do if id:match('^mars/cycler_stop') then at=i end end
  -- a departure whose way out to the pass is short, leaving just in time
  local clock,probe=g.universe.clock+5
  for _=1,30 do
   probe=assert(CT.plan({id='npc/twin_cycler',speed=1200},'jupiter','mars',clock))
   local fly=probe[2].t1-probe[2].t0
   local t0=probe[3].m.ta-fly-3
   if t0>=clock and fly<300 and fly>20 then clock=t0 break end
   clock=probe[4].depart+1
  end
  g.universe.clock=clock
  local b=g.player.body
  b:setPosition(g.arenaRadius+T.spaceHandoff+500,0);b:setLinearVelocity(0,0);g.player.intent.thrust=0
  for _=1,4 do
   g:step(1/120)
   if g.pendingSpace then local sp=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(sp) end
  end
  assert(g.fieldId==require('src.fields').spaceMap('jupiter'),'not out in Jupiter space for the cycler twin')
  local r={id='npc/twin_cycler',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=g.universe.clock}
  r.ship.cargo={};r.ship.fuelCharge=T.reactorFuelEnergy
  g.universe.npcs={[r.id]=r};g.alifeOnline={}
  A.start(r,g.universe.clock,at)
  local plan=r.transit.plan
  -- partway into the fly out, where the twins have something to disagree on
  local fly=plan[2]
  local skip=math.max(0,fly.t0+.2*(fly.t1-fly.t0)-g.universe.clock)
  g.universe.clock=g.universe.clock+skip
  local w=assert(CT.sample(g,r,g.universe.clock),'cycler twin has no place in the space')
  local wd=math.sqrt(w.x*w.x+w.y*w.y)
  local px,py=w.x+w.x/wd*12000,w.y+w.y/wd*12000
  g.player.body:setPosition(px,py)
  g:alifeVisit(r.id,r,g.universe.clock,px,py,0,true)
  assert(g.alifeOnline[r.id],'cycler twin not woken')
  local secs=math.max(2,math.min(10,(fly.t1-g.universe.clock)*.6))
  twin(g,r,function(t) return CT.sample(g,r,t) end,secs,'cycler stop jupiter>pass',function(e)
   g:step(1/120);g.pendingSpace=nil
   local x,y=e.body:getPosition();local d=math.sqrt(x*x+y*y)
   g.player.body:setPosition(x+x/d*12000,y+y/d*12000);g.player.body:setLinearVelocity(0,0)
  end)
 end
 print('ok  online/offline twins off the planet: '..(Fields.oneMap('jupiter','io') and 'nav mesh leg to a moon' or 'system space chain')..', cycler stop to the pass')
end
