-- Legs inside a planet's map on the system nav mesh (src/space_flight.lua
-- SF.way): between two of Earth's stations on far
-- sides of the planet, the record's way goes round Earth on the mesh, never
-- through its pull band, offline and flown live, and gets there in about
-- the leg's time.
return function()
 local T,Fields=require('src.tuning'),require('src.fields')
 if not Fields.merged('earth') then
  print('ok  local nav mesh: off (one map per planet)')
  return
 end
 local A,L,Ship=require('src.alife'),require('src.locations'),require('src.ship')
 local SF=require('src.space_flight')
 local g=require("src.game").new();g.autosaveOff=true
 g:loadField('earth',{player=Ship.record(g.player)})
 local clock=g.universe.clock
 -- the two stations furthest round the planet from each other
 local best,a,b=-1
 local list=L.stations('earth')
 for i=1,#list do for j=i+1,#list do
  local ax,ay=L.position(list[i],clock);local bx,by=L.position(list[j],clock)
  local d=math.abs((math.atan2(by,bx)-math.atan2(ay,ax)+math.pi)%(2*math.pi)-math.pi)
  if d>best then best,a,b=d,list[i],list[j] end
 end end
 local R=Fields.earth.planetR
 local block=R+math.min(T.surfacePullRange,R*.5)+T.navPullClear
 local ship=Ship.record(g.player)
 -- (at the pace the game gives this hull)
 local r={id='npc/navlocal',ship=ship,speed=require('src.npc').travelSpeed(ship),affiliation='estates',
  route={a,b},index=1,fuelClock=clock,state='docked',area='earth',node=a}
 r.ship.cargo={}
 r.ship.fuelCharge=T.reactorFuelEnergy
 g.universe.npcs[r.id]=r
 A.start(r,clock,2)
 assert(r.state=='travel','leg between Earth stations is not a local leg')
 local way=assert(r.navWay,'leg between Earth stations has no mesh way')
 assert(#way.pts>2,'a leg round Earth went straight: '..#way.pts..' points')
 -- offline: every point of it clear of the body and its pull band
 if os.getenv("NAVDEBUG") then for i,q in ipairs(way.pts) do print(("   way %d %.0f,%.0f r=%.0f at %.2f"):format(i,q[1],q[2],math.sqrt(q[1]^2+q[2]^2),way.at[i])) end end
 local low=math.huge
 for k=0,40 do
  local x,y=A.point(r,r.depart+(r.arrive-r.depart)*k/40)
  low=math.min(low,math.sqrt(x*x+y*y))
 end
 assert(low>block-600,('the offline way dips to %.0f px from Earth, its band ends at %.0f'):format(low,block))
 -- live: woken at the start, flown, and in near the far station in time
 local sx,sy=L.position(a,clock)
 local b0=g.player.body
 r.depart=clock;r.arrive=clock+way.time
 local x0,y0=A.point(r,clock+1)
 b0:setPosition(x0+1500,y0);b0:setLinearVelocity(0,0)
 g:alifeVisit(r.id,r,clock,x0+1500,y0,0,true)
 local e=assert(g.alifeOnline[r.id],'ship on the local leg not woken')
 -- (you only watch from beside it, set down wherever it is: rock it
 -- passes would otherwise kill you)
 g.player.invulnerable=true
 local steps,lowLive,tx,ty=0,math.huge
 local limit=math.ceil(way.time*1.6*120)
 while steps<limit do
  steps=steps+1
  g:step(1/120)
  -- (the same record's ship, should it be woken again)
  e=g.alifeOnline[r.id] or e
  if e.removed or e.dead or not e.body or e.body:isDestroyed() then break end
  local x,y=e.body:getPosition()
  lowLive=math.min(lowLive,math.sqrt(x*x+y*y))
  -- (keep pace beside it, so it stays awake)
  local vx,vy=e.body:getLinearVelocity()
  b0:setPosition(x+1200,y);b0:setLinearVelocity(vx,vy)
  tx,ty=L.position(b,g.universe.clock)
  if os.getenv("NAVDEBUG") and steps%1200==0 then print(("   t=%.0f ship %.0f,%.0f r=%.0f stop %.0f,%.0f"):format(steps/120,x,y,math.sqrt(x*x+y*y),tx or 0,ty or 0)) end
  if (x-tx)^2+(y-ty)^2<4000^2 then break end
 end
 assert(not e.dead,'the ship died on its way round Earth')
 assert(not e.removed and e.body and not e.body:isDestroyed(),('the ship left the map after %.0f s: record %s at %s'):format(steps/120,tostring(r.state),tostring(r.route[r.index])))
 local x,y=e.body:getPosition()
 assert((x-tx)^2+(y-ty)^2<4000^2,('the ship never got near %s: %.0f px off after %.0f s (leg %.0f s)'):format(b,math.sqrt((x-tx)^2+(y-ty)^2),steps/120,way.time))
 assert(lowLive>R+300,('the live ship came down to %.0f px from Earth (surface %.0f)'):format(lowLive,R))
 -- (and in about when its record gets in: it keeps to the leg clock, B-094)
 assert(math.abs(steps/120-way.time)<way.time*.25,('the live ship took %.0f s on a %.0f s leg'):format(steps/120,way.time))
 g:remove(e,true);g.alifeOnline[r.id]=nil;g.universe.npcs[r.id]=nil
 -- a job out on the far side of the planet (a wreck, loot, a rock) is
 -- joined to the mesh too: the offline approach goes round, not through
 local Actions=require('src.npc_actions')
 local j={id='npc/navjob',ship=ship,speed=r.speed,affiliation='estates',route={a,b},index=2,fuelClock=clock,
  state='travel',area='earth',depart=clock,arrive=clock+1000}
 local ax,ay=L.position(a,clock)
 local bx,by=L.position(b,clock)
 j.task={kind='navjob'}
 local ctx={r=j,u=g.universe,clock=clock,game=g}
 Actions.request(ctx,{kind='approach',target={provider='location',id=b}})
 j.action.rebase=nil
 local pos=function(t) return Actions.position(j,t) end
 Actions.step(ctx)
 local act=assert(j.action,'the job approach ended at once')
 assert(act.navWay,'a far job approach in Earth\'s map has no way on the mesh')
 local lowJob=math.huge
 for k=0,40 do
  local x,y=pos(act.started+(act.arriveAt-act.started)*k/40)
  if x then lowJob=math.min(lowJob,math.sqrt(x*x+y*y)) end
 end
 assert(lowJob>block-600,('a job approach dips to %.0f px from Earth, its band ends at %.0f'):format(lowJob,block))
 g.universe.npcs[j.id]=nil
 print(('ok  local nav mesh: %s to %s round Earth, %d points, %.0f s by the mesh, flown live in %.0f s, lowest %.0f px (band %.0f); a job approach round it too (%.0f s)'):format(
  a,b,#way.pts,way.time,steps/120,math.min(low,lowLive),block,act.arriveAt-act.started))
end
