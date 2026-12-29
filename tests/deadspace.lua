-- Acceleration gates and deadspace (src/deadspace.lua, docs/world/deadspace.md):
-- the gates stand clear in every planet's space, one lists what you know and
-- fires you across the coast into a pocket and back beside it.
-- Run on its own with love . --deadspacetest; part of love . --test.
return function()
 local T=require('src.tuning')
 local Game=require('src.game')
 local Fields=require('src.fields')
 local L=require('src.locations')
 local D=require('src.deadspace')
 local Sites=require('src.sites')
 local List=require('src.ui.gate_list')
 local Gates=require('data.gates')
 local dt=1/120
 local function run(g,s) for _=1,math.ceil(s/dt) do g:step(dt) end end
 local function until_(g,s,fn) for _=1,math.ceil(s/dt) do if fn() then return true end;g:step(dt) end;return fn() end
 local function dist(ax,ay,bx,by) return math.sqrt((ax-bx)^2+(ay-by)^2) end

 -- One gate a planet, on the eight planets, clear of everything in its space.
 local n=0
 for planet in pairs(Gates) do
  n=n+1
  local node=assert(L.byId[D.gateNode(planet)],'no location for the gate at '..planet)
  local x,y=L.position(node.id,0);local gx,gy=D.gateSpot(planet)
  assert(dist(x,y,gx,gy)<1,'the gate at '..planet..' is not where its location says')
  assert(math.sqrt(x*x+y*y)>Fields[planet].radius+5000,planet..' gate is inside its planet\'s map')
  for _,id in ipairs(Fields.systemBodies(planet,true)) do
   if id~=planet then
    local bx,by=Fields.bodyCenter(id,0)
    assert(dist(x,y,bx,by)>Fields[id].radius+10000,planet..' gate is too close to '..id)
   end
  end
  for _,st in ipairs(Fields[planet].stationIds) do
   local sx,sy=L.position(st,0);assert(dist(x,y,sx,sy)>15000,planet..' gate is too close to '..st)
  end
 end
 for _,p in ipairs({'mercury','venus','earth','mars','jupiter','saturn','uranus','neptune'}) do assert(Gates[p],'no gate at '..p) end
 assert(n==8,'gates where none should be')

 -- Earth's: nothing known, then a destination, the shot, the pocket and home.
 local g=Game.new({field='earth'});g.autosaveOff=true
 local u=g.universe
 local gate=assert(D.findGate(g,'earth'),'no gate standing in Earth\'s space')
 for _,e in ipairs(g.entities) do
  if e.kind=='asteroid' then
   local ex,ey=e.body:getPosition();local gx,gy=gate.body:getPosition()
   assert(dist(ex,ey,gx,gy)>T.deepGateClear-1000,'loose rock laid against the gate')
  end
 end
 local function approach(q,e)
  local p=q.player
  local bx,by=q:driverBreech(e)
  p.driverCooldown=0
  p.body:setPosition(bx-math.cos(e.angle)*600,by-math.sin(e.angle)*600)
  p.body:setLinearVelocity(0,0);p.body:setAngle(e.angle)
 end
 approach(g,gate)
 assert(until_(g,20,function() return List.isOpen(g) end),'flying up to the gate did not open its list')
 assert(#D.known(u,'earth')==0,'a new world knows a destination')
 List.keypressed(g,'return')
 assert(g.driverMenu and not g.player.launch,'the gate fired at nothing')
 List.keypressed(g,'escape')
 assert(not g.driverMenu,'Esc did not leave the gate')
 local inst=D.create(u,'earth');inst.known=true
 assert(#D.known(u,'mars')==0 and #D.known(u,'earth')==1,'a destination is known at the wrong gate')
 approach(g,gate)
 assert(until_(g,20,function() return List.isOpen(g) end),'the gate did not take the ship a second time')
 List.keypressed(g,'return')
 assert(g.player.launch,'picking a destination did not fire the gate')
 assert(until_(g,10,function() return g.coast end),'the shot did not reach the coast')
 assert(g.fieldId=='coast' and #g.entities==1,'the coast is not empty')
 -- rotation is yours, course and speed are not
 local t0=g.time
 local c=g.coast
 g.player.body:setAngle(c.heading+math.pi);g.player.intent.thrust=1
 run(g,1)
 local vx,vy=g.player.body:getLinearVelocity()
 assert(math.abs(math.sqrt(vx*vx+vy*vy)-T.gateCoastSpeed)<80,'thrust changed the speed of the coast')
 assert(math.abs(math.cos(g.player.body:getAngle()-c.heading)+1)<.1,'the coast took the helm')
 -- a save made out there is written as the far end
 local saved=g:saveState()
 assert(saved.field==Sites.fieldId(inst.id,1) and not saved.trip,'a save mid-coast is not written in the pocket')
 g.player.intent.thrust,g.player.intent.boost=0,false
 assert(until_(g,10,function() return not g.coast end),'the coast never ended')
 assert(g.time-t0>T.gateCoast-1.5,'the coast was cut short')
 assert(g.fieldId==Sites.fieldId(inst.id,1),'came out of the coast in '..g.fieldId)
 local x,y=g.player.body:getPosition()
 assert(g.player.coasting and math.cos(g.player.body:getAngle()-math.atan2(-y,-x))<-.8,'arrived turned some other way than flown')
 -- no brakes at all: the glide still ends inside the pocket, short of its crew
 local start=dist(x,y,0,0)
 g.player.armor=1e9;g.player.intent.thrust,g.player.intent.boost=0,false
 run(g,12)
 x,y=g.player.body:getPosition()
 print(('ok  gates: 8 stand clear; coast %.1f s, glide of %d px into the pocket'):format(T.gateCoast,start-dist(x,y,0,0)))
 assert(not g.player.dead and dist(x,y,0,0)<start-2500,'did not coast in')
 assert(dist(x,y,0,0)>T.aggroRange+3000,'coasted straight into the crew')
 -- and home, by the gate back
 local back
 for _,e in ipairs(g.entities) do if e.gate and e.gate.exit then back=e end end
 assert(back and g:gateOpen(back),'no open way back out of the first pocket')
 approach(g,back)
 assert(until_(g,20,function() return g.coast end),'the return gate did not fire')
 assert(until_(g,12,function() return not g.coast end),'the coast home never ended')
 assert(g.fieldId=='earth','the way out does not lead home but to '..g.fieldId)
 g.player.intent.thrust,g.player.intent.boost=0,false
 run(g,8)
 x,y=g.player.body:getPosition();local gx,gy=D.gateSpot('earth')
 assert(dist(x,y,gx,gy)<9000 and not g.player.driverTractor and not g.driverMenu,'not put down beside the gate')
 print(('ok  gates: out and back, %d px from the gate'):format(dist(x,y,gx,gy)))
end
