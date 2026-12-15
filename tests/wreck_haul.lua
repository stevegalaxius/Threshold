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
 local Fields=require('src.fields')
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
 -- a live husk in the loaded map is listed too, and clamps off the map
 local Ship=require('src.ship')
 local px,py=game.player.body:getPosition()
 local ship=Ship.new(game,{hull=small,x=px+30000,y=py})
 local husk=game:spawnHusk(ship,px+30000,py,0,0,0,0);ship.body:destroy()
 husk.origin={npc='test/live'}
 WH.tick(game)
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
 print('ok  whole wrecks: listed for salvage, hauled on a berth, sold, refitted or scrapped; left to carriers')
end
