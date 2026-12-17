-- System space (src/system_space.lua): Jupiter and its moons as bubbles in
-- one open space. Fly out of a map's edge and you're in the space; fly
-- into a moon and you're in its map, with no cut and nothing pushing back.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local T=require('src.tuning')
 assert(Fields.openEdge('jupiter') and Fields.openEdge('io'),'Jupiter system has no system space')
 for _,id in ipairs({'mercury','venus','earth','luna','mars','phobos','deimos','belt','ring','saturn','titan','enceladus','uranus','titania','neptune','triton','pluto','shoals','antichthon','cordelia','milliways','ceres_quarry','quarry'}) do
  assert(Fields.openEdge(id),'no system space at '..id)
 end
 -- Wildcat hideouts: a site's own map, put out past the outermost moon in
 -- its planet's space at a spot picked when it opens, flown to straight
 -- from the planet (no gate, driver or buoys), and gone when it closes
 do
  local G=require('src.travelgraph')
  local L=require('src.locations')
  local Sites=require('src.sites')
  local hg=Game.new({field='jupiter',preview=true});hg.autosaveOff=true
  local hu=hg.universe
  for _,i in pairs(Sites.list(hu)) do Sites.close(hu,i,hg) end
  local made={}
  for _,planet in ipairs({'mercury','jupiter','jupiter','saturn','pluto'}) do
   made[#made+1]=assert(Sites.spawn(hu,'wildcat_hideout',{home=planet}),'no hideout spot off '..planet)
  end
  for _,inst in ipairs(made) do
   local planet,h=inst.home,Sites.fieldId(inst.id,1)
   local sys=T.systemSpace[planet]
   assert(Fields.isHideout(h) and Fields.systemOf(h)==planet and sys.orbits[h],'hideout not out in its space: '..h)
   assert(Fields.spaceLinked(planet,h),'no way from '..planet..' out to '..h)
   for _,m in ipairs(Fields.moonsOf(planet)) do
    if sys.orbits[m] then
     assert(sys.orbits[h]>sys.orbits[m]+Fields[m].radius,'hideout inside a moon\'s orbit: '..h)
     assert(not Fields.spaceLinked(h,m),'hideout linked to a moon: '..h)
    end
   end
   local hx,hy=Fields.bodyCenter(h,0)
   assert(math.sqrt(hx*hx+hy*hy)+Fields[h].radius<sys.radius,'hideout past the edge of the space: '..h)
   for _,l in ipairs(Fields.spaceLinks(planet)) do assert(l[1]~=h and l[2]~=h,'buoys out to '..h) end
   -- (built into its planet's map, T.mergedHideouts: open space, no gate)
   if Fields.oneMap(planet,h) then
    assert(not L.byId[planet..'/to_'..h],'a departure to '..h..' in one open map')
   else
    assert(G.transit(planet..'/to_'..h,h..'/to_'..planet,0),'no departure between '..planet..' and '..h)
   end
  end
  local a,b=Sites.fieldId(made[2].id,1),Sites.fieldId(made[3].id,1)
  local ax,ay=Fields.bodyCenter(a,0);local bx,by=Fields.bodyCenter(b,0)
  assert((ax-bx)^2+(ay-by)^2>(2*Fields[a].radius)^2,'two hideouts on top of each other')
  local st=L.station('jupiter','trade')
  local route=table.concat(assert(G.plan(st,a..'/holding',0),'no route out to a Jupiter hideout'),' ')
  if Fields.oneMap('jupiter',a) then
   assert(route==st..' '..a..'/holding','a Jupiter hideout not flown to straight: '..route)
  else
   assert(route:find('jupiter/to_'..a,1,true),'a Jupiter hideout not reached from Jupiter: '..route)
  end
  Sites.close(hu,made[2],hg)
  assert(not Fields[a] and not L.byId[a..'/holding'] and not L.byId['jupiter/to_'..a],'a closed hideout stayed in the space')
  for _,inst in ipairs(made) do if Sites.list(hu)[inst.id] then Sites.close(hu,inst,hg) end end
 end
 -- The belt (Ceres): rock right across the space, thickest along its
 -- centre line, none inside a map, and the quarry a bubble with a buoy
 -- chain cleared through the rock to it
 do
  assert(Fields.spaceLinked('belt','ceres_quarry'),'no chain out to the Ceres quarry')
  local s=Game.new({field='space_belt',preview=true})
  local function count(x,y,r)
   local n=0
   for _,list in ipairs({s.entities,s.sleepers or {}}) do
    for _,e in ipairs(list) do
     if e.ringIndex and not e.removed then
      local ex,ey=e.body:getPosition()
      if (ex-x)^2+(ey-y)^2<r*r then n=n+1 end
     end
    end
   end
   return n
  end
  local band=Fields.ringBands('belt')[1]
  local qx,qy=Fields.bodyCenter('ceres_quarry',s.universe.clock)
  local QR=Fields.ceres_quarry.radius
  -- (across Ceres from the quarry, well out of both: open belt)
  -- (and off the cyclers' lanes across the belt, which are cleared too)
  local qd=math.sqrt(qx*qx+qy*qy)
  local function offLanes(x,y)
   for _,l in ipairs(require('src.cyclers').lanes('belt')) do
    local dx,dy=l.bx-l.ax,l.by-l.ay
    local t=math.max(0,math.min(1,((x-l.ax)*dx+(y-l.ay)*dy)/(dx*dx+dy*dy)))
    if (l.ax+dx*t-x)^2+(l.ay+dy*t-y)^2<(T.cyclerLaneClear+7000)^2 then return false end
   end
   return true
  end
  local ox,oy
  for k=0,40 do
   local a=math.atan2(-qy,-qx)+(k%2==0 and 1 or -1)*math.floor((k+1)/2)*0.15
   local d=Fields.belt.radius+T.beltHalo+12000
   ox,oy=math.cos(a)*d,math.sin(a)*d
   if offLanes(ox,oy) and (ox-qx)^2+(oy-qy)^2>(QR+20000)^2 then break end
  end
  s:updateRing(ox,oy)
  local n=count(ox,oy,6000)
  local want=band.rock*Fields.ringShape(band,math.abs(oy))*math.pi*6^2
  assert(n>want*0.4 and n<want*2.2,('the belt has %d rocks where it should have about %.0f'):format(n,want))
  s:updateRing(qx,qy)
  assert(count(qx,qy,QR)==0,'belt rock laid inside the Ceres quarry')
  -- along the chain out to it: cleared
  local ax,ay,bx,by=Fields.spaceEnds('belt','ceres_quarry',s.universe.clock)
  local mx,my=(ax+bx)/2,(ay+by)/2
  s:updateRing(mx,my)
  assert(count(mx,my,T.spaceCorridor*0.4)==0,'belt rock left on the chain to the quarry')
  -- and it carries on into the quarry's own map, out of the rock to the
  -- depot, with room round its drill rocks
  -- (built into the belt's map when merged, T.mergedMoons: at its place,
  -- its lanes in its own coordinates)
  local q=Game.new({field='ceres_quarry',preview=true});q.autosaveOff=true
  local reg=q.regions and q.regions.ceres_quarry
  local qox,qoy=Fields.center('ceres_quarry')
  local qlanes=reg and reg.beltLanes or q.beltLanes
  local lanes=assert(qlanes and #qlanes>0 and qlanes,'no lane cut through the Ceres quarry')
  for _,list in ipairs({q.entities,q.sleepers or {}}) do
   for _,e in ipairs(list) do
    local x,y
    if e.kind=='asteroid' and not e.giant then x,y=e.body:getPosition();x,y=x-qox,y-qoy end
    if x and x*x+y*y<Fields.ceres_quarry.radius^2 then
     assert(not Fields.onLane(lanes,x,y,T.spaceCorridor),'rock on the lane through the Ceres quarry')
     for _,s2 in ipairs(Fields.ceres_quarry.miningAsteroids) do
      assert((x-s2.x)^2+(y-s2.y)^2>(s2.radius+T.quarryDrillRoom)^2,'rock crowding a drill rock')
     end
    end
   end
  end
 end
 -- the cartel's outer grids are bubbles in their planet's space, not lanes
 assert(Fields.systemOf('cordelia')=='uranus' and Fields.systemOf('milliways')=='pluto','a cartel grid is not in its planet\'s space')
 -- Saturn's ring reaches out into the system, streamed in cells round you:
 -- real rock near you, none far off, and what you break stays broken
 do
  local s=Game.new({field='space_saturn',preview=true})
  local function near(x,y,r)
   local n,first=0,nil
   for _,list in ipairs({s.entities,s.sleepers or {}}) do
    for _,e in ipairs(list) do
     if e.ringIndex and not e.removed then
      local ex,ey=e.body:getPosition()
      if (ex-x)^2+(ey-y)^2<r*r then n=n+1;first=first or e end
     end
    end
   end
   return n,first
  end
  -- the F ring, just past the map's edge: as thick as it's set
  local F=Fields.ringBands('saturn')[1]
  local y=-(F[1]+F[2])/2
  s:updateRing(0,y)
  local n,rock=near(0,y,2600)
  local want=F.rock*math.pi*2.6^2
  assert(n>want*0.4 and n<want*2,('the F ring has %d rocks where it should have about %.0f'):format(n,want))
  assert(Fields.ringShape(Fields.ringBands('saturn')[3],200000)>0.9,'the E ring is not thickest on Enceladus\'s orbit')
  assert(near(0,-y,2600)==0,'ring rock laid on the far side of Saturn')
  rock.dead=true;rock.removed=true
  local rx,ry=rock.body:getPosition()
  -- (you, out in the ring on the far side, not inside Saturn's bubble)
  s.player.body:setPosition(0,-y);s.player.body:setLinearVelocity(0,0)
  s:updateRing(0,-y);s:step(1/120)
  assert(s.fieldId=='space_saturn','left Saturn space: '..s.fieldId)
  assert(near(0,y,2600)==0,'ring cells behind you were kept')
  s:updateRing(0,y)
  for _,list in ipairs({s.entities,s.sleepers}) do for _,e in ipairs(list) do
   if e.ringIndex and not e.removed then
    local ex,ey=e.body:getPosition()
    assert((ex-rx)^2+(ey-ry)^2>1,'a broken ring rock came back')
   end
  end end
  local m=near(0,y,2600)
  assert(m==n-1,('the ring did not come back the same: %d rocks, %d before'):format(m,n))
 end
 -- The cartel planets on the belt's and Earth's orbits (the Shoals,
 -- Antichthon): no wall, and flying out of the map puts you in the space.
 for _,id in ipairs({'shoals','antichthon'}) do
  local cg=Game.new({field=id,preview=true});cg.autosaveOff=true
  for _,e in ipairs(cg.entities) do assert(not e.outer,id..' laid a rock wall') end
  local cb=cg.player.body
  local R=cg.arenaRadius
  cg.player.intent.thrust=0
  cb:setPosition(R-200,0);cb:setLinearVelocity(1500,0)
  for _=1,240 do
   cg:step(1/120);cg:updateSpaceStaging()
   if cg.pendingSpace then local to=cg.pendingSpace;cg.pendingSpace=nil;cg:crossSpace(to) end
   cb=cg.player.body
  end
  -- (with the space built round the planet's map there's nothing to
  -- cross: T.mergedPlanetSpace)
  if Fields.merged(id) then assert(cg.fieldId==id and cg.space and cg.space.core,'flying out of '..id..' left its map: '..cg.fieldId)
  else assert(cg.fieldId=='space_'..id,'did not cross out of '..id..': '..cg.fieldId) end
 end
 -- Cyclers (src/cyclers.lua): a hull passing a planet is a moving bubble
 -- in its space. Catch it in its slow stretch and you cross into its map,
 -- where it sits still; when the pass ends it carries you off, out of the
 -- space, with its edge a soft brake.
 do
  local Cyclers=require('src.cyclers')
  local L=Cyclers.loop('ring')
  local depart,h=Cyclers.nextDeparture(L,1,20000)
  local st=Cyclers.state(L,h,depart-1)
  assert(st.phase=='pass' and st.planet=='earth')
  local id=Cyclers.fieldId(L,h)
  assert(not Cyclers.boardable(id,st.arrive+1,0,0),'a ship sitting still was swept up by a cycler coming in fast')
  do local _,_,fvx,fvy=Cyclers.at(id,st.arrive+1)
   local f=1-400/math.sqrt(fvx*fvx+fvy*fvy)
   assert(Cyclers.boardable(id,st.arrive+1,fvx*f,fvy*f),'a ship that caught a fast cycler could not board') end
  local w0,w1=Cyclers.window(st);local mid=(w0+w1)/2
  local cg=Game.new({field='space_earth',preview=true});cg.autosaveOff=true
  cg.universe.clock=mid
  local seen=false
  for _,b in ipairs(Fields.systemBubbles('earth',mid)) do seen=seen or b==id end
  assert(seen,'a passing cycler is not a bubble in Earth space')
  do local _,_,mvx,mvy=Cyclers.at(id,mid);local m=math.sqrt(mvx*mvx+mvy*mvy)
   assert(not Cyclers.boardable(id,mid,-mvx/m*T.cyclerBoardSpeed,-mvy/m*T.cyclerBoardSpeed),'a ship flying the other way was swept up by a cycler') end
  local x,y,vx,vy=Cyclers.at(id,mid)
  local R=Fields[id].radius
  -- just outside its edge, keeping pace and closing at 600 px/s
  local cb=cg.player.body
  cg.player.intent.thrust=0
  cb:setPosition(x+R+800,y);cb:setLinearVelocity(vx-600,vy)
  for _=1,360 do
   -- (keeping pace as the hull bends round the bubbles in its way: its
   -- path curves, so a straight run drifts off it)
   if cg.fieldId~=id then
    local hx,hy,hvx,hvy=Cyclers.at(id,cg.universe.clock);local px,py=cb:getPosition()
    local dx,dy=hx-px,hy-py;local d=math.max(1,math.sqrt(dx*dx+dy*dy))
    cb:setLinearVelocity(hvx+dx/d*600,hvy+dy/d*600)
   end
   cg:step(1/120);cg:updateSpaceStaging()
   if cg.pendingSpace then local to=cg.pendingSpace;cg.pendingSpace=nil;cg:crossSpace(to) end
   if cg.fieldId==id then break end
  end
  assert(cg.fieldId==id,'did not cross into the cycler: '..cg.fieldId)
  assert(Fields.systemOf(id)=='earth' and cg:edgeRadius()==math.huge,'aboard a passing cycler but not in Earth space')
  local hull=assert(cg:locationEntity('station:'..id),'no cycler station in its map')
  for _=1,240 do cg:step(1/120);cg:updateSpaceStaging() end
  assert(cg.spaceTrail,'no Earth space round a passing cycler')
  -- dock aboard, the ordinary way: it sits still in its own map
  local home=cg.universe.home
  local dock=hull.dock
  local dx,dy=cg.dockWorld(hull,1,dock.x2+dock.runway*1.2,0,dock)
  cb=cg.player.body
  cb:setPosition(dx,dy);cb:setLinearVelocity(hull.body:getLinearVelocity());cb:setAngle(cg.dockAngle(hull,1,dock)+math.pi)
  for _=1,120*30 do cg.player.intent.thrust=0;cg:step(1/120);if cg.state=='docked' then break end end
  assert(cg.state=='docked','could not dock aboard a cycler')
  assert(cg.universe.home==home,'a cycler became home')
  assert(require('src.ui.cyclers').offered(cg),'no departures board aboard a cycler')
  -- the pass ends: off on the ride, out of any space
  cg.universe.clock=st.depart+5
  cg:step(1/120);cg:updateSpaceStaging()
  assert(cg.fieldId==id and not Fields.systemOf(id),'the cycler did not leave Earth space')
  assert(not cg.spaceTrail and cg:edgeRadius()==cg.arenaRadius,'Earth space still round the cycler on its ride')
  assert(cg.state=='docked','came undocked when the cycler left')
  -- a save made aboard on the ride loads back aboard, still docked, and
  -- the cycler comes into its next stop's space as before
  local saved=cg:saveState()
  local lg2=Game.new({preview=true});lg2.autosaveOff=true
  lg2:loadState(saved)
  assert(lg2.fieldId==id and lg2.state=='docked','a save aboard a cycler did not load back aboard: '..tostring(lg2.fieldId)..' '..tostring(lg2.state))
  local arrive=Cyclers.arrival(L,h,st.slot,2)
  lg2.universe.clock=arrive+1
  lg2:step(1/120);lg2:updateSpaceStaging()
  assert(Fields.systemOf(id)=='mars','the cycler did not come into Mars space')
 end
 local g=Game.new({field='jupiter',preview=true})
 g.autosaveOff=true
 for _,list in ipairs({g.entities,g.sleepers or {}}) do
  for _,e in ipairs(list) do assert(not e.outer,'Jupiter laid a rock wall') end
 end
 assert(#g.moonGates==0,'Jupiter still has moon gates')
 local b=g.player.body
 local function fly(steps)
  for _=1,steps do
   g:step(1/120)
   g:updateSpaceStaging()
   if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
   b=g.player.body
  end
 end
 -- Out of Jupiter's map toward Io, coasting: into the space, same speed.
 -- The moons turn round Jupiter as one rigid wheel: the gaps between them
 -- never change.
 do
  local ax,ay=Fields.bodyCenter('io',0);local bx,by=Fields.bodyCenter('callisto',0)
  local cx,cy=Fields.bodyCenter('io',5000);local dx,dy=Fields.bodyCenter('callisto',5000)
  assert(T.moonOrbitPeriod<=0 or math.abs(ax-cx)>1,'moons did not move')
  assert(math.abs(math.sqrt((ax-bx)^2+(ay-by)^2)-math.sqrt((cx-dx)^2+(cy-dy)^2))<1,'moons moved apart')
 end
 local ix,iy=Fields.bodyCenter('io',g.universe.clock)
 local d=math.sqrt(ix*ix+iy*iy)
 local ux,uy=ix/d,iy/d
 local R=g.arenaRadius
 -- (ships have drag: compare with the same coast well inside the map)
 -- Rocks and ships are placed by the run's random seed; clear the line
 -- the coasts below follow, so a bump can't pass for a handoff error.
 local function onLine(x,y) return math.abs(-x*uy+y*ux)<3000 end
 for i=#g.entities,1,-1 do
  local e=g.entities[i]
  if e~=g.player and e.body and not e.body:isDestroyed() and onLine(e.body:getPosition()) then g:remove(e,true) end
 end
 -- (a sleeping rock marked removed is dropped the next time it's looked at)
 for _,e in ipairs(g.sleepers or {}) do
  local x,y
  if e.sleep and not e.sleep.still then x,y=g:sleeperPos(e) else x,y=e.body.x,e.body.y end
  if x and onLine(x,y) then e.removed=true end
 end
 -- (with the space built round Jupiter's map, T.mergedPlanetSpace, there's
 -- no crossing out of it: tests/merged_space.lua checks that instead)
 if not Fields.merged('jupiter') then
 g.player.intent.thrust=0
 b:setPosition(-ux*(R-25000),-uy*(R-25000))
 b:setLinearVelocity(ux*1500,uy*1500)
 -- (half way, for the shorter hop into Io below)
 fly(120)
 local cvx,cvy=b:getLinearVelocity()
 local control2=cvx*ux+cvy*uy
 fly(120)
 cvx,cvy=b:getLinearVelocity()
 local control=cvx*ux+cvy*uy
 local cx0,cy0=b:getPosition()
 local coast=(cx0*ux+cy0*uy)+(R-25000)
 b:setPosition(ux*(R-200),uy*(R-200))
 b:setLinearVelocity(ux*1500,uy*1500)
 fly(240)
 assert(g.fieldId=='space_jupiter','did not cross out into Jupiter space: '..g.fieldId)
 assert(g.placeTitle and g.placeTitle.text=='Jupiter system','no place title out in space')
 local x,y=b:getPosition()
 local vx,vy=b:getLinearVelocity()
 -- Crossing is seamless: the ship ends where the same coast inside the
 -- map left it, to within one step of flight, and no slower, past one
 -- step of drag. (A handoff that moves, brakes or nudges a ship shows up here.)
 local drag=(1500-control)/240
 local off=x*ux+y*uy-(R-200+coast)
 assert(math.abs(off)<1500/120,('crossing moved the ship %.0f px'):format(off))
 -- (open space may drag less than the map: never more, and never a push)
 local along=vx*ux+vy*uy
 assert(along>control-drag and along<=1500 and math.abs(-vx*uy+vy*ux)<drag,('crossing or open space changed the ship\'s speed by %.1f, %.1f across'):format(along-control,-vx*uy+vy*ux))
 assert(g.space.sides.jupiter and g.space.sides.jupiter.scene,'Jupiter not kept beside the space')
 assert(#g.spaceBuoys>0,'no nav buoys')
 local m2m=0
 for _,bu in ipairs(g.spaceBuoys) do if bu.from~='jupiter' then m2m=m2m+1 end end
 assert(m2m>0,'no buoys between the moons')
 -- Jump ahead to just outside Io's bubble and coast in. Io is moving:
 -- arriving, your speed is taken relative to it.
 local IR=Fields.io.radius
 ix,iy=Fields.bodyCenter('io',g.universe.clock)
 local ivx,ivy=Fields.bodyVelocity('io',g.universe.clock)
 b:setPosition(ix-ux*(IR+300),iy-uy*(IR+300))
 b:setLinearVelocity(ux*1500+ivx,uy*1500+ivy)
 fly(120)
 assert(g.fieldId=='io','did not cross into Io: '..g.fieldId)
 assert(g.spaceTrail and g.spaceTrail.scene,'space not kept behind on arrival')
 assert(g.placeTitle and g.placeTitle.text=='Io','no place title on arrival in Io')
 x,y=b:getPosition()
 assert(x*x+y*y<IR*IR,'arrived outside Io\'s map')
 vx,vy=b:getLinearVelocity()
 -- (Io moves across your line at about 90 px/s: none of it shows up here,
 -- past what drag took off the ship's share of it before it arrived)
 local fwd=vx*ux+vy*uy
 local lost=math.sqrt(ivx*ivx+ivy*ivy)*(1500-control2)/1500
 assert(fwd>control2-drag and fwd<=1500 and math.abs(-vx*uy+vy*ux)<lost+drag,('arriving in Io changed the ship\'s speed relative to it by %.1f, %.1f across'):format(fwd-control2,-vx*uy+vy*ux))
 -- A save out in space comes back as Io's frame, outside its edge.
 g:step(1/120)
 b:setPosition(-ux*(IR+5000),-uy*(IR+5000))
 b:setLinearVelocity(-ux*1500,-uy*1500)
 fly(30)
 assert(g.fieldId=='space_jupiter','did not leave Io')
 local state=g:saveState()
 assert(state.field=='io' and state.player.at.x*state.player.at.x+state.player.at.y*state.player.at.y>IR*IR,'space save not written in Io\'s frame')
 print('ok  system space: out of Jupiter, '..#g.spaceBuoys..' buoys ('..m2m..' moon to moon), into Io and out, saved in Io\'s frame')
 -- A wreck that drifts out past a map's edge goes into the system space
 -- (its own physics world, so the space's ships and rock hit it), is kept
 -- in the space's saved area, and drifts back into the map the same way.
 do
  local wg=Game.new({field='jupiter',preview=true});wg.autosaveOff=true
  local WR=wg.arenaRadius
  local husk=assert(wg:spawnHusk(wg.player,-(WR+2000),0,0,0,0,0),'no husk')
  local pb=wg.player.body
  pb:setPosition(-(WR-500),3000);pb:setLinearVelocity(0,0)
  for _=1,400 do wg:updateSpaceStaging();if wg.spaceTrail then break end end
  local t=assert(wg.spaceTrail,'no space built at Jupiter\'s edge')
  wg:exchangeEdgeObjects()
  assert(husk.removed,'the wreck past the edge stayed in Jupiter\'s map')
  local moved
  for _,e in ipairs(t.scene.entities) do if e.kind=='husk' and e.persistenceId==husk.persistenceId then moved=e end end
  moved=moved or t.scene.entities[#t.scene.entities]
  assert(moved and moved.kind=='husk' and moved.body:getWorld()==t.scene.world,'the wreck did not go into the space')
  local mx,my=moved.body:getPosition()
  assert(math.abs(mx+t.x+(WR+2000))<1 and math.abs(my+t.y)<1,'the wreck moved crossing over')
  local snap=t.scene:captureArea()
  assert(snap and #snap.objects>=1,'the space did not keep its wreck')
  -- and back in
  local cx,cy=-t.x,-t.y
  moved.body:setPosition(cx-(WR-1000),cy)
  wg:exchangeEdgeObjects()
  assert(moved.removed,'the wreck drifting into Jupiter stayed in the space')
  local back=wg.entities[#wg.entities]
  assert(back.kind=='husk' and back.body:getWorld()==wg.world,'the wreck did not come back into Jupiter\'s map')
  print('ok  system space: a wreck past a map\'s edge goes into the space, is kept there, and drifts back in')
 end
 end
end
