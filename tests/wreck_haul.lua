-- Whole wrecks (src/wreck_haul.lua): the salvage board lists a whole
-- wreck bound for a yard, a crew with a berth that fits clamps it on and
-- sells it there, and the yard scraps it or refits it for its lot. Crews
-- that can't carry it leave it alone only while a carrier works salvage
-- in that system. Part of love . --test.
return function(game)
 local u=game.universe
 local WH=require('src.wreck_haul')
 local Tasks=require('src.tasks');local Actions=require('src.npc_actions')
 local T=require('src.tuning');local data=require('src.data')
 local Berths=require('src.berths');local D=require('src.dealers')
 local Fields=require('src.fields');local Hold=require('src.inventory.hold')
 local L=require('src.locations');local copy=require('src.persistence').copy
 local yards=WH.yards()
 assert(#yards>=4,'salvage yards not found')
 assert(D.def(yards[1]) and D.def(yards[1]).refit,'a salvage yard has no refit lot')
 -- a carrier hull and a hull that fits on it
 local carrier,small
 local ids={};for id in pairs(data.hulls) do ids[#ids+1]=id end;table.sort(ids)
 for _,c in ipairs(ids) do
  if data.hulls[c].berths and #data.hulls[c].berths>0 then
   for _,h in ipairs(ids) do
    if h~=c and data.hulls[h].playable~=false and not data.hulls[h].berths and Berths.free({hull=data.hulls[c],carried={}},h) then carrier,small=c,h;break end
   end
  end
  if carrier then break end
 end
 assert(carrier,'no carrier hull takes any other hull')
 -- a planet with salvage work and a yard it can reach
 local Salvager=require('src.salvager')
 local area,yard
 for _,a in ipairs(Fields.list) do
  local st=Salvager.hasWork(a) and L.station(a,'trade')
  if st and WH.nearestYard(st,u.clock) then area,yard=a,st;break end
 end
 assert(area,'no planet with salvage work reaches a yard')
 local clock=u.clock
 local saved={chance=T.refurbishChance}
 local function wreck(id,extra)
  u.alifeWrecks=u.alifeWrecks or {}
  local w={id=id,label='Test wreck',area=area,clock=clock,expires=clock+600,
   worldPosition={x=0,y=0},ship={hull=small,loadout=copy(data.hulls[small].loadout or {}),cargo={steel_plate=2},color={.5,.6,.7}}}
  for k,v in pairs(extra or {}) do w[k]=v end
  -- (somewhere to be: an offline wreck sits at its worldPosition or on its lane)
  local G=require('src.travelgraph')
  if not pcall(G.wreckPoint,w,clock) then w.from,w.to,w.progress=yard,yard,0 end
  u.alifeWrecks[id]=w
  return w
 end
 local function offerFor(key)
  Salvager.refresh(u,clock)
  for _,x in pairs(Tasks.state(u).offers) do if x.kind=='salvage' and x.piece==key then return x end end
 end
 local def=Tasks.definitions.salvage
 local function haul(id,refurbish)
  local o=offerFor('w:'..id)
  assert(o and o.whole,'whole wreck not listed on the salvage board as whole')
  assert(WH.isYard(o.yard),'whole wreck not bound for a salvage yard')
  local hauler={id='npc/test_wreck_hauler',ship={hull=carrier,carried={},cargo={}},credits=0,node=o.source,state='docked',
   area=L.byId[o.source].area,workProfile='scavenger'}
  u.npcs[hauler.id]=hauler
  assert(def.eligible(u,hauler,o,o.source,clock),'salvage crew with a berth not eligible for the whole wreck')
  local t=copy(o)
  assert(def.prepare(u,hauler,t,o.source,clock) and t.haul,'crew with a fitting berth not set to haul the wreck')
  o.owner,o.state=hauler.id,'reserved';hauler.task=t
  -- out at the wreck: clamped on after T.wreckClampTime (the offline twin)
  local ctx={u=u,r=hauler,clock=clock,game=game}
  local target=Actions.targets.wreck.resolve(ctx,{id=t.piece,area=t.pieceArea})
  assert(target,'hauler cannot find the wreck')
  local op=Actions.operations.clamp
  assert(op.offline(ctx,target,1,{})=='running','wreck clamped on before the hauler had held alongside')
  assert(op.offline(ctx,target,T.wreckClampTime,{progress=0})=='done','wreck not clamped on')
  assert(not u.alifeWrecks[id],'hauled wreck still lying in space')
  local rec=hauler.ship.carried[t.berth]
  assert(rec and rec.wreck and rec.hull==small,'wreck not on the hauler\'s berth')
  require('src.wreck_haul').toYard(ctx)
  assert(t.target==t.yard and hauler.salvageGoal==t.yard,'hauler not bound for the yard with the wreck')
  -- at the yard: sold
  T.refurbishChance=refurbish and 1 or 0
  local before=#D.lots(u,t.yard)
  local pay=t.value
  assert(Tasks.arrive(u,hauler,t.yard,clock,game),'wreck sale did not settle')
  T.refurbishChance=saved.chance
  -- (plus the wreck bounty for clearing it: src/wreck_bounty.lua)
  assert(pay>0 and hauler.credits>=pay,'hauler not paid for the wreck')
  assert(not hauler.ship.carried,'wreck still on the berth after the sale')
  u.npcs[hauler.id]=nil
  return #D.lots(u,t.yard)-before,t.yard
 end
 -- an intact wreck the yard refits: on its lot, as a used ship
 wreck('test/haul1')
 local added,where=haul('test/haul1',true)
 local lot=D.lots(u,where)[#D.lots(u,where)]
 assert(added==1 and lot.refurbished and lot.hull==small and lot.condition<1,'intact wreck not refitted for the yard\'s lot')
 -- one shot up on the way is scrap, whatever the dice say
 wreck('test/haul2',{shotSalvage=true})
 added=haul('test/haul2',true)
 assert(added==0,'a shot-up wreck was refitted')
 local s=u.salvageYards[where]
 assert(s and s.bought==2 and s.refurbished==1 and s.scrapped==1,'yard tallies wrong')
 -- the parts counter: stripped modules wait in the yard's record, go on its
 -- shelf as used parts at a cut price, and leave when their time is up
 local mod;for id in pairs(data.modules) do if data.items[id] then mod=id;break end end
 WH.addPart(u,where,mod,1,u.clock)
 assert(#s.parts>=1,'stripped module not kept for the parts counter')
 local Gm=require('src.game');local shelf=Gm.newShelf()
 WH.stockCounter(u,where,shelf)
 local part;for _,g in ipairs(shelf.grids) do for _,st in ipairs(g.stacks) do if st.id==mod then part=st end end end
 assert(part and part.resale and not s.parts,'parts counter did not stock the shelf')
 local was=Gm.marketStation;Gm.marketStation=where
 local cheap=Gm.buyPrice(part)
 Gm.marketStation=nil
 local full=Gm.buyPrice(part)
 Gm.marketStation=was
 assert(cheap<full or full==0,'used part not sold cheap at the yard')
 WH.addPart(u,where,mod,1,u.clock-T.partsCounterTime-1)
 shelf=Gm.newShelf();WH.stockCounter(u,where,shelf)
 assert(#shelf.grids[1].stacks==0,'an expired part reached the counter')
 -- a live husk in the loaded map is listed too, and clamps off the map
 local Ship=require('src.ship')
 local px,py=game.player.body:getPosition()
 local ship=Ship.new(game,{hull=small,x=px+30000,y=py})
 local husk=game:spawnHusk(ship,px+30000,py,0,0,0,0);ship.body:destroy()
 husk.origin={npc='test/live'}
 WH.tick(game)
 WH.tick({sideScene=true,universe=u})
 assert(WH.scene.game==game,'a map open beside yours took over as the loaded map for whole wrecks')
 local found=offerFor(WH.describe('live',husk,game.fieldId,husk.id).key)
 if found then
  local w=WH.find(u,clock,game,found.piece,found.pieceArea)
  assert(w and w.entity==husk,'live wreck not found by its key')
 else
  -- (a loaded map with no trade station posts no salvage work)
  assert(not Salvager.hasWork(Fields.moons[game.fieldId] and Fields.moons[game.fieldId].parent or game.fieldId),'a live whole wreck is not listed')
 end
 game:remove(husk)
 -- a crew with no berth leaves a whole wreck to a carrier working salvage
 -- in the system, and shoots it when there is none
 local w3=wreck('test/haul3')
 local o3=offerFor('w:test/haul3')
 local shooter={id='npc/test_shooter',ship={hull='intaki_wisp',cargo={}},credits=0,node=o3.source,state='docked',area=L.byId[o3.source].area,workProfile='scavenger'}
 local carrierRec={id='npc/test_carrier',ship={hull=carrier,cargo={}},node=o3.source,state='docked',area=L.byId[o3.source].area,workProfile='scavenger'}
 u.npcs[carrierRec.id]=carrierRec
 assert(WH.leftForCarriers(u,w3,w3.area,clock+1),'a whole wreck not left to a carrier in its system')
 u.npcs[carrierRec.id]=nil
 assert(not WH.leftForCarriers(u,w3,w3.area,clock+2),'a whole wreck kept from the shooters with no carrier about')
 u.alifeWrecks['test/haul3']=nil;Salvager.refresh(u,clock)
 -- a refreshed listing follows its piece: whole and hull come and go with it
 local w4=wreck('test/haul4')
 local o4=offerFor('w:test/haul4')
 assert(o4 and o4.whole and o4.hull==small,'whole wreck not listed whole')
 o4.whole,o4.hull=nil,nil
 Salvager.refresh(u,clock)
 assert(o4.whole and o4.hull==small,'a refreshed whole listing lost its hull')
 w4.part=true   -- (a broken-off part is never hauled whole)
 Salvager.refresh(u,clock)
 assert(not o4.whole and not o4.hull and not o4.yard,'a listing no longer whole still reads whole')
 u.alifeWrecks['test/haul4']=nil;Salvager.refresh(u,clock)
 -- a hauler awake in the map: a released job takes the wreck off the live
 -- ship too, so folding the ship back into its record doesn't bring it back
 -- (and hold the berth for good)
 local function clamped(id)
  wreck(id)
  local o=offerFor('w:'..id)
  local r={id='npc/test_wreck_hauler',ship={hull=carrier,carried={},cargo={}},credits=0,node=o.source,state='docked',
   area=L.byId[o.source].area,workProfile='scavenger',route={o.source,o.source},index=1}
  u.npcs[r.id]=r
  local t=copy(o)
  assert(def.prepare(u,r,t,o.source,clock) and t.haul,'crew with a fitting berth not set to haul the wreck')
  o.owner,o.state=r.id,'reserved';r.task=t
  local ctx={u=u,r=r,clock=clock,game=game}
  local target=Actions.targets.wreck.resolve(ctx,{id=t.piece,area=t.pieceArea})
  assert(Actions.operations.clamp.offline(ctx,target,T.wreckClampTime,{progress=0})=='done','wreck not clamped on')
  return r,t,ctx
 end
 local r5,t5=clamped('test/haul5')
 local e5=Ship.new(game,{hull=carrier,x=px+60000,y=py})
 e5.alifeId=r5.id;e5.intent=e5.intent or Ship.emptyIntent()
 game.entities[#game.entities+1]=e5;game.alifeOnline[r5.id]=e5
 WH.mirror(game,r5)
 assert(e5.carried and e5.carried[t5.berth],'live hauler not showing the wreck on its berth')
 r5.state='idle'
 Tasks.release(u,r5,'test',clock)
 assert(not r5.ship.carried,'released job left the wreck on the record\'s berth')
 assert(not (e5.carried and next(e5.carried)),'released job left the wreck on the live hauler\'s berth')
 require('src.alife').capture(game,e5,false)
 assert(not r5.ship.carried,'a released wreck came back when the live hauler was folded into its record')
 -- (and one left over on a berth from an older save is dropped)
 r5.ship.carried={[1]={hull=small,wreck={intact=true},haul='task/gone'}}
 def.before({u=u,r=r5,clock=clock,game=game})
 assert(not r5.ship.carried,'a wreck from a job the hauler no longer holds kept its berth')
 game.alifeOnline[r5.id]=nil;game:remove(e5);u.npcs[r5.id]=nil
 -- docked short of the yard with the wreck aboard: on to the yard from
 -- there, and written off if there's no way there for T.wreckHaulGiveUp
 local r6,t6,ctx6=clamped('test/haul6')
 def.before(ctx6)
 assert(t6.phase=='selling' and t6.target==t6.yard,'docked hauler not bound for the yard with its wreck')
 local plan=def.continue and def.continue({u=u,r=r6,node=r6.node,clock=clock,game=game})
 assert(plan and plan.route and plan.route[#plan.route]==t6.yard,'docked hauler has no route on to the yard')
 local G=require('src.travelgraph');local live=G.live
 G.live=function() end
 local ok,err=pcall(function()
  local wait=def.continue({u=u,r=r6,node=r6.node,clock=clock,game=game})
  assert(wait and wait.wait and r6.task==t6,'a hauler with no way to the yard gave up at once')
  def.continue({u=u,r=r6,node=r6.node,clock=clock+T.wreckHaulGiveUp,game=game})
  assert(not r6.task and not r6.ship.carried,'a hauler with no way to the yard kept its wreck')
 end)
 G.live=live
 assert(ok,err)
 u.npcs[r6.id]=nil;Salvager.refresh(u,clock)
 -- a crew loads what fits of the wreck's cargo into its own hold and sells
 -- it at a trade station after the yard; the yard buys the rest cheap
 do
  local Ship,Stats=require('src.ship'),require('src.stats')
  local function holdFor(hullId)
   local hull=data.hulls[hullId]
   return Hold.new(Ship.holdLayout({hull=hull,loadout=hull.loadout,stats=Stats.compute(hull,hull.loadout)}),true)
  end
  local wh=holdFor(small);Hold.add(wh,'steel_plate',6)
  wreck('test/haul4',{ship={hull=small,loadout=copy(data.hulls[small].loadout or {}),hold=Hold.serialize(wh),color={.5,.5,.5}}})
  local o=offerFor('w:test/haul4')
  local hauler={id='npc/test_cargo_hauler',ship={hull=carrier,carried={},cargo={},hold=Hold.serialize(holdFor(carrier))},credits=0,
   node=o.source,state='docked',area=L.byId[o.source].area,workProfile='ship_hauler'}
  u.npcs[hauler.id]=hauler
  local t=copy(o);assert(def.prepare(u,hauler,t,o.source,clock) and t.haul,'cargo test hauler not hauling')
  o.owner,o.state=hauler.id,'reserved';hauler.task=t
  local ctx={u=u,r=hauler,clock=clock,game=game}
  local target=Actions.targets.wreck.resolve(ctx,{id=t.piece,area=t.pieceArea})
  assert(Actions.operations.clamp.offline(ctx,target,T.wreckClampTime,{progress=0})=='done','cargo wreck not clamped')
  assert((hauler.salvageCargo or {}).steel_plate,'crew did not load the wreck\'s cargo into its hold')
  require('src.wreck_haul').toYard(ctx)
  local done=Tasks.arrive(u,hauler,t.yard,clock,game)
  assert(not done,'crew sold the wreck\'s cargo at the yard instead of a market')
  do
   assert(t.phase=='selling' and t.target~=t.yard,'crew not off to sell the wreck\'s cargo')
   local before=hauler.credits
   assert(Tasks.arrive(u,hauler,t.target,clock,game),'wreck cargo sale did not settle')
   assert(hauler.credits>before,'crew not paid for the wreck\'s cargo')
  end
  assert(not next(hauler.salvageCargo or {}),'wreck cargo left unsold')
  u.npcs[hauler.id]=nil
 end
 -- the player: tractors a whole wreck onto its own berth, then sells it at
 -- a salvage yard's hangar
 local p=game.player
 if p.dockState then game:undock() end
 local saved2={hull=p.hull,loadout=p.loadout,carried=p.carried}
 p.hull=data.hulls[carrier];p.loadout=copy(data.hulls[carrier].loadout or {});p.carried={}
 local Bm=require('src.berths')
 local px2,py2=p.body:getPosition()
 local s2=Ship.new(game,{hull=small,x=px2+250,y=py2})
 local h2=game:spawnHusk(s2,px2+250,py2,0,0,0,0);s2.body:destroy()
 -- (your own wreck: yours to tractor home, as well as a crew's to take)
 h2.origin={player=true,hull=data.hulls[small].name,claimUntil=u.clock+900}
 h2.body:setLinearVelocity(p.body:getLinearVelocity())
 assert(Bm.towable(p,h2,game),'a whole wreck is not towable onto the player\'s berth')
 assert(Bm.startTow(p,h2,game),'player tow of a whole wreck did not start')
 p.towTarget=h2
 for _=1,60*30 do game:step(1/60);if not p.towTarget then break end end
 local slot2;for i,rec in pairs(p.carried or {}) do if rec.wreck then slot2=i end end
 assert(slot2 and h2.removed,'whole wreck not clamped onto the player\'s berth')
 -- a save keeps it a wreck (src/world.lua saveShip)
 local state=game:saveState()
 local savedRec=state.player and state.player.ship.carried and state.player.ship.carried[tostring(slot2)]
 assert(savedRec and savedRec.wreck and savedRec.wreck.value,'a wreck on the player\'s berth is saved as a plain ship')
 -- (yard here is the trade station the wrecks were listed from, not a yard)
 local ok2,why2=Bm.unload(game,yard)
 assert(not ok2 and why2=='ONLY A SALVAGE YARD BUYS WRECKS','a wreck unloaded somewhere other than a yard: '..tostring(why2))
 local credits=u.credits
 local ok3,why3=Bm.unload(game,yards[1])
 assert(ok3 and u.credits>credits and not p.carried[slot2],'player wreck not sold at the yard: '..tostring(why3))
 p.hull,p.loadout,p.carried=saved2.hull,saved2.loadout,saved2.carried
 print('ok  whole wrecks: listed for salvage, hauled on a berth, sold, refitted or scrapped; stripped modules on the parts counter; left to carriers; released or stranded hauls let go; crews sell wreck cargo at market; the player hauls and sells their own')
end
