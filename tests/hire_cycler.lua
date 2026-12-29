-- A hire riding a cycler with you (love . --hirecycler): out into Earth
-- space with a hire on your wing, catch a Ring loop hull in its slow
-- stretch and cross in, dock aboard, ride it out of the space and into
-- its next stop's, undock and fly off with the hire still on your wing.
return function()
 local Game=require('src.game')
 local Squads=require('src.squads');local Hires=require('src.hires')
 local Chat=require('src.npc_chat');local Live=require('src.live_ships')
 local Fields=require('src.fields');local Cyclers=require('src.cyclers')
 local T=require('src.tuning')
 local g=Game.new();g.autosaveOff=true
 local function step(n)
  for _=1,n do
   g:step(1/120);g:updateSpaceStaging()
   if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
  end
 end
 step(360)
 local u=g.universe;u.credits=1e6
 if g.player.dockState then g:undock() end
 step(120)
 assert(g.fieldId=='earth','not at Earth: '..tostring(g.fieldId))
 local e
 for _,o in ipairs(g.entities) do
  local r=Chat.record(g,o)
  if o.kind=='ship' and r and Squads.canHire(u,r) and Chat.ignores(g,o,r)~='outlaw' then e=o;break end
 end
 assert(e,'no hireable ship awake at Earth')
 if e.dockState then g:undockShip(e) end
 local r=Chat.record(g,e)
 assert(Squads.hire(g,r),'hire failed')
 local function hireBy()
  local p=g.player;local px,py=g.player.body:getPosition();local pvx,pvy=g.player.body:getLinearVelocity()
  local h=Live.here(g,r.id)
  if h and not h.dockState then h.body:setPosition(px+400,py+300);h.body:setLinearVelocity(pvx,pvy) end
  return h
 end
 -- out past Earth's map edge, the hire well behind you: it flies on
 -- after you in the map you left and comes across, rather than giving up
 -- and going back to a station
 local R=g.arenaRadius
 g.player.body:setPosition(R-3000,0);g.player.body:setLinearVelocity(0,0);g.player.intent.thrust=0
 hireBy();step(240);hireBy();step(120)
 assert(r.escort,'the hire is not flying with you')
 do local h=Live.here(g,r.id);h.body:setPosition(R-3000-9000,0);h.body:setLinearVelocity(0,0) end
 g.player.body:setPosition(R+T.spaceHandoff+300,0);g.player.body:setLinearVelocity(0,0)
 for _=1,240 do step(1);if g.fieldId==require('src.fields').spaceMap('earth') then break end end
 assert(g.fieldId==require('src.fields').spaceMap('earth'),'did not cross into Earth space: '..g.fieldId)
 local caught
 for i=1,120*90 do
  g.player.body:setLinearVelocity(0,0);step(1)
  if Live.here(g,r.id) then caught=i/120;break end
 end
 print(('  a hire 9000 px behind when you left Earth\'s map: escort=%s, %s'):format(tostring(r.escort),caught and ('came across after '..math.floor(caught)..' s') or 'never came across'))
 assert(caught and r.escort,'a hire lagging behind gave up following you out of the map')
 step(240);hireBy()
 assert(r.escort,'the hire did not come out into Earth space with you')
 assert(Live.here(g,r.id),'the hire is not in Earth space with you')
 -- the next Ring loop hull through Earth space, in its slow stretch
 local L=Cyclers.loop('ring')
 local depart,h=Cyclers.nextDeparture(L,1,u.clock+200)
 local st=Cyclers.state(L,h,depart-1)
 local id=Cyclers.fieldId(L,h)
 local w0,w1=Cyclers.window(st)
 u.clock=w0+5
 local x,y,vx,vy=Cyclers.at(id,u.clock)
 local HR=Fields[id].radius
 g.player.body:setPosition(x+HR+800,y);g.player.body:setLinearVelocity(vx-600,vy)
 local hh=Live.here(g,r.id)
 -- (the hire well behind you, pacing the hull: it has to catch the hull
 -- and come aboard after you on its own)
 if hh then hh.body:setPosition(x+HR+800+9000,y);hh.body:setLinearVelocity(vx,vy) end
 for _=1,120*10 do
  if g.fieldId~=id then
   local hx,hy,hvx,hvy=Cyclers.at(id,u.clock);local px,py=g.player.body:getPosition()
   local dx,dy=hx-px,hy-py;local d=math.max(1,math.sqrt(dx*dx+dy*dy))
   g.player.body:setLinearVelocity(hvx+dx/d*600,hvy+dy/d*600)
  end
  step(1)
  if g.fieldId==id then break end
 end
 assert(g.fieldId==id,'did not cross into the cycler: '..g.fieldId)
 local aboard
 for i=1,120*60 do step(1);if Live.here(g,r.id) then aboard=i/120;break end end
 print(('  a hire 9000 px behind when you boarded: escort=%s, %s'):format(tostring(r.escort),aboard and ('came aboard after '..math.floor(aboard)..' s') or 'never came aboard'))
 assert(r.escort,'the hire did not cross onto the cycler with you')
 local he=Live.here(g,r.id)
 assert(he,'the hire is not aboard the cycler\'s map with you')
 print(('  hire aboard %s with you (%s)'):format(id,tostring(he.dockState and 'docked' or 'flying')))
 -- dock aboard
 local hull=assert(g:locationEntity('station:'..id),'no cycler station in its map')
 local dock=hull.dock
 local dx,dy=g.dockWorld(hull,1,dock.x2+dock.runway*1.2,0,dock)
 g.player.body:setPosition(dx,dy);g.player.body:setLinearVelocity(hull.body:getLinearVelocity());g.player.body:setAngle(g.dockAngle(hull,1,dock)+math.pi)
 for _=1,120*30 do g.player.intent.thrust=0;step(1);if g.state=='docked' then break end end
 assert(g.state=='docked','could not dock aboard the cycler')
 step(120*20)
 local docked=Live.here(g,r.id)
 print(('  docked aboard: hire escort=%s, %s'):format(tostring(r.escort),docked and (docked.dockState and 'docked' or 'flying') or 'not here'))
 -- off on the ride, then into the next stop's space
 u.clock=st.depart+5;step(2)
 assert(g.fieldId==id and not Fields.systemOf(id),'the cycler did not leave Earth space')
 local riding=Live.here(g,r.id)
 print(('  riding: hire escort=%s, %s'):format(tostring(r.escort),riding and 'aboard' or 'not here'))
 local nx=Cyclers.state(L,h,st.depart+5)
 u.clock=nx.arrive+5;step(240)
 local nst=Cyclers.state(L,h,u.clock)
 assert(Fields.systemOf(id)==nst.planet,'not into the next stop\'s space: '..tostring(Fields.systemOf(id)))
 local there=Live.here(g,r.id)
 print(('  at %s: hire escort=%s, %s, record %s at %s'):format(nst.planet,tostring(r.escort),there and 'aboard' or 'not here',tostring(r.state),tostring(r.node)))
 assert(r.escort and there,'the hire did not ride the cycler with you')
 -- off the hull and out of its bubble into the stop's space, together
 g:undock();step(240)
 -- (straight out from the door first: some doors open into a harbour in the
 -- middle of the hull, and only the way they face is clear)
 local da=g.dockAngle(hull,1,hull.dock)
 local clear=hull.def.radius+600
 for _=1,120*10 do
  local px,py=g.player.body:getPosition();if px*px+py*py>clear*clear then break end
  g.player.body:setLinearVelocity(math.cos(da)*900,math.sin(da)*900)
  step(1)
 end
 local HR2=Fields[id].radius
 for _=1,120*20 do
  local px,py=g.player.body:getPosition();local d=math.max(1,math.sqrt(px*px+py*py))
  g.player.body:setLinearVelocity(px/d*1500,py/d*1500)
  local he2=Live.here(g,r.id)
  if he2 and not he2.dockState then he2.body:setPosition(px-px/d*400,py-py/d*400);he2.body:setLinearVelocity(px/d*1500,py/d*1500) end
  step(1)
  if g.fieldId==require('src.fields').spaceMap(nst.planet) then break end
 end
 assert(g.fieldId==require('src.fields').spaceMap(nst.planet),'did not fly off the cycler into '..nst.planet..' space: '..g.fieldId)
 step(240)
 assert(r.escort and Live.here(g,r.id),'the hire did not come off the cycler with you')
 print('ok  hire rides a cycler with you: out into Earth space, aboard, docked, the ride, and off with you into '..nst.planet..' space')
end
