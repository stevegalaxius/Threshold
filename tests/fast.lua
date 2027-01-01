-- The whole test suite: love . --test
-- Quick checks of every major system. love . --test slow adds the live
-- flights and long sims, and runs once before a merge. Add a
-- check here only if it is fast; longer runs get their own tests/*.lua and
-- love . --<flag>, and measurements for tuning belong in tools/probes/.
return function(game)
 local Game=require('src.game')
 local Fields=require('src.fields')
 local Save=require('src.save')
 local Stock=require('src.stockpile')
 local L=require('src.locations')
 -- love . --test slow sets this: the live flights and long sims below run
 -- only then, once before a merge, so the everyday run stays quick.
 local slow=_G.TEST_SLOW
 local function fresh() local g=Game.new();g.autosaveOff=true;return g end
 local function run(g,seconds) for _=1,math.floor(seconds*60) do g:step(1/60) end end
 local function finite(n) return type(n)=='number' and n==n and n~=math.huge and n~=-math.huge end

 -- 1. Content: every map loads and runs a second without crashing.
 -- This is the check for station, layout and data edits.
 require("tests.windows")((function() local g=require("src.game").new();g.autosaveOff=true;return g end)())
 require("tests.icon_model")(game)
 -- A standoff can fit the ship and still leave a station wall in the way.
 do
  local Nav=require('src.local_navigation')
  local world=love.physics.newWorld()
  local wall=love.physics.newBody(world,0,0,'static')
  local obstacle={kind='station',body=wall}
  love.physics.newFixture(wall,love.physics.newRectangleShape(110,900)):setUserData(obstacle)
  local actor={body=love.physics.newBody(world,-500,0,'dynamic'),halfLength=20,hull={radius=20}}
  local scene={world=world,entities={obstacle},time=0}
  local function sight(x,y)
   local blocked=false
   world:rayCast(x,y,100,0,function() blocked=true;return 0 end)
   return not blocked
  end
  assert(not sight(-200,0))
  assert(Nav.waypoint(scene,actor,-200,0,{cx=100,cy=0,stand=300,sight=sight}))
  local last=actor.detour.path[#actor.detour.path]
  assert(sight(last[1],last[2]),'salvage path ends behind the station')
  actor.detour=nil
  assert(not Nav.waypoint(scene,actor,-200,0,{cx=100,cy=0,stand=300,sight=function() return false end}),
   'salvage planned an approach to a completely blocked wreck')
 end
 -- A stationary ship in the path of a turning arm has to move even
 -- though the station centre and the ship have zero relative velocity.
 do
  local Nav=require('src.local_navigation')
  local world=love.physics.newWorld()
  local station=love.physics.newBody(world,0,0,'kinematic')
  station:setUserData({kind='station'})
  love.physics.newFixture(station,love.physics.newRectangleShape(300,0,500,40,0))
  local actor={body=love.physics.newBody(world,0,450,'dynamic'),halfLength=20,hull={radius=20}}
  local scene={world=world,time=0}
  local _,_,_,still=Nav.steer(scene,actor,0,1,80,0,0,{horizon=4})
  station:setAngularVelocity(.5)
  actor.navigation=nil
  local _,_,_,turning=Nav.steer(scene,actor,0,1,80,0,0,{horizon=4})
  assert(still==0 and turning>0,'steering missed a rotating station arm')
  local x,y=Nav.clearWake(scene,actor,300,0)
  assert(x~=300 or y~=0,'offline ship woke in solid scenery')
  local xx,yy=Nav.clearWake(scene,actor,x,y)
  assert(xx==x and yy==y,'clear wake position moved')
 end
 -- A live drill chunk found inside a ship traps it (the collision spins
 -- the ship in place): Mining.unstickChunks lifts it out beside the ship.
 do
  local g=fresh();g:loadField('ceres_quarry')
  local ship
  for _,e in ipairs(g.entities) do if e.kind=='ship' and not e.isPlayer and not e.dockState then ship=e;break end end
  assert(ship,'no NPC ship flying in Ceres Quarry to test chunks on')
  do
   local sx,sy=ship.body:getPosition()
   local chunk=g:spawnAsteroid(sx+5,sy,40,'rock')
   g.miningLive=g.miningLive or {};g.miningLive['test/chunk']={kind='rock',object=chunk}
   require('src.mining').unstickChunks(g)
   local cx,cy=chunk.body:getPosition()
   assert((cx-sx)^2+(cy-sy)^2>(ship.halfLength+40)^2,'drill chunk left inside a ship')
   g.miningLive['test/chunk']=nil
  end
 end
 require("tests.station_markets")()
 require("tests.cyclers")()
 require("tests.freight_recovery")()
 require("tests.faction_travel")()
 require("tests.faction_combat")()
 require("tests.aggression")()
 require("tests.encounter_handoff")()
 require("tests.open_edge")()
 if slow then require("tests.merged_space")() end
 if slow then require("tests.nav_local")() end
 require("tests.whale").quick()
 require("tests.space_nav")()
 require("tests.local_map")()
 require("tests.float_origin")()
 if slow then require("tests.space_traffic")() end
 require("tests.loaded_freight")()
 require("tests.cargo_tags")()
 require("tests.delivery_parking")()
 require("tests.owned_delivery")()
 require("tests.player_contract_loss")()
 require("tests.dock_traffic")()
 require("tests.wreck_haul")(game)
 require("tests.outposts")()
 require("tests.station_acts")()
 -- (gates and deadspace, tests/deadspace.lua: about a minute, so they run in
 -- love . --test slow, as love . --deadspacetest, and in love . --test deadspace)
 if slow then require("tests.trip_twin")() end
 -- A ship riding a cycler is berthed aboard it: offline, as online and for
 -- the player, its reactor burns nothing for the ride.
 do
  local g=fresh();local F=require('src.reactor_fuel')
  local r
  for _,x in pairs(g.universe.npcs) do if x.ship and x.state~='dead' then r=x;break end end
  F.advance(r,g.universe.clock,g.universe)
  r.state,r.transit='transit',{kind='cycler'}
  local before=F.remaining(r.ship)
  F.advance(r,g.universe.clock+3600,g.universe)
  assert(F.remaining(r.ship)==before,'a ship riding a cycler burnt fuel')
  print('ok  cycler ride burns no fuel')
 end
 require("tests.tractor_flow")()
 require("tests.docking")()
 if slow then require("tests.dock_routes").lanes() end
 require("tests.notables")()
 require("tests.station_slots")()
 require("tests.retool")()
 require("tests.npc_base_orders")()
 require("tests.facility_prune")()
 require("tests.pricing")()
 require("tests.hotbar")()
 require("tests.sound")()
 require("tests.comms")(fresh())
 local g=fresh()
 -- (moons and outposts are regions of their planet's map, so loading one
 -- loads the planet again: each real map is loaded once, and the outposts
 -- as regions are checked by tests/merged_space.lua)
 local maps,seenMap={},{}
 for _,id in ipairs(Fields.list) do
  local key=Fields.mergedMoon(id) or id
  if not seenMap[key] then seenMap[key]=true;maps[#maps+1]=id end
 end
 for _,id in ipairs(maps) do
  local ok,err=xpcall(function() g:loadField(id);run(g,1) end,debug.traceback)
  assert(ok,('map %s: %s'):format(id,tostring(err)))
  if id=='jupiter' then
   local city=assert(g:locationEntity('station:jupiter_1'))
   local fixture
   for _,f in ipairs(city.body:getFixtures()) do
    if not f:isSensor() and f:getShape():getType()=='polygon' then fixture=f;break end
   end
   local cx,cy=fixture:getShape():computeMass(1)
   local x,y=city.body:getWorldPoint(cx,cy)
   -- (you near it: a station far from you is out of the physics,
   -- Game:streamStations, and nothing is woken there)
   g.player.body:setPosition(x+(city.radius or 0)+3000,y);g:streamStations()
   local nx,ny=require('src.local_navigation').clearWake(g,g.player,x,y)
   assert(fixture:testPoint(x,y) and not fixture:testPoint(nx,ny),'wake inside Olympus hull')
  end
  assert(#g.entities>0,'map '..id..' has no entities')
 end
 print('ok  content: '..#maps..' maps load ('..#Fields.list..' areas)')
 -- The station registry (docs/stations.md) matches src/world_layout.lua.
 do
  local f=io.open('src/world_layout.lua','r')
  if f then
   f:close()
   assert(require('tools.station_doc').current(),'docs/stations.md is out of date: run luajit tools/station_doc.lua')
   print('ok  station registry up to date')
   assert(require('tools.manufacturers_doc').current(),'docs/manufacturers.md is out of date: run luajit tools/manufacturers_doc.lua')
   print('ok  manufacturer overview up to date')
  else print('skip station registry: run from the repo root to check it') end
 end

 -- 2. Boot: the starting map runs ten seconds of play with a live player.
 game.autosaveOff=true
 game:loadField(Fields.start)
 run(game,10)
 assert(game.player and not game.player.dead,'player missing or dead after 10s')
 local npcs=0 for _ in pairs(game.universe.npcs or {}) do npcs=npcs+1 end
 assert(npcs>0,'universe has no NPCs')
 print('ok  boot: 10s on '..tostring(Fields.start)..', '..npcs..' NPCs')

 -- 3. Save/load: the player and NPC count survive a round trip.
 local hull=game.player.hull.id
 assert(Save.write('test',game:saveState()),'save failed')
 g=fresh()
 local packed=love.filesystem.read('save_test.lua')
 assert(packed:byte(1)==0x1f,'save not compressed')
 local state=assert(Save.read('test'))
 -- a plain (readable) save still loads
 love.filesystem.write('save_test.lua',Save.unpack(packed))
 assert(Save.read('test'),'plain save did not load')
 g:loadState(state)
 Save.delete('test')
 assert(g.player and g.player.hull.id==hull,'player ship changed on load')
 assert(g.fieldId==game.fieldId,'loaded into a different map')
 local after=0 for _ in pairs(g.universe.npcs or {}) do after=after+1 end
 assert(after==npcs,('NPCs %d before save, %d after'):format(npcs,after))
 -- satellites are their own kind, not wrecks, before and after a load
 -- (a save from before says "husk" with sat set: it loads as a satellite)
 local function sats(game)
  local n=0
  for _,e in ipairs(game.entities) do
   if e.sat then assert(e.kind=='satellite','satellite '..e.sat..' is a '..tostring(e.kind));n=n+1 end
   if e.kind=='satellite' then assert(e.sat,'a satellite with no record') end
  end
  return n
 end
 local before=sats(game)
 assert(before>0,'no satellites in '..game.fieldId..' to check')
 assert(sats(g)==before,'satellites lost or duplicated on load')
 -- an older save, where satellites were saved as "husk"
 local aged,seen=0,{}
 local function age(t)
  if type(t)~='table' or seen[t] then return end
  seen[t]=true
  if t.kind=='satellite' and t.sat then t.kind='husk';aged=aged+1 end
  for _,v in pairs(t) do age(v) end
 end
 age(state)
 assert(aged>0,'no saved satellites found to age')
 local g2=fresh();g2:loadState(state)
 assert(sats(g2)==before,'an older save lost its satellites')
 print('ok  save/load (satellites stay their own kind)')

 -- 4. Economy: one simulated hour of markets keeps stock sane.
 local u=game.universe
 local Econ=require('src.economy')
 require('src.supplies').universe=u
 local start=u.clock
 for clock=start,start+(slow and 3600 or 900),60 do u.clock=clock;Econ.update(u,clock) end
 -- (the checks after this one count on an hour having passed)
 u.clock=start+3600
 local stations=0
 for _,area in ipairs(Fields.list) do
  for _,id in ipairs(L.stations(area,'trade')) do
   stations=stations+1
   for item in pairs(require('src.data').items) do
    local n=Stock.count(u,id,item)
    assert(finite(n) and n>=0,('%s has %s of %s'):format(id,tostring(n),item))
   end
  end
 end
 assert(stations>0,'no trade stations')
 print('ok  economy: '..(slow and '1h' or '15 min')..' across '..stations..' stations')

 -- News: an hour of outlets prints stories, their price nudges stay inside
 -- the cap, and reports alone can't make a faction hostile.
 do
  local News,Rep=require('src.news'),require('src.reputation')
  local saved,clock0=u.news,u.clock;u.news=nil
  for clock=start,start+3600,30 do u.clock=clock;News.flush(u,clock,game) end
  local n=#News.state(u).stories
  assert(n>0,'an hour of news printed nothing')
  -- a live feed: headlines go out at many different times, not in one batch
  -- (no one moment holds most of the hour's news)
  local times,most={},0
  for _,st in ipairs(News.state(u).stories) do times[st.clock]=(times[st.clock] or 0)+1;most=math.max(most,times[st.clock]) end
  assert(n<3 or most*2<=n,('%d of %d stories went out at one time'):format(most,n))
  for key,items in pairs(News.state(u).nudges) do
   for item in pairs(items) do
    local f=News.factor(u,key,item)
    assert(f>=1-News.T.nudgeCap-1e-6 and f<=1+News.T.nudgeCap+1e-6,('%s %s news factor %.2f past the cap'):format(key,item,f))
   end
  end
  local savedRep=require('src.persistence').copy(u.reputation)
  for h=1,30 do u.clock=u.clock+3600;for _=1,5 do Rep.addReported(u,'estates',-20) end end
  assert(not Rep.hostile(Rep.standing(u,'estates')),'reports alone made the Estates hostile')
  u.reputation=savedRep;u.news=saved;u.clock=clock0
  print(('ok  news: %d stories in an hour, at most %d at one time'):format(n,most))
  -- the News tab draws (docked or not) without error; NEWS_SHOT=1 also
  -- saves a picture of it to the save folder as news_tab.png
  local View=require('src.ui.news')
  local cw,ch=love.graphics.getDimensions()
  local canvas=love.graphics.newCanvas(cw,ch)
  love.graphics.setCanvas(canvas);love.graphics.clear(.05,.06,.08,1)
  u.news=nil
  for clock=clock0,clock0+3*News.T.tick,30 do u.clock=clock;News.flush(u,clock,game) end
  -- read every paper, so both columns have something in them
  for _,o in ipairs(News.order) do News.state(u).subs[o]={since=u.clock,paidUntil=u.clock+3600} end
  View.draw(game)
  love.graphics.setCanvas()
  if os.getenv('NEWS_SHOT') then canvas:newImageData():encode('png','news_tab.png');print('    saved news_tab.png to '..love.filesystem.getSaveDirectory()) end
  u.news=saved;u.clock=clock0
 end

 -- Squads: police serve in battlegroups of flagship + squads; a squad
 -- elects a new leader when its leader dies, and answers a call for help.
 do
  local Squads=require('src.squads');local T=require('src.tuning')
  local state=Squads.state(u)
  local squads,members=0,0
  for id,q in pairs(state.squads) do
   squads=squads+1
   local leaderIn=false
   for _,mid in ipairs(q.members) do
    local m=u.npcs[mid];members=members+1
    assert(m and m.squad==id,'squad '..id..' lists '..mid..' which is not in it')
    if mid==q.leader then leaderIn=true end
   end
   assert(leaderIn,'squad '..id..' leader is not a member')
  end
  assert(squads>0,'no police squads formed')
  local q;for _,id in ipairs((function() local t={};for id in pairs(state.squads) do t[#t+1]=id end;table.sort(t);return t end)()) do
   if #state.squads[id].members>=2 then q=state.squads[id];break end end
  if q then
   local old=u.npcs[q.leader];local saved=old.state
   old.state='dead';u.squadsNext=nil
   Squads.update(game,u.clock)
   assert(q.leader~=old.id and u.npcs[q.leader].squad==q.id,'no new leader after the leader died')
   old.state=saved;old.squad=nil
   Squads.enlist(game,old,false)
   local g=Squads.group(u,q.group);local spare
   for _,id in ipairs(g.squads) do local o=state.squads[id];if o and o.goal=='patrol' then spare=o;break end end
   if spare then
    local node=u.npcs[spare.leader].node or Fields[g.system].buoyIds[1]
    assert(Squads.call(game,g,node,u.clock,'test',1)==1,'call for help sent nobody')
    for _,id in ipairs(g.squads) do local o=state.squads[id];if o and o.goal=='respond' then o.goal='patrol';o.respond=nil end end
   end
  end
  -- military yards: hidden from buyers, stocked for their faction's police
  local Dealers=require('src.dealers')
  local kyrakos='station:jupiter_2'
  assert(Dealers.def(kyrakos).service=='jove' and #Dealers.lots(u,kyrakos,true)==0
   and not Dealers.serviceYard('jove') and not Dealers.buildsShips(kyrakos),
   'Kyrakos assigned ships before its fleet was authored')
  for _,faction in ipairs({'estates','diwan'}) do
   local yard=Dealers.serviceYard(faction)
   assert(yard,'no military yard for '..faction)
   Dealers.state(u,yard)
   assert(#Dealers.lots(u,yard)==0,faction..' military yard lot is on sale')
   local before=#Dealers.lots(u,yard,true)
   assert(before>0,faction..' military yard has no ships')
   local ship=require('src.npc_ship_supply').fromYard(u,faction,{requires={armed=true}})
   assert(ship and #Dealers.lots(u,yard,true)==before-1,faction..' police could not draw a ship from the yard')
  end
  -- a hull trade-in carries the old hold's cargo into the new ship
  do
   local Refit=require('src.npc_refit');local copy=require('src.persistence').copy
   local npc
   for _,r in pairs(u.npcs) do if r.populationGroup=='hauler' and r.ship and r.state~='dead' then npc=r;break end end
   local saved=copy(npc);local traded
   for _,area in ipairs(require('src.fields').list) do
    for _,key in ipairs(require('src.locations').stations(area,'trade')) do
     if not traded and #Dealers.lots(u,key)>0 then
      local before=copy(npc.ship.cargo or {});before.steel_plate=(before.steel_plate or 0)
      local Hold=require('src.inventory.hold')
      if npc.ship.hold then local h=Hold.deserialize(npc.ship.hold);Hold.add(h,'steel_plate',1);npc.ship.hold=Hold.serialize(h);npc.ship.cargo=Hold.totals(h)
      else npc.ship.cargo.steel_plate=before.steel_plate+1 end
      before.steel_plate=before.steel_plate+1
      npc.credits=1e7;npc.area=area
      -- (stripped of its modules, so any lot ship scores better)
      local lo={};for i in ipairs(require("src.data").hulls[npc.ship.hull].slots) do lo[i]=false end
      npc.ship.loadout=lo
      for _=1,20 do if not traded then traded=Refit.hull(npc,key,u,u.clock,-1e9) end end
      if traded then
       for id,n in pairs(before) do assert((npc.ship.cargo[id] or 0)>=n,'trade-in lost '..id..' ('..(npc.ship.cargo[id] or 0)..' of '..n..')') end
      else npc.ship=copy(saved.ship) end
     end
    end
   end
   assert(traded,'no hauler hull trade-in happened')
   for k in pairs(npc) do npc[k]=nil end;for k,v in pairs(saved) do npc[k]=v end
  end
  -- mining crews: an ambitious miner with money founds one, crew-minded
  -- miners sign on, the boss pays wages, an unpaid member quits and a
  -- better-paying crew poaches an unhappy one
  local crews=0
  do
   local copy=require('src.persistence').copy
   local savedNpcs={};for id,r in pairs(u.npcs) do savedNpcs[id]=copy(r) end
   local savedState=copy(state)
   local function restore()
    for id in pairs(u.npcs) do if not savedNpcs[id] then u.npcs[id]=nil end end
    for id,r in pairs(savedNpcs) do local t=u.npcs[id];for k in pairs(t) do t[k]=nil end;for k,v in pairs(r) do t[k]=v end end
    for k in pairs(state) do state[k]=nil end;for k,v in pairs(savedState) do state[k]=v end
   end
   local Pers=require('src.personality')
   -- (a fresh world's miners start too poor to found anything)
   for _,q in pairs(state.squads) do assert(q.kind~='miner','a crew formed before anyone could afford one') end
   local miners={};for id,r in pairs(u.npcs) do if r.populationGroup=='miner' and r.state~='dead' and not r.wildcat and not r.squad then miners[#miners+1]=r end end
   table.sort(miners,function(a,b) return a.id<b.id end)
   local system=Squads.system(miners[1].home or miners[1].area)
   local founders,joiners={},{}
   for _,r in ipairs(miners) do
    if Pers.ensure(r).ambition>=T.crewFounderAmbition then founders[#founders+1]=r
    elseif Squads.crewMinded(r) then joiners[#joiners+1]=r end
   end
   -- (how many roll crew-minded depends on the world's ids; make up the
   -- numbers from the rest rather than hang the test on one roll)
   for _,r in ipairs(miners) do
    if #joiners>=3 then break end
    if Pers.ensure(r).ambition<T.crewFounderAmbition and not Squads.crewMinded(r) then r.crewMinded=true;joiners[#joiners+1]=r end
   end
   assert(#founders>=2 and #joiners>=3,'not enough ambitious and crew-minded miners to test with')
   for _,r in ipairs({founders[1],founders[2],joiners[1],joiners[2],joiners[3]}) do r.home=miners[1].home;r.area=miners[1].area end
   local poor=Squads.crewUp(game,founders[1])
   assert(not poor,'a miner founded a crew without the money')
   founders[1].credits=1e6
   local crew=Squads.crewUp(game,founders[1])
   assert(crew and crew.leader==founders[1].id,'a rich ambitious miner founded no crew')
   assert(Squads.crewUp(game,joiners[1])==crew,'a crew-minded miner did not sign on')
   crews=crews+1
   local boss=u.npcs[crew.leader];local m
   for _,id in ipairs(crew.members) do if id~=crew.leader then m=u.npcs[id];break end end
   -- paid: wage moves from boss to member and loyalty rises
   boss.credits=1e6;m.credits=0;m.loyalty=.5
   Squads.payroll(u,u.clock,3600)
   assert(m.credits>0 and boss.credits<1e6,'crew boss paid no wage')
   assert(m.squad~=crew.id or m.loyalty>.5 or Squads.bestOffer(u,crew),'loyalty did not rise while paid')
   -- the boss takes a cut of a sale
   if m.squad==crew.id then assert(Squads.cut(u,m,100)<100,'boss took no cut') end
   -- unpaid: loyalty falls to zero and the member quits
   if m.squad~=crew.id then Squads.leave(u,m);Squads.join(u,crew,m) end
   boss.credits=0;m.loyalty=.3
   for _=1,4 do Squads.payroll(u,u.clock,3600) end
   assert(m.squad~=crew.id,'unpaid crew member never left')
   -- poaching: a clearly better crew with room takes a low-loyalty member
   founders[2].credits=1e6
   local rich=Squads.crewUp(game,founders[2])
   assert(rich,'second founder founded no crew')
   do
    Squads.leave(u,m);m.squadFreeUntil=nil;Squads.join(u,crew,m)
    boss.credits=1e6;u.npcs[rich.leader].credits=1e6
    rich.size=#rich.members+1;rich.wage=crew.wage*2;m.loyalty=.2
    Squads.payroll(u,u.clock,60)
    assert(m.squad==rich.id,'better-paying crew did not poach')
   end
   -- joining is a roll against independence: loners stay out
   local loners,minded=0,0
   for _,r in pairs(u.npcs) do
    if r.state~='dead' and (r.populationGroup=='miner' or r.populationGroup=='hunter') and not r.wildcat then
     if Squads.crewMinded(r) then minded=minded+1 else loners=loners+1
      assert(not (r.squad and Squads.of(u,r) and Squads.of(u,r).payer=='leader'),r.id..' is a loner but in a crew') end
    end
   end
   assert(loners>0 and minded>0,('crew roll gave %d loners, %d joiners'):format(loners,minded))
   -- a member takes the same job as its boss: another mine job at the
   -- boss's drill site
   assert(Squads.crewUp(game,joiners[2])==crew or Squads.of(u,joiners[2]),'second joiner found no crew')
   do
    local Tasks=require('src.tasks');local byTarget={}
    for _,o in pairs(Tasks.state(u).offers) do
     if o.kind=='mine' and o.state=='available' then byTarget[o.target]=(byTarget[o.target] or 0)+1 end
    end
    local target,src
    local ts={};for t,n in pairs(byTarget) do if n>=1 then ts[#ts+1]=t end end;table.sort(ts)
    for _,t in ipairs(ts) do for _,o in pairs(Tasks.state(u).offers) do if o.kind=='mine' and o.target==t and o.state=='available' then target,src=t,o.source end end;if target then break end end
    local mm;for _,id in ipairs(crew.members) do if id~=crew.leader and u.npcs[id].squad==crew.id then mm=u.npcs[id];break end end
    assert(target and mm,'no mine job or crew member for the same-job check')
    do
     local bt,mt,mn,ms=boss.task,mm.task,mm.node,mm.state
     boss.task={kind='mine',target=target,source=src}
     mm.task=nil;mm.node=src;mm.state='docked'
     mm.ship.cargo={};mm.ship.hold=nil
     Squads._crewPlan({node=src,clock=u.clock},u,mm,crew)
     assert(mm.task and mm.task.kind=='mine' and mm.task.target==target,'crew member did not take a job at the boss\'s site')
    end
   end
   -- hires: the player leads a squad under the same rules
   local hire
   local hids={};for id,r in pairs(u.npcs) do if r.populationGroup=='hauler' and r.ship and r.state~='dead' and not r.squad then hids[#hids+1]=id end end
   table.sort(hids);hire=u.npcs[hids[1]]
   assert(hire and Squads.hire(game,hire,1000),'could not hire a hauler')
   local hq=Squads.playerSquad(u)
   assert(Squads.of(u,hire)==hq and hq.leader=='player','hire is not in the player squad')
   assert(not Squads.hire(game,founders[2]),'hired a crew boss away from its crew')
   hq.playerNode,hq.playerDocked=hire.node or hire.base,false
   local creditsBefore=u.credits;u.credits=1e6
   Squads.payroll(u,u.clock,3600)
   assert(u.credits<1e6 and (hire.wageEarnings or 0)>0,'hire was not paid from the player')
   u.credits=0;hire.loyalty=.3
   for _=1,4 do Squads.payroll(u,u.clock,3600) end
   assert(not Squads.of(u,hire),'unpaid hire never quit')
   assert(Squads.hire(game,hire) and Squads.dismiss(game,hire) and not hire.squad,'dismiss failed')
   u.credits=creditsBefore
   restore()
  end
  local flags=0;for _,g in pairs(state.groups) do if g.flagship then flags=flags+1 end end
  print(('ok  squads: %d squads, %d ships in them, %d flagships; crews found, hire, pay, quit and poach'):format(squads,members,flags))
 end

 -- 5. Satellites: fuel runs down offline, a hauler's refuel job tops it up.
 local Sat=require('src.satellites')
 for _,r in pairs(u.satellites) do assert(not Sat.retired[r.kind],'retired satellite kind still in orbit: '..r.id) end
 -- hubs: placed per planet as their own satellite kind
 local hub
 local hubSlot
 for _,slot in ipairs(Sat.layout('neptune',Fields.neptune)) do if slot.kind=='hub' then hub=Sat.record(u,slot,'neptune');hubSlot=slot;Sat.refuel(u,hub.id,'test') end end
 assert(hub and hub.kind=='hub','Neptune has no hub satellite')
 -- no satellite slot sits on a station orbit (either track)
 for id,F in pairs(Fields) do if type(F)=='table' and F.planetR and require('src.data').satellites[id] then
  for _,slot in ipairs(Sat.layout(id,F)) do if not slot.buoy then assert(not Sat.onTrack(F,slot.alt),('%s sits on a station orbit of %s (alt %d)'):format(slot.id,id,slot.alt)) end end
 end end
 for _,slot in ipairs(Sat.layout('earth',Fields.earth)) do assert(slot.kind~='hub','Earth should have no hub') end
 Sat.refuel(u,hub.id,'test')
 local F=require('src.reactor_fuel').item()
 assert(require('src.stockpile').count(u,Sat.shelf(hub),F)>0,'hub shelf opens without fuel')
 -- an NPC short of fuel near it flies out, holds on the berth and buys
 do
  local Actions=require('src.npc_actions');local Hold=require('src.inventory.hold')
  local npc
  -- (a ship with a plain cargo list: a grid hold may be packed full)
  for _,r in pairs(u.npcs) do if r.ship and not r.ship.hold and r.state~='dead' and r.state~='escaped' then npc=r;break end end
  local saved=require('src.persistence').copy(npc)
  local hx,hy=Sat.home(u,hub)
  if npc.ship.hold then local h=Hold.deserialize(npc.ship.hold);Hold.take(h,F,Hold.count(h,F));npc.ship.hold=Hold.serialize(h);npc.ship.cargo=Hold.totals(h) else npc.ship.cargo[F]=0 end
  npc.ship.fuelCharge=0;npc.task=nil;npc.action=nil;npc.nextHubAt=nil;npc.service=nil
  npc.state,npc.area='idle','neptune'
  npc.node=hubSlot.buoy or Fields.neptune.buoyIds[1] or Fields.neptune.holdingId
  -- (Meridian Platform, Neptune's one station, can be the nearer stop: leave
  -- it out, this is about the hub)
  local Supplies=require('src.supplies');local supports=Supplies.supports
  Supplies.supports=function(id) return id~='station:neptune_1' and supports(id) end
  local clock=u.clock
  -- (it goes to whichever hub is nearest: count them all)
  local function served() local n=0;for _,r in pairs(u.satellites) do if r.kind=='hub' then n=n+(r.served or 0) end end;return n end
  local before=served()
  local ctx={u=u,r=npc,clock=clock,game={universe=u}}
  assert(require('src.upkeep').need(npc)=='fuel','drained NPC does not need fuel')
  assert(require('src.sat_jobs').hubVisit(ctx),'NPC short of fuel ignored the hub')
  for _=1,2000 do
   if not npc.action then break end
   clock=clock+5;Actions.step({u=u,r=npc,clock=clock,game={universe=u}})
  end
  assert(served()>before,'hub did not serve the NPC: '..tostring(npc.lastAction and npc.lastAction.status)..' '..tostring(npc.lastAction and npc.lastAction.reason)..' '..tostring(npc.action and npc.action.phase))
  assert((npc.ship.cargo[F] or 0)>0,'NPC left the hub without fuel')
  Supplies.supports=supports
  for k in pairs(npc) do npc[k]=nil end;for k,v in pairs(saved) do npc[k]=v end
 end
 -- a hub's two berths are claimed one each; a third ship finds none free
 do
  local Actions,Jobs=require('src.npc_actions'),require('src.sat_jobs')
  local ships,saved={},{}
  for _,r in pairs(u.npcs) do if #ships<3 and r.ship and r.state~='dead' and r.state~='escaped' then ships[#ships+1]=r;saved[r]=require('src.persistence').copy(r) end end
  local got={}
  for k,r in ipairs(ships) do
   r.task,r.action,r.state,r.area,r.node=nil,nil,'idle','neptune',Fields.neptune.holdingId or (Fields.neptune.buoyIds or {})[1]
   local ctx={u=u,r=r,clock=u.clock,game={universe=u}}
   local spec=Jobs.freeBerth(ctx,hub,'hubservice')
   got[k]=spec and spec.target.berth
   if spec then Actions.request(ctx,spec).fromJob=true;Actions.step(ctx) end
  end
  assert(got[1] and got[2] and got[1]~=got[2],'two ships could not take both hub berths')
  assert(got[3]==nil,'a third ship got a berth on a full hub')
  for _,r in ipairs(ships) do
   if r.action then Actions.cancel({u=u,r=r,clock=u.clock,game={universe=u}},'test') end
   for k in pairs(r) do r[k]=nil end;for k,v in pairs(saved[r]) do r[k]=v end
  end
 end
 -- a hub refuel's canister and restock come out of the trade station's stock
 do
  local Jobs,Tasks,Actions,Stock=require('src.sat_jobs'),require('src.tasks'),require('src.npc_actions'),require('src.stockpile')
  local source,here=Jobs.places('neptune')
  Stock.add(u,source,F,40)
  local shelfBefore=Stock.count(u,Sat.shelf(hub),F)
  for _,i in ipairs({1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20}) do Stock.take(u,Sat.shelf(hub),F,1) end
  local stationBefore=Stock.count(u,source,F)
  hub.fuelAt=u.clock-Sat.fuelLife*0.9;Sat.fuel(u,hub)
  local offer=Jobs.post(u,hub,'satrefuel')
  local npc
  for _,r in pairs(u.npcs) do if r.ship and not r.ship.hold and r.state~='dead' and r.state~='escaped' then npc=r;break end end
  local saved=require('src.persistence').copy(npc)
  local t=require('src.persistence').copy(offer);t.phase='prepare'
  npc.task,npc.action=nil,nil
  assert(Tasks.definitions.satrefuel.prepare(u,npc,t,source,u.clock),'hub refuel job could not load at its station')
  assert(Stock.count(u,source,F)<stationBefore,'the canisters did not come out of the station')
  npc.task=t;npc.state,npc.node,npc.area='idle',here,require('src.locations').get(here).area
  local clock=u.clock
  for _=1,2000 do
   local ctx={u=u,r=npc,clock=clock,game={universe=u}}
   if not npc.action then local spec=Tasks.definitions.satrefuel.nextAction(ctx);if not spec then break end;Actions.request(ctx,spec).fromJob=true end
   Actions.step(ctx);clock=clock+5
  end
  assert(hub.fuel==1,'hub was not refuelled')
  assert(Stock.count(u,Sat.shelf(hub),F)>shelfBefore-20,'hub shelf was not restocked from the hauler')
  for k in pairs(npc) do npc[k]=nil end;for k,v in pairs(saved) do npc[k]=v end
  Jobs.clear(u,hub.id)
 end
 -- a ship never waits on a hub with an empty tank
 do
  local Jobs=require('src.sat_jobs')
  local r;for _,o in pairs(u.npcs) do if o.ship and o.state~='dead' then r=o;break end end
  local saved=require('src.persistence').copy(r)
  r.ship.cargo[F]=0;r.ship.fuelCharge=0
  if r.ship.hold then local Hold=require('src.inventory.hold');local h=Hold.deserialize(r.ship.hold);Hold.take(h,F,Hold.count(h,F));r.ship.hold=Hold.serialize(h);r.ship.cargo=Hold.totals(h) end
  local c=require('src.reactor_fuel').condition(r)
  assert(c=='empty' or c=='stranded','drained ship still has fuel: '..tostring(c))
  assert(not Jobs.holdForHub(r,u.clock),'empty ship held off its station visit for a hub')
  for k in pairs(r) do r[k]=nil end;for k,v in pairs(saved) do r[k]=v end
 end
 hub.fuelAt=u.clock-Sat.fuelLife*2;Sat.fuel(u,hub)
 assert(not Sat.hubWorking(u,hub),'dry hub still works')
 Sat.refuel(u,hub.id,'test')
 -- a hauler takes a refuel job and flies out to the satellite (offline)
 local Tasks=require('src.tasks');local Actions=require('src.npc_actions')
 local npc
 for _,r in pairs(u.npcs or {}) do if r.ship and r.state~='dead' and r.area then npc=r;break end end
 assert(npc,'no NPC for the refuel job')
 local Jobs=require('src.sat_jobs')
 local sat
 for id,r in pairs(u.satellites) do if r.kind~='hub' and not Sat.npcOwned(r) and not r.lost and Jobs.places(r.field) then sat=r;break end end
 sat.fuelAt=u.clock-Sat.fuelLife*0.9;Sat.fuel(u,sat)
 local offer=Jobs.post(u,sat,'satrefuel')
 local _,here=Jobs.places(sat.field)
 local savedTask,savedState,savedNode,savedAction=npc.task,npc.state,npc.node,npc.action
 npc.action=nil;npc.task={kind='satrefuel',id=offer.id,sat=sat.id,source=offer.source,target=here,cargo={item='deuterium_canister',amount=1}}
 npc.state,npc.node,npc.area='idle',here,require('src.locations').get(here).area
 local def=Tasks.definitions.satrefuel
 local clock=u.clock
 for _=1,400 do
  local ctx={u=u,r=npc,clock=clock,game={universe=u}}
  if not npc.action then local spec=def.nextAction(ctx);if not spec then break end;Actions.request(ctx,spec).fromJob=true end
  Actions.step(ctx);clock=clock+5
 end
 assert(npc.task.serviced and sat.fuel==1,'hauler did not refuel the satellite out at its berth')
 assert(npc.lastAction and npc.lastAction.operation=='satservice' and npc.lastAction.status=='done','refuel was not a work action at the satellite')
 npc.task,npc.state,npc.node,npc.action=savedTask,savedState,savedNode,savedAction
 Jobs.clear(u,sat.id)
 local sid
 for id,r in pairs(u.satellites or {}) do if not r.lost and r.kind~='hub' and not Sat.npcOwned(r) and r.field~=game.fieldId then sid=id;break end end
 if not sid then
  for id,r in pairs(u.satellites or {}) do if not r.lost and not Sat.npcOwned(r) then sid=id;break end end
 end
 assert(sid,'no satellite records')
 local rec=u.satellites[sid]
 Sat.refuel(u,sid,'test')
 rec.fuelAt=u.clock-Sat.fuelLife*0.8;u.satCheckAt=nil
 Sat.tick(u)
 assert(rec.fuel>0 and rec.fuel<Sat.refuelAt,'fuel did not drain')
 local job
 for _,o in pairs(require('src.tasks').state(u).offers) do if o.kind=='satrefuel' and o.sat==sid then job=o end end
 assert(job,'no refuel job posted')
 u.satCheckAt=nil;Sat.tick(u)
 local n=0
 for _,o in pairs(require('src.tasks').state(u).offers) do if o.kind=='satrefuel' and o.sat==sid then n=n+1 end end
 assert(n==1,'refuel job posted twice')
 rec.fuelAt=u.clock-Sat.fuelLife;Sat.fuel(u,rec)
 assert(Sat.dry(rec) and rec.dryAt and #Sat.levers(rec).vend==0,'dry satellite still vends')
 assert(Sat.refuel(u,sid,'test') and rec.fuel==1 and not rec.dryAt,'refuel failed')
 -- left dry, its orbit decays and it comes down: lost, with a launch job
 rec.fuelAt=u.clock-Sat.fuelLife-Sat.deorbit;rec.seenAt=nil;u.satCheckAt=nil;Sat.tick(u)
 assert(rec.lost,'neglected satellite never came down')
 local Q=require('src.quests')
 local function board() Q.state(u).next=0;Q.state(u).offers={};Q.state(u).cooldown={};Q.update(u,u.clock,game)
  for _,q in pairs(Q.state(u).offers) do if q.kind=='sat_launch' and q.subject==sid then return q end end end
 local launch
 for _,o in pairs(require('src.tasks').state(u).offers) do if o.kind=='satlaunch' and o.sat==sid then launch=o end end
 assert(launch,'no launch job posted')
 local def=require('src.tasks').definitions.satlaunch
 local owner=Sat.faction(rec)
 if owner then
  -- a faction's satellite: its technicians have the job to themselves a while
  assert(launch.techOwner==owner,'faction satellite job not held for its technicians')
  assert(not board(),'launch job on the player\'s board before it spilled over')
  assert(not def.eligible(u,{},launch,launch.source),'a hauler took a faction launch before it spilled over')
  assert(def.eligible(u,{affiliation=owner},launch,launch.source),'the faction\'s technician cannot take its launch job')
  -- then it spills over: to any hauler, and to the player in good standing
  launch.techUntil=u.clock;rec.spillAt.satlaunch=u.clock
  -- (neutral: the station still deals with you, but it's short of Friendly)
  local Rep=require('src.reputation');Rep.addStanding(u,owner,require('src.tuning').satJobRep/2-Rep.standing(u,owner))
  local q=board();assert(q,'no launch job on the station board after it spilled over')
  local ok,why=Q.accept(u,q.id,u.clock,game)
  assert(not ok and why:match('standing'),'took a faction launch without standing: '..tostring(why))
  Rep.addStanding(u,owner,300)
 else
  assert(not require('src.tasks').npcMayClaim(u,launch,u.clock),'haulers can take a new launch job before the player sees it')
 end
 -- the same job on the player's station board
 local posted=board()
 assert(posted,'no launch job on the station board')
 -- once the player holds the launch, haulers leave its board job alone
 assert(def.eligible(u,{},launch,launch.source),'hauler cannot take an open launch job')
 assert(Q.accept(u,posted.id,u.clock,game),'could not accept the launch job')
 assert(not def.eligible(u,{},launch,launch.source),'hauler took a launch the player holds')
 Q.abandon(u,posted.id,u.clock,game)
 -- and a launch a hauler already took isn't offered to the player
 launch.owner='npc/test'
 Q.state(u).next=0;Q.state(u).offers={};Q.state(u).cooldown={};Q.update(u,u.clock,game)
 for _,q in pairs(Q.state(u).offers) do assert(not (q.kind=='sat_launch' and q.subject==sid),'launch offered while a hauler has it') end
 launch.owner=nil
 assert(Sat.relaunch(u,sid,'test') and not rec.lost,'relaunch failed')
 -- the player's own: a package used in orbit, with standing, up to the cap
 do
  local Rep=require('src.reputation');local U=require('src.item_use');local Hold=require('src.inventory.hold')
  game:loadField('earth');run(game,1)
  local p,w,R=game.player,game.well,game.field.planetR
  local function give() if p.hold then Hold.add(p.hold,'satellite_package',1);p.cargo=Hold.totals(p.hold) else p.cargo.satellite_package=1 end end
  p.dockState=nil;game.state='playing';p.body:setPosition(w.x+R*1.8,w.y);give()
  local f=Rep.ofArea('earth');Rep.addStanding(u,f,-100)
  local ok,why=U.can(game,p,'satellite_package')
  assert(not ok and why:match('authorities'),'deployed without standing: '..tostring(why))
  Rep.addStanding(u,f,200)
  -- (Earth traffic leaving by a nearby cycler stop can clip the ship and
  -- cancel the deploy as a hit; that is the rule working, so try again)
  local why0;require('src.events').on('use_cancel',function(e,id,w) if e==p then why0=w end end)
  for try=1,3 do why0=nil;if #Sat.mine(u)==0 then if try>1 then give() end;assert(U.begin(game,p,'satellite_package'),'could not deploy');run(game,4) end;if why0~='hit' then break end end
  local mine=Sat.mine(u);assert(#mine==1 and mine[1].owner=='player','no satellite of the player\'s own: '..tostring(why0))
  local r=mine[1];r.paidAt=u.clock-3600;local c0=u.credits;u.satCheckAt=nil;Sat.tick(u)
  assert(u.credits-c0==Sat.income,'income: '..(u.credits-c0))
  -- (below the station orbit: a deploy on a track is refused)
  for i=2,Sat.playerCap do local r2=Sat.deploy(game,(function() p.body:setPosition(w.x-R*(1.3+i*0.1),w.y+i*900);return p end)());assert(r2,'deploy '..i) end
  p.body:setPosition(w.x,w.y-R*2.5);local _,full=Sat.canDeploy(game,p);assert(full and full:match('already'),'no cap')
  -- sending a hauler from the Manage tab: its refuel job, open to NPCs at once
  r.fuelAt=u.clock-Sat.fuelLife*.3;u.credits=5000
  assert(Sat.orderRefuel(u,r.id),'refuel order refused')
  local o=require('src.sat_jobs').offer(u,'satrefuel',r.id)
  assert(o and (o.npcClaimAt or 0)<=u.clock,'ordered refuel not open to haulers')
  Sat.markLost(u,r);assert(not u.satellites[r.id] and #Sat.mine(u)==Sat.playerCap-1,'lost satellite not cleared')
  for _,x in ipairs(Sat.mine(u)) do Sat.markLost(u,x) end
 end
 -- forward bases: kept clear of the stations in a map, and put up out in
 -- system space too (turning with the moons, clear of their maps), each
 -- place with its own cap, and each base out there a travel-graph node
 do
  local T=require('src.tuning')
  game:loadField('earth');run(game,1)
  local p,w=game.player,game.well
  p.dockState=nil;game.state='playing'
  local Rep=require('src.reputation');Rep.addStanding(u,Rep.ofArea('earth'),300)
  local st
  for _,e in ipairs(game.entities) do if e.kind=='station' and not e.removed then st=e;break end end
  local sx,sy=st.body:getPosition()
  assert(Sat.badOrbit(game,sx+st.radius+500,sy,'fob'),'a forward base allowed right beside a station')
  -- (out across Jupiter's edge into its space)
  game:loadField('jupiter');run(game,1)
  p=game.player;p.dockState=nil;game.state='playing';p.intent.thrust=0
  local R0=game.arenaRadius+T.spaceHandoff+500
  p.body:setPosition(0,-R0);p.body:setLinearVelocity(0,0)
  for _=1,4 do game:step(1/120);if game.pendingSpace then local to=game.pendingSpace;game.pendingSpace=nil;game:crossSpace(to) end end
  assert(game.fieldId==require('src.fields').spaceMap('jupiter'),'not out in Jupiter space: '..game.fieldId)
  p=game.player;p.dockState=nil;game.state='playing'
  local ok,why=Sat.canDeploy(game,p,'passive')
  assert(not ok and why:match('orbit'),'a satellite put up in system space: '..tostring(why))
  -- (a spot well out past the moons)
  local Fields=require('src.fields')
  local spot
  for a=0,6.2,0.1 do
   local d=T.systemSpace.jupiter.orbits.callisto+Fields.callisto.radius+T.fobSpaceClear+3000
   if not Sat.badSpaceSpot(game,math.cos(a)*d,math.sin(a)*d) then spot={math.cos(a)*d,math.sin(a)*d};break end
  end
  assert(spot,'no room for a forward base anywhere past Callisto')
  local ix,iy=Fields.bodyCenter('io',u.clock)
  assert(Sat.badSpaceSpot(game,ix,iy),'a forward base allowed inside Io\'s map')
  p.body:setPosition(spot[1],spot[2]);p.body:setLinearVelocity(0,0)
  for _,r in ipairs(Sat.fobs(u)) do Sat.markLost(u,r) end
  local r=assert(Sat.deploy(game,p,'fob'),select(2,Sat.canDeploy(game,p,'fob')))
  -- it's held where it was put, with a node of Jupiter's map there, so
  -- deliveries and refuels route out to it
  assert(r.fixed and Sat.inSpace(r.field),'base out in the space not held in place')
  local e
  for _,x in ipairs(game.entities) do if x.sat==r.id then e=x end end
  assert(e,'no base spawned out in the space')
  local G=require('src.travelgraph');local L=require('src.locations')
  local target=assert(require('src.ship_delivery').fobTarget(u,r.id),'no route out to a base in the space')
  local nx,ny=L.position(target,u.clock)
  local sx,sy=Sat.slotPoint(u,r,u.clock)
  assert(L.byId[target].area=='jupiter' and (nx-sx)^2+(ny-sy)^2<1,'base\'s node not where the base is')
  -- it turns with the moons, node and all, keeping its distance from Io
  local function gap(c) local bx,by=Sat.slotPoint(u,r,c);local mx,my=Fields.bodyCenter('io',c);return math.sqrt((bx-mx)^2+(by-my)^2) end
  assert(math.abs(gap(u.clock)-gap(u.clock+3000))<1,'base out in the space drifts against the moons')
  local qx,qy=L.position(target,u.clock+3000);local px,py=Sat.slotPoint(u,r,u.clock+3000)
  assert((qx-px)^2+(qy-py)^2<1,'base\'s node doesn\'t turn with it')
  -- deliveries out there pay for the run out past Jupiter's map
  do
   local Tr=require('src.transport');local item='water'
   for id in pairs(require('src.data').items) do if require('src.data').items[id].volume then item=id;break end end
   local near={source=L.station('jupiter','trade'),target=L.stations('jupiter')[2] or L.station('jupiter','trade'),item=item,amount=1,placed=u.clock}
   local far={source=near.source,target=target,item=item,amount=1,placed=u.clock}
   Tr.quote(near,u.clock,u);Tr.quote(far,u.clock,u)
   assert(far.routeAU>2 and Tr.payment(far)>Tr.payment(near),'freight out to the base costs no more than across Jupiter: '..Tr.payment(far)..' vs '..Tr.payment(near))
  end
  local route=assert(G.plan(L.station('io','trade'),target,u.clock),'no route from Io out to the base')
  assert(route[#route]==target,'route out to the base ends elsewhere')
  -- a Jupiter ship holding at the base wakes out here in the space, and
  -- flying back inside Jupiter's map it leaves the space
  do
   local rec
   for _,q in pairs(u.npcs or {}) do if q.area=='jupiter' and (q.state=='docked' or q.state=='idle' or q.state=='travel') and not q.encounter and not q.assault and not q.squad and not q.task and not game.alifeOnline[q.id] and not require('src.npc_access').capabilities(q).armed then rec=q;break end end
   -- (not one on an assault or in a squad: their own orders say where they
   -- wake; and unarmed, or the wildcat hunts can take it off to a hideout)
   if rec then
    rec.state,rec.node,rec.route,rec.index,rec.action,rec.queue,rec.docking='idle',target,{target},1,nil,nil,nil
    rec.readyAt=u.clock+600
    -- (holding there, not off on the next job the board offers it)
    local worker=rec.taskWorker;rec.taskWorker=nil
    -- (where the record has it holding, off the node)
    local bx,by=require('src.alife').point(rec,u.clock)
    assert(require('src.alife').pastEdge(rec,u.clock),'a ship at the base not counted out past Jupiter\'s map')
    game.player.body:setPosition(bx+300,by)
    game:updateALife(true)
    local woke=game.alifeOnline[rec.id]
    assert(woke and not woke.removed,('a ship at the base not woken out in the space: %s state %s task %s assault %s squad %s encounter %s'):format(
     rec.id,tostring(rec.state),tostring(rec.task and rec.task.kind),tostring(rec.assault~=nil),tostring(rec.squad),tostring(rec.encounter~=nil)))
    woke.body:setPosition(0,Fields.jupiter.radius-T.spaceHandoff-200)
    game:updateTrafficBodies(u.clock,bx,by)
    assert(not game.alifeOnline[rec.id],'a ship back inside Jupiter\'s map kept in the space')
    rec.taskWorker=worker
    game.alifeBaseRec=rec
   else print('    (no idle Jupiter ship for the base wake check)') end
  end
  -- towed and let go, that's its place, and its node follows it
  game.player.towTarget=e;game:step(1/120)
  local ex,ey=e.body:getPosition()
  e.body:setPosition(ex+5000,ey);e.body:setLinearVelocity(0,0)
  game:step(1/120);game.player.towTarget=nil;game:step(1/120)
  local mx,my=L.position(require('src.ship_delivery').fobTarget(u,r.id),u.clock)
  local bx,by=e.body:getPosition()
  assert((mx-bx)^2+(my-by)^2<200^2,'base\'s node stayed behind when it was towed')
  -- goods can be ordered out to it too, into its locker, with a rough
  -- delivery estimate
  do
   local B=require('src.buy_orders');local Tr=require('src.transport')
   local item=B.catalogue(u,target,u.clock)[1]
   assert(item,'nothing to order out to the base')
   u.credits=1e7
   local o=assert(B.place(u,item,1,nil,'storage',u.clock,r.id))
   local t=require('src.tasks').state(u).offers[o.taskId]
   assert(o.target==target and t and t.fob==r.id,'buy order not routed out to the base')
   assert(Tr.eta(o.source,target,u.clock),'no delivery estimate out to the base')
   B.delivered(u,o.id,target,item,1,u.clock)
   local got=require('src.inventory.hold').totals(require('src.stalls').storage(u,'sat:'..r.id))[item]
   assert(got==1,'goods not put in the base\'s locker')
   assert(Tr.etaText(600)=='about 10 min' and Tr.etaText(3*3600)=='about 3 h','delivery estimate text')
   -- a low base burns a canister from its locker rather than posting a job
   local H=require('src.inventory.hold')
   local lk=require('src.stalls').storage(u,'sat:'..r.id)
   H.add(lk,'deuterium_canister',1)
   r.fuel,r.fuelAt=0.1,u.clock
   assert(Sat.selfRefuel(u,r) and r.fuel==1 and H.count(lk,'deuterium_canister')==0,'base did not refuel from its locker')
   assert(not Sat.selfRefuel(u,r),'base refuelled from an empty locker')
   -- right after a load the bases' nodes aren't bound yet when the
   -- satellites' upkeep runs: a refuel posted then still names the base
   Fields.setBaseNodes({});Sat.nodesFor=nil
   r.fuel,r.fuelAt=0.1,u.clock;u.satCheckAt=nil
   require('src.sat_jobs').clear(u,r.id,'satrefuel')
   Sat.tick(u)
   local job
   for _,o in pairs(require('src.tasks').state(u).offers) do if o.kind=='satrefuel' and o.sat==r.id then job=o end end
   assert(job and job.target==Fields.baseNodeId('jupiter',r.id),'a refuel for a base out in the space posted with no place to fly to: '..tostring(job and job.target))
   require('src.sat_jobs').clear(u,r.id,'satrefuel')
  end
  -- dry long enough, it's lost like one that came out of orbit, and its
  -- node goes
  local id=r.id
  r.fuel,r.fuelAt,r.dryAt=0,u.clock-Sat.deorbit*2,u.clock-Sat.deorbit*2
  game:step(1/120)
  assert(not u.satellites[id],'a dry base out in the space lasted for ever')
  assert(not L.byId[Fields.baseNodeId('jupiter',id)],'a lost base\'s node stayed')
  local left=game.alifeBaseRec
  if left then assert(left.node~=Fields.baseNodeId('jupiter',id),'a ship left at a lost base\'s node');game.alifeBaseRec=nil end
  game:loadField('earth');run(game,1)
 end
 -- buoy satellites never sit in a station's orbit: over a day of clock,
 -- each news satellite keeps clear of every station on its map
 do
  local Sat,L,Fields=require('src.satellites'),require('src.locations'),require('src.fields')
  local n,moved=0,{}
  -- (a station's room: its hull, and out along each dock's runway, where
  -- ships line up to come in)
  local room={}
  local function needs(sid)
   if not room[sid] then
    local def=L.stationDefinition(sid);local r=def.radius
    for _,dk in ipairs(def.docks or {}) do r=math.max(r,math.sqrt((dk.x2 or 0)^2+(dk.yc or 0)^2)+(dk.runway or 600)) end
    room[sid]=r
   end
   return room[sid]
  end
  for id,F in pairs(Fields) do
   if type(F)=='table' and F.planetR then
    for _,slot in ipairs(Sat.newsSlots(id,F)) do
     n=n+1
     local r={id=slot.id,field=id,kind=slot.kind,buoy=slot.buoy}
     if Sat.buoyOffset(r)~=Sat.kinds.news.buoyOffset then moved[#moved+1]=slot.id..'@'..Sat.buoyOffset(r) end
     for k=0,47 do
      local clock=k*1800
      local x,y=Sat.slotPoint(u,r,clock)
      for _,sid in ipairs(F.stationIds or {}) do
       -- (slots are round their own body; a merged moon's stations are
       -- placed in its planet's map, T.mergedMoons)
       local sx,sy=L.position(sid,clock)
       local cx,cy=Fields.center(id)
       sx,sy=sx-cx,sy-cy
       local d=math.sqrt((sx-x)^2+(sy-y)^2)
       assert(d>=needs(sid),('%s comes within %.0f of %s, inside its %.0f of room'):format(slot.id,d,sid,needs(sid)))
      end
     end
    end
   end
  end
  assert(n>0,'no news satellites placed')
  -- and no station sits on a trade buoy
  for id,F in pairs(Fields) do
   if type(F)=='table' and F.buoyIds then
    for _,b in ipairs(F.buoyIds) do
     for _,sid in ipairs(F.stationIds or {}) do
      for k=0,47 do
       local bx,by=L.position(b,k*1800);local sx,sy=L.position(sid,k*1800)
       local d=math.sqrt((sx-bx)^2+(sy-by)^2)
       assert(d>=needs(sid),('%s sits %.0f from %s %s, inside its %.0f of room'):format(sid,d,id,b,needs(sid)))
      end
     end
    end
   end
  end
  print(('    %d news satellites clear of stations; moved off a station orbit: %s'):format(n,#moved>0 and table.concat(moved,', ') or 'none'))
 end
 print('ok  satellites: hubs, fuel, refuel and replacement jobs, your own')

 -- 5b. Market stalls: rent one, stock it, and NPCs docking there buy from it.
 do
  local Stall=require('src.stalls');local Shop=require('src.npc_shopping');local Hold=require('src.inventory.hold');local Rep=require('src.reputation')
  local k='station:earth_1'
  Rep.addStanding(u,Rep.ofNode(k),-200)
  assert(not Stall.canRent(u,k),'rented without standing')
  Rep.addStanding(u,Rep.ofNode(k),300);u.credits=50000
  local s=assert(Stall.open(u,k),'could not rent')
  local h=Hold.new({{key='hull',name='x',w=10,h=10}})
  Hold.add(h,'patch_kit',6);Hold.add(h,'rounds_m',60);Hold.add(h,'iron_ore',5);Stall.stock(s,h,'iron_ore',5)
  assert(Stall.stock(s,h,'patch_kit',6)==6 and Stall.stock(s,h,'rounds_m',60)==60,'stocking failed')
  Stall.setTag(s,'cheap')
  local c0=u.credits
  for _,r in pairs(u.npcs) do
   if r.ship and r.state~='dead' and not r.ship.hold then
    r.credits=3000;r.dockedAt=(r.dockedAt or 0)+1
    for i,v in pairs(r.ship.cargo or {}) do r.ship.cargo[i]=math.floor(v*.3) end
    Shop.visit(u,r,k,u.clock)
   end
  end
  assert(u.credits>c0 and #s.ledger>0,'no NPC bought from the stall')
  u.credits=0;s.paidTo=u.clock-1;Stall.tick(u,nil)
  assert(not Stall.get(u,k),'stall stayed open with rent unpaid')
  assert(Hold.count(u.stations[k].storage,'iron_ore')==5,'closed stall lost its stock')
 end
 print('ok  market stalls: rent, stock, NPC shopping, rent lapse')
 -- Runtime station owners (B-083): a saved override wins over the authored owner.
 do
  local Rep=require('src.reputation')
  local k='station:earth_1';local was=Rep.ofNode(k,u);local other
  for f in pairs(Rep.FACTIONS) do if f~=was then other=other and (f<other and f or other) or f end end
  local seen;local Ev=require('src.events');local fn=function(_,n,new) seen=n..'>'..tostring(new) end;Ev.on('station_owner_changed',fn)
  assert(Rep.setOwner(u,k,other) and Rep.ofNode(k,u)==other,'owner override not read')
  assert(seen==k..'>'..other,'no owner change event')
  assert(not Rep.setOwner(u,k,'nobody_faction'),'took an unknown faction')
  assert(Rep.setOwner(u,k,false) and Rep.ofNode(k,u)==nil,'could not leave a station unowned')
  assert(Rep.setOwner(u,k,was) and Rep.ofNode(k,u)==was and u.stationOwners==nil,'restoring the authored owner left an override')
  Ev.off('station_owner_changed',fn)
 end
 -- Who sells what (stakes) and who has a full market (quartermaster only elsewhere)
 do
  local Stakes,T,Sv=require('src.stakes'),require('src.tuning'),require('src.station_services')
  assert(Stakes.cap('station:shoals_3')==1 and not Stakes.strategic('station:shoals_3'),'a freeport should sell outright')
  assert(Stakes.cap('station:io_1')<=T.stakePublicCap,'an industrial station sold outright')
  assert(not Stakes.forSale('station:cyc_ring_1'),'a cycler is for sale')
  assert(Sv.fullMarket('station:shoals_3') and Sv.fullMarket('station:earth_2') and not Sv.fullMarket('station:io_1'),'full markets wrong')
  assert(Sv.buys('station:io_1',require('src.reactor_fuel').item()) and not Sv.buys('station:io_1','beam_l_base'),'quartermaster buys wrong')
  assert(not require('src.stalls').canRent(u,'station:io_1'),'rented a stall without a full market')
 end
print('ok  runtime station owners; stakes by strategic value; quartermasters')

 -- Station stakes (B-065): bought only when offered, capped on public
 -- stations, waive stall and berth rent, and pay dividends from real gains.
 do
  local Stakes,Stall,Rent,A,T=require('src.stakes'),require('src.stalls'),require('src.berth_rent'),require('src.accounts'),require('src.tuning')
  local copy=require('src.persistence').copy
  local k='station:earth_2'
  assert(not A.factionRun(k) and Stakes.public(k),k..' should be a public, privately run station')
  local saved={credits=u.credits,stalls=copy(u.stalls),stakes=copy(u.stakes),offers=copy(u.stakeOffers),
   stations=copy(u.stations),accounts=copy(u.accounts),clock=u.clock,next=u.stakesNext}
  u.credits=1e9;u.stakes={};u.stakeOffers={}
  assert(not Stakes.buy(u,k),'bought a stake nobody offered')
  -- a station in debt offers one
  A.state(u)[A.of(k)]=T.stakeOfferBelow-1;u.stakesNext=nil;Stakes.tick(u)
  assert(Stakes.offerAt(u,k),'a station in debt offered no stake')
  assert(Stakes.buy(u,k) and Stakes.held(u,k)>0,'could not buy the offered stake')
  assert(A.balance(u,k)>=T.stakeOfferBelow,'the sale did not pay into the station')
  -- a public station never sells past its cap; quests can offer more
  Stakes.offer(u,k,1,'test');assert(Stakes.offerAt(u,k).share<=T.stakePublicCap-Stakes.held(u,k)+1e-9,'public cap broken')
  -- perks in proportion: stall rent cut by the share, free berth cells
  -- for one ship but not a fleet
  u.stalls={};u.stalls[k]={tag='fair',stock={},paidTo=u.clock+1,ledger={},earned=0,rentPaid=0}
  local c=u.credits;u.clock=u.clock+3600;Stall.tick(u)
  assert(c-u.credits<Stall.rent and c-u.credits>0,'stall rent not cut in proportion to the stake')
  u.stalls={}
  -- berths: your share of the station's own hangar cells and outside
  -- berths, and no more
  local cells,berths,allCells,allBerths=Stakes.allowance(u,k)
  assert(allCells>0 and cells==math.floor(Stakes.held(u,k)*allCells+.5),'hangar allowance is not a share of the station')
  assert(berths==math.floor(Stakes.held(u,k)*allBerths+.5),'berth allowance is not a share of the station')
  -- (a hull that fits in the free cells, parked inside)
  local hull,fp
  for id,hd in pairs(require('src.data').hulls) do
   if hd.shape then local f=Rent.footprint(id);if f<=cells and (not fp or f>fp or f==fp and id<hull) then hull,fp=id,f end end
  end
  assert(hull,('a %d%% stake (%d cells) fits no hull'):format(Stakes.held(u,k)*100,cells))
  u.stations=u.stations or {};u.stations[k]={hangar={{hull=hull,bay={x=0,y=0}}}}
  c=u.credits;u.clock=u.clock+5*3600;Rent.tick(u)
  assert(u.credits==c,'one ship in the stake\'s free hangar space paid rent')
  local fleet={};for i=1,math.floor(cells/fp)+berths+2 do fleet[i]=i%2==0 and {hull=hull,bay={x=0,y=0}} or {hull=hull} end
  u.stations[k]={hangar=fleet}
  c=u.credits;u.clock=u.clock+3600;Rent.tick(u)
  assert(u.credits<c,'a whole fleet parked rent-free on a small stake')
  u.stations[k]=nil
  -- dividends from a gain, none from a loss
  A.receive(u,k,1e6);c=u.credits;u.clock=u.clock+Stakes.DAY;u.stakesNext=nil;Stakes.tick(u)
  assert(u.credits>c,'no dividend from a station that gained')
  A.reserve(u,k,1e5);c=u.credits;u.clock=u.clock+Stakes.DAY;u.stakesNext=nil;Stakes.tick(u)
  assert(u.credits==c,'dividend paid from a loss')
  -- the Manage tab's Ownership pane draws, with an offer up; STAKE_SHOT=1
  -- saves it as stake_pane.png
  do
   Stakes.offer(u,k,.05,'test')
   local View=require('src.ui.stall');local p=game.player;local ds=p.dockState
   p.dockState={station={key=k,name=L.byId[k].name}}
   View.pane='stake'
   local cw,ch=love.graphics.getDimensions();local canvas=love.graphics.newCanvas(cw,ch)
   love.graphics.setCanvas(canvas);love.graphics.clear(.05,.06,.08,1)
   View.draw(game);love.graphics.setCanvas()
   if os.getenv('STAKE_SHOT') then canvas:newImageData():encode('png','stake_pane.png') end
   View.pane='stall';p.dockState=ds
  end
  u.credits,u.stalls,u.stakes,u.stakeOffers,u.stations,u.accounts,u.clock,u.stakesNext=saved.credits,saved.stalls,saved.stakes,saved.offers,saved.stations,saved.accounts,saved.clock,saved.next
  print('ok  station stakes: offered in debt, public cap, perks in proportion, dividends')
 end
 -- 5d. Shore leave: crews tire underway the same online and offline, rest
 -- at a station for a price paid to its account, and eat and drink there.
 do
  local Fatigue=require('src.crew_fatigue');local Needs=require('src.station_needs')
  local Accounts=require('src.accounts');local Repairs=require('src.npc_repair')
  local copy=require('src.persistence').copy
  local base
  for _,r in pairs(u.npcs) do
   if r.ship and r.homeStation and r.state~='dead' and not r.squad and not r.wildcat and r.workProfile=='freight_regular' then base=r;break end
  end
  assert(base,'no hauler to test shore leave on')
  local a,b=copy(base),copy(base)
  for _,r in ipairs({a,b}) do r.state='travel';r.transit=nil;r.rest=nil;r.fatigue=.1;r.fatigueAt=0 end
  Fatigue.settle(a,600)
  for t=10,600,10 do Fatigue.settle(b,t) end
  assert(math.abs(a.fatigue-b.fatigue)<1e-9 and a.fatigue>.1,'fatigue depends on the step: '..a.fatigue..' vs '..b.fatigue)
  -- tired enough: upkeep books shore leave
  local home=require('src.locations').canonical(base.homeStation)
  local r=copy(base);r.id='shore_leave_test';r.squad=nil;r.rest=nil
  r.fatigue=.9;r.fatigueAt=u.clock;r.credits=5000;r.restSpend=0
  assert(Fatigue.needs(r),'a tired crew does not want rest')
  local need=require('src.upkeep').need(r)
  assert(need=='rest' or need=='fuel' or need=='repair' or need=='supplies','upkeep missed the rest need: '..tostring(need))
  -- the stay, its pay, and what the crew eats
  r.service={station=home,need='rest',saved={route={home,home},index=1}}
  r.state='docked';r.node=home
  u.npcs[r.id]=r
  local before,food=Accounts.balance(u,home),Needs.use(u,home,'food')
  Repairs.begin(r,home,u.clock,60,u)
  assert(r.rest and r.rest.stop>u.clock,'no shore leave began')
  local paid=5000-r.credits
  assert(paid>0 and r.restSpend==paid,'shore leave was not paid for')
  assert(Accounts.balance(u,home)>before,'the station was not paid')
  assert(Fatigue.resting(u,home)>=1 and Needs.use(u,home,'food')>food,'resting crews do not eat')
  Fatigue.settle(r,r.rest.stop)
  assert(not r.rest and r.fatigue<.05,'rest left the crew at '..r.fatigue)
  -- a broke crew still rests, without paying
  r.fatigue=.9;r.fatigueAt=u.clock;r.credits=0;r.rest=nil
  Repairs.begin(r,home,u.clock,60,u)
  assert(r.restSpend==paid and r.credits==0 and r.rest.to==0,'a broke crew rested wrongly')
  u.npcs[r.id]=nil
 end
 print('ok  shore leave: tiring is step-independent, rest is paid to the station, resting crews eat')
 -- 5c. Buy orders: the player pays up front, the order goes on the freight
 -- board, a delivery lands in their storage, a cancel refunds the rest.
 do
  local B=require('src.buy_orders');local Tasks=require('src.tasks');local Hold=require('src.inventory.hold')
  local k='station:earth_1';u.credits=100000
  local cat=B.catalogue(u,k,u.clock);assert(#cat>0,'nothing on offer to order')
  local item=cat[1];local c0=u.credits
  local o=assert(B.place(u,item,4,k,'storage',u.clock),'order refused')
  assert(u.credits==c0-o.unit*o.amount,'order not paid up front')
  local t=Tasks.state(u).offers[o.taskId]
  assert(t and t.kind=='transport' and t.stocked and t.playerOrder==o.id and t.target==k,'order not on the freight board')
  assert(B.status(u,o)=='open','new order not open')
  local before=Hold.count(require('src.stalls').storage(u,k),item)
  Tasks.state(u).offers[o.taskId]=nil
  B.delivered(u,o.id,k,item,1,u.clock)
  assert(Hold.count(require('src.stalls').storage(u,k),item)==before+1,'delivery not in storage')
  assert(not o.done and Tasks.state(u).offers[o.taskId],'rest of a part delivery not reposted')
  local c1=u.credits
  assert(B.cancel(u,o),'cancel refused')
  assert(u.credits==c1+(o.amount-1)*o.unit and o.done=='cancelled' and not Tasks.state(u).offers[o.taskId],'cancel did not refund the rest')
  -- the whole amount in closes it
  local o2=assert(B.place(u,item,1,k,'storage',u.clock))
  Tasks.state(u).offers[o2.taskId]=nil
  B.delivered(u,o2.id,k,item,1,u.clock);assert(o2.done=='delivered','full delivery not done')
  u.buyOrders=nil
 end
 print('ok  buy orders: escrow, freight board, delivery, cancel refund')

 -- Routing: no route doubles back or goes the long way round. Gates used
 -- to join only their nearest node (a trader bound for Triton flew out to
 -- Neptune's far buoy first), stations just over 120 degrees apart went the
 -- long way round, and drill sites, drivers and gates were used as waypoints.
 -- The router is Dijkstra over real leg lengths, so a bad route can only come
 -- from a missing or wrong link. Each route is measured against the best one
 -- through the same places with every pair linked (every leg still curving
 -- round the planet, gates still endpoints): the gap is what the links cost.
 -- (links stop short of half way round by design, so a trip between nearly
 -- opposite stations at different heights pays up to about 1.45 for it.
 -- Put back, the long-way-round bug costs 2 and up, the nearest-buoy gate
 -- bug leaves routes missing, and links cut to a quarter turn reach 3.8.)
 do
  local G=require('src.travelgraph')
  local T=require('src.tuning')
  local worst={ratio=0}
  for _,area in ipairs(Fields.list) do
   local f=Fields[area];local graph=G.build(area);local open=G.fresh(area)
   for clock=0,1800,300 do
    for _,a in ipairs(f.locations) do for _,b in ipairs(f.locations) do
     -- (cycler stops ring the planet; a trip from one only ever runs to a
     -- station, so stop-to-stop or stop-to-gate pairs aren't real routes)
     -- (two anchors of one station, such as the Heaven-Ladder's, aren't a trip)
     if a~=b and (a.accessOf or a.id)~=(b.accessOf or b.id) and a.kind~='mining_site' and b.kind~='mining_site' and not (a.cycler and b.kind~='station') and not (b.cycler and a.kind~='station') then
      local r=assert(G.route(graph,a.id,b.id,clock,600),'no route '..a.id..' -> '..b.id)
      local ids={r.start};for _,leg in ipairs(r.legs) do ids[#ids+1]=leg.edge.to end
      for i=2,#ids do
       local k=L.get(ids[i]).kind
       assert(i==#ids or (k~='moon_gate' and k~='driver' and k~='mining_site') or r.through,'route passes through '..ids[i]..': '..table.concat(ids,' > '))
      end
      do
       local keep=T.directLinkAngle;T.directLinkAngle=2*math.pi
       local best=G.route(open,a.id,b.id,clock,600)
       T.directLinkAngle=keep
       local ratio=r.duration/best.duration
       if ratio>worst.ratio then worst={ratio=ratio,route=table.concat(ids,' > ')} end
       assert(ratio<1.6,('route %.2f times the best way round at %d: %s'):format(ratio,clock,table.concat(ids,' > ')))
      end
     end
    end end
   end
  end
  print(('    route furthest from the best way round: %.2f, %s'):format(worst.ratio,worst.route))
 end
 -- A wreck on the lane to a site whose gate has gone (the site closed) stays
 -- at the lane end still on the map; it used to fail on the missing gate.
 do
  local G=require('src.travelgraph')
  local graph=G.build('belt');local keep=graph.order[1]
  local x,y=G.wreckPoint({area='belt',from=keep,to='belt/to_site/gone/1',progress=.5},0)
  local kx,ky=G.position(graph,keep,0)
  assert(x==kx and y==ky,'a wreck by a closed site gate sits at the other lane end')
  print('ok  wrecks: a lane to a closed site leaves the wreck at the end still there')
 end
 -- A ship just out of earth_1 for earth_2 that is sent to the outbound buoy (back
 -- past earth_1) turns round where it is, instead of flying on to earth_2
 -- and doubling back, and doesn't jump doing it.
 do
  local A,G=require('src.alife'),require('src.travelgraph')
  -- (not a wildcat: they patch up at their site, not at stations; and not
  -- cartel crew, whom the Estates won't let dock at Earth. Lowest id
  -- first, so the pick doesn't depend on table order.)
  local Rep=require('src.reputation')
  local r
  for _,n in pairs(game.universe.npcs) do
   if n.ship and not n.wildcat and not Rep.cartelCrew(n) and (not r or n.id<r.id) then r=n end
  end
  local keep=require('src.persistence').copy(r)
  -- (a plain ship on the move: whatever dock or driver queue the record
  -- was waiting in belongs to its old route)
  r.state='travel';r.area='earth';r.encounter=nil;r.speed=600;r.queue=nil
  r.route={'station:earth_1','station:earth_2'};r.index=2
  local span=G.length(G.build('earth'),{from='station:earth_1',to='station:earth_2'},0)/600
  r.depart=-.1*span;r.arrive=r.depart+span
  local x,y=A.trackPoint(r,0)
  assert(A.redirect(r,'earth/trade_buoy_b',0),'no way to the outbound buoy')
  assert(r.route[r.index]=='station:earth_1','flew on to '..r.route[r.index]..' before turning: '..table.concat(r.route,' > '))
  local xx,yy=A.trackPoint(r,0)
  assert(math.abs(x-xx)+math.abs(y-yy)<1,'ship jumped turning round')
  for k in pairs(r) do r[k]=nil end;for k,v in pairs(keep) do r[k]=v end
 end
 -- NPC 150's saved Mars leg. Its former buoy has moved behind the ship.
 do
  local A=require('src.alife')
  local clock=25780.866668
  local goal='access:mars_3_3'
  local route={'station:mars_2','mars/trade_buoy_b',goal}
  local r={id='test/mars-hauler',area='mars',route=route,index=2,state='travel',speed=600,
   action={kind='dock',target={id=goal}},spread=0}
  -- (just out of station:mars_2, where it was saved: taken from the
  -- station so the check holds when Mars's map is laid out again)
  local x,y=require('src.locations').position('station:mars_2',clock)
  x,y=x+150,y+60
  assert(A.refreshBuoy(r,2,clock,x,y) and r.route[2]==goal and #route==3,'stale transit buoy retained')
  local xx,yy=A.point(r,clock)
  assert(math.abs(x-xx)+math.abs(y-yy)<1,'shortcut moved the ship during handoff')
  r.route=route;r.task={target=route[2]}
  assert(not A.refreshBuoy(r,2,clock,x,y),'skipped an assigned buoy')
 end
 -- A repair stop past the node it was heading for: the ship rejoins its
 -- route at the station instead of coming back to that node first.
 do
  local U,G,Repairs=require('src.upkeep'),require('src.travelgraph'),require('src.npc_repair')
  -- (not a wildcat: they patch up at their site, not at stations; and not
  -- cartel crew, whom the Estates won't let dock at Earth. Lowest id
  -- first, so the pick doesn't depend on table order.)
  local Rep=require('src.reputation')
  local r
  for _,n in pairs(game.universe.npcs) do
   if n.ship and not n.wildcat and not Rep.cartelCrew(n) and (not r or n.id<r.id) then r=n end
  end
  local keep=require('src.persistence').copy(r)
  r.state='travel';r.area='earth';r.encounter=nil;r.worldRecovery=nil;r.waitingForHome=nil;r.driverState=nil
  r.service=nil;r.nextServiceAt=nil;r.speed=600
  r.route={'station:earth_1','station:earth_5','earth/trade_buoy_b','station:earth_3'};r.index=2
  local clock=game.universe.clock
  local span=G.length(G.build('earth'),{from='station:earth_1',to='station:earth_5'},clock)/600
  r.depart=clock-.9*span;r.arrive=r.depart+span
  local need,supports=U.need,Repairs.supports
  U.need=function() return 'repair' end;Repairs.supports=function(id) return id=='station:earth_3' end
  local ok=U.plan(r,clock)
  U.need,Repairs.supports=need,supports
  assert(ok and r.service,'no repair visit planned')
  assert(r.route[#r.route]=='station:earth_3' and r.service.saved.index==4,'repair visit doubles back: '..table.concat(r.route,' > '))
  for k in pairs(r) do r[k]=nil end;for k,v in pairs(keep) do r[k]=v end
 end
 do
  -- A leg keeps the way round the planet it started on: just past
  -- half-way round, the shorter way is now the other side, and redrawing
  -- it that way flipped ships across the planet (and again on waking).
  local G=require('src.travelgraph')
  local a=math.rad(179);local b=math.rad(-179)
  local x,y=G.interpolate(1000,0,1000*math.cos(a),1000*math.sin(a),.5,false,false,1)
  assert(y>0,'leg flipped to the other way round')
  x,y=G.interpolate(1000,0,1000*math.cos(b),1000*math.sin(b),.5,false,false,1)
  assert(y>0,'leg flipped to the other way round past half-way')
  x,y=G.interpolate(1000,0,1000*math.cos(b),1000*math.sin(b),.5,false,false)
  assert(y<0,'free leg should take the shorter way')
 end
 print('ok  routing: no detours, turns round when re-tasked, repair stops rejoin, keeps its way round')
 -- 6. Jobs: wreck bounties pay whoever clears a posted ship wreck, ore contracts
 -- go up where drills ship home, and the Jobs tab lays them all out.
 do
  local B=require('src.wreck_bounty')
  local area=game.fieldId;local payer=assert(B.payer(area),'no bounty payer for '..area)
  local credits=u.credits
  -- the player drills a real wreck apart
  local victim
  for _,e in ipairs(game.entities) do if e.kind=='ship' and e.alifeId and not e.dead then victim=e;break end end
  -- (none in sight: wake one of this map's records rather than rely on
  -- where the traffic happens to be)
  if not victim then
   local ids={};for id,r in pairs(u.npcs) do if r.area==game.fieldId and r.state~='docked' and r.state~='dead' and r.state~='escaped' and r.state~='transit' and not (game.alifeOnline or {})[id] then ids[#ids+1]=id end end
   table.sort(ids)
   for _,id in ipairs(ids) do local e=require('src.alife').wake(game,u.npcs[id]);if e and not e.dead then victim=e;break end end
  end
  assert(victim,'no NPC ship to wreck')
  local husk=game:spawnHusk(victim,victim.body:getX()+400,victim.body:getY(),0,0,0,0)
  assert(husk.origin,'ship wreck has no origin')
  -- (the authority posts the bounty where the ship dies: Game reap; this
  -- husk was made by hand)
  assert(B.post(u,victim.alifeId,area,husk.steel,'test'),'no wreck bounty posted')
  -- the posted wreck is listed as a job on the Bounties pane
  do
   local Q=require('src.quests');Q.state(u).next=0;Q.update(u,u.clock,game)
   local listed;for _,q in pairs(Q.state(u).offers) do if q.kind=='wreck_bounty' and q.subject==victim.alifeId then listed=q end end
   assert(listed and listed.giver==payer and listed.unit==B.rate(husk.steel),'a posted wreck is not on the board at its price')
  end
  local pieces=0
  for _,e in ipairs(game.entities) do if e.kind=='husk' and e.origin==husk.origin then pieces=pieces+1;e.dead=true;e.drilled=true;e.lastHitBy=game.player end end
  run(game,.1)
  -- the player's bounty goes on the pending tally, paid out in one lump
  local recent=B.state(u).recent
  local owed=recent and recent.by[payer] or 0
  assert(owed>0,'clearing a wreck ('..pieces..' pieces) paid no bounty')
  assert(recent.wrecks==1,'a wreck in pieces paid more than once')
  -- an NPC clean-up crew is paid into its own credits
  local npc
  for _,r in pairs(u.npcs) do if r.ship and r.state~='dead' then npc=r;break end end
  local before=npc.credits or 0
  B.post(u,'test',area,5)
  B.cleared(game,npc,{kind='husk',origin={npc='test'},steel=5},area)
  assert((npc.credits or 0)==before+B.rate(5),'NPC was not paid the wreck bounty')
  assert(not B.cleared(game,npc,{kind='husk',origin={npc='test'},steel=5},area),'a wreck bounty paid twice')
  assert(not B.cleared(game,npc,{kind='husk',origin={npc='unposted'},steel=5},area),'a wreck nobody posted paid a bounty')
  assert(not B.cleared(game,npc,{kind='husk',steel=5},area),'a derelict paid a bounty')
  B.notice(u,u.clock+require('src.tuning').bountyNoticeSeconds)
  assert(u.credits==credits+owed and not B.state(u).recent,'bounty not paid out')
  -- ore contracts: a drill home short of its ore posts one
  local Q=require('src.quests');local Mining=require('src.mining')
  local home,item
  for _,site in pairs(Mining.state(u).sites) do if site.home and site.item then home,item=L.canonical(site.home),site.item;break end end
  assert(home,'no drill sites')
  Stock.take(u,home,item,Stock.count(u,home,item))
  -- (only ore contracts may post here: a stranded NPC near the home or a
  -- satellite job outranks them and could fill the station's slots, which
  -- made this check fail now and then)
  local order=Q.order;Q.order={'ore_delivery'}
  Q.state(u).next=0;Q.state(u).offers={};Q.state(u).cooldown={};Q.state(u).active={}
  local ok,err=pcall(Q.update,u,u.clock,game)
  Q.order=order
  assert(ok,err)
  local ore
  for _,q in pairs(Q.state(u).offers) do if q.kind=='ore_delivery' and q.giver==home then ore=q end end
  assert(ore,'no ore contract at '..home)
  -- the board is per system: every station in it lists the contract
  local sys=Q.system(home)
  for _,area in ipairs(Fields.list) do
   for _,st in ipairs(L.stations(area,'trade')) do
    local listed=false
    for _,q in ipairs(Q.offersInSystem(u,st)) do if q==ore then listed=true end end
    assert(listed==(Q.system(st)==sys and Q.willOffer(u,home)),'ore contract listing wrong at '..st)
   end
  end
  -- the Jobs tab, docked there and in flight
  local Board,View=require('src.player_contracts'),require('src.ui.jobs')
  local station=Board.station;Board.station=function() return home end
  local ok,err=pcall(function() View.draw(game) end)
  Board.station=station
  assert(ok,err)
  View.draw(game)
 end
 -- a freight pickup only bundles freight: a satellite job on the same lane
 -- is a board order too, with no item
 do
  local Tasks=require('src.tasks');local copy=require('src.persistence').copy
  local t
  for _,o in pairs(Tasks.state(u).offers) do if o.kind=='transport' and o.order and o.state=='available' then t=o;break end end
  assert(t,'no freight order on the board')
  local sat=Tasks.post(u,{kind='satrefuel',source=t.source,target=t.target,sat='test',order=true,cooldown=60,cargo={item='deuterium_canister',amount=1}})
  local hull
  for _,n in pairs(u.npcs) do if n.ship and (require('src.data').hulls[n.ship.hull].hold or 0)>0 then hull=n.ship.hull;break end end
  local r={id='npc/test',ship={hull=hull,loadout={},cargo={}},node=t.source}
  local job=copy(t);job.phase=nil
  local ok,err=pcall(Tasks.definitions.transport.prepare,u,r,job,t.source,u.clock)
  Tasks.state(u).offers[sat.id]=nil
  assert(ok,'freight bundling tripped on a satellite job: '..tostring(err))
 end
 print('ok  jobs: wreck bounties, ore contracts and the Jobs tab')
 -- NPC property: a spare hull parks at the owner's home as a tenant (not
 -- in the player's hangar), swaps with the ship it flies, pays rent from
 -- the owner's wallet, and goes up for sale when the owner can't pay or dies.
 do
  local Assets,Rent,data=require('src.npc_assets'),require('src.berth_rent'),require('src.data')
  local L=require('src.locations')
  -- The spare is the smallest other hull with a hold at least as big as the
  -- owner's ship, so the ship it leaves can take the spare's place. The
  -- owner is the first (by id) whose home lot has room for the spare and
  -- two of its own hulls: how full a lot is
  -- after the hour of simulation above depends on the run's random seed.
  local function spareFor(hull)
   local own=data.hulls[hull];local best
   for id,h in pairs(data.hulls) do
    if id~=hull and h.shape and (h.hold or 0)>0 and not h.station and h.playable~=false and (h.mass or 0)>=(own and own.mass or 0)
     and (not best or (h.mass or 0)<(data.hulls[best].mass or 0)) then best=id end
   end
   return best
  end
  local ids={};for id in pairs(u.npcs) do ids[#ids+1]=id end;table.sort(ids)
  local r,home,rec,held,original,other,tried
  for _,id in ipairs(ids) do
   local n=u.npcs[id]
   local h=n.state~='dead' and n.ship and not n.squad and require('src.npc_home').get(n,u)
   local spare=h and spareFor(n.ship.hull)
   if spare and L.byId[h] and L.byId[h].kind=='station' and L.canonical(h)==h and require('src.dealers').def(h) then
    tried=(tried and tried..', ' or '')..h
    local before=require('src.persistence').copy(n.ship)
    rec=Assets.park(u,n,h,{hull=spare,loadout=data.fitLoadout(data.hulls[spare],data.hulls[spare].loadout),cargo={}})
    -- the lot also needs room for two of the owner's own hulls: the one
    -- forfeited below goes up for sale on this lot, and the owner then
    -- parks that hull again
    if rec and #require('src.dealer_parking').plan(u,h,n.ship.hull,2,nil,true)<2 then Assets.unpark(u,n,h,rec);rec=nil end
    if rec then r,home,held,original,other=n,h,n.ship.hull,before,spare;break end
   end
  end
  assert(tried,'no NPC with a home station that has a lot')
  assert(rec,'no room to park an NPC spare at any NPC home lot: '..tried)
  assert(#Assets.ships(u,r)==1,'spare not on the ledger')
  local st=require('src.stockpile').record(u,home)
  for _,p in ipairs(st.hangar or {}) do assert(p~=rec,'NPC spare is in the player hangar') end
  local was=r.state;r.state='docked';r.node=home
  r.ship.hold=nil;r.ship.cargo={}
  assert(Assets.swap(u,r,home,rec,u.clock),'swap into the spare failed')
  assert(r.ship.hull==other,'not flying the spare after a swap')
  local back=Assets.ships(u,r)[1]
  assert(back and back.rec.hull==held,'the old ship is not parked after a swap')
  -- rent comes out of the owner's wallet
  local credits=r.credits;r.credits=1e6
  back.rec.lease.paidTo=u.clock-1
  Rent.tickTenants(u)
  assert(r.credits<1e6 and #Assets.ships(u,r)==1,'NPC did not pay its berth rent')
  -- can't pay: forfeited to the lot
  r.credits=0;back.rec.lease.paidTo=u.clock-(Rent.graceHours+2)*3600;back.rec.lease.owed=0
  Rent.tickTenants(u)
  assert(#Assets.ships(u,r)==0 and #Assets.tenants(u,home)==0,'unpaid NPC spare not forfeited')
  -- the owner dies: its spare goes too
  -- (the forfeited spare went onto the dealer's lot; a lot that was nearly
  -- full, which depends on the run, has no place left for another spare,
  -- so it's sold off first)
  local lots=u.dealers and u.dealers[home] and u.dealers[home].lots
  if lots and #lots>0 then table.remove(lots) end
  local again=Assets.park(u,r,home,{hull=held,loadout=r.ship.loadout,cargo={}})
  assert(again,'no room to park the second spare')
  local state=r.state;r.state='dead'
  Rent.tickTenants(u)
  assert(#Assets.tenants(u,home)==0,'dead NPC still owns a parked hull')
  r.state=was;r.credits=credits;r.ship=original;r.assets=nil
 end
 print('ok  npc property: spare hulls park, swap, pay rent and are forfeited')

 -- NPC forward bases: seeded mostly out past civilized space, within each
 -- area's cap, clear of stations; a spare moors there and swaps; the owner
 -- pays the fuel
 do
  local Assets,Sat,T=require('src.npc_assets'),require('src.satellites'),require('src.tuning')
  local L,Fields=require('src.locations'),require('src.fields')
  assert(u.npcBasesSeeded,'NPC bases were not seeded')
  -- (seeding goes on as crews that join after the start turn up)
  Assets.seedBases(u)
  local count,frontier,civil={},0,0
  for _,s in pairs(u.satellites) do
   if s.kind=='fob' and Sat.npcOwned(s) and not s.lost then
    count[s.field]=(count[s.field] or 0)+1
    -- (one out in a system space counts by the planet it's round)
    local home=Fields[s.field].space or s.field
    if T.npcBaseCaps.frontier[home] then frontier=frontier+1 else civil=civil+1 end
    local x,y=Sat.slotPoint(u,s,u.clock)
    for _,sid in ipairs(Fields[s.field].stationIds or {}) do
     local sx,sy=L.position(sid,u.clock)
     assert((sx-x)^2+(sy-y)^2>=2500^2,s.id..' sits on top of '..sid)
    end
    assert(Sat.faction(s)==nil,'an NPC base answers to a faction')
   end
  end
  for area,n in pairs(count) do assert(n<=(Fields[area].space and T.npcBaseSpaceCap or Assets.baseCap(area)),'too many NPC bases in '..area) end
  assert(frontier>0,'no NPC bases out past civilized space')
  local areas,with,list=0,0,{}
  for area in pairs(T.npcBaseCaps.frontier) do
   local planet=Fields[area] and Fields.systemOf(area)
   local out=planet and count['space_'..planet] or 0
   if Fields[area] then areas=areas+1;if (count[area] or 0)+out>0 then with=with+1 end;list[#list+1]=area..'='..(count[area] or 0) end
  end
  for f,n in pairs(count) do if Fields[f].space then list[#list+1]=f..'='..n end end
  table.sort(list)
  print('    npc bases: '..table.concat(list,' '))
  assert(with>=areas*0.75,('only %d of %d frontier areas have NPC bases'):format(with,areas))
  assert(civil<=frontier,'more NPC bases in civilized space than out past it')
  -- one owner: moor a spare, swap into it, pay the fuel
  local s,r
  for _,b in pairs(u.satellites) do
   if b.kind=='fob' and Sat.npcOwned(b) and not b.lost and u.npcs[b.owner] then s,r=b,u.npcs[b.owner];break end
  end
  assert(s,'no owned NPC base')
  local original=require('src.persistence').copy(r.ship);local credits=r.credits;local assets=require('src.persistence').copy(r.assets)
  local key='sat:'..s.id
  local small
  for id,h in pairs(require('src.data').hulls) do
   if h.shape and not h.station and (h.hold or 0)>0 and Sat.freeMooring(s,Assets.tenants(u,key),id) then small=id;break end
  end
  assert(small,'no hull fits a base mooring')
  local rec=Assets.park(u,r,key,{hull=small,loadout={},cargo={}})
  assert(rec and rec.fobBerth,'spare not moored at the base')
  r.ship.hold=nil;r.ship.cargo={}
  local flew=r.ship.hull
  if Sat.freeMooring(s,Assets.tenants(u,key),flew,rec) then
   assert(Assets.swap(u,r,key,rec,u.clock),'swap at the base failed')
   assert(r.ship.hull==small,'not flying the spare from the base')
  end
  r.credits=1e6
  assert(Assets.baseUpkeep(u,s) and r.credits<1e6,'owner did not pay its base fuel')
  -- put things back
  for _,t in ipairs(Assets.tenants(u,key)) do if t.owner==r.id then Assets.unpark(u,r,key,t) end end
  r.ship=original;r.credits=credits;r.assets=assets
 end
 print('ok  npc bases: seeded past civilized space, moorings, swaps, upkeep')

 -- Errand plans: a captain wanting a base plans a kit stop at a seller and
 -- a deploy stop; each stop's purpose does its part; a spare for a base is
 -- ordered out to it with a hauler, and counts against its moorings
 do
  local Assets,Sat,Tasks=require('src.npc_assets'),require('src.satellites'),require('src.tasks')
  local Stock=require('src.stockpile')
  local sellers=Assets.kitSellers()
  assert(#sellers>0,'no station sells the forward base kit')
  local seller=sellers[1]
  Stock.add(u,seller,'fob_kit',1)
  local r
  for _,n in pairs(u.npcs) do if n.state~='dead' and n.ship and not n.squad and not Assets.base(u,n) and not n.task then r=n;break end end
  assert(r,'no NPC free for an errand')
  local saved={credits=r.credits,node=r.node,state=r.state,area=r.area,assets=require('src.persistence').copy(r.assets)}
  r.credits=1e6;r.node=seller;r.state='idle';r.area=require('src.locations').byId[seller].area
  local ctx={u=u,r=r,clock=u.clock,node=seller}
  assert(Assets.planBase(ctx),'no base errand planned')
  local t=r.task
  assert(t and t.kind=='base_errand' and t.phase=='delivery' and t.kitAboard and (r.ship.cargo or {}).fob_kit==1,'kit not loaded at the seller it was docked at')
  local def=Tasks.definitions.base_errand
  def.complete(u,r,t,t.target,u.clock)
  assert(t.deployAt and not Assets.base(u,r),'base went up without the deploy time')
  def.continue({u=u,r=r,node=t.target,clock=t.deployAt})
  assert(not r.task and ((r.ship.cargo or {}).fob_kit or 0)==0,'errand not finished with the kit used up')
  local base=Assets.base(u,r)
  -- (in the errand's map, or out in the system space round it: about half
  -- go there, T.npcBaseSpaceShare)
  local bf=base and Fields[base.field]
  assert(base and (base.field==t.area or bf and bf.space and bf.space==Fields.systemOf(t.area)),'base not where the errand went: '..tostring(base and base.field)..' for '..tostring(t.area))
  -- a spare out to it, on a hauler
  -- (stations in id order, and the first lot that can go: a lot whose
  -- hull no carrier can take, or a yard with no way there, is skipped.
  -- Picking the first lot in hash order made this pass or fail by chance.)
  local D=require('src.dealers');local SD=require('src.ship_delivery')
  local ids={}
  for id,place in pairs(require('src.locations').byId) do if place.kind=='station' then ids[#ids+1]=id end end
  table.sort(ids)
  local lot,o,tried
  for _,id in ipairs(ids) do
   for _,l in ipairs(D.lots(u,id)) do
    if not l.soldTo and Sat.freeMooring(base,Assets.tenants(u,'sat:'..base.id),l.hull) then
     tried=true
     o=SD.orderNpc(u,r,id,l,base.id)
     if o then lot=l;break end
    end
   end
   if lot then break end
  end
  assert(lot or not tried,'NPC spare not ordered out to its base from any yard')
  if lot then
   assert(o.npcOwner==r.id and o.fob==base.id,'NPC spare not ordered out to its base')
   assert(Assets.pendingDeliveries(u,r)==1,'ordered spare not counted')
   -- a hauler takes it out and moors it: the job settles, paid (it was
   -- once called lost here, since the berth is empty after the handover)
   local Tasks,data=require('src.tasks'),require('src.data')
   local Berths=require('src.berths')
   local carrierHull
   local hullIds={};for id,h in pairs(data.hulls) do if h.berths then hullIds[#hullIds+1]=id end end;table.sort(hullIds)
   for _,h in ipairs(hullIds) do if Berths.free({hull=data.hulls[h],carried={}},lot.hull) then carrierHull=h;break end end
   if carrierHull then
    local hauler={id='npc/fob_hauler',ship={hull=carrierHull,carried={},cargo={}},credits=0,node=o.source,state='docked'}
    u.npcs[hauler.id]=hauler
    local t=require('src.persistence').copy(o)
    local def=Tasks.definitions.ship_delivery
    assert(def.prepare(u,hauler,t,o.source,u.clock) and t.phase=='delivery','hauler did not load the spare')
    o.owner,o.state=hauler.id,'reserved';hauler.task=t
    local SD=require('src.ship_delivery')
    local before=#Assets.tenants(u,'sat:'..base.id)
    assert(SD.handover({u=u,r=hauler},{sat=base})=='done','spare not moored at the base')
    assert(Tasks.arrive(u,hauler,t.target,u.clock),'moored spare delivery did not settle')
    assert(hauler.credits==o.npcFee and #Assets.tenants(u,'sat:'..base.id)==before+1,'hauler unpaid or spare not on the base')
    u.npcs[hauler.id]=nil
    -- the player carries the next one out, docks at the base (theirs to
    -- enter only while they carry it) and moors it there
    local Board=require('src.player_contracts')
    local o2,lot2
    for _,id in ipairs(ids) do
     for _,l in ipairs(D.lots(u,id)) do
      if not l.soldTo and Berths.free({hull=data.hulls[carrierHull],carried={}},l.hull) and Sat.freeMooring(base,Assets.tenants(u,'sat:'..base.id),l.hull) then
       r.credits=(r.credits or 0)+l.price+100000
       o2=SD.orderNpc(u,r,id,l,base.id);if o2 then lot2=l;break end
      end
     end
     if o2 then break end
    end
    if o2 then
     local p=game.player;local saved={hull=p.hull,loadout=p.loadout,carried=p.carried}
     p.hull=data.hulls[carrierHull];p.loadout=require('src.persistence').copy(data.hulls[carrierHull].loadout or {});p.carried={}
     o2.readyAt=0
     local station=Board.station;Board.station=function() return o2.source end
     local ok,msg=Board.accept(game,o2.id);assert(ok,msg)
     if Board.active(game).phase=='pickup' then ok,msg=Board.advance(game);assert(ok,msg) end
     assert(Board.deliveringTo(u,base.id) and Sat.permits(game,base,p),'player carrying a spare may not dock at its base')
     local before2,credits=#Assets.tenants(u,'sat:'..base.id),u.credits
     Board.station=function() return 'sat:'..base.id end
     ok,msg=Board.advance(game);assert(ok,msg)
     assert(u.credits==credits+o2.npcFee and #Assets.tenants(u,'sat:'..base.id)==before2+1,'player spare delivery to the base not settled')
     assert(not Sat.permits(game,base,p),'player may still dock at the NPC base after the delivery')
     Board.station=station;p.hull,p.loadout,p.carried=saved.hull,saved.loadout,saved.carried
    else print('    (player forward base delivery skipped: no second lot fits)') end
   else
    require('src.tasks').state(u).offers[o.id]=nil;lot.soldTo=nil
   end
  end
  -- clean up the test's base
  Sat.markLost(u,base)
  r.credits,r.node,r.state,r.area,r.assets=saved.credits,saved.node,saved.state,saved.area,saved.assets
 end
 print('ok  npc errands: base errand job (kit, deploy), spare flown out to the base')
 -- The player carries an NPC's own spare to its new home for the fee
 -- (src/ship_delivery.lua owned ships), and can hand it back at the pickup.
 do
  local u=game.universe
  local SD,Assets,Board,data=require('src.ship_delivery'),require('src.npc_assets'),require('src.player_contracts'),require('src.data')
  local copy=require('src.persistence').copy
  local source,target='station:belt_2','station:ring_1'
  local npc={id='npc/test-spare-owner',name='Owner',state='idle',credits=1e6,ship={hull='mack_mustang'}}
  u.npcs[npc.id]=npc
  local tenant=assert(Assets.park(u,npc,source,{hull='mack_mustang',loadout={},cargo={}}))
  local o=assert(SD.orderNpcSpare(u,npc,source,tenant,target),'spare order not posted')
  o.readyAt=0
  local p=game.player;local saved={hull=p.hull,loadout=p.loadout,carried=p.carried}
  p.hull=data.hulls.mack_longhorn_carrier;p.loadout=copy(p.hull.loadout or {});p.carried={}
  local station=Board.station;Board.station=function() return source end
  local ok,msg=Board.accept(game,o.id);assert(ok,msg)
  if Board.active(game).phase=='pickup' then ok,msg=Board.advance(game);assert(ok,msg) end
  assert(next(p.carried) and #Assets.shipsAt(u,npc,source)==0,'player did not collect the spare')
  -- handed back at the pickup: parked again, the job back on the board
  ok,msg=Board.cancel(game);assert(ok,msg)
  assert(not next(p.carried) and #Assets.shipsAt(u,npc,source)==1 and SD.ownedRec(u,o),'cancelled spare not parked back')
  local o2=require('src.tasks').state(u).offers[o.id];o2.readyAt=0
  ok,msg=Board.accept(game,o.id);assert(ok,msg)
  if Board.active(game).phase=='pickup' then ok,msg=Board.advance(game);assert(ok,msg) end
  local credits=u.credits
  Board.station=function() return target end
  ok,msg=Board.advance(game);assert(ok,msg)
  assert(u.credits==credits+o.npcFee and #Assets.shipsAt(u,npc,target)==1,'player spare delivery not paid or not parked')
  Board.station=station;p.hull,p.loadout,p.carried=saved.hull,saved.loadout,saved.carried
  for _,s in ipairs(Assets.ships(u,npc)) do Assets.unpark(u,npc,s.key,s.rec) end
  u.npcs[npc.id]=nil
 end
 print('ok  owned ship delivery: the player carries an NPC spare for the fee')

 -- Passengers: residential demand stays capped and expires; a fast,
 -- comfortable ship earns more than a pod hauler, within the bounds; a
 -- contract runs through the shared controller; resident storage survives
 -- a save and frees on departure or death; and the player can take one.
 do
  local P,Tasks,T=require('src.passengers'),require('src.tasks'),require('src.tuning')
  local data,copy=require('src.data'),require('src.persistence').copy
  local homes=P.stations()
  assert(#homes>=3,'expected the authored residential stations')
  local clock0=u.clock
  -- Four hours of posting with nobody taking anything: demand stays
  -- under each station's cap, trips to other planets come up at about the
  -- share the stations' routes give them, every residential station has
  -- one it can post, return commutes come up, and unwanted offers make way
  -- for new ones instead of holding the board.
  local inter,ret,seenIds,any={}, false,{},nil
  local interPosts,allPosts=0,0
  local posted0=P.state(u).posted
  for clock=clock0,clock0+4*3600,60 do
   u.clock=clock;P.update(u,clock)
   for _,id in ipairs(homes) do assert(P.outstanding(u,id)<=P.cap(id),'passenger demand over cap at '..id) end
   for _,o in ipairs(P.offers(u)) do
    if not seenIds[o.id] then
     seenIds[o.id]=true;any=o
     if o.home then allPosts=allPosts+1 end
     assert(o.party>=1 and o.party<=T.passengerMaxParty,'party size out of range')
     assert(o.flown and o.fixed and o.fixed>0,'passenger journey not measured')
     if o.home and (o.routeAU or 0)>0 then inter[o.home]=true;interPosts=interPosts+1;assert(P.baseFare(o)>P.baseFare({party=o.party,routeAU=0,flown=0,fixed=0}),'a trip between planets pays no more than none') end
     if o.home and o.target==o.home then ret=true end
    end
    assert(o.state~='available' or o.expires>u.clock-1,'expired offer still on the board')
   end
  end
  assert(any,'no passenger contracts posted')
  -- (which route a post takes is a weighted draw, so a station with few
  -- trips off its planet can go four hours without one by chance, about
  -- one run in 30: check the share across all stations, and that a station
  -- that drew none has a route off its planet it could have drawn)
  assert(interPosts>=allPosts*.1,('only %d of %d passenger trips went to another planet'):format(interPosts,allPosts))
  for _,id in ipairs(homes) do
   if not inter[id] then
    local can=false
    for _,r in ipairs(P.config(id).routes or {}) do
     if require('src.transport').route(id,r.to,u.clock) and P.routeAU({source=id,target=r.to},u.clock)>0 then can=true end
    end
    assert(can,id..' has no passenger route to another planet')
   end
  end
  assert(ret,'no return trips posted')
  -- (with a full board and no takers, stale offers were replaced: posting
  -- went on well past the stations' combined cap)
  local capSum=0;for _,id in ipairs(homes) do capSum=capSum+P.cap(id) end
  assert(P.state(u).posted-posted0>2*capSum,'a full board of unwanted offers stopped new posts')
  -- expiry: an hour later nothing old is left unaccepted
  local later=u.clock+T.passengerExpiry+1
  for _,o in ipairs(P.offers(u)) do if o.state=='available' then o.expires=u.clock end end
  P.update(u,later)
  for _,o in ipairs(P.offers(u)) do assert(o.state~='available' or o.posted>=later-1,'stale passenger offer survived expiry') end
  u.clock=later
  -- fares: Wayfarer (comfortable bay) vs a hauler with a Climate Pod
  local o=P.offers(u)[1] or P.post(u,homes[1],u.clock)
  local probe=copy(o);probe.party=4
  local yacht={hull='amw_wayfarer',loadout=data.hulls.amw_wayfarer.loadout}
  local mule=data.hulls.ferrous_mule;local pod=copy(mule.loadout or {})
  local fitted=false
  for i,slot in ipairs(mule.slots or {}) do if slot.family=='utility' and not fitted then pod[i]='climate_pod_s';fitted=true end end
  local hauler={hull='ferrous_mule',loadout=pod}
  assert(P.seatCount(hauler)>=4,'pod hauler should seat the party')
  local fy,dy=P.fare(probe,yacht);local fh=P.fare(probe,hauler)
  assert(fy and fh and fy>fh,('a comfortable fast ship should out-earn the pod hauler (%s vs %s)'):format(tostring(fy),tostring(fh)))
  assert(fy<=P.maxFare(probe) and fh>=math.floor(P.baseFare(probe)),'fare outside its bounds')
  assert(dy.speedShare<=T.passengerSpeedMax and dy.comfortShare<=T.passengerComfortMax,'fare premium over its cap')
  assert(P.fare(probe,{hull='ferrous_mule',loadout=mule.loadout})==nil,'a ship without climate seats got a fare')
  -- the shared controller: an NPC Wayfarer takes, boards, delivers
  local job=P.post(u,homes[1],u.clock);job.party=2;job.amount=2
  local r={id='npc/passenger_test',workProfile='freight_regular',ship={hull='amw_wayfarer',loadout=copy(yacht.loadout),cargo={}},node=job.source,state='docked',area=L.get(job.source).area}
  u.npcs[r.id]=r
  for id,x in pairs(Tasks.state(u).offers) do if x~=job and x.state=='available' then x.readyAt=(x.readyAt or 0)+1e9;x._held=true end end
  local t=Tasks.choose(u,r,job.source,u.clock)
  for _,x in pairs(Tasks.state(u).offers) do if x._held then x.readyAt=x.readyAt-1e9;x._held=nil end end
  assert(t and t.kind=='passenger' and t.id==job.id,'NPC did not take the passenger contract')
  assert(t.phase=='delivery' and (r.ship.cargo.passengers or 0)==2,'party not aboard after pickup')
  local fare=t.fare;r.ship.loadout={}   -- refitting after accepting can't reprice it
  assert(Tasks.arrive(u,r,job.target,u.clock),'passenger delivery failed')
  assert((r.credits or 0)==fare and (r.ship.cargo.passengers or 0)==0 and not Tasks.state(u).offers[job.id],'delivery settled wrong')
  u.npcs[r.id]=nil
  -- residential homes: new ships prefer one with homes to spare, park in
  -- its berths like anywhere else, and the home survives a save
  -- (a small new habitat can have nobody yet: take the first with residents)
  local home=homes[1]
  for _,id in ipairs(homes) do if #P.residents(u,id)>0 then home=id;break end end
  local living=#P.residents(u,home)
  assert(living>0,'no ship chose a residential home')
  local any=P.residents(u,home)[1]
  local Save=require('src.save')
  assert(Save.write('test_res',game:saveState()))
  local g2=fresh();g2:loadState(assert(Save.read('test_res')));Save.delete('test_res')
  assert(g2.universe.npcs[any.id].homeStation==home,'residential home lost on save/load')
  assert(require('src.dock_room').capacity(home,any.ship.hull)>0,'residential home has no berth for its ship')
  -- the player: quote, accept and drop off through the Jobs board
  local Board=require('src.player_contracts')
  local pj=P.post(u,homes[1],u.clock);pj.party=1;pj.amount=1
  local station=Board.station;Board.station=function() return pj.source end
  local q,why=Board.quote(game,pj)
  if q then
   local ok,msg=Board.accept(game,pj.id);assert(ok,msg)
   assert(Board.active(game).fare==q.payment,'player fare not locked at the quoted price')
   Board.station=function() return pj.target end
   local credits=u.credits
   local done,m2=Board.advance(game);assert(done,m2)
   assert(u.credits==credits+q.payment,'player not paid the locked fare')
  else
   assert(why,'no reason given for an unavailable passenger contract')
  end
  Board.station=station
  local okDraw,err=pcall(function() require('src.ui.jobs').draw(game) end);assert(okDraw,err)
  print(('ok  passengers: %d homes, demand capped, fares %d vs %d, controller, homes, player%s'):format(#homes,fy,fh,q and '' or ' ('..why..')'))
 end
 -- Ship deliveries for the player: a dealer's restock off the shared
 -- board onto the player's berth, delivered to the dealer's lot and paid
 -- like an NPC hauler; the ship can't be dropped elsewhere on the way.
 do
  local SD,D,Tasks,Berths=require('src.ship_delivery'),require('src.dealers'),require('src.tasks'),require('src.berths')
  local Board,data,copy=require('src.player_contracts'),require('src.data'),require('src.persistence').copy
  -- (a shop with an empty lot wants every hull it sells)
  local _,shops=SD.stations();local shopId
  for _,id in ipairs(shops) do local _,def=D.state(u,id);if def and def.hulls and #def.hulls>0 then shopId=id;break end end
  assert(shopId,'no shop that restocks by delivery')
  local shop=D.state(u,shopId);local shopLots=shop.lots;shop.lots={}
  SD.refresh(u,u.clock)
  local p=game.player
  local saved={hull=p.hull,loadout=p.loadout,carried=p.carried}
  local offer,carrier
  local ids={}
  for id,o in pairs(Tasks.state(u).offers) do if o.kind=='ship_delivery' and o.state=='available' and not o.playerDelivery and not o.fob and not o.npcOwner then ids[#ids+1]=id end end
  table.sort(ids)
  local hulls={};for id,h in pairs(data.hulls) do if h.berths then hulls[#hulls+1]=id end end
  table.sort(hulls)
  for _,id in ipairs(ids) do
   for _,h in ipairs(hulls) do
    if Berths.free({hull=data.hulls[h],carried={}},Tasks.state(u).offers[id].hull) then offer,carrier=Tasks.state(u).offers[id],h;break end
   end
   if offer then break end
  end
  assert(offer,'no dealer ship delivery on the board to test with')
  p.hull=data.hulls[carrier];p.loadout=copy(data.hulls[carrier].loadout or {});p.carried={}
  offer.readyAt=0
  local station=Board.station;Board.station=function() return offer.source end
  local q,why=Board.quote(game,offer);assert(q,why)
  local okList,errList=pcall(function() require('src.ui.jobs').View=nil;require('src.ui.jobs').pane='freight';require('src.ui.jobs').draw(game) end);assert(okList,errList)
  local ok,msg=Board.accept(game,offer.id);assert(ok,msg)
  local t=Board.active(game)
  if t.phase=='pickup' then ok,msg=Board.advance(game);assert(ok,msg) end
  local okDraw,err=pcall(function() require('src.ui.jobs').draw(game) end);assert(okDraw,err)
  local rec,slot=Board.contractShip(game,t)
  assert(rec and rec.hull==offer.hull,'contract ship not on the berth')
  assert(not Berths.unload(game,offer.source,slot),'contract ship could be parked off the berth')
  Board.station=function() return t.target end
  local credits,lots=u.credits,#D.lots(u,t.target)
  ok,msg=Board.advance(game);assert(ok,msg)
  assert(u.credits==credits+q.payment,'player not paid the delivery fee')
  assert(#D.lots(u,t.target)==lots+1 and not Board.active(game) and not Board.contractShip(game,t),'ship not handed to the dealer')
  Board.station=station
  p.hull,p.loadout,p.carried=saved.hull,saved.loadout,saved.carried
  for id,o in pairs(Tasks.state(u).offers) do if o.kind=='ship_delivery' and o.target==shopId and o.state=='available' then Tasks.state(u).offers[id]=nil end end
  shop.lots=shopLots
  -- an NPC away from home buys a spare and has it delivered to its home
  -- station; here the player carries it, and it parks there as the NPC's
  do
   local Assets=require('src.npc_assets')
   local buyer
   local npcIds={};for id in pairs(u.npcs) do npcIds[#npcIds+1]=id end;table.sort(npcIds)
   for _,id in ipairs(npcIds) do local r=u.npcs[id];if r.homeStation and L.byId[L.canonical(r.homeStation)] and L.byId[L.canonical(r.homeStation)].kind=='station' and r.state~='dead' and not Assets.base(u,r) then buyer=r;break end end
   local npcOrder,yard,lot2,carrier2
   if buyer then
    local home=L.canonical(buyer.homeStation)
    local factories=SD.stations()
    for _,src in ipairs(factories) do
     if src~=home then
      for _,l in ipairs(D.lots(u,src)) do
       if not l.soldTo and not l.playerOrder then
        for _,h in ipairs(hulls) do if Berths.free({hull=data.hulls[h],carried={}},l.hull) then carrier2=h;break end end
        if carrier2 then
         local credits=buyer.credits;buyer.credits=(buyer.credits or 0)+l.price+100000
         npcOrder=SD.orderNpc(u,buyer,src,l,nil,home)
         if npcOrder then yard,lot2=src,l;break end
         buyer.credits=credits;carrier2=nil
        end
       end
      end
      if npcOrder then break end
     end
    end
   end
   if npcOrder then
    assert(lot2.soldTo==npcOrder.id and Assets.pendingDeliveries(u,buyer)>=1,'NPC station order not pending')
    local before=#Assets.tenants(u,npcOrder.target)
    p.hull=data.hulls[carrier2];p.loadout=copy(data.hulls[carrier2].loadout or {});p.carried={}
    npcOrder.readyAt=0
    Board.station=function() return yard end
    local q3,why3=Board.quote(game,npcOrder);assert(q3 and q3.payment==npcOrder.npcFee,why3 or 'NPC order not quoted at its fee')
    ok,msg=Board.accept(game,npcOrder.id);assert(ok,msg)
    if Board.active(game).phase=='pickup' then ok,msg=Board.advance(game);assert(ok,msg) end
    Board.station=function() return npcOrder.target end
    local credits=u.credits
    ok,msg=Board.advance(game);assert(ok,msg)
    assert(u.credits==credits+npcOrder.npcFee,'player not paid the NPC buyer\'s fee')
    local list=Assets.tenants(u,npcOrder.target)
    assert(#list==before+1 and list[#list].owner==buyer.id,'NPC spare not parked at its home station')
    Board.station=station
    p.hull,p.loadout,p.carried=saved.hull,saved.loadout,saved.carried
   else print('    (NPC station order skipped: no buyer or yard)') end
  end
  print('ok  ship deliveries: player takes a dealer restock, carries it on a berth, delivers and is paid; and an NPC buyer\'s spare')
 end
 -- Wildcat sites: a crew rolled once, raids and back, a bounty after
 -- three losses paid per kill, hunters clearing it offline, save/load,
 -- and a site opening on its own.
 do
  local Sites,W=require('src.sites'),require('src.wildcats')
  local Tasks=require('src.tasks')
  local g=fresh();g:loadField('earth');run(g,1)
  local gu=g.universe
  local function freeHome()
   for _,h in ipairs(Sites.homes()) do if Sites.freeHideout(gu,h) then return h end end
   -- every hideout taken: close one of the sites the world opened
   for _,i in pairs(Sites.list(gu)) do
    if Sites.template(i).hideout then local h=i.home;Sites.close(gu,i,g);if Sites.freeHideout(gu,h) then return h end end
   end
  end
  local inst=assert(Sites.spawn(gu,'wildcat_hideout',{home=assert(freeHome(),'no hideout free')}),'hideout site not spawned')
  local homeDriver=W.door(gu,inst.home,inst.id)
  assert(Fields.isHideout(Sites.fieldId(inst.id,1)),'the site is not in a hideout map')
  local crew=W.crew(gu,inst.id)
  -- (the crew is rolled from the template's enemy pieces: within their sum)
  local lo,hi=0,0
  for _,pk in ipairs(Sites.template(inst).pockets) do for _,pc in ipairs(pk.pieces) do
   if pc.type=='enemies' and pc.crew then lo,hi=lo+pc.crew[1],hi+pc.crew[2] end
  end end
  assert(lo>0 and #crew>=lo and #crew<=hi,('nest crew %d, template says %d to %d'):format(#crew,lo,hi))
  assert(inst.discovered,'a wild site opens off the driver')
  for _,r in ipairs(crew) do
   assert(r.garrison and r.wildcat and r.populationGroup=='wildcat','crew not posted')
   assert(r.ship and require('src.data').hulls[r.ship.hull],'crew hull')
  end
  -- out raiding round Mars and home again with loot for the hoard
  local r=crew[1]
  assert(W.sortie(g,r),'sortie failed')
  assert(not r.garrison and (r.area==inst.home or r.area==Sites.fieldId(inst.id,1)) and r.wildcat.out,'not out of its hideout')
  r.ship.cargo=r.ship.cargo or {};r.ship.cargo.steel_plate=(r.ship.cargo.steel_plate or 0)+6
  if r.ship.hold then local Hold=require('src.inventory.hold');local h=Hold.deserialize(r.ship.hold);Hold.add(h,'steel_plate',6);r.ship.hold=Hold.serialize(h) end
  r.stolenCargo={steel_plate=6}
  W.goHome(g,r,'test')
  assert(r.task and r.task.kind=='wildcat_home','not heading home')
  r.state='idle';r.node=r.task.target
  W.tick(g,gu.clock)
  assert(r.garrison,'not back at its post')
  assert(W.base(gu,inst),'the crew has no hideout')
  local got=W.hoardTotals(gu,inst).steel_plate or 0
  assert(got==6,'hoard got '..tostring(got))
  assert((require('src.inventory.hold').totals(W.locker(gu,inst)).steel_plate or 0)==6,'hoard not in the hideout locker')
  -- every site is under bounty: on the driver, with hunter slots on the board
  W.postBounty(gu,inst)
  assert(inst.bounty and inst.discovered,'no bounty on the site')
  local slots=0
  for _,o in pairs(Tasks.state(gu).offers) do if o.kind=='site_bounty' and o.site==inst.id then slots=slots+1 end end
  assert(slots==math.max(require('src.tuning').bountySlots,math.ceil(#crew/2)),'bounty slots '..slots)
  assert(inst.pay and inst.pay>0,'no prize on the hideout\'s contract')
  -- the player's kill goes on the pending payout from the paying station
  local B=require('src.wreck_bounty')
  local station=inst.bounty.station
  local recent=B.state(gu).recent
  local before=recent and recent.by[station] or 0
  local victim=crew[2];victim.state='dead'
  local pay=W.death(gu,victim,'player')
  assert(pay and B.state(gu).recent.by[station]==before+pay,'player bounty not pending')
  -- the hideout's contract: you take it off the Bounties pane, a hunter on
  -- one of its slots lands the last kill and takes the prize on top of its
  -- heads, and your job ends with nothing; a last kill by a ship not on it
  -- pays no prize
  do
   local D,Q=require('src.deadspace'),require('src.quests')
   local h=assert(freeHome(),'no hideout for the contract check')
   local race=assert(Sites.spawn(gu,'wildcat_hideout',{home=h}),'no site for the contract check')
   W.postBounty(gu,race)
   assert(race.pay,'no contract on the hideout')
   Q.state(gu).next=0;Q.update(gu,gu.clock,g)
   local offer
   for _,q in pairs(Q.state(gu).offers) do if q.kind=='hideout' and q.subject==race.id then offer=q end end
   assert(offer and offer.giver==race.bounty.station and offer.unit==race.pay,'the hideout contract is on no board')
   assert(Q.accept(gu,offer.id,gu.clock,g) and race.playerSigned,'the player could not take the hideout contract')
   local rival
   for _,o in pairs(gu.npcs) do
    if not rival and o.state~='dead' and o.state~='escaped' and not o.wildcat and not o.squad and not o.assault and require('src.npc_access').capabilities(o).armed then rival=o end
   end
   assert(rival,'no armed record to race you')
   rival.task={id='test/race',kind='site_bounty',site=race.id,target=W.door(gu,race.home,race.id)}
   local money=rival.credits or 0
   local heads=0
   for _,c in ipairs(W.crew(gu,race.id)) do heads=heads+W.perHead(c);W.kill(gu,c,gu.clock,rival.id) end
   W.cleared(g,gu,race,'hunters')
   assert(race.done and race.winner==rival.id,'the contract went to '..tostring(race.winner))
   assert(math.abs((rival.credits or 0)-(money+heads+race.pay))<1,('the winner got %d, heads %d and contract %d'):format((rival.credits or 0)-money,heads,race.pay))
   assert(Q.state(gu).active[offer.id]==nil and Q.state(gu).last.id==offer.id and Q.state(gu).last.status=='failed','the player\'s contract did not end when another crew cleared it')
   Sites.close(gu,race,g)
   rival.task=nil
   -- nobody on the contract got the last kill: no prize
   local h2=assert(freeHome(),'no hideout for the outsider check')
   local other=assert(Sites.spawn(gu,'wildcat_hideout',{home=h2}),'no site for the outsider check')
   W.postBounty(gu,other)
   money=rival.credits or 0;heads=0
   for _,c in ipairs(W.crew(gu,other.id)) do heads=heads+W.perHead(c);W.kill(gu,c,gu.clock,rival.id) end
   W.cleared(g,gu,other,'attrition')
   assert(not other.winner and math.abs((rival.credits or 0)-(money+heads))<1,'a ship not on the contract was paid its prize')
   Sites.close(gu,other,g)
   print(('ok  wildcats: hideout contract of %d CR went to the crew that cleared it, on top of %d CR of heads'):format(race.pay,heads))
  end
  -- hunters: two armed records go in and fight it out offline
  local hunters={}
  for _,o in pairs(gu.npcs) do
   if #hunters<3 and o.state~='dead' and require('src.npc_access').capabilities(o).armed and not o.wildcat and not o.squad then hunters[#hunters+1]=o end
  end
  assert(#hunters>0,'no armed record to hunt with')
  for _,h in ipairs(hunters) do
   h.task={id='test/'..h.id,kind='site_bounty',site=inst.id,target=homeDriver}
   require('src.supplies').provision(h)
   -- (off the scene first, as W.tick does when a hunter reaches the driver)
   local e=g.alifeOnline and g.alifeOnline[h.id]
   if e then require('src.alife').capture(g,e,false);g:remove(e,true);g.alifeOnline[h.id]=nil end
   assert(W.beginAssault(gu,h),'assault refused')
  end
  -- (other hunters may take the bounty meanwhile: the test follows its own)
  local function ours() for _,h in ipairs(hunters) do if h.assault and h.state~='dead' then return true end end end
  local armor0=0;for _,c in ipairs(crew) do if c.state~='dead' then armor0=armor0+c.ship.armor end end
  local clock=gu.clock
  -- (long enough for a hunter to give up: T.hunterAssaultTime)
  local TT=require('src.tuning')
  for _=1,math.ceil(TT.hunterAssaultTime*1.5/TT.offlineCombatTick) do
   clock=clock+TT.offlineCombatTick;gu.clock=clock
   W.tick(g,clock)
   if inst.done or not ours() then break end
  end
  local dead,armor1=0,0
  for _,c in ipairs(crew) do if c.state=='dead' then dead=dead+1 else armor1=armor1+c.ship.armor end end
  assert(armor1<armor0,'the hunters did no damage')
  if not (inst.done or not ours()) then
   local why={};for _,h in ipairs(hunters) do why[#why+1]=h.id..' '..tostring(h.state)..' pocket '..tostring(h.assault and h.assault.pocket)..' since '..tostring(h.assault and h.assault.since) end
   error('the fight never ended at '..gu.clock..': '..table.concat(why,'; '))
  end
  -- cleared: the hideout is a wreck with the hoard in it, the site a salvage area
  if inst.done then
   assert(inst.salvage and not W.base(gu,inst),'cleared site is not a salvage area')
   local wrecks=W.wrecksIn(gu,inst)
   assert(#wrecks>0,'the hideout left no wreck')
   local posted=0
   for _,o in pairs(Tasks.state(gu).offers) do if o.kind=='salvage' and o.pieceArea==Sites.fieldId(inst.id,1) then posted=posted+1 end end
   assert(posted>0,'no salvage work posted for the cleared site')
   print(('ok  wildcats: cleared hideout left %d wrecks, %d salvage jobs by way of it'):format(#wrecks,posted))
  end
  -- a wrecked hideout, by hand: the hoard is in its hold, the overflow in containers
  do
   local h=assert(freeHome(),'no hideout for the wreck check')
   local w=assert(Sites.spawn(gu,'wildcat_hideout',{home=h}),'no site for the wreck check')
   local Hold=require('src.inventory.hold')
   Hold.add(W.locker(gu,w),'steel_plate',5)
   w.hoard={electronics=40}
   W.wreckBase(gu,w)
   local hull,boxes=0,0
   for _,id in ipairs(W.wrecksIn(gu,w)) do
    local rec=gu.alifeWrecks[id]
    local got=Hold.totals(Hold.deserialize(rec.lootHold))
    if rec.design then hull=hull+(got.steel_plate or 0) else boxes=boxes+(got.electronics or 0) end
   end
   assert(hull==5,'the hideout wreck holds '..hull..' of the locker\'s 5')
   assert(boxes>0,'the overflow is in no container')
   Sites.close(gu,w,g)
   assert(#W.wrecksIn(gu,w)==0,'closing the site left its wrecks')
  end
  -- everyone killed in the fight left a saved wreck in the pocket
  local fallen=0
  for _,c in ipairs(crew) do if c~=victim and c.state=='dead' then fallen=fallen+1
   local w=gu.alifeWrecks and gu.alifeWrecks[c.id]
   assert(w and w.area:sub(1,#Sites.fieldId(inst.id,1)-1)==Sites.fieldId(inst.id,1):sub(1,-2) and w.worldPosition,'site death left no wreck in its pocket')
  end end
  for _,h in ipairs(hunters) do if h.state=='dead' then fallen=fallen+1
   assert(gu.alifeWrecks and gu.alifeWrecks[h.id],'dead hunter left no wreck')
  end end
  -- save and load keep the site and its crew
  local live=#W.crew(gu,inst.id)
  assert(Save.write('test',g:saveState()),'save failed')
  local g2=fresh();g2:loadState(assert(Save.read('test')));Save.delete('test')
  if not inst.done then
   assert(Sites.list(g2.universe)[inst.id],'site lost on load')
   assert(#W.crew(g2.universe,inst.id)==live,'crew changed on load')
  end
  -- a site opens on its own
  assert(#Sites.homes()>0,'no planet can host a wildcat site')
  -- a save with too few fills its share at once
  gu.siteSpawnNext=nil
  local new=Sites.tick(g,gu.clock)
  assert(not new or Sites.template(new).wild and #W.crew(gu,new.id)>0,'a site opened with no crew')
  local open=0;for _,i in pairs(Sites.list(gu)) do if Sites.template(i).wild and not i.done then open=open+1 end end
  assert(Sites.shortfall(gu)<=0 or open>=require('src.tuning').sitesMax or open>=#Sites.homes()*require('src.tuning').sitesPerPlanet,
   'sites short of their share after the first look ('..Sites.shortfall(gu)..' wildcats short, '..open..' open)')
  print(('ok  wildcats: %d sites open on the first look, %d wildcats short of the share'):format(open,math.max(0,Sites.shortfall(gu))))
  -- warp into a site mid-fight: hunters and crew come up as live ships and
  -- go at each other
  do
   local site=assert(Sites.spawn(gu,'wildcat_hideout',{home=assert(freeHome(),'no second hideout free'),discovered=true}),'second hideout site not spawned')
   -- (its door: the holding position in the hideout, out in the planet's space)
   local siteDriver=W.door(gu,site.home,site.id)
   local hideout=Sites.fieldId(site.id,1)
   assert(require('src.locations').get(siteDriver).area==hideout,'a hideout\'s door is not in the hideout')
   for _=1,3 do W.harm(gu,W.crew(gu,site.id)[1]) end
   local hs={}
   for _,o in pairs(gu.npcs) do
    if #hs<2 and o.state~='dead' and o.state~='escaped' and not o.assault and require('src.npc_access').capabilities(o).armed and not o.wildcat and not o.squad then hs[#hs+1]=o end
   end
   for _,h in ipairs(hs) do
    h.task={id='test2/'..h.id,kind='site_bounty',site=site.id,target=siteDriver}
    require('src.supplies').provision(h);W.beginAssault(gu,h)
   end
   local armor=0;for _,c in ipairs(W.crew(gu,site.id)) do armor=armor+c.ship.armor end
   g:enterSite(site.id);run(g,2)
   -- (built into its planet's map, T.mergedHideouts: that map, holding it)
   assert(g:holds(hideout),'not in the hideout')
   -- in and out across the open space from the planet: no driver either way
   local G=require('src.travelgraph')
   local Fields_=require('src.fields')
   local station=require('src.locations').stations(site.home)[1]
   local into=G.plan(station,hideout..'/holding',gu.clock)
   assert(into,'no route into the hideout')
   local out=G.plan(hideout..'/holding',station,gu.clock)
   assert(out,'no route out of the hideout')
   local via=false
   for _,id in ipairs(into) do
    assert(require('src.locations').get(id).kind~='driver','a route into a hideout used a driver')
    if id==site.home..'/to_'..hideout then via=true end
   end
   assert(via or Fields_.oneMap(site.home,hideout),'a route into a hideout did not fly out from its planet')
   for _,id in ipairs(out) do assert(require('src.locations').get(id).kind~='driver','a route out of a hideout used a driver') end
   local live={hunter=0,enemy=0}
   for _,e in ipairs(g.entities) do
    if e.kind=='ship' and e.siteHunter then live.hunter=live.hunter+1 end
    if e.kind=='ship' and e.siteEnemy then live.enemy=live.enemy+1 end
   end
   assert(live.hunter>0,('%d of %d hunters live in the pocket'):format(live.hunter,#hs))
   assert(live.enemy>0,'no crew live in the pocket')
   run(g,25)
   g:captureALife(false)
   local after=0;for _,c in ipairs(W.crew(gu,site.id)) do after=after+c.ship.armor end
   -- the crew can win clean: a dead hunter counts as a fight too
   local killed=false;for _,h in ipairs(hs) do if h.state=='dead' then killed=true end end
   assert(after<armor or site.done or killed,'no fight in the pocket')
   print(('ok  wildcats: warped in on %d hunters and %d crew mid-fight'):format(live.hunter,live.enemy))
  end
  print(('ok  wildcats: crew of %d, raid and home, bounty, %d dead after the hunters%s'):format(#crew,dead,inst.done and ', site cleared' or ''))
 end
 -- Dungeon sites sit out in their planet's system space like hideouts (no
 -- mass driver fires you there): pocket 1 is a body of the space with no
 -- exit gate, the deeper pockets are its own maps, and a deep exit gate
 -- sends you back to pocket 1.
 do
  local g=fresh();local u=g.universe;local Sites=require('src.sites');local Fields=require('src.fields')
  local inst=assert(Sites.spawn(u,'smugglers_hollow',{home='mars',discovered=true}),'no room for a site off Mars')
  local first=Sites.fieldId(inst.id,1)
  assert(Fields[first] and Fields.systemOf(first)=='mars','pocket 1 not out in Mars space')
  assert(Fields[Sites.fieldId(inst.id,2)] and not Fields.systemOf(Sites.fieldId(inst.id,2)),'pocket 2 not a map of its own')
  g:enterSite(inst.id);run(g,1)
  assert(g:holds(first),'not in pocket 1')
  local inward,exit=false,false
  for _,e in ipairs(g.entities) do if type(e.gate)=='table' then
   if e.gate.to==2 then inward=true end
   if e.gate.to=='exit' then exit=true end
  end end
  assert(inward and not exit,'pocket 1 gates wrong')
  g:throughGate({site=inst.id,pocket=3,to='exit'});run(g,1)
  assert(g:holds(first),'deep exit gate did not lead back to pocket 1: '..tostring(g.fieldId))
  Sites.close(u,inst,g)
  assert(not Fields[Sites.fieldId(inst.id,2)],'closed site left its pockets')
  print('ok  sites: dungeon out in system space, gates in, exit back to its first pocket')
 end
 -- Frame materials: every built hull names its frame in its own file, the
 -- industry table agrees, and its assembly takes that frame and plate.
 do
  local data=require('src.data');local Ind=require('data.industry');local C=require('src.commodities')
  for _,set in ipairs({Ind.lineups,Ind.serviceLineups}) do for _,hulls in pairs(set) do for _,id in ipairs(hulls) do
   local frame=data.hulls[id].frame
   assert(Ind.frames[frame or ''],id..': no frame material (frame = "steel", "titanium" or "composite")')
   assert(Ind.hullFrames[id]==frame,id..': D.hullFrames out of step with its hull')
   assert(data.hulls[id].maker==Ind.makerOf[id].name,id..': maker out of step with data/manufacturers.lua')
   local has={};for _,input in ipairs(C.inputs(C.byId['assemble_'..id])) do has[input.item]=true end
   assert(has[Ind.frames[frame].frame] and has[Ind.frames[frame].plate],id..': assembly does not take its frame material')
  end end end
  for item in pairs(Ind.frameItems) do local made=false;for _,c in ipairs(C.byItem(item)) do if next(c.make) then made=true end end;assert(made,item..': no station makes it') end
  print('ok  frames: each hull builds on its own material')
 end
 -- Police gear comes through the economy: a service hull's assembly takes
 -- its stock modules, and a police pilot is issued a scanner off the shelf.
 do
  local data=require('src.data');local Ind=require('data.industry');local C=require('src.commodities')
  for _,hulls in pairs(Ind.serviceLineups) do for _,id in ipairs(hulls) do
   local fit=Ind.serviceFits[id];local loadout=data.hulls[id].loadout
   assert(fit and #fit==#loadout,id..': D.serviceFits out of step with its hull')
   local count={};for _,m in ipairs(fit) do count[m]=(count[m] or 0)+1 end
   for _,m in ipairs(loadout) do count[m]=(count[m] or 0)-1 end
   for m,n in pairs(count) do assert(n==0,id..': D.serviceFits out of step with its hull ('..m..')') end
   local wants=0;for _,input in ipairs(C.inputs(C.byId['assemble_'..id])) do if data.modules[input.item] then wants=wants+input.n end end
   assert(wants==#loadout,id..': assembly does not take its modules')
  end end
  assert(C.makes('station:mercury_4','scanner'),'nothing makes Deep Scanners')
  local g=fresh();local u=g.universe;local S=require('src.npc_ship_supply');local D=require('src.dealers')
  local key=D.serviceYard('estates')
  assert(require('src.reserves').minimum(key,'scanner')>=Ind.serviceYardStock.scanner,'the yard keeps no scanners')
  local ship={hull='estates_rapier',loadout={}};for i,id in ipairs(data.hulls.estates_rapier.loadout) do ship.loadout[i]=id end
  Stock.take(u,key,'scanner',Stock.count(u,key,'scanner'))
  assert(not S.issueGear(u,key,ship,{role='patrol'}),'issued a scanner with none in stock')
  for _,id in ipairs(ship.loadout) do assert(id~='scanner','issued a scanner with none in stock') end
  local before=Stock.count(u,key,'scanner');Stock.add(u,key,'scanner',1)
  assert(S.issueGear(u,key,ship,{role='patrol'}),'no scanner issued')
  local has=false;for _,id in ipairs(ship.loadout) do has=has or id=='scanner';assert(id~='tug_beam','the scanner should replace the tug beam') end
  assert(has and Stock.count(u,key,'scanner')==before and Stock.count(u,key,'tug_beam')>=1,'scanner swap did not go through the yard shelf')
  print('ok  police gear: yards import their modules and issue scanners from stock')
 end
  do
  -- pirate bounties: a robbery where a station keeps the law makes the
  -- raider wanted; whoever kills it is paid, and the warrant lapses
  local g=fresh();local u=g.universe;local PB=require('src.pirate_bounty');local T=require('src.tuning')
  local area
  for _,a in ipairs(require('src.fields').list) do if require('src.wreck_bounty').payer(a) then area=a;break end end
  local pirate,hunter
  for _,r in pairs(u.npcs) do
   if r.ship and not pirate then pirate=r elseif r.ship and not hunter then hunter=r end
  end
  PB.robbed(u,pirate,area)
  local w=PB.active(u,pirate);assert(w and w.amount>0,'a robbery did not make the pirate wanted')
  local first=w.amount;PB.robbed(u,pirate,area)
  assert(PB.active(u,pirate).amount>first,'a second robbery did not raise the bounty')
  local amount=PB.active(u,pirate).amount
  local before=hunter.credits or 0
  PB.death(u,pirate,hunter.id)
  assert(not pirate.wanted and (hunter.credits or 0)>before,'the killer of a wanted pirate was not paid')
  PB.robbed(u,pirate,area);u.clock=u.clock+T.pirateWantedHours*3600+1
  assert(not PB.active(u,pirate) and not PB.death(u,pirate,'player'),'a lapsed warrant still paid')
  print(('ok  pirate bounties: wanted after a robbery, %d cr after two, paid to the killer, lapses'):format(amount))
  end
  do
  -- bounty jobs: a warrant is posted as a job at its paying station; held,
  -- it marks the last sighting and is done when the player lands the kill,
  -- and ends with no standing lost when someone else does
  local g=fresh();local u=g.universe;local PB=require('src.pirate_bounty');local Q=require('src.quests');local T=require('src.tuning')
  local area
  for _,a in ipairs(require('src.fields').list) do if require('src.wreck_bounty').payer(a) then area=a;break end end
  local pirates={}
  for _,r in pairs(u.npcs) do if r.ship and r.state~='dead' and #pirates<2 then pirates[#pirates+1]=r end end
  local function offerFor(r) for id,q in pairs(Q.state(u).offers) do if q.kind=='bounty' and q.subject==r.id then return id,q end end end
  for i,r in ipairs(pirates) do PB.robbed(u,r,area,1000*i,500) end
  Q.state(u).next=0;Q.update(u,u.clock,g)
  local id1,q1=offerFor(pirates[1]);local id2=offerFor(pirates[2])
  assert(q1 and id2,'a warrant was not posted as a bounty job')
  assert(q1.giver==PB.active(u,pirates[1]).station and q1.unit==PB.active(u,pirates[1]).amount,'a bounty job is not posted by the paying station for the warrant amount')
  assert(Q.accept(u,id1,u.clock,g) and Q.accept(u,id2,u.clock,g),'a bounty job could not be taken')
  local s=Q.warrantSighting(u,q1);assert(s and s.x==1000 and s.area==area,'a bounty job has no last sighting')
  local Rep=require('src.reputation');local faction=Rep.ofNode(q1.giver)
  local before=Rep.standing(u,faction)
  PB.death(u,pirates[1],'player');PB.death(u,pirates[2],nil)
  Q.state(u).next=0;Q.update(u,u.clock,g)
  assert(q1.state=='done','the player\'s kill did not complete the bounty job')
  local q2=Q.state(u).active[id2];assert(not q2,'a bounty job outlived its pirate')
  assert(Rep.standing(u,faction)>before,'the player\'s bounty kill earned no standing')
  -- a squad kill: a hire's kill pays the player and every hire an even
  -- share, and the player's share carries the standing
  do
   local S=require('src.squads');local B=require('src.wreck_bounty')
   local pirate,hire
   for _,r in pairs(u.npcs) do
    if r.ship and r.state~='dead' and not r.squad and r~=pirates[1] and r~=pirates[2] then
     if not pirate then pirate=r elseif not hire then hire=r end
    end
   end
   local q=S.playerSquad(u,true);q.members[#q.members+1]=hire.id;hire.squad=q.id;hire.battlegroup=q.group
   assert(S.hiredBy(u,hire),'test hire not in the player\'s squad')
   PB.robbed(u,pirate,area);local w=PB.active(u,pirate)
   local credits,owed0=hire.credits or 0,(B.state(u).recent and B.state(u).recent.by[w.station] or 0)
   local stand=Rep.standing(u,Rep.ofNode(w.station))
   local share=PB.death(u,pirate,hire.id)
   local n=#S.hires(u)+1
   assert(share and math.abs(share-w.amount/n)<1e-6,'the player\'s share of a squad kill is not an even split')
   assert(math.abs((hire.credits or 0)-credits-w.amount/n)<1e-6,'the hire was not paid its share')
   assert(B.state(u).recent.by[w.station]>owed0 and Rep.standing(u,Rep.ofNode(w.station))>stand,'a squad kill gave the player no pay or standing')
  end
  print('ok  bounty jobs: warrants posted at the paying station, sighting kept, done on your kill')
  end
 -- Drug crises (src/crisis.lua): a hungry station takes fentanyl at its
 -- peak, posts a crisis delivery, and settles back once fed; a wildcat in
 -- its system turns its moss demand off; police there look harder.
 do
  local g=fresh();local u=g.universe;local T=require('src.tuning')
  local Cr=require('src.crisis');local Q=require('src.quests');local C=require('src.commodities');local Food=require('src.food')
  local key='station:callisto_1';local fent=C.byId.use_fentanyl
  assert(Cr.consumers()[key],'Valhalla Port takes no crisis drugs')
  local calm=Cr.useScale(u,key,fent)
  assert(math.abs(calm-T.crisisBaseUse)<1e-9,'a calm station uses more than its base share')
  local calmTarget=require('src.economy').target(u,key,'fentanyl')
  local clock=u.clock or 0
  for _=1,math.ceil(T.crisisFoodCheckHours*12)+24 do clock=clock+300;Cr.step(u,key,'food_shortage',1,300,clock) end
  local e=Cr.get(u,key,'fentanyl')
  assert(e.active and e.intensity>.9,'a food shortage started no fentanyl crisis')
  assert(Cr.useScale(u,key,fent)>.95,'the crisis did not run fentanyl use to its peak')
  assert(require('src.economy').target(u,key,'fentanyl')>calmTarget,'the crisis did not raise the fentanyl target')
  assert(Cr.tradeScale(u,key,'steel_plate')<1 and Cr.tradeScale(u,key,Food.item)==1,'trade cut wrong (food must be spared)')
  local ctx={taken={},stations={key},perStation={},perKind={}}
  local offer=Q.generators.drug_crisis.propose(u,key,clock,ctx)[1]
  assert(offer and offer.item=='fentanyl' and offer.amount>0 and offer.unit>require('src.markets').price(u,key,'fentanyl'),'no crisis delivery posted')
  for _=1,math.ceil(T.crisisFoodResolveHours*12)+30 do clock=clock+300;Cr.step(u,key,'food_shortage',0,300,clock) end
  assert(not e.active and e.intensity==0,'the fentanyl crisis never ended')
  assert(not Q.generators.drug_crisis.keep(u,{giver=key,item='fentanyl'}),'a crisis delivery outlived its crisis')
  -- moss is steady leisure use, damped while wildcats are in the system
  local moss=C.byId.use_moss
  assert(Cr.useScale(u,key,moss)==1,'calm moss use is not its authored rate')
  -- safe skies build a boom: more moss, a lounge run, police with time on their hands
  for _=1,math.ceil((T.mossBoomHours+T.mossBoomRamp)*12)+2 do clock=clock+300;Cr.step(u,key,'wildcat_threat',0,300,clock) end
  assert(math.abs(Cr.useScale(u,key,moss)-T.mossBoomUse)<1e-9,'a long clear spell built no moss boom')
  local run=Q.generators.lounge_supply.propose(u,key,clock,{taken={}})[1]
  assert(run and run.item=='cannabinoid_moss' and run.amount>0,'a moss boom posted no lounge run')
  assert(Cr.heat(u,L.byId[key].area)>0,'a boom in Jovian space freed no patrols')
  local ctx2=Cr.context(u)
  local sys=Fields.moons[L.byId[key].area] and Fields.moons[L.byId[key].area].parent or L.byId[key].area
  ctx2.wildcats[sys]=1
  assert(Cr.signal.wildcat_threat(u,key,ctx2)==1,'a wildcat in the system was not noticed')
  for _=1,60 do clock=clock+300;Cr.step(u,key,'wildcat_threat',1,300,clock) end
  assert(math.abs(Cr.useScale(u,key,moss)-T.crisisThreatUse)<1e-9,'wildcats did not damp moss use')
  assert(Cr.intensity(u,key)==0 and #Q.generators.drug_crisis.propose(u,key,clock,{taken={}})==0 and not Q.generators.lounge_supply.keep(u,{giver=key}),'damped moss counted as a crisis or kept its boom')
  -- Elysium (Earth) is an Estates fence: a fentanyl crisis there heats up Earth's police
  for _=1,200 do clock=clock+300;Cr.step(u,'station:earth_2','food_shortage',1,300,clock) end
  assert(Cr.heat(u,L.byId['station:earth_2'].area)>0,'an outlawed crisis added no police heat')
  assert(Cr.heat(u,L.byId['station:triton_3'].area)==0 or not require('src.contraband').inspects(u,require('src.reputation').ofNode('station:triton_3')),'Neptune has nobody to enforce a ban')
  print('ok  drug crises: food shortage drives fentanyl, delivery offered, settles; wildcats damp moss; police heat')
 end
 do
  -- live ships: a ship awake in the map beside you is found, with its offset
  local Live=require('src.live_ships')
  local ship,other={alifeId='n1'},{alifeId='n2'}
  local side={alifeOnline={n1=ship},sideScene=true}
  local root={alifeOnline={n2=other},space={sides={cyc={scene=side,x=500,y=-200}}}}
  side.mainScene=root
  local e,scene,ox,oy=Live.find(root,'n1')
  assert(e==ship and scene==side and ox==500 and oy==-200,'a ship in the map beside you was not found')
  assert(Live.here(root,'n1')==nil and Live.awake(root,'n1'),'here/awake disagree about a side scene ship')
  e,scene,ox,oy=Live.find(side,'n2')
  assert(e==other and scene==root and ox==-500 and oy==200,'a side scene does not see the main map')
  ship.removed=true
  assert(not Live.awake(root,'n1'),'a removed body still counts as awake beside you')
  assert(not Live.find(root,'nobody') and not Live.awake(nil,'n1'),'found a ship that is nowhere')
  -- the finder (one map list for a loop over every record) answers like find
  ship.removed=nil
  for _,g in ipairs({root,side}) do
   local find=Live.finder(g)
   for _,id in ipairs({'n1','n2','nobody'}) do
    local a={Live.find(g,id)};local b={find(id)}
    assert(a[1]==b[1] and a[2]==b[2] and a[3]==b[3] and a[4]==b[4],'Live.finder disagrees with Live.find on '..id)
   end
  end
  -- and per-frame debug views use it: Live.find per record on every frame
  -- made enough garbage for a GC sweep (a 3-frame hitch) every half second
  for _,f in ipairs({'src/ui/alife_overlay.lua','src/ui/alife_inspector.lua','src/ui/npc_traffic.lua'}) do
   local src=assert(io.open(f)):read('*a')
   assert(not src:find('Live%.find%('),f..' calls Live.find in a per-frame loop; use Live.finder')
  end
  -- only the maps that own ships read alifeOnline directly; the rest ask src/live_ships.lua
  local owners={['src/alife.lua']=true,['src/alife_bodies.lua']=true,['src/alife_game.lua']=true,['src/alife_place.lua']=true,['src/game.lua']=true,['src/game_wrecks.lua']=true,['src/transit.lua']=true,['src/live_ships.lua']=true,['src/side_maps.lua']=true}
  local bad={}
  local function walk(dir)
   for _,name in ipairs(love.filesystem.getDirectoryItems(dir)) do
    local path=dir..'/'..name
    if love.filesystem.getInfo(path,'directory') then walk(path)
    elseif name:match('%.lua$') and not owners[path] then
     local text=love.filesystem.read(path) or ''
     if text:find('alifeOnline%[') then bad[#bad+1]=path end
    end
   end
  end
  walk('src')
  assert(#bad==0,'read alifeOnline directly (use src/live_ships.lua): '..table.concat(bad,', '))
  -- shots cross the seam both ways: from your map into a side scene's
  -- physics world and back, and a target over there is aimed at where it is
  local Game=require('src.game')
  local function map(x,y)
   local g=setmetatable({world=love.physics.newWorld(0,0),entities={},alifeOnline={}},Game)
   local body=love.physics.newBody(g.world,x,y,'dynamic')
   local e={kind='ship',body=body}
   love.physics.newFixture(body,love.physics.newCircleShape(30)):setUserData(e)
   return g,e
  end
  local main,mine=map(0,0)
  local beside,theirs=map(0,0) -- at its own origin, which sits at (2000,0) in main
  main.space={sides={cyc={scene=beside,x=2000,y=0}}}
  beside.sideScene,beside.mainScene=true,main
  theirs.alifeGame=beside;mine.isPlayer=true
  main.world:update(0);beside.world:update(0)
  local hit=main:raycast(100,0,2100,0,mine,true)
  assert(hit and hit.entity==theirs and hit.scene==beside and math.abs(hit.x-1970)<1,'a shot from your map did not reach a ship in the map beside it')
  hit=beside:raycast(-100,0,-2100,0,theirs,true)
  assert(hit and hit.entity==mine and hit.scene==main and math.abs(hit.x+1970)<1,'a ship beside you could not shoot back into your map')
  assert(not main:raycast(100,0,2100,0,mine,false),'a raycast without sides crossed into another map')
  local tx=Live.pose(beside,mine);assert(math.abs(tx+2000)<1,'a target in the next map was aimed at in the wrong place')
  tx=Live.pose(main,theirs);assert(math.abs(tx-2000)<1,'a ship beside you is posed in the wrong place')
  main.entities={mine};beside.entities={theirs}
  local found={}
  Live.each(main,function(e,x,y,scene) found[e]={x,y,scene} end)
  assert(found[theirs] and math.abs(found[theirs][1]-2000)<1 and found[theirs][3]==beside,'Live.each missed the ship beside you or put it in the wrong place')
  found={}
  Live.each(beside,function(e,x,y) found[e]={x,y} end)
  assert(found[mine] and math.abs(found[mine][1]+2000)<1,'Live.each from a side scene missed the map you are in')
  main.world:destroy();beside.world:destroy()
  -- a cycler hold from an older save (no depart) still plans
  do
   local CT=require('src.npc_cycler')
   local ok,err=pcall(CT.plan,{id='npc/oldhold',speed=1200},'earth','mars',1000,nil,nil,nil,{loop='corporate',hull=1})
   assert(ok,'a cycler pick with no departure broke planning: '..tostring(err))
  end
  print('ok  live ships: found in the map beside you, with its offset; shots and aim cross the seam; nobody else reads alifeOnline')
 end
 -- Docked and waiting twins: a ship docked offline is drawn where it wakes
 -- (its berth, or the hangar door), and one waiting outside a full station
 -- for a service berth is drawn outside it and wakes as an arrival, clear
 -- of the hull, rather than inside it with nothing to move it on.
 do
  local A,Live,R=require('src.alife'),require('src.live_ships'),require('src.dock_room')
  local g=fresh();g:loadField('belt');run(g,1)
  local u=g.universe
  g.player.body:setPosition(1e6,1e6)
  local ids={};for id in pairs(u.npcs) do ids[#ids+1]=id end;table.sort(ids)
  local checked=0
  for _,id in ipairs(ids) do
   local r=u.npcs[id]
   if r.state=='docked' and r.node and L.get(r.node).area=='belt' and L.get(r.node).kind=='station' and not Live.here(g,id) and not r.docking then
    local x,y=A.point(r,u.clock)
    A.wake(g,r)
    local e=Live.here(g,id)
    if e and e.dockState then
     local ex,ey=e.body:getPosition()
     local d=math.sqrt((ex-x)^2+(ey-y)^2)
     assert(d<50,('%s docked offline at %s is drawn %d from where it wakes (berth %s, woke in %s)'):format(id,r.node,d,tostring(r.dockBerth),tostring(e.dockState.berth or 'the hangar')))
     checked=checked+1
    end
   end
   if checked>=4 then break end
  end
  assert(checked>0,'no ship docked offline in the belt to check')
  -- the waiting twin
  local r
  for _,id in ipairs(ids) do local o=u.npcs[id];if o.state~='dead' and not Live.here(g,id) and o.ship then r=o;break end end
  local id='station:belt_2'
  r.state='idle';r.area='belt';r.node=id;r.route={'belt/trade_buoy_a',id};r.index=2
  r.service={station=id,berthWaitSince=u.clock};r.untilTime=u.clock+60;r.action=nil;r.task=nil
  R.holdOutside(u,r,id,u.clock)
  local x,y=A.point(r,u.clock);local sx,sy=L.position(id,u.clock)
  local ok,def=pcall(L.stationDefinition,id)
  local reach=0;for _,b in ipairs(def.berths or {}) do reach=math.max(reach,math.sqrt(b.x*b.x+b.y*b.y)) end
  assert(math.sqrt((x-sx)^2+(y-sy)^2)>reach,'a ship waiting for a berth is drawn inside the station')
  A.wake(g,r)
  local e=Live.here(g,r.id)
  assert(e and r.state=='travel','a ship waiting for a berth did not wake as an arrival: '..tostring(r.state))
  local ex,ey=e.body:getPosition()
  for _,o in ipairs(g.entities) do if o.kind=='station' and o.body then for _,f in ipairs(o.body:getFixtures()) do
   assert(f:isSensor() or not f:testPoint(ex,ey),'a ship waiting for a berth woke inside '..tostring(o.locationId))
  end end end
  print(('ok  docked twins: %d docked ships drawn where they wake; a berth wait outside the station, woken as an arrival'):format(checked))
 end
 -- faction police: corporations without police field none; Providence does
 do
  local S=require('src.security');local u=game.universe
  assert(S.policeWanted(u,'uranus')==0 and S.policeWanted(u,'triton')==0,'Bowman or Black Hexagon fielded police')
  assert(S.policeWanted(u,'ring')>0,'Providence fields no police')
  print(('ok  faction police: none for Bowman or Black Hexagon, %d at Providence'):format(S.policeWanted(u,'ring')))
 end
 -- lit hulls and planets: the shaders build, and every hull and station part
 -- gets a bevel with no broken corner in it (src/render_light.lua,
 -- src/planet_look.lua)
 do
  local Light=require('src.render_light');local Look=require('src.planet_look')
  local data=require('src.data');local Fields=require('src.fields')
  local lg=love.graphics;local n=0
  for _,set in ipairs({data.hulls,data.stations}) do for id,def in pairs(set) do for _,part in ipairs(def.parts or {}) do
   for _,v in ipairs(Light.bevel(part)) do local x,y=v[1],v[2]
    assert(math.abs(x-part.cx)<=part.reach*2+1 and math.abs(y-part.cy)<=part.reach*2+1,'a broken bevel on '..id) end
   n=n+1
  end end end
  local canvas=lg.newCanvas(64,64);lg.setCanvas(canvas)
  local bodies=0
  for id,F in pairs(Fields) do if type(F)=='table' and F.planetR and not F.transit then
   local what=F.gas and 'gas' or F.rocky and 'rock' or 'air'
   lg.clear(0,0,0,0)
   local rock=F.rocky and Fields.rockShape(F.name,F.planetR,F.lumpy,F.maria)
   lg.push();lg.translate(32,32);lg.scale(24/F.planetR)
   assert(Look.draw((F.name or id):lower(),what,0,0,F.planetR,F.hue,1000,rock),'the planet shader does not build')
   lg.pop();lg.setCanvas()
   local r,g,b,a=canvas:newImageData():getPixel(24,24)
   lg.setCanvas(canvas)
   assert(a>.9 and r+g+b>.1,id..' is not drawn on its day side')
   bodies=bodies+1
  end end
  assert(Look.drawFront('jupiter',0,0,45000,{1,1,1},0,43000,0,3360),'the clouds in front of a city do not draw')
  lg.setCanvas()
  assert(Light.beginGlow(),'the glow does not build');Light.endGlow()
  assert(not lg.getCanvas(),'the glow left its canvas on')
  -- rocks: every kind gets its faces, a cut one too, and a giant its mesh
  do
   local RockLook=require('src.rock_look')
   local on=Light.hulls;Light.hulls=true
   for _,kind in ipairs{'rock','ice','junk'} do
    for _,verts in ipairs{{-30,-20,25,-28,34,18,-10,30},{-30,-20,25,-28,34,18}} do
     assert(RockLook.draw({id=7,debris=kind,radius=36,radius0=40,verts=verts},0,0,1,0,.2,.2,.2,nil,1),'a '..kind..' has no faces')
    end
   end
   local outline={}
   for j=0,27 do local a=j/28*2*math.pi;outline[#outline+1]=math.cos(a)*900;outline[#outline+1]=math.sin(a)*900 end
   assert(RockLook.giant({id=1,radius=900,outline=outline,shade=.6,craters={{100,0,90}}}),'a giant asteroid has no mesh')
   assert(Light.shape({0,0,40,0,40,20,0,20},{.2,.2,.2},{.5,.5,.5},1,true,1,9,{{20,10,1,1,1,1}},3),'a loose shape is not lit')
   local box=Light.build('test',{{0,0,40,0,40,20,0,20},{5,5,35,5,35,15,5,15,layer='detail'}},true)
   Light.drawHull(box,{.6,.6,.6},.3,1,1,nil,nil,nil,1)   -- (sooted, as a wreck is)
   Light.hulls=on
  end
  print(('ok  looks: %d parts lit, %d planets and moons drawn'):format(n,bodies))
 end
 require('tests.moon_frames')(fresh())
 -- B-118: a dead pilot who can pay the clone fee waits at a clone bay
 -- with no ship, and wakes there as itself once the bay has cell stock and
 -- it has a ship (here a spare it keeps there), paying the fee then; a
 -- hire rejoins your squad; a broke one is gone for good
 do
  local g=fresh();local u=g.universe;local T=require('src.tuning')
  local A=require('src.alife');local C=require('src.clones')
  local Squads=require('src.squads')
  local rich,poor
  for _,r in pairs(u.npcs) do
   if r.populationGroup=='hauler' and r.state~='dead' and (not rich or r.id<rich.id) then rich=r end
  end
  for _,r in pairs(u.npcs) do
   if r.populationGroup=='hauler' and r~=rich and r.state~='dead' and (not poor or r.id<poor.id) then poor=r end
  end
  assert(rich and poor,'no two haulers to kill')
  assert(Squads.hire(g,rich),'could not hire the hauler')
  local name=require('src.origins').fullName(rich)
  local ambition=rich.ambition
  local spare=require('src.persistence').copy(rich.ship)
  rich.credits=T.cloneFee+500;poor.credits=T.cloneFee-1
  rich.state='dead';poor.state='dead';rich.ship.armor=0;poor.ship.armor=0
  u.squadsNext=0;Squads.update(g,u.clock)
  assert(rich.hireSquad==Squads.PLAYER,'the hire was not marked lost from your squad')
  local clock=u.clock+T.alifeGoneLinger+1
  A.pruneGone(u,u.clock,{});A.pruneGone(u,clock,{})
  assert(not u.npcs[rich.id] and not u.npcs[poor.id],'the dead were not pruned')
  local c=u.cloneBay and u.cloneBay[rich.id]
  assert(c and not u.cloneBay[poor.id],'the clone bay took the wrong pilots')
  assert(C.hasBay(c.bay),'the clone waits at a station with no bay: '..tostring(c.bay))
  assert(c.record.credits==T.cloneFee+500,'the fee was taken before waking')
  assert(require('src.npc_assets').park(u,c.record,c.bay,spare),'no room for the spare at the bay')
  local Stock=require('src.stockpile')
  -- an empty bay holds its clone; with stock in, it wakes in its spare
  while Stock.available(u,c.bay,'cell_stock')>0 do Stock.take(u,c.bay,'cell_stock',1) end
  u.clock=clock+T.cloneGrowTime+1;u.cloneBayNext=0;C.update(g,u.clock)
  assert(u.cloneBay[rich.id] and not u.npcs[rich.id],'an empty bay let a clone out')
  Stock.add(u,c.bay,'cell_stock',1)
  u.cloneBayNext=0;C.update(g,u.clock)
  local r=u.npcs[rich.id]
  assert(r and not u.cloneBay[rich.id],'the clone never woke')
  assert(r.credits==500,'the clone did not pay its fee on waking: '..tostring(r.credits))
  assert(r.ambition==ambition and require('src.origins').fullName(r)==name,'the clone is not the same pilot')
  assert(r.ship.hull==spare.hull and r.shipAcquisition.source=='spare','the clone did not take its spare')
  assert(r.state=='docked' and r.node==c.bay,'the clone is not docked at its bay: '..tostring(r.state)..' '..tostring(r.node))
  assert(Squads.of(u,r)==Squads.playerSquad(u),'the hire did not rejoin your squad')
  assert(Stock.available(u,c.bay,'cell_stock')==0,'the revival used no cell stock')
  -- one whose spare is at another station wakes in the courtesy shuttle,
  -- flies there and swaps into it; the shuttle isn't kept
  local far
  for _,o in pairs(u.npcs) do
   if o.populationGroup=='hauler' and o.state~='dead' and not o.squad and (not far or o.id<far.id) then far=o end
  end
  local farSpare=require('src.persistence').copy(far.ship)
  far.credits=T.cloneFee+100;far.state='dead';far.ship.armor=0
  A.pruneGone(u,u.clock,{});A.pruneGone(u,u.clock+T.alifeGoneLinger+1,{})
  local fc=u.cloneBay[far.id];assert(fc,'the second clone is not in a bay')
  local elsewhere
  for id,p in pairs(require('src.locations').byId) do
   if p.kind=='station' and id~=fc.bay and not p.accessOf and p.area==require('src.locations').get(fc.bay).area and (not elsewhere or id<elsewhere) then elsewhere=id end
  end
  assert(elsewhere and require('src.npc_assets').park(u,fc.record,elsewhere,farSpare),'no other station for the spare')
  Stock.add(u,fc.bay,'cell_stock',1)
  u.clock=u.clock+T.alifeGoneLinger+T.cloneGrowTime+2;u.cloneBayNext=0;C.update(g,u.clock)
  local fr=u.npcs[far.id]
  assert(fr and fr.ship.hull==T.starterHull and fr.task and fr.task.kind=='ship_errand' and fr.task.target==elsewhere,'the clone did not set off in the shuttle for its spare')
  require('src.tasks').definitions.ship_errand.continue({u=u,r=fr,clock=u.clock,node=elsewhere})
  assert(fr.ship.hull==farSpare.hull and not fr.task and not fr.ship.issuedBy,'the clone did not swap into its spare')
  assert(#require('src.npc_assets').ships(u,fr)==0,'the shuttle was kept as a spare')
  -- every line of work wakes: one pilot of each, in its own spare at its bay
  local woke={}
  for _,role in ipairs(require('src.population').order) do
   local pick
   for _,o in pairs(u.npcs) do
    if o.populationGroup==role and o.state~='dead' and o.state~='escaped' and o.ship and not Squads.hiredBy(u,o) and not o.flagship
     and C.bayFor(o,o.homeStation) and (not pick or o.id<pick.id) then pick=o end
   end
   -- (couriers, technicians and hunters only arrive later: send one)
   if not pick then
    for _,area in ipairs(require('src.fields').list) do
     local made=require('src.population').spawn(g,area,role,false)
     if made and made.ship and C.bayFor(made,made.homeStation) then pick=made;break end
    end
   end
   if pick then
    local ship=require('src.persistence').copy(pick.ship);ship.carried=nil
    pick.credits=T.cloneFee+10;pick.state='dead';pick.ship.armor=0
    -- (straight into the bay: the prune waits on anyone still pointing at it)
    u.npcs[pick.id]=nil
    assert(C.admit(u,pick,u.clock),'a '..role..' did not go into a bay')
    local pc=u.cloneBay[pick.id]
    if pc and not require('src.npc_assets').park(u,pc.record,pc.bay,ship) then print('    clones: no room for a '..role..' spare at '..pc.bay) end
    if pc and require('src.npc_assets').shipsAt(u,pc.record,pc.bay)[1] then
     -- (stock first after the clock moves: the bay's residents use some)
     u.clock=u.clock+T.alifeGoneLinger+T.cloneGrowTime+2
     Stock.available(u,pc.bay,'cell_stock');Stock.add(u,pc.bay,'cell_stock',1)
     u.cloneBayNext=0;C.update(g,u.clock)
     local back=u.npcs[pick.id]
     assert(back and back.ship and back.ship.hull==ship.hull and back.populationGroup==role,'a '..role..' clone did not wake in its spare: '..tostring(back and back.ship and back.ship.hull)..' vs '..ship.hull..', in bay '..tostring(u.cloneBay[pick.id]~=nil)..', spares '..#require('src.npc_assets').ships(u,pc.record))
     woke[#woke+1]=role
    end
   end
  end
  print('    clones woke: '..table.concat(woke,', '))
  assert(#woke>=5,'too few lines of work woke: '..table.concat(woke,', '))
  -- with no ship to fetch, the shuttle is refitted for the work: a miner
  -- gets a drill
  local minerArea
  for _,o in pairs(u.npcs) do if o.populationGroup=='miner' and o.home and (not minerArea or o.home<minerArea) then minerArea=o.home end end
  assert(C.worksInShuttle(g,'miner',minerArea),'the shuttle cannot be fitted for mining at '..tostring(minerArea))
  assert(C.worksInShuttle(g,'hauler','earth'),'the shuttle cannot be fitted for hauling')
  print(('ok  clones: %s woke at %s in its spare and rejoined your squad; another flew the shuttle to its spare; %s woke too; the broke one stayed dead'):format(name,c.bay,table.concat(woke,', ')))
 end
 require('tests.lost_base')(fresh())
 require('tests.crash_net')(fresh())
 require('tests.content_refs')()
 require('tests.container_life')(fresh())
 require('tests.hail')()
 -- last: it loads the data again, as a restart does
 require('tests.editor_content')(fresh())
 if slow then require('tests.hires')() end
 print('ALL TESTS PASSED')
end
