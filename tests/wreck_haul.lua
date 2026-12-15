-- Wreck hauling (src/wreck_haul.lua): a whole wreck goes on the board,
-- the shooters keep off it, a berth hauler clamps it on and sells it to a
-- salvage yard, which scraps it or refits it for its lot. Part of
-- love . --test.
return function(game)
 local u=game.universe
 local WH=require('src.wreck_haul')
 local Tasks=require('src.tasks');local Actions=require('src.npc_actions')
 local T=require('src.tuning');local data=require('src.data')
 local Berths=require('src.berths');local D=require('src.dealers')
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
 local yard=yards[1];local area=L.byId[yard].area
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
 local function haul(id,refurbish)
  WH.refresh(u,clock,nil)
  local o
  for _,x in pairs(Tasks.state(u).offers) do if x.kind=='wreck_haul' and x.wreck=='w:'..id then o=x end end
  assert(o,'whole wreck not listed for hauling')
  assert(WH.isYard(o.target),'wreck haul not bound for a salvage yard')
  assert(WH.reserved(u.alifeWrecks[id],clock),'salvage crews not kept off a haulable wreck')
  for _,p in ipairs(require('src.salvager').pieces(u,clock)) do assert(p.id~='w:'..id,'salvage board still lists a wreck held for the haulers') end
  local hauler={id='npc/test_wreck_hauler',ship={hull=carrier,carried={},cargo={}},credits=0,node=o.source,state='docked',area=L.byId[o.source].area}
  u.npcs[hauler.id]=hauler
  local def=Tasks.definitions.wreck_haul
  assert(def.eligible(u,hauler,o,o.source,clock),'berth hauler not eligible for the wreck')
  local t=copy(o)
  assert(def.prepare(u,hauler,t,o.source,clock) and t.phase=='pickup','wreck haul not prepared')
  o.owner,o.state=hauler.id,'reserved';hauler.task=t
  -- out at the wreck: clamped on after T.wreckClampTime (the offline twin)
  local ctx={u=u,r=hauler,clock=clock,game=game}
  local target=Actions.targets.wreck.resolve(ctx,{id=t.wreck,area=t.pieceArea})
  assert(target,'hauler cannot find the wreck')
  local op=Actions.operations.clamp
  assert(op.offline(ctx,target,1,{})=='running','wreck clamped on before the hauler had held alongside')
  local a={progress=0}
  assert(op.offline(ctx,target,T.wreckClampTime,a)=='done','wreck not clamped on')
  assert(not u.alifeWrecks[id],'hauled wreck still lying in space')
  local rec=hauler.ship.carried[t.berth]
  assert(rec and rec.wreck and rec.hull==small,'wreck not on the hauler\'s berth')
  -- at the yard: sold
  T.refurbishChance=refurbish and 1 or 0
  local before=#D.lots(u,t.target)
  local steel=require('src.stockpile').record(u,t.target)
  local pay=t.value
  assert(Tasks.arrive(u,hauler,t.target,clock,game),'wreck sale did not settle')
  T.refurbishChance=saved.chance
  assert(pay>0 and hauler.credits>=pay,'hauler not paid for the wreck: '..tostring(hauler.credits)..' of '..tostring(pay))
  assert(not hauler.ship.carried,'wreck still on the berth after the sale')
  u.npcs[hauler.id]=nil
  return #D.lots(u,t.target)-before,t.target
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
 -- a live husk in the loaded map is listed too, and clamps off the map
 local Ship=require('src.ship')
 local px,py=game.player.body:getPosition()
 local ship=Ship.new(game,{hull=small,x=px+30000,y=py})
 local husk=game:spawnHusk(ship,px+30000,py,0,0,0,0);ship.body:destroy()
 husk.origin={npc='test/live'}
 WH.refresh(u,clock,game)
 local found
 for _,o in pairs(Tasks.state(u).offers) do if o.kind=='wreck_haul' and o.wreck==husk.origin.wreckKey then found=o end end
 assert(found and found.pieceArea==game.fieldId,'a live wreck in the loaded map is not listed')
 local w=WH.find(u,clock,game,found.wreck,found.pieceArea)
 assert(w and w.entity==husk,'live wreck not found by its key')
 Tasks.state(u).offers[found.id]=nil;game:remove(husk)
 print('ok  wreck hauling: listed, kept from the shooters, clamped on, sold, refitted or scrapped')
end
