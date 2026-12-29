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

 -- The contract ------------------------------------------------------------------
 -- A new world opens its share, one a gate, each posted by a station of the
 -- gate's own system.
 local Q=require('src.quests');local Tasks=require('src.tasks')
 local W=require('src.wildcats');local Fields_=Fields
 local open=D.open(u)
 assert(#open>=T.deepMax,'a new world opened only '..#open..' complexes')
 for _,i in ipairs(open) do
  assert(i.giver and Fields_.mapOf(L.get(i.giver).area)==i.home,'a contract posted from another system')
  assert(W.posted(u,i.id)>=6 and not i.spot and not Sites.flown(i),'a complex without a crew, or on the map')
 end
 local before=Sites.shortfall(u)
 local job=D.create(u,'earth')
 assert(Sites.shortfall(u)==before,'a complex\'s crew counts toward the hideouts\' share')
 Q.state(u).next=0;Q.update(u,u.clock,g)
 local offer
 for _,q in pairs(Q.state(u).offers) do if q.kind=='complex' and q.subject==job.id then offer=q end end
 assert(offer and offer.giver==job.giver and offer.title=='Clear the complex','the contract is on no board')
 assert(not D.knows(u,job),'the way there is known before the contract is taken')
 -- three crews at once, and no more
 local task=D.offer(u,job)
 for i=1,3 do assert(Tasks.sign(task,'crew/'..i,u.clock),'crew '..i..' could not sign on') end
 assert(not Tasks.sign(task,'crew/4',u.clock) and Tasks.full(task),'a fourth crew signed on')
 local took,why=Q.accept(u,offer.id,u.clock,g)
 assert(not took and why,'the player signed on to a full contract')
 for i=1,3 do Tasks.unsign(task,'crew/'..i) end
 for id in pairs(Q.state(u).offers) do if id==offer.id then took=true end end
 assert(took and Q.accept(u,offer.id,u.clock,g),'the player could not take the contract')
 assert(D.knows(u,job) and task.holders.player and job.expires>=u.clock+T.deepSiteLife-1,'taking it did not open the way')
 assert(#Q.active(u)==1 and Q.complexMarker(g,Q.active(u)[1]),'the held contract does not mark its gate')
 -- dropping it takes the way there off the gate's list
 assert(Q.abandon(u,offer.id,u.clock,g) and not D.knows(u,job) and not task.holders.player,'dropping it kept the way there')
 -- nobody came: it closes when its hour is up
 local n0=#D.open(u);job.expires=u.clock-1
 D.tick(g,u.clock)
 assert(not Sites.list(u)[job.id] and not Fields[Sites.fieldId(job.id,2)] and #D.open(u)==n0-1,'a complex outlived its hour')
 print(('ok  contracts: %d open in a new world, three crews each, the way there with the contract'):format(#open))

 -- Through all three with a hire -------------------------------------------------
 local Squads,Hires=require('src.squads'),require('src.hires')
 u.credits=1e6
 local prize=D.create(u,'earth');D.sign(u,prize,'player',u.clock)
 Q.state(u).next=0;Q.update(u,u.clock,g)
 -- (signed for directly above: the job itself)
 Q.state(u).active['quest/test']={id='quest/test',kind='complex',giver=prize.giver,subject=prize.id,area='earth',unit=prize.pay,amount=1,quiet=true,title='Clear the complex',state='active',deadline=prize.expires}
 local hire
 for _,r in pairs(u.npcs) do if not hire and Squads.canHire(u,r) and require('src.encounters').profile(r).dps>0 and not (r.task and r.task.site) then hire=r end end
 assert(hire,'nobody to hire')
 local px,py=g.player.body:getPosition()
 assert(Squads.hire(g,hire))
 require('src.live_ships').release(g,hire.id)
 hire.area,hire.node,hire.state='earth',D.gateNode('earth'),'idle';hire.route={hire.node,hire.node};hire.index=1;hire.transit,hire.queue,hire.docking=nil,nil,nil
 require('src.alife').wake(g,hire,{x=px+400,y=py,a=0,vx=0,vy=0,w=0,clock=u.clock})
 run(g,1)
 assert(hire.escort,'the hire is not flying with the player')
 local function kill(field)
  local n=0
  local crew=W.members(u,field)
  local function here() for _,r in ipairs(crew) do if not require('src.live_ships').here(g,r.id) then return false end end return true end
  until_(g,20,function() g.player.armor=1e9;return here() end)
  for _,r in ipairs(crew) do
   if r.state=='dead' then goto next end
   local e=require('src.live_ships').here(g,r.id);if not e then local q=Fields[field].spawn;print(r.id,r.state,r.area,r.node,r.wildcat and r.wildcat.x,r.wildcat and r.wildcat.y,q[1],q[2],g.player.body:getX(),g.player.body:getY()) end;assert(e,'a crew ship is not here to fight')
   assert(e.siteEnemy and require('src.combat').hostile(g,e,require('src.live_ships').here(g,hire.id)),'the crew ignores your hire')
   e.lastHitBy=g.player;e.dead=true;n=n+1
   ::next::
  end
  return n
 end
 local function gateTo(to) for _,e in ipairs(g.entities) do if e.gate and e.gate.site and e.gate.to==to then return e end end end
 gate=D.findGate(g,'earth')
 g.player.armor=1e9
 approach(g,gate)
 local he=require('src.live_ships').here(g,hire.id)
 he.body:setPosition(g.player.body:getX()+500,g.player.body:getY()+300)
 assert(until_(g,20,function() return List.isOpen(g) end));g:engageGate(prize.id)
 local Warning=require('src.ui.gate_warning')
 local credits=u.credits
 for n=1,3 do
  assert(until_(g,20,function() return g.coast end),'no coast to pocket '..n)
  assert(until_(g,12,function() return not g.coast end))
  assert(g.fieldId==Sites.fieldId(prize.id,n),'expected pocket '..n..', got '..g.fieldId)
  g.player.armor=1e9;g.player.intent.thrust,g.player.intent.boost=0,false
  run(g,.5)
  assert(require('src.live_ships').here(g,hire.id),'the hire did not come through to pocket '..n)
  assert(not Hires.command(g,hire,'home'),'a hire can leave a locked complex')
  local out=gateTo('exit')
  assert(out and (g:gateOpen(out)==true)==(n==1),n==1 and 'the way back is shut in the first pocket' or 'a way out is open past the first pocket')
  if n<3 then assert(not g:gateOpen(gateTo(n+1)),'the way in is open before the pocket is cleared') end
  if n==2 then
   -- a save in here loads in here, with the crew and the lock as they were
   local st=g:saveState()
   local g2=Game.new();g2.autosaveOff=true;g2:loadState(st)
   assert(g2.fieldId==g.fieldId and Sites.list(g2.universe)[prize.id].crews.player and W.posted(g2.universe,prize.id)==W.posted(u,prize.id),'a complex does not survive a save')
   Sites.syncHideouts(u);Sites.restore(u)
  end
  assert(kill(g.fieldId)>0,'pocket '..n..' is empty');run(g,.5)
  if n<3 then
   local on=gateTo(n+1);assert(g:gateOpen(on),'the way in stayed shut')
   g.player.driverCooldown=0
   approach(g,on)
   local e=require('src.live_ships').here(g,hire.id);e.body:setPosition(g.player.body:getX()+300,g.player.body:getY()+500)
   if n==1 then
    assert(until_(g,20,function() return Warning.isOpen(g) end),'no warning before the lock');Warning.keypressed(g,'return')
   end
  end
 end
 run(g,2)
 assert(prize.done and prize.clearedBy=='player','the complex is not cleared')
 assert(u.credits-credits>=T.deepPay*.5,'clearing it paid '..(u.credits-credits))
 assert(#Q.active(u)==0,'the contract is still open')
 local out=gateTo('exit');assert(g:gateOpen(out),'locked in after clearing it')
 g.player.driverCooldown=0;approach(g,out)
 assert(until_(g,20,function() return g.coast end));assert(until_(g,12,function() return not g.coast end))
 assert(g.fieldId=='earth');run(g,1)
 D.tick(g,u.clock);Sites.prune(u,'earth',g)
 assert(not Sites.list(u)[prize.id],'a cleared complex is still there')
 print(('ok  complex: three pockets with a hire along, locked past the first, paid %d CR'):format(u.credits-credits))
end
