return function()
 local Game=require('src.game')
 local A=require('src.alife')
 local Ship=require('src.ship')
 local T=require('src.tuning')
 -- (the moon lanes are left only to the cartel grids: Cordelia Drift off
 -- Uranus here)
 local g=Game.new({field='uranus',preview=true})
 g.autosaveOff=true
 local function gateTo(target)
  for _,gate in ipairs(g.moonGates) do if gate.to==target then return gate end end
  error('missing gate to '..target)
 end
 local function atGate(gate,depth,speed)
  local c,s=math.cos(gate.a),math.sin(gate.a)
  local b=g.player.body
  b:setPosition(gate.x+c*depth-s*900,gate.y+s*depth+c*900)
  b:setLinearVelocity(c*speed,s*speed)
  g.camera.x,g.camera.y=b:getPosition()
  g:updateMoonGates(0)
 end
 -- Draw through the normal background entry point at the same camera
 -- position as a settled Ceres sky, including on the first lane frame.
 local function checkSky()
  local lg=love.graphics
  local canvas=lg.newCanvas(96,96)
  lg.push('all');lg.setCanvas(canvas);lg.origin()
  require('src.sky').draw(g.camera,'uranus','uranus',1)
  lg.setCanvas()
  local reference=canvas:newImageData()
  lg.setCanvas(canvas)
  require('src.render').background(g.camera,g.fieldId,g)
  lg.pop()
  local actual=canvas:newImageData()
  local matches=reference:getString()==actual:getString()
  reference:release();actual:release();canvas:release()
  assert(matches,'moon flight changed the planetary backdrop')
 end
 local gate=gateTo('cordelia')
 atGate(gate,-200,0)
 assert(g.laneStage and g:finishLaneStage(),'parked observer has no view into the lane')
 local st=g.laneStage
 local lane=st.scene
 local world=lane.world
 local checked=0
 for _,rock in ipairs(lane.sleepers) do
  if rock.lane then
   assert(not rock.drift and rock.sleep.vx==0 and rock.sleep.vy==0,
    'moon-lane rock acquired scripted motion')
   checked=checked+1
  end
 end
 assert(checked>0,'no moon-lane debris tested')
 checkSky()
 -- Use the normal simulation step. Hit a rock that initially belongs to
 -- the other world and require a real Box2D hull contact with that rock.
 local function hitSideRock(side)
  local body=g.player.body
  local x,y=body:getPosition()
  local c,s=math.cos(gate.a),math.sin(gate.a)
  local radius=65
  local rock=side.scene:spawnAsteroid(x-side.x-160*s,y-side.y+160*c,radius,'rock',nil,true)
  local shipAngle=math.atan2(c,-s)
  body:setAngle(shipAngle)
  body:setLinearVelocity(-s*300,c*300)
  g.player.intent.aimX,g.player.intent.aimY=x-s*1000,y+c*1000
  local contacted=false
  for _=1,90 do
   g:step(1/120)
   for _,contact in ipairs(body:getContacts()) do
    local a,b=contact:getFixtures()
    if contact:isTouching() and (a:getUserData()==rock or b:getUserData()==rock) then contacted=true;break end
   end
   if contacted then break end
  end
  assert(contacted,'hull passed through adjacent-grid rock')
  assert(rock.body:getWorld()==g.world and not rock.removed,'contact lost the real rock')
  local vx,vy=rock.body:getLinearVelocity()
  assert(vx*vx+vy*vy>1,'contact transferred no momentum to the rock')
  local rx,ry=rock.body:getPosition()
  local hp=rock.hp
  g:returnNearbyDebris(x+6000,y+6000)
  assert(rock.body:getWorld()==side.scene.world and rock.hp==hp)
  local hx,hy=rock.body:getPosition()
  assert(math.abs(rx-hx-side.x)<1 and math.abs(ry-hy-side.y)<1)
  side.scene:remove(rock)
 end
 g.alifeOnline={}
 hitSideRock(g:sideScenes()[1])
 atGate(gate,-200,0)
 local r={id='npc/crossing',ship=Ship.record(g.player),speed=400,affiliation='estates',
  route={'cordelia/to_uranus','uranus/to_cordelia','uranus/trade_buoy_a'},index=2,
  fuelClock=g.universe.clock}
 r.ship.cargo={}
 r.ship.fuelCharge=T.reactorFuelEnergy
 g.universe.npcs={[r.id]=r}
 g.alifeOnline={}
 A.start(r,g.universe.clock,2)
 r.arrive=g.universe.clock+1
 r.depart=r.arrive-st.trip.length/r.speed
 lane.prewakeNext=nil
 g:stepSides(1/60)
 local approaching=assert(lane.alifeOnline[r.id],'inbound NPC missing before the line')
 assert(not g.alifeOnline[r.id])
 -- Fly until the same record and velocity pass into the local world.
 local beforeX,beforeY
 for _=1,300 do
  beforeX,beforeY=approaching.body:getPosition()
  g.universe.clock=g.universe.clock+1/60;g.time=g.time+1/60
  g:stepSides(1/60)
  if g.alifeOnline[r.id] then break end
 end
 local arrived=assert(g.alifeOnline[r.id],'inbound NPC never flew through the line')
 local x,y=arrived.body:getPosition()
 assert(math.sqrt((x+st.trip.origin.x-beforeX)^2+(y+st.trip.origin.y-beforeY)^2)<30,
  'incoming NPC jumped on its handoff frame')
 assert(approaching.removed and not lane.alifeOnline[r.id] and arrived.alifeRecord==r)

 -- Dispatch a second ship outward across the same gate.
 local outgoing=require('src.persistence').copy(r)
 outgoing.id='npc/outbound'
 outgoing.route={'uranus/trade_buoy_a','uranus/to_cordelia','cordelia/to_uranus','station:cordelia_1'}
 g.universe.npcs[outgoing.id]=outgoing
 A.start(outgoing,g.universe.clock,2)
 local ex,ey=gate.x+math.cos(gate.a)*T.alifeGateExit,gate.y+math.sin(gate.a)*T.alifeGateExit
 local evx,evy=math.cos(gate.a)*55,math.sin(gate.a)*55
 local departing=A.wake(g,outgoing,{x=ex,y=ey,vx=evx,vy=evy,a=gate.a,w=0})
 departing.alifeDepart=true
 g:updateTrafficBodies(g.universe.clock,g.player.body:getPosition())
 g:updateTrafficBodies(g.universe.clock,g.player.body:getPosition())
 local cruising=assert(lane.alifeOnline[outgoing.id],'outbound NPC never entered visible lane')
 local lx,ly=cruising.body:getPosition()
 local lvx,lvy=cruising.body:getLinearVelocity()
 assert(not g.alifeOnline[outgoing.id] and departing.removed)
 assert(math.abs(lx-ex-st.trip.origin.x)<1 and math.abs(ly-ey-st.trip.origin.y)<1)
 assert(math.abs(lvx-evx)<1 and math.abs(lvy-evy)<1,'outbound transfer changed velocity')

 -- Leaving the gate slowly preserves the entry velocity, then the ship
 -- accelerates under its own power to cover the long leg.
 local burned=false
 for _=1,120 do
  g.universe.clock=g.universe.clock+1/120;g.time=g.time+1/120
  g:stepSides(1/120)
  burned=burned or cruising.mainBurn>.1
 end
 lvx,lvy=cruising.body:getLinearVelocity()
 assert(burned and lvx*math.cos(gate.a)+lvy*math.sin(gate.a)>75,
  'moon traffic kept the gate crossing speed as its cruise speed')

 local rocks={}
 for _,list in ipairs({g.entities,g.sleepers}) do
  for _,e in ipairs(list) do if e.kind=='asteroid' then rocks[e]=true end end
 end
 atGate(gate,5,563)
 checkSky()
 assert(g.world==world and g.trip.originScene.alifeOnline[r.id]==arrived)
 for _,list in ipairs({g.trip.originScene.entities,g.trip.originScene.sleepers}) do
  for _,e in ipairs(list) do rocks[e]=nil end
 end
 assert(not next(rocks),'crossing removed local debris')

 hitSideRock(g:sideScenes()[1])
 local rock=g:spawnAsteroid(0,0,80,'rock')
 rock.dead=true;g:reap()
 assert(rock.removed)
 local witness=g:spawnAsteroid(300,40,40,'rock')
 local cx,cy=g:laneEndCenter(false)
 -- Leave the player in transit while traffic crosses into the staged moon.
 local endX,endY=g:fromLane(g.lane.half-15,cruising.cruiseOffset)
 cruising.body:setPosition(endX,endY)
 local exitAngle=g:laneHeading(g.lane.half)
 cruising.body:setAngle(exitAngle)
 cruising.body:setLinearVelocity(math.cos(exitAngle)*400,math.sin(exitAngle)*400)
 local fx,fy=g:fromLane(g.lane.half-900,cruising.cruiseOffset)
 g.player.body:setPosition(fx,fy)
 g.player.body:setLinearVelocity(0,0)
 local ahead=g.trip.dest.scene
 for _=1,120 do
  g:step(1/120)
  g:updateTrafficBodies(g.universe.clock,g.player.body:getPosition())
  if ahead.alifeOnline[outgoing.id] then break end
 end
 local localShip=assert(ahead.alifeOnline[outgoing.id])
 assert(not localShip.cruise and localShip.route[localShip.routeIndex].locationId=='station:cordelia_1')
 local ax,ay=localShip.body:getPosition()
 for _=1,120 do g:step(1/120) end
 local bx,by=localShip.body:getPosition()
 assert(g.lane and ahead.alifeOnline[outgoing.id]==localShip and (bx-ax)^2+(by-ay)^2>100,
  'traffic failed to continue its local leg while observed from the lane')
 local arc=require('src.local_navigation').orbitTurn
 local turn=arc(math.pi-.01)
 for _,offset in ipairs({.01,-.02,.02}) do
  turn=arc(math.pi+offset,turn)
  assert(turn>0,'orbital steering reversed near opposite bearings')
 end
 assert(arc(math.pi+.4,turn)<0,'orbital steering retained a materially longer route')
 local gx,gy,heading=require('src.locations').position('cordelia/to_uranus',0)
 local c,s=math.cos(heading),math.sin(heading)
 g.player.body:setPosition(cx+gx-5*c,cy+gy-5*s)
 g.player.body:setLinearVelocity(-c*563,-s*563)
 g:updateLane(1/60)
 assert(g.pendingArrive==true,'did not reach destination gate')
 g.pendingArrive=nil;g:arrive(false)
 assert(g.fieldId=='cordelia' and g.trail.scene.world==world)
 checkSky()
 local returnGate=gateTo('uranus')
 atGate(returnGate,5,563)
 checkSky()
 assert(g.trip.to=='uranus' and g.world==world)
 if witness.sleep then
  local retained=false
  for _,rock in ipairs(g.sleepers) do if rock==witness then retained=true;break end end
  assert(retained,'turnaround lost the sleeping lane rock')
 else
  assert(witness.body:getWorld()==world)
 end
 assert(not witness.removed and rock.removed,'turnaround rebuilt the destroyed rock')
 g:updateLane(1/60)
 assert(not g.pendingArrive,'turnaround sent the player straight back to the quarry')
 -- Return to Ceres, linger looking at the mouth, then leave its view.
 cx,cy=g:laneEndCenter(false)
 local mx,my=gate.x,gate.y
 c,s=math.cos(gate.a),math.sin(gate.a)
 g.player.body:setPosition(cx+mx-c*20,cy+my-s*20)
 g.player.body:setLinearVelocity(-c*563,-s*563)
 g:updateLane(1/60)
 assert(g.pendingArrive==true)
 g.pendingArrive=nil;g:arrive(false)
 assert(g.fieldId=='uranus' and g.trail.scene.world==world)
 g.universe.clock=g.universe.clock+T.moonLaneMemory+1
 g:stepSides(1/60)
 assert(g.trail and not world:isDestroyed(),'visible lane expired')
 g.player.body:setPosition(-mx,-my)
 g.universe.clock=g.universe.clock+T.moonLaneMemory-1
 g:stepSides(1/60)
 assert(g.trail and not world:isDestroyed(),'recently observed lane expired early')
 g.universe.clock=g.universe.clock+2
 g:stepSides(1/60)
 assert(not g.trail and world:isDestroyed(),'offscreen lane never expired')

 -- An inbound driver has no walkable gate the player can stage. Catch
 -- it during its final coast while it is still beyond the local edge.
 local Fields=require('src.fields')
 r.route={Fields.earth.driverId,Fields.uranus.driverId,'uranus/trade_buoy_a'}
 r.state='travel';r.area='earth'
 A.start(r,g.universe.clock,2)
 r.arrive=g.universe.clock+8;r.depart=r.arrive-r.transit.length/r.transit.speed
 local ax,ay=Fields.orbitPos('uranus',r.arrive)
 local bx,by=Fields.orbitPos('earth',r.arrive)
 local angle=math.atan2(by-ay,bx-ax)
 local px,py=g.arenaRadius*math.cos(angle),g.arenaRadius*math.sin(angle)
 g:alifeVisit(r.id,r,g.universe.clock,px,py,0,true)
 local inbound=assert(g.alifeOnline[r.id],'driver arrival missing during final coast')
 local ix,iy=inbound.body:getPosition()
 local vx,vy=inbound.body:getLinearVelocity()
 assert(ix*ix+iy*iy>g.arenaRadius^2 and ix*vx+iy*vy<0,'driver arrival did not fly in from outside')
 -- Short corridors can put the far moon's outer belt on screen from the
 -- local map. Sample an identifiable rock through the actual renderer.
 -- (Cordelia's corridor is longer than the Ceres quarry's was: its outer
 -- belt reaches a little further here, so it's in sight from the gate)
 local L=require('src.locations')
 local mapOuter=T.mapOuter
 T.mapOuter=mapOuter+8000
 g=Game.new({field='uranus',preview=true})
 local quarry=gateTo('cordelia')
 g.camera.zoom=T.minZoom
 atGate(quarry,-5,0)
 local preview=assert(g.laneStage)
 local far=assert(preview.far and preview.far.scene,'far moon missing before crossing')
 local function sideOf(scene)
  for _,side in ipairs(g:sideScenes()) do if side.scene==scene then return side end end
  error('visible far world missing')
 end
 local side=sideOf(far)
 local rx,ry=g.camera.x-side.x+1100,g.camera.y-side.y-900
 local marker=far:spawnAsteroid(rx,ry,100,'rock')
 marker.rare,marker.fill,marker.shade=nil,{0,1,0},1
 local function drawn()
  local lg=love.graphics
  local w,h=lg.getDimensions()
  local canvas=lg.newCanvas(w,h)
  lg.push('all');lg.setCanvas(canvas);lg.origin();lg.clear()
  require('src.render').world(g)
  lg.pop()
  local offset=sideOf(far)
  local sx,sy=g.camera:toScreen(rx+offset.x,ry+offset.y)
  local pixels=canvas:newImageData()
  local red,green,blue=pixels:getPixel(math.floor(sx),math.floor(sy))
  pixels:release();canvas:release()
  assert(green>.9 and red<.1 and blue<.1,'far belt missing from rendered frame')
 end
 drawn()
 atGate(quarry,5,6008)
 assert(g.trip.dest.scene==far,'handoff replaced visible moon')
 drawn()

 T.mapOuter=mapOuter
 print('ok  grid crossing: inbound traffic, debris continuity, reverse flight and out-of-view expiry')
end
