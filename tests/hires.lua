-- The player's hires as wingmen (src/hires.lua, src/squads.lua): on the
-- player's side in a fight, in formation on its wing, orders, the lane
-- after it, and what happens when a hire or the player dies. Part of
-- love . --test.
return function()
 local Game=require('src.game')
 local Squads=require('src.squads');local Hires=require('src.hires')
 local Combat=require('src.combat');local Security=require('src.security')
 local Chat=require('src.npc_chat');local Comms=require('src.comms')
 local L=require('src.locations')
 local T=require('src.tuning')
 local g=Game.new();g.autosaveOff=true
 local function run(seconds) for _=1,math.floor(seconds*60) do g:step(1/60) end end
 run(3)
 local u=g.universe;u.credits=1e6
 local p=g.player
 if p.dockState then g:undock() end
 -- a live, hireable ship out flying
 local e
 for _,o in ipairs(g.entities) do
  local r=Chat.record(g,o)
  if o.kind=='ship' and r and not o.dockState and Squads.canHire(u,r) and Chat.ignores(g,o,r)~='outlaw' then e=o;break end
 end
 if not e then
  for _,o in ipairs(g.entities) do
   local r=Chat.record(g,o)
   if o.kind=='ship' and r and Squads.canHire(u,r) and Chat.ignores(g,o,r)~='outlaw' then e=o;break end
  end
  assert(e,'no hireable A-Life ship awake')
  if e.dockState then g:undockShip(e) end
 end
 local r=Chat.record(g,e)
 local other
 for _,o in ipairs(g.entities) do if o.kind=='ship' and o~=e and o~=p and Chat.record(g,o) and not o.dockState and not Combat.allied(u,p,o) and not Combat.allied(u,e,o) then other=o;break end end
 assert(not Combat.allied(u,p,e),'a stranger counts as the player\'s ally')
 assert(Squads.hire(g,r),'hire failed')
 assert(Squads.hiredBy(u,r) and Hires.record(g,e)==r,'hire not known as the player\'s')
 -- on the player's side: allied both ways, no lock on each other
 assert(Combat.allied(u,p,e) and Combat.allied(u,e,p),'a hire is not allied with the player')
 assert(not Combat.hostile(g,p,e) and not Security.hostile(g,e,p),'player and hire still see each other as hostile')
 -- whoever shoots the player is the hire's target
 local px,py=p.body:getPosition()
 local foe=g:spawnEnemy('gunner',px+1500,py,{idle=true})
 p.aggressor,p.lastHitTime=foe,g.time
 e.securityThink=nil
 assert(Security.hostile(g,e,foe),'the player\'s attacker is not fair game for its hire')
 assert(Squads.sharedTarget(g,e,Security.hostile)==foe,'hire does not take on the player\'s attacker')
 p.aggressor,p.lastHitTime=nil,nil
 -- "take my target": the player's lock, even one that hasn't attacked
 if other then
  p.lock=other
  local aok,awhy=Hires.command(g,r,'attack');assert(aok,'attack order refused: '..tostring(awhy))
  assert(e.hireTarget==other,'attack order did not set the target');assert(Security.hostile(g,e,other),'the ordered target is not fair game')
  e.hireTarget=nil;p.lock=nil
 end
 foe.dead=true
 -- formation: a slot off the player's wing, matching its velocity
 do
  local sx,sy,vx,vy=Hires.station(g,e,r,false)
  assert(sx,'a following hire has no slot on the wing')
  local d=math.sqrt((sx-px)^2+(sy-py)^2)
  assert(d>100 and d<1000,('wing slot %.0f px from the player'):format(d))
  local back,side=Hires.slot(1);local b2,s2=Hires.slot(2)
  assert(back==b2 and side==-s2,'the first pair is not either side of the player')
 end
 -- far behind on the other side of the planet: it catches up round the
 -- planet on the nav mesh, never through it (AI.hireWay)
 local roundAway
 do
  local Fields=require('src.fields')
  local R=Fields[g.fieldId].planetR or 0
  if R>0 and require('src.space_flight').meshPlanet(g.fieldId) then
   local band=R+math.min(T.surfacePullRange,R*.5)
   local far=band+12000
   local ox,oy=p.body:getPosition()
   p.body:setPosition(far,0);p.body:setLinearVelocity(0,0);p.intent.thrust=0
   e.body:setPosition(-far,0);e.body:setLinearVelocity(0,0)
   local low,planned=math.huge,false
   for _=1,40*60 do
    g:step(1/60)
    p.body:setPosition(far,0);p.body:setLinearVelocity(0,0)
    if e.removed or not e.body or e.body:isDestroyed() then break end
    local x,y=e.body:getPosition();low=math.min(low,math.sqrt(x*x+y*y))
    -- (seen on the way, not at the end: once near its slot it drops the
    -- way, and whether that step came before the end was luck)
    planned=planned or (e.hireWay and e.hireWay.way and true)
    if (x-far)^2+y^2<4000^2 then break end
   end
   assert(planned,'a hire far behind round the planet planned no way on the mesh')
   assert(low>band,('a hire catching up came down to %.0f px from the planet, its band ends at %.0f'):format(low,band))
   roundAway=low
   p.body:setPosition(ox,oy);e.body:setPosition(ox+300,oy);e.body:setLinearVelocity(0,0);e.hireWay=nil
   px,py=ox,oy
  end
 end
 -- orders: hold, dock, home, back to follow; each one the plan follows
 assert(Hires.command(g,r,'hold') and r.hireOrder=='hold' and r.hireHold,'hold order not kept')
 assert(L.byId[r.hireHold],'hold point is not a place')
 local q=Squads.playerSquad(u)
 local plan=Squads._hirePlan(u,r,q,L.canonical(r.node or r.hireHold),u.clock)
 assert(plan,'no plan on hold')
 assert(Hires.command(g,r,'dock') and r.hireOrder=='dock' and L.get(r.hireDock).kind=='station','dock order has no station')
 assert(Hires.status(g,r):find('ock'),'roster status for a docking hire: '..Hires.status(g,r))
 assert(Hires.command(g,r,'follow') and r.hireOrder==nil and r.hireDock==nil,'follow did not clear the order')
 -- the hail offers Orders to a hire, not Business
 do
  e.comms=nil
  local berth=e.dockState;e.dockState=nil
  local ch=assert(Chat.hail(g,e))
  local Lines=require('data.chat')
  local function choose(label)
   for i,o in ipairs(Comms.options(ch)) do if o.label==Chat.fill(ch,label) then Comms.choose(ch,i);return true end end
   error('no option '..label..' at '..tostring(ch.node))
  end
  for _,o in ipairs(Comms.options(ch)) do assert(o.label~=Lines.labels.business,'a hire is offered Business') end
  choose(Lines.labels.orders);choose(Lines.labels.hold)
  assert(ch.node=='ordered' and r.hireOrder=='hold','hold order from the hail not taken')
  choose(Lines.labels.orders);choose(Lines.labels.follow)
  assert(r.hireOrder==nil,'follow from the hail not taken')
  assert(not Chat.holding(g,e),'a hire stops to talk instead of flying on')
  Comms.close(ch,'ended');e.dockState=berth
 end
 -- on a lane: hires head for where the player comes out
 do
  local gate
  for id,place in pairs(L.byId) do
   local from,to=id:match('^([%w_]+)/to_([%w_]+)$')
   if from and place.kind=='moon_gate' and L.byId[to..'/to_'..from] then gate={from=from,to=to};break end
  end
  if gate then
   local lane,trip=g.lane,g.trip
   g.lane,g.trip=true,{from=gate.from,to=gate.to}
   assert(Squads.playerNode(g)==gate.to..'/to_'..gate.from,'hires don\'t head for the far end of the player\'s lane')
   g.lane,g.trip=lane,trip
  end
 end
 -- flying with the player: on its wing it takes up escort, its record an
 -- idle record at the node nearest the player; after a crossing it's put
 -- beside the player even if it was asleep; docking ends it
 do
  local Live=require('src.live_ships')
  if p.dockState then g:undock() end
  local px2,py2=p.body:getPosition()
  if e.dockState then g:undockShip(e) end
  e.body:setPosition(px2+300,py2+300);e.body:setLinearVelocity(p.body:getLinearVelocity())
  Hires.update(g)
  assert(r.escort,'a hire on the wing is not flying with the player')
  local area,node=Hires.place(g)
  assert(r.state=='idle' and r.area==area and r.node==node,'escort record not kept at the player\'s place')
  -- asleep across a crossing (the map changed under it): woken beside you
  require('src.alife').capture(g,e,true);g:remove(e,true)
  assert(not Live.here(g,r.id),'hire still awake')
  g.hireMap='somewhere else'
  Hires.update(g)
  local woke=Live.here(g,r.id)
  assert(woke,'a hire flying with the player was left behind by a crossing')
  local wx,wy=woke.body:getPosition();local qx,qy=p.body:getPosition()
  assert((wx-qx)^2+(wy-qy)^2<T.hireEscortRange^2,'carried hire woke far from the player')
  e=woke
  local ox,oy=wx-qx,wy-qy
  assert(math.abs(ox-r.escortOffset.x)<50 and math.abs(oy-r.escortOffset.y)<50,'carried hire did not wake where it was beside you')
  -- never pulled across: one that isn't close by when you cross stays put
  e.body:setPosition(qx+T.hireEscortRange+2000,qy)
  Hires.update(g)
  require('src.alife').capture(g,e,true);g:remove(e,true)
  r.escortOffset={x=T.hireEscortRange+2000,y=0}
  g.hireMap='a third place'
  Hires.update(g)
  assert(not Live.here(g,r.id) and not r.escort,'a hire far off was pulled to the player at a crossing')
  r.escort,r.escortOffset=true,{x=300,y=300};g.hireMap='a fourth place';Hires.update(g);e=Live.here(g,r.id)
  assert(e,'re-woken hire missing')
  -- asleep with no crossing: it fell behind, and routes after you instead
  require('src.alife').capture(g,e,true);g:remove(e,true)
  Hires.update(g)
  assert(not r.escort and not Live.here(g,r.id),'a hire that fell behind still counts as flying with you')
  r.escort=true;g.hireMap='again';Hires.update(g);e=Live.here(g,r.id)
  assert(e,'re-woken hire missing')
  -- ordered to hold: no longer flying with you
  Hires.command(g,r,'hold');Hires.update(g)
  assert(not r.escort,'a holding hire still travels with you')
  Hires.command(g,r,'follow')
 end
 -- the player dies: hires hold by the wreck, lose loyalty, the shaky quit
 do
  r.loyalty=.9
  local r2
  for _,o in pairs(u.npcs) do if o~=r and Squads.canHire(u,o) and not o.flagship then r2=o;break end end
  assert(Squads.hire(g,r2),'second hire failed')
  r2.loyalty=.1
  Hires.playerDied(g)
  assert(Squads.hiredBy(u,r) and r.loyalty<.9,'a loyal hire left, or lost nothing, when the player died')
  assert(r.hireOrder=='hold' and r.hireGuarding,'hire did not stay by the wreck')
  assert(not Squads.hiredBy(u,r2),'a hire with no loyalty left stayed on')
  assert(u.hireLosses and u.hireLosses[1].id==r2.id,'the quit was not listed')
  Hires.playerWoke(g)
  assert(r.hireOrder==nil and not r.hireGuarding,'hire did not come back to the player after it woke')
  -- a hire killed is reported once
  local n=#u.hireLosses
  u.squadsNext=nil;Squads.update(g,u.clock)
  r.state='dead'
  u.squadsNext=nil;Squads.update(g,u.clock)
  assert(#u.hireLosses==n+1 and u.hireLosses[1].id==r.id and u.hireLosses[1].how=='was killed','a killed hire was not reported')
  u.squadsNext=nil;Squads.update(g,u.clock)
  assert(#u.hireLosses==n+1,'a killed hire was reported twice')
 end
 print(('ok  hires: allied, defend%s, wing slot, catch up round the planet%s, five orders, lane, travels with you, deaths (%d lost listed)'):format(other and ' and attack' or ' (no stranger awake to attack)',roundAway and (' (lowest %.0f px)'):format(roundAway) or ' (no mesh here)',#u.hireLosses))
end
