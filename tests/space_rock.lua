-- Ships flying the nav mesh through belt rock (love . --spacerocktest):
-- a hideout is opened out in Providence's space, beyond the belt, and a
-- handful of ships fly there from Providence's map, woken round you, along
-- their mesh routes (src/space_flight.lua) through the rock. Fails on a
-- death or a ship that never arrives; prints the damage they took and how
-- their time compared with their record's.
-- How much of a record's way out (in twentieths) runs through rock.
local function rockyOf(r,merged)
 local A,SF,SN,T=require('src.alife'),require('src.space_flight'),require('src.space_nav'),require('src.tuning')
 local rocky=0
 if merged then
  assert(r.navWay,'no nav route out to the hideout')
  for k=1,20 do
   local x,y=A.point(r,r.depart+(r.arrive-r.depart)*(k-.5)/20)
   if SN.terrain('ring',SN.toWheel('ring',x,y,0))>=T.navRockCover then rocky=rocky+1 end
  end
 else
  local leg=assert(SF.of(r),'no nav route out to the hideout')
  for k=1,20 do
   local x,y=SF.point('ring',leg,(k-.5)/20,0)
   if SN.terrain('ring',x,y)>=T.navRockCover then rocky=rocky+1 end
  end
 end
 return rocky
end
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local L=require('src.locations')
 local A=require('src.alife')
 local Ship=require('src.ship')
 local Sites=require('src.sites')
 local SF=require('src.space_flight')
 local SN=require('src.space_nav')
 local T=require('src.tuning')
 local N=tonumber(os.getenv("CROWD") or 6)
 local g=Game.new({field='ring',preview=true})
 g.autosaveOff=true
 local u=g.universe
 for _,i in pairs(Sites.list(u)) do Sites.close(u,i,g) end
 -- (one off to the side, so the straight way out crosses the belt rather
 -- than running up the cleared cycler corridor)
 -- (and where a reckless ship's way out, at the pace the game gives the
 -- hull, really goes through the belt: a fast hull can go round it)
 local function crosses(h)
  SN.finish('ring')
  local merged=Fields.oneMap('ring',h)
  local ship=Ship.record(g.player)
  local c={id='npc/rockprobe',navCaution=0,ship=ship,speed=require('src.npc').travelSpeed(ship),affiliation='estates',
   route=merged and {L.station('ring','trade'),h..'/holding'} or {'ring/to_'..h,h..'/holding'},index=1,fuelClock=u.clock}
  c.ship.cargo={};c.ship.fuelCharge=T.reactorFuelEnergy
  u.npcs[c.id]=c
  A.start(c,u.clock,2)
  local ok,rocky=pcall(rockyOf,c,merged)
  u.npcs[c.id]=nil
  return ok and rocky>=4
 end
 local inst,h
 for _=1,40 do
  inst=assert(Sites.spawn(u,'wildcat_hideout',{home='ring'}),'no hideout spot off Providence')
  h=Sites.fieldId(inst.id,1)
  local hx,hy=Fields.bodyCenter(h,0)
  if math.abs(hx)>math.abs(hy) and crosses(h) then break end
  Sites.close(u,inst,g);inst=nil
 end
 assert(inst,'no hideout off to the side of Providence with the belt on the way')
 -- (a new hideout changes the world's layout, which the next map load
 -- reconciles every record's route against: do it now, not on the
 -- ships set off below when the hideout's map is built ahead of them)
 require('src.alife').seed(g)
 local b=g.player.body
 b:setPosition(0,g.arenaRadius+T.spaceHandoff+500);b:setLinearVelocity(0,0)
 for _=1,4 do
  g:step(1/120)
  if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
 end
 assert(g.fieldId==require('src.fields').spaceMap('ring'),'not out in Providence space: '..g.fieldId)
 -- (a hideout built into Providence's map, T.mergedHideouts: an ordinary
 -- leg over the mesh from Providence's station, no departure)
 local merged=Fields.oneMap('ring',h)
 local hold=h..'/holding'
 local function run(tag,caution)
  g.universe.npcs={};g.alifeOnline={}
  local route=merged and {L.station('ring','trade'),hold} or {'ring/to_'..h,hold}
  local recs,bodies={},{}
  local t0=u.clock
  b=g.player.body
  for i=1,N do
   local ship=Ship.record(g.player)
   -- (at the pace the game gives this hull, so the record's clock follows
   -- any change to hulls, engines or NPC cruise)
   local c={id='npc/rock'..tag..i,navCaution=caution,ship=ship,speed=require('src.npc').travelSpeed(ship),affiliation='estates',route=route,index=1,fuelClock=t0}
   c.ship.cargo={};c.ship.fuelCharge=T.reactorFuelEnergy
   u.npcs[c.id]=c
   -- (a few seconds apart, as ships leave a station)
   A.start(c,t0-4*(i-1),2)
   recs[i]=c
  end
  -- how much of the way is through rock: the point of the test
  local rocky=rockyOf(recs[1],merged)
  local plan=recs[1].arrive-recs[1].depart
  local function centre()
   local sx,sy,n=0,0,0
   for _,o in pairs(bodies) do local e=o.e if e.body and not e.body:isDestroyed() and not e.removed then local x,y=e.body:getPosition();sx,sy,n=sx+x,sy+y,n+1 end end
   if n>0 then return sx/n,sy/n end
  end
  b=g.player.body
  local p
  if merged then local x,y=A.point(recs[1],u.clock);p={x=x,y=y}
  else p=assert(A.spacePoint(recs[1],u.clock)) end
  b:setPosition(p.x+9000,p.y);b:setLinearVelocity(0,0)
  local function wake()
   local px,py=b:getPosition()
   for _,c in ipairs(recs) do
    if not bodies[c.id] and (c.state=='transit' or merged and c.state=='travel') then
     g:alifeVisit(c.id,c,u.clock,px,py,0,true)
     local e=g.alifeOnline[c.id]
     if e then bodies[c.id]={e=e,hp=e.armor,low=e.armor,woke=u.clock} end
    end
   end
  end
  local rockHits=0
  local hitsIn,deaths={belt=0,clear=0},{}
  local crowd={};for _,c in ipairs(recs) do crowd[c.id]=true end
  local off=require('src.events').on('hit',function(e,amount,source,cause)
   if e and e.alifeId and crowd[e.alifeId] and source and source.kind=='asteroid' then
    rockHits=rockHits+amount
    -- (where it was hit: in the belt's rock, which a reckless ship's
    -- route chose, or in clear space, where caution changes nothing and
    -- only its steering round loose rock can save it)
    local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
    local cover=SN.terrain('ring',SN.toWheel('ring',x,y,u.clock))
    local where=cover>=T.navRockCover and 'belt' or 'clear'
    hitsIn[where]=hitsIn[where]+amount
    if e.dead or e.armor<=0 then deaths[#deaths+1]=('%s in %s %.0f s out at %.0f px/s'):format(e.alifeId,where,u.clock-t0,math.sqrt(vx*vx+vy*vy)) end
   end
   if os.getenv('ROCK_LOG') and e and e.alifeId and crowd[e.alifeId] and source and source.kind=='asteroid' then local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity();print('  HIT',e.alifeId,u.clock-t0,math.floor(x),math.floor(y),math.floor(math.sqrt(vx*vx+vy*vy)),amount,source.radius,bodies[e.alifeId] and bodies[e.alifeId].woke and u.clock-bodies[e.alifeId].woke) end
  end)
  local steps=0
  wake()
  local arrived={}
  while steps<120*900 do
   if steps%12==0 then wake() end
   steps=steps+1
   g:step(1/120);g.pendingSpace=nil
   g:updateSpaceStaging()
   b=g.player.body
   local live=0
   for id,o in pairs(bodies) do
    local e=o.e
    -- (in one map with it, it's there once it's close: then it goes)
    if merged and not e.removed and e.body and not e.body:isDestroyed() and not e.dead then
     local x,y=e.body:getPosition();local tx,ty=L.position(hold,u.clock)
     if (x-tx)^2+(y-ty)^2<2500^2 then
      arrived[id]=u.clock;o.gone=u.clock;g:remove(e,true);g.alifeOnline[id]=nil
     end
    end
    if not e.removed and e.body and not e.body:isDestroyed() and not e.dead then
     live=live+1
     if e.armor<o.low then o.low=e.armor end
    elseif not o.gone then
     o.gone=u.clock
     local r=u.npcs[id]
     if os.getenv('ROCK_LOG') then print('  gone',id,r and r.state,r and r.area,u.clock-t0) end
     if r and r.state~='transit' and r.state~='dead' then arrived[id]=u.clock end
    end
   end
   if os.getenv('ROCK_LOG') and steps==240 then
    for id,o in pairs(bodies) do local e=o.e if e.body and not e.body:isDestroyed() then
     local r=u.npcs[id];local ds=e.dockState
     print('  DBGW',id,r.state,r.index,r.route[r.index],ds and ds.phase,ds and ds.station and ds.station.locationId,e.dockExit and 'exit',e.launch and 'launch',e.queued and 'queued',r.queue and 'q',e.routeIndex,e.route and #e.route,e.body:isActive(),e.aiVelocity and e.aiVelocity.x)
    end end
   end
   if os.getenv('ROCK_LOG') and steps%(120*30)==0 then
    for id,o in pairs(bodies) do local e=o.e if e.body and not e.body:isDestroyed() then
     local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity();local r=u.npcs[id]
     local hx,hy=Fields.bodyCenter(h,u.clock)
     print(('  %4.0f %s at %.0f,%.0f v%.0f f%s to hideout %.0f state %s'):format(u.clock-t0,id,x,y,math.sqrt(vx*vx+vy*vy),merged and '-' or ('%.2f'):format(A.spaceProgress(r,x,y,u.clock)),math.sqrt((x-hx)^2+(y-hy)^2),r.state))
    end end
   end
   local cx,cy=centre()
   if cx then b:setPosition(cx+9000,cy);b:setLinearVelocity(0,0) end
   if steps%6==0 then local px,py=b:getPosition();g:updateTrafficBodies(u.clock,px,py) end
   if live==0 and next(bodies) and steps>240 then break end
  end
  require('src.events').off('hit',off)
  local dead,late,hurt,n=0,0,0,0
  local worst=0
  for _,c in ipairs(recs) do
   local o=bodies[c.id]
   if o then
    n=n+1
    if o.e.dead or c.state=='dead' then dead=dead+1 end
    hurt=hurt+(o.hp-o.low)
    if not arrived[c.id] then late=late+1
    else worst=math.max(worst,math.abs(arrived[c.id]-c.arrive)) end
   end
  end
  print(('space rock (%s): %d ships woken, way %.0f%% through rock, leg %.0f s by the record; %d dead, %d never arrived, armor lost %.0f (rock %.0f: %.0f in the belt, %.0f in clear space), arrivals within %.0f s of the record'):format(
   tag,n,rocky*5,plan,dead,late,hurt,rockHits,hitsIn.belt,hitsIn.clear,worst))
  for _,d in ipairs(deaths) do print('  died: '..d) end

  assert(n>0,'no ship woke on the way out')
  assert(dead==0,dead..' ships died flying through the belt')
  assert(late==0,late..' ships never reached the hideout')
  -- (a local leg over the mesh keeps to its record's clock too, B-094;
  -- in thick rock a live ship can still fall a little behind)
  assert(worst<plan*.25,('ships arrived %.0f s off their record\'s time, on a %.0f s leg'):format(worst,plan))
  return rocky
 end
 run('careful')
 local rocky=run('reckless',0)
 assert(rocky>=4,'a reckless ship\'s way out never went through the belt')
 Sites.close(u,inst,g)
end
