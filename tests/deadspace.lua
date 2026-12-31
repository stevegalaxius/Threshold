-- Acceleration gates and deadspace (src/deadspace.lua, docs/world/deadspace.md):
-- the gates stand clear in every planet's space, one lists what you know and
-- swings and fires you down the gate lane into a pocket, and back beside it.
-- Run on its own with love . --deadspacetest or love . --test deadspace;
-- part of love . --test slow.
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
 -- it swings round to the complex before it fires, as a mass driver does
 local want=D.bearing(inst)
 local function off(e) return math.abs((want-e.angle+math.pi)%(2*math.pi)-math.pi) end
 local swung=off(gate)
 assert(until_(g,30,function() return g.lane or g.fieldId=='lane' end),'the shot never went down a lane')
 assert(swung>0.05 or off(gate)<0.01,'the gate did not turn')
 local trip=g.trip
 assert(trip and trip.gate and trip.to==Sites.fieldId(inst.id,1),'not the gate lane into the complex')
 assert(math.abs((trip.bearing-want+math.pi)%(2*math.pi)-math.pi)<0.01,'the lane does not leave on the bearing the gate swung to')
 local t0=g.time
 g.player.intent.thrust,g.player.intent.boost=0,false
 -- the lane carries you, from the speed the shot left off at, then lets you go
 local p0=g.player
 local vx,vy=p0.body:getLinearVelocity()
 assert(trip.shot and trip.shot>=T.deepShotMin and math.abs(math.sqrt(vx*vx+vy*vy)-trip.shot)<600,('the lane picked up at %d px/s, not the shot\'s %s'):format(math.sqrt(vx*vx+vy*vy),tostring(trip.shot)))
 assert(not p0.runup,'held on a run-up into a gate\'s lane')
 local rock=0;for _,e in ipairs(g.entities) do if e.kind=='asteroid' then rock=rock+1 end end
 assert(rock==0,rock..' rocks laid out on a gate\'s lane')
 assert(until_(g,10,function() return not g.player.deepRide end),'never let go of in the lane')
 local free=g.time-t0
 -- from there on you can turn and brake, and stop short of the pocket
 local function brake()
  local p=g.player;local x,y=p.body:getPosition();local vx,vy=p.body:getLinearVelocity()
  p.intent.aimX,p.intent.aimY=x-vx*10,y-vy*10
  local a=p.body:getAngle();local want=math.atan2(-vy,-vx)
  p.intent.thrust=math.cos(want-a)>0.9 and 1 or 0
 end
 assert(until_(g,10,function() brake();return g.fieldId==Sites.fieldId(inst.id,1) end),'the lane never came out in the pocket, but in '..tostring(g.fieldId))
 local x,y=g.player.body:getPosition()
 vx,vy=g.player.body:getLinearVelocity()
 assert(math.cos(math.atan2(vy,vx)-math.atan2(-y,-x))>0.9,'came out of the lane flying some other way than in to the pocket')
 local start=dist(x,y,0,0)
 local R=Fields[g.fieldId].radius
 assert(start>R,('came out of the lane %d px inside the pocket\'s edge'):format(R-start))
 g.player.armor=1e9
 until_(g,20,function() brake();local vx,vy=g.player.body:getLinearVelocity();return vx*vx+vy*vy<100^2 end)
 x,y=g.player.body:getPosition()
 local stop=dist(x,y,0,0)
 assert(stop>R,('braking from where the lane let go still ran %d px into the pocket'):format(R-stop))
 g.player.intent.thrust=0
 print(('ok  gates: 8 stand clear; turned %.2f rad, free of the lane after %.1f s, came out %d px short of the edge, stopped %d px short'):format(swung,free,start-R,stop-R))
 assert(not g.player.dead,'died coming in')
 local W=require('src.wildcats')
 for _,r in ipairs(W.members(u,g.fieldId)) do
  local e=require('src.live_ships').here(g,r.id)
  if e then local ex,ey=e.body:getPosition();assert(dist(x,y,ex,ey)>1500,'came straight in on top of the crew') end
 end
 -- and home, by the gate back
 local back
 for _,e in ipairs(g.entities) do if e.gate and e.gate.exit then back=e end end
 assert(back and g:gateOpen(back),'no open way back out of the first pocket')
 approach(g,back)
 assert(until_(g,30,function() return g.lane or g.fieldId=='lane' end),'the return gate did not fire')
 local ok=until_(g,40,function() return g.fieldId=='earth' end)
 assert(ok,'the way out does not lead home but to '..tostring(g.fieldId))
 g.player.intent.thrust,g.player.intent.boost=0,false
 -- (back at the edge of Earth's whole system space, not by its gate or in
 -- the middle)
 x,y=g.player.body:getPosition();local gx,gy=D.gateSpot('earth')
 gate=D.findGate(g,'earth')
 local R=T.systemSpace.earth.radius;local rr=math.sqrt(x*x+y*y)
 assert(rr>R-T.deepHomeIn-2000 and rr<R,('came home %d px from the middle of Earth\'s space, not at its edge (%d)'):format(rr,R))
 g.player.armor=1e9
 run(g,4)
 assert(not g.player.driverTractor and not g.driverMenu,'the gate caught the ship coming home')
 print(('ok  gates: out and back, home at the edge of Earth\'s space (%d px in)'):format(R-rr))

 -- The contract ------------------------------------------------------------------
 -- A new world opens its share, one a gate, each posted by a station of the
 -- gate's own system.
 local Q=require('src.quests');local Tasks=require('src.tasks')
 local W=require('src.wildcats');local Fields_=Fields
 local open=D.open(u)
 assert(#open>=T.deepMax,'a new world opened only '..#open..' complexes')
 for _,i in ipairs(open) do
  assert(i.giver and Fields_.mapOf(L.get(i.giver).area)==i.home,'a contract posted from another system')
  assert(W.posted(u,i.id)==3 and not i.spot and not Sites.flown(i),'a complex without a crew, or on the map')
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
 -- (whatever is about out by the gate is not what's tested here)
 assert(not g.player.dead,'died by the gate after coming home');g.player.armor=1e9
 u.credits=1e6
 local prize=D.create(u,'earth');D.sign(u,prize,'player',u.clock)
 Q.state(u).next=0;Q.update(u,u.clock,g)
 -- (signed for directly above: the job itself)
 Q.state(u).active['quest/test']={id='quest/test',kind='complex',key='complex|'..prize.id,giver=prize.giver,subject=prize.id,area='earth',unit=prize.pay,amount=1,quiet=true,title='Clear the complex',state='active',deadline=prize.expires}
 local hire
 local ids={};for id in pairs(u.npcs) do ids[#ids+1]=id end;table.sort(ids)
 for _,id in ipairs(ids) do local r=u.npcs[id];if not hire and Squads.canHire(u,r) and require('src.encounters').profile(r).dps>0 and not (r.task and r.task.site) and not r.encounter then hire=r end end
 assert(hire,'nobody to hire')
 local px,py=g.player.body:getPosition()
 assert(Squads.hire(g,hire))
 require('src.live_ships').release(g,hire.id)
 hire.area,hire.node,hire.state='earth',D.gateNode('earth'),'idle';hire.route={hire.node,hire.node};hire.index=1;hire.transit,hire.queue,hire.docking=nil,nil,nil
 hire.offset,hire.dockBerth,hire.pose,hire.hireOrder,hire.hireHold,hire.hireDock=nil,nil,nil,nil,nil,nil
 assert(require('src.alife').wake(g,hire,{x=px+400,y=py,a=0,vx=0,vy=0,w=0,clock=u.clock}),'the hire would not wake')
 run(g,1)
 assert(hire.escort,('the hire is not flying with the player: %s %s %s'):format(tostring(hire.state),tostring(hire.hireOrder),tostring(require('src.live_ships').here(g,hire.id)~=nil)))
 local function kill(field)
  local n=0
  local crew=W.members(u,field)
  local function here() for _,r in ipairs(crew) do if not require('src.live_ships').here(g,r.id) then return false end end return true end
  -- (flown over to them: what's tested here is the lock, not the flying)
  local c0=crew[1] and crew[1].wildcat
  if c0 then
   g.player.body:setPosition(c0.x+3000,c0.y);g.player.body:setLinearVelocity(0,0)
   local he=require('src.live_ships').here(g,hire.id);if he then he.body:setPosition(c0.x+3300,c0.y+400);he.body:setLinearVelocity(0,0) end
  end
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
  assert(until_(g,30,function() return g.lane or g.fieldId=='lane' end),'no lane to pocket '..n)
  -- fired after you, it flies the lane behind you, in sight
  local function inLane() local e=require('src.live_ships').here(g,hire.id);return e and e.deepShot and e end
  assert(until_(g,3,inLane),'the hire is not flying the lane to pocket '..n..' behind you')
  local hs=g:toLane(inLane().body:getPosition());local ps=g:toLane(g.player.body:getPosition())
  assert(hs<ps and ps-hs<g.trip.shot*T.deepHireGap*2,('the hire is %d px from you in the lane'):format(ps-hs))
  local came=until_(g,40,function() return g.fieldId==Sites.fieldId(prize.id,n) end)
  assert(came,'the lane to pocket '..n..' never came out: in '..tostring(g.fieldId))
  assert(g.fieldId==Sites.fieldId(prize.id,n),'expected pocket '..n..', got '..g.fieldId)
  g.player.armor=1e9;g.player.intent.thrust,g.player.intent.boost=0,false
  -- (fired after you, it comes out of the lane after you)
  local hs=hire.gateShot
  assert(until_(g,5,function() return require('src.live_ships').here(g,hire.id)~=nil end),
   ('the hire did not come through to pocket %d: %s, on a shot %s, awake %s'):format(n,tostring(hire.state),tostring(hs and hs.from..' to '..hs.to),tostring(require('src.live_ships').awake(g,hire.id))))
  require('src.live_ships').here(g,hire.id).armor=1e9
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
   -- (a loose rock can knock you off the way in: line up again)
   local ok=false
   for _=1,4 do
    if ok then break end
    approach(g,on)
    local e=assert(require('src.live_ships').here(g,hire.id),'the hire is gone from pocket '..n..': '..tostring(hire.state));e.body:setPosition(g.player.body:getX()+300,g.player.body:getY()+500)
    ok=until_(g,5,function() return Warning.isOpen(g) or n==2 and g.player.launch end)
   end
   assert(ok,n==1 and 'no warning before the lock' or 'the gate on never took you')
   if n==1 then Warning.keypressed(g,'return') end
  end
 end
 run(g,2)
 assert(prize.done and prize.clearedBy=='player','the complex is not cleared')
 assert(u.credits-credits>=T.deepPay*.5,'clearing it paid '..(u.credits-credits))
 assert(#Q.active(u)==0,'the contract is still open')
 local out=gateTo('exit');assert(g:gateOpen(out),'locked in after clearing it')
 g.player.driverCooldown=0;approach(g,out)
 assert(until_(g,30,function() return g.lane or g.fieldId=='lane' end));assert(until_(g,40,function() return g.fieldId=='earth' end))
 assert(g.fieldId=='earth');run(g,1)
 D.tick(g,u.clock);Sites.prune(u,'earth',g)
 assert(not Sites.list(u)[prize.id],'a cleared complex is still there')
 print(('ok  complex: three pockets with a hire along, locked past the first, paid %d CR'):format(u.credits-credits))

 -- NPC crews ---------------------------------------------------------------------
 local P=require('src.population');local Rep=require('src.reputation');local Live=require('src.live_ships')
 local Personality=require('src.personality');local History=require('src.npc_history')
 local function hunters(planet,n)
  local list={}
  for _=1,n*4 do
   if #list<n then
    P.spawn(g,planet,'hunter',false)
    local r=u.npcs['npc/'..u.nextNpcId]
    if r and r.workProfile=='bounty_hunter' and not r.testHunter then
     Live.release(g,r.id);r.testHunter=true;list[#list+1]=r
     require('src.supplies').provision(r)
     r.state='idle';r.area=planet;r.node=D.gateNode(planet);r.route={r.node,r.node};r.index=1;r.transit,r.offset,r.docking=nil,nil,nil
    end
   end
  end
  assert(#list==n,'only '..#list..' hunters to be had')
  return list
 end
 local function crewOn(inst,list)
  local boss=list[1]
  assert(D.sign(u,inst,boss.id,u.clock),'a hunter could not sign on')
  for i,r in ipairs(list) do
   r.task={id=i==1 and inst.offer or 'complex_crew/'..r.id,kind=i==1 and 'complex' or 'complex_crew',site=inst.id,
    boss=i>1 and boss.id or nil,target=D.gateNode(inst.home),phase='hunting'}
   inst.crews[boss.id].members[r.id]=true
  end
  return boss
 end
 local function enemies(inst) local l={};for n=1,3 do for _,r in ipairs(W.members(u,Sites.fieldId(inst.id,n))) do l[#l+1]=r end end;return l end

 -- Offline: wait at the gate, go in, fight through all three, out and paid;
 -- a player on the same contract loses it, with nothing paid.
 local raced=D.create(u,'mars')
 for _,r in ipairs(enemies(raced)) do r.ship.armor=math.min(r.ship.armor,15) end
 local pack=hunters('mars',3);local boss=crewOn(raced,pack)
 D.sign(u,raced,'player',u.clock)
 Q.state(u).active['quest/race']={id='quest/race',kind='complex',key='complex|'..raced.id,giver=raced.giver,subject=raced.id,area='mars',unit=raced.pay,amount=1,quiet=true,title='Clear the complex',state='active',deadline=raced.expires}
 local paid0=0;for _,r in ipairs(pack) do paid0=paid0+(r.credits or 0) end
 local mine=u.credits
 local depth=0
 for _=1,900 do
  u.clock=u.clock+4;D.tick(g,u.clock)
  for _,r in ipairs(pack) do if r.assault then depth=math.max(depth,r.assault.pocket) end end
  if raced.done and #W.hunters(u,raced.id)==0 then break end
 end
 assert(raced.done and raced.clearedBy and raced.clearedBy~='player' and depth==3,'the hunters did not clear it: '..tostring(raced.clearedBy)..' depth '..depth)
 local paid=0;for _,r in ipairs(pack) do if r.state~='dead' then
  paid=paid+(r.credits or 0);assert(not r.assault and r.area=='mars' and not (r.task and r.task.site==raced.id),r.id..' never came home') end end
 assert(paid>paid0 and u.credits==mine and #Q.active(u)==0,'the race was paid wrong')
 Sites.prune(u,'earth',g);assert(not Sites.list(u)[raced.id],'a complex they cleared is still open')

 -- What losing a race to the player does: nothing to a crew still on its way,
 -- something to one inside, more to one that lost somebody, and less where
 -- you were on good terms or fought side by side. Never an enemy in one go.
 local function lost(set)
  local inst=D.create(u,'venus');local r=hunters('venus',1)[1];crewOn(inst,{r})
  local pers=Personality.ensure(r);pers.ambition=.5
  local before=set.had or 0;Rep.addGoodwill(u,r,before-Rep.goodwill(u,r));before=Rep.goodwill(u,r)
  if set.inside then r.assault={site=inst.id,pocket=1,x=0,y=0,since=u.clock,deep=true,beside=set.beside};r.state='assault' end
  if set.lost then inst.crews[r.id].lost=1 end
  if set.ambition then pers.ambition=set.ambition end
  D.sign(u,inst,'player',u.clock);inst.lastKill='player'
  for _,e in ipairs(enemies(inst)) do e.state='dead' end
  D.cleared(g,u,inst)
  local change=Rep.goodwill(u,r)-before
  local noted=false
  for _,h in ipairs(r.history or {}) do if (h.kind or h[1])=='outraced' then noted=true end end
  r.assault=nil;u.npcs[r.id]=nil;Sites.close(u,inst,g)
  return change,Rep.hostile(before+change)
 end
 local away,inside,worse,keen=lost{},lost{inside=true},lost{inside=true,lost=true},lost{inside=true,ambition=1}
 assert(away==0,'a crew that never got there held it against you')
 assert(inside<0 and worse<inside and keen<inside,('grudges: inside %.1f, lost one %.1f, ambitious %.1f'):format(inside,worse,keen))
 assert(lost{inside=true,had=60}>inside and lost{inside=true,had=-15}<inside,'history with you makes no difference')
 assert(lost{inside=true,beside=true}>=-1,'fighting side by side did not even it out')
 local _,enemy=lost{inside=true,lost=true,ambition=1,had=-20}
 assert(not enemy,'one lost race made an enemy')
 local r={id='npc/test-hot'};Personality.ensure(r).aggression=.9
 Rep.addGoodwill(u,r,-80);assert(D.vengeful(u,r));Personality.ensure(r).aggression=.2;assert(not D.vengeful(u,r),'a calm captain comes after you')
 print(('ok  races: 3 hunters cleared one offline; losing costs %.0f, %.0f with a crewmate lost'):format(inside,worse))

 -- Live: a crew at the gate you're parked by flies into it, and comes into the
 -- pocket you're in the way you did.
 gate=assert(D.findGate(g,'earth'));g.player.armor=1e9
 g.player.body:setPosition(gate.body:getX()+2500,gate.body:getY()+2500);g.player.body:setLinearVelocity(0,0)
 local seen=D.create(u,'earth');local two=hunters('earth',2);crewOn(seen,two)
 seen.crews[two[1].id].go=true
 for i,h in ipairs(two) do
  local bx,by=g:driverBreech(gate)
  assert(require('src.alife').wake(g,h,{x=bx-2600*math.cos(gate.angle)-i*600*math.sin(gate.angle),y=by-2600*math.sin(gate.angle)+i*600*math.cos(gate.angle),a=0,vx=0,vy=0,w=0,clock=u.clock}),'no live hunter')
 end
 local fired=0
 local t0=u.clock
 local took=until_(g,85,function()
  g.player.armor=1e9;g.player.body:setLinearVelocity(0,0)
  for _,h in ipairs(two) do local e=Live.here(g,h.id)
   if e and e.launch and not h.flew then h.flew=true;fired=fired+1 end
   -- (held on the shot till you're on the lane yourself)
   local s=h.gateShot;if s and not h.held then h.held=true;s.depart=u.clock+120;h.assault.hop=D.rideEnd(s) end
  end
  return two[1].assault and two[2].assault
 end)
 assert(took and fired>=1,('the crew did not take the gate: %s, %s, fired %d'):format(tostring(two[1].state),tostring(two[2].state),fired))
 assert(not Live.here(g,two[1].id),'a ship on the shot is still here')
 -- you go through after them, and see them in the lane ahead of you
  D.sign(u,seen,'player',u.clock)
 -- (once it's swung back from firing them)
 until_(g,20,function() g.player.armor=1e9;return (gate.aimLeft or 0)<0.002 end)
 -- (anything loose can knock you off the way in: line up again)
 local took=false
 for _=1,4 do
  if took then break end
  g.player.driverCooldown=0;approach(g,gate)
  took=until_(g,10,function() g.player.armor=1e9;return List.isOpen(g) end)
 end
 assert(took,('the gate did not take you after the crew: ship %s, tractor %s, menu %s, cooldown %s, known %s, at %s, open %s %s, aim %s, field %s'):format(tostring(gate.driverShip),tostring(g.player.driverTractor~=nil),tostring(g.driverMenu~=nil),tostring(g.player.driverCooldown),tostring(D.knows(u,seen)),table.concat({g:driverLocal(gate,g.player.body:getPosition())}," "),tostring(g:gateOpen(gate)),tostring((select(2,g:gateOpen(gate)))),tostring(gate.aimLeft),g.fieldId));g:engageGate(seen.id)
 assert(until_(g,30,function() return g.lane or g.fieldId=='lane' end),'no lane after the crew')
 -- (a moment ahead of you: the gate took them a while before it took you)
 for _,h in ipairs(two) do
  local s=assert(h.gateShot,'a hunter on the shot has no ride down the lane');assert(s.to==g.trip.to and s.from==g.trip.from,'the crew is on another lane than yours')
  s.depart=u.clock-0.25;h.assault.hop=D.rideEnd(s)
 end
 local function ahead(h) local e=Live.here(g,h.id);return e and e.deepShot and g:toLane(e.body:getPosition())>g:toLane(g.player.body:getPosition()) end
 if not until_(g,2,function() return ahead(two[1]) and ahead(two[2]) end) then
  local ps=g:toLane(g.player.body:getPosition())
  for _,h in ipairs(two) do local e=Live.here(g,h.id);local smp=require('src.alife').laneSample(g,h,u.clock)
   print(h.id,h.state,h.gateShot and h.gateShot.from,h.gateShot and h.gateShot.to,g.trip.from,g.trip.to,e and e.deepShot,e and g:toLane(e.body:getPosition()),ps,smp and smp.along,h.gateShot and u.clock-h.gateShot.depart) end
  error('the crew is not in sight in the lane ahead of you')
 end
 assert(until_(g,15,function() g.player.armor=1e9;return g.fieldId==Sites.fieldId(seen.id,1) end),'the lane after the crew did not come out in its pocket')
 local both=until_(g,15,function() g.player.armor=1e9;return Live.here(g,two[1].id) and Live.here(g,two[2].id) end)
 if not both then
  local px,py=g.player.body:getPosition()
  for _,h in ipairs(two) do local a=h.assault;print(h.id,h.state,a and a.pocket,a and a.x,a and a.y,a and a.hop,h.gateShot and 'shot',Live.awake(g,h.id),h.area,px,py,g.fieldId) end
 end
 assert(both,'the crew did not come out of the lane into the pocket: '..tostring(two[1].assault and two[1].assault.hop)..' '..u.clock)
 for _,h in ipairs(two) do assert(not h.gateShot and not h.assault.hop,'out of the lane but still on the shot') end
 for _,h in ipairs(two) do
  local e=Live.here(g,h.id);local s1=Fields[g.fieldId].spawn
  assert(not require('src.combat').hostile(g,e,g.player),'a rival crew shoots at you for being there')
  h.ship.armor=1e6;e.armor=1e6
 end
 for _,r in ipairs(W.members(u,g.fieldId)) do local e=Live.here(g,r.id);if e then e.lastHitBy=Live.here(g,two[1].id);e.dead=true else W.kill(u,r,u.clock,two[1].id) end end
 run(g,.5)
 -- on to the next pocket by its gate, ahead of you
 local function where(h) local e=Live.here(g,h.id);if not e or not e.gateRun then return ' not at a gate' end
  local lx,ly=g:driverLocal(e.gateRun.gate,e.body:getPosition());return (' %.0f s in, at %.0f %.0f, launching %s, gate busy %s'):format(u.clock-e.gateRun.at,lx,ly,tostring(e.launch~=nil),tostring(e.gateRun.gate.driverShip~=nil)) end
 local t1=u.clock
 local onward=until_(g,150,function() g.player.armor=1e9;return two[1].assault and two[1].assault.pocket==2 end)
 assert(onward,'the crew did not go on: '..tostring(two[1].state)..where(two[1]))
 print(('ok  gate: a live crew of 2 through it, in sight in the lane ahead of you and out into the pocket, on to the next %.0f s after it was clear'):format(u.clock-t1))

 -- A hire that wasn't with you at the gate makes the trip on its own: it
 -- flies its route to the planet's gate (where you are, as far as it's
 -- concerned), the gate fires it, and it comes out of the lane where you are.
 local late
 for _,id in ipairs(ids) do local r=u.npcs[id];if not late and Squads.canHire(u,r) and not r.encounter and not (r.task and r.task.site) then late=r end end
 assert(late,'nobody to hire late')
 Live.release(g,late.id)
 local st
 for _,o in ipairs(L.list('earth')) do if o.kind=='station' and not st then st=o.id end end
 late.area,late.node,late.state='earth',st,'docked';late.route={st,st};late.index=1
 late.transit,late.queue,late.docking,late.offset,late.dockBerth,late.pose=nil,nil,nil,nil,nil,nil
 assert(Squads.hire(g,late),'the late hire would not sign on')
 late.hireOrder=nil
 local gnode=L.canonical(D.gateNode('earth'))
 local t2=u.clock
 local made=until_(g,360,function() g.player.armor=1e9;return Live.here(g,late.id)~=nil end)
 if not made then print(late.id,late.state,late.area,late.node,late.route and late.route[#late.route],gnode,late.gateShot and 'on a shot',late.taskStatus,g.fieldId) end
 assert(made,'a hire left behind never made the trip through the gate to you')
 print(('ok  gate: a hire left at %s made the trip through the gate on its own in %.0f s'):format(st,u.clock-t2))
end
