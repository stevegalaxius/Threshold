-- NPC traffic in a system space (src/system_space.lua): no gates, routes
-- only along the buoy chains, and a ship between two bodies flies its
-- chain for real when you're out there, into the map at the far end.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local L=require('src.locations')
 local G=require('src.travelgraph')
 local A=require('src.alife')
 local Ship=require('src.ship')
 local T=require('src.tuning')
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
 local g=Game.new({field='jupiter',preview=true})
 g.autosaveOff=true
 local b=g.player.body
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
 assert(g.fieldId=='space_jupiter','not out in Jupiter space: '..g.fieldId)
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
 while g.alifeOnline[r.id] and steps<120*30 do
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
 assert(not g.alifeOnline[r.id],'hauler never reached Io')
 assert(r.state=='travel' and r.area=='io','hauler did not carry on in Io: '..tostring(r.state)..' '..tostring(r.area))
 local took=g.universe.clock-start
 assert(took>duration*0.2 and took<duration*1.5,('hauler took %.1f s for a %.1f s half chain'):format(took,duration/2))
 local side=g.space.sides.io
 assert(side and side.scene and side.scene.alifeOnline and side.scene.alifeOnline[r.id],'hauler did not cross into Io\'s map')
 print(('ok  system space traffic: chains only, Io to Callisto via Jupiter, hauler flew the chain into Io in %.1f s'):format(took))

 -- Between planets NPCs ride the cyclers (src/cyclers.lua): a route leaves
 -- by one planet's cycler stop and comes in by the other's, and the leg
 -- between them gets in when the schedule says, waits included, with no
 -- fuel burnt on the way. Io (a moon) goes out by way of Jupiter.
 do
  local Cyclers=require('src.cyclers')
  local from,to=L.station('io','trade'),L.station('mars','trade')
  local route=assert(G.plan(from,to,1000),'no route Io to Mars')
  local at
  for i,id in ipairs(route) do if id=='mars/cycler_stop' then at=i end end
  assert(at and route[at-1]=='jupiter/cycler_stop','Io to Mars does not ride the cyclers from Jupiter: '..table.concat(route,' '))
  local clock=1000
  local r={id='npc/cycler',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=clock}
  r.ship.cargo={}
  A.start(r,clock,at)
  local trip=Cyclers.trip('jupiter','mars',clock)
  assert(r.state=='transit' and r.transit.kind=='cycler','the leg between cycler stops is not a cycler trip')
  assert(math.abs(r.arrive-trip.arrive)<1e-6 and r.arrive>clock+60,'a cycler trip does not keep the schedule')
  assert(not require('src.reactor_fuel').needsPropulsion(r),'a ship riding a cycler burns fuel')
  print(('ok  cycler traffic: Io to Mars rides from Jupiter, in after %.0f min on %d loop(s)'):format((r.arrive-clock)/60,#trip.legs))

  -- Online, out in Jupiter's space: a ship booked on a cycler waits where
  -- its hull's slow stretch starts, burns along the pass as it comes up,
  -- catches it and goes aboard (the record rides on).
  local now=g.universe.clock
  local leg=Cyclers.trip('jupiter','mars',now).legs[1]
  local p=A.cyclerPass(leg)
  if p.burn-8<now then
   leg=Cyclers.trip('jupiter','mars',leg.depart+1).legs[1];p=A.cyclerPass(leg)
  end
  g.universe.clock=p.burn-8
  g:step(1/120);g.pendingSpace=nil
  assert(Cyclers.trip('jupiter','mars',g.universe.clock).legs[1].depart==leg.depart,'the wait moved the departure')
  local c={id='npc/catch',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=g.universe.clock}
  c.ship.cargo={};c.ship.fuelCharge=T.reactorFuelEnergy
  g.universe.npcs={[c.id]=c};g.alifeOnline={}
  A.start(c,g.universe.clock,at)
  assert(c.transit.kind=='cycler' and c.transit.trip.legs[1].depart==leg.depart,'not booked on the hull it waits for')
  local w=assert(A.cyclerSample(g,c,g.universe.clock),'a ship waiting for its cycler has no place in the space')
  assert(g.fieldId=='space_jupiter','not out in Jupiter space: '..g.fieldId)
  b=g.player.body
  b:setPosition(w.x+2500,w.y);b:setLinearVelocity(0,0)
  g:alifeVisit(c.id,c,g.universe.clock,w.x+2500,w.y,0,true)
  local e=assert(g.alifeOnline[c.id],'ship waiting for its cycler not woken near you')
  assert(e.alifeCycler,'woken ship is not after its cycler')
  local steps=0
  while g.alifeOnline[c.id] and steps<120*60 do
   steps=steps+1
   g:step(1/120)
   g.pendingSpace=nil
   g:updateSpaceStaging()
   b=g.player.body
   if not e.removed and e.body and not e.body:isDestroyed() then
    -- keep pace beside it, too far off to be swept aboard yourself
    local x,y=e.body:getPosition()
    local vx,vy=e.body:getLinearVelocity()
    local _,_,tx,ty=Cyclers.passPoint(p.L,leg.hull,p.meet,p.st)
    local tv=math.sqrt(tx*tx+ty*ty)
    b:setPosition(x-ty/tv*15000,y+tx/tv*15000);b:setLinearVelocity(0,0)
   end
   if steps%60==0 and not e.removed and e.body and not e.body:isDestroyed() then
    local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
    local hx,hy=Fields.bodyCenter(p.id,g.universe.clock);local hvx,hvy=Fields.bodyVelocity(p.id,g.universe.clock)
   end
   if steps%6==0 then
    local px,py=b:getPosition()
    g:updateTrafficBodies(g.universe.clock,px,py)
   end
  end
  assert(not g.alifeOnline[c.id],'ship never caught its cycler')
  assert(c.transit and c.transit.boarded,'ship left the space without boarding its cycler')
  assert(g.universe.clock<leg.depart,'ship boarded after its hull left')
  print(('ok  cycler catch: waited, burned and boarded %.0f s before the hull left Jupiter'):format(leg.depart-g.universe.clock))

  -- Missing the pass books the soonest trip from then.
  local m={id='npc/miss',ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=leg.depart-100}
  m.ship.cargo={}
  A.start(m,leg.depart-100,at)
  assert(m.transit.trip.legs[1].depart==leg.depart,'not booked on the same hull')
  assert(A.cyclerCheck(g,e,m,leg.depart+1)=='chasing','a missed cycler is given up')
  assert(m.transit.trip.legs[1].depart>leg.depart and m.arrive==m.transit.trip.arrive,'a missed cycler does not rebook')
 end
end
