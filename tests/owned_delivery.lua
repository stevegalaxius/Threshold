-- Delivering a ship you (or an NPC) already own (src/ship_delivery.lua,
-- owned ships): ordered from the hangar, collected, parked at the far
-- end; called off with the fee back; paid at resale value if the hauler
-- is lost with it; an NPC's spare sent to its new home.
return function()
 local SD,Tasks=require('src.ship_delivery'),require('src.tasks')
 local Stock,Parking=require('src.stockpile'),require('src.dealer_parking')
 local Game=require('src.game')
 local copy=require('src.persistence').copy
 local source,target='station:belt_2','station:ring_1'
 local u={clock=0,npcs={},stations={},dealers={},credits=1e6}
 local def=Tasks.definitions.ship_delivery
 local function stored()
  local h=Stock.record(u,source)
  h.hangar=h.hangar or {}
  local rec={hull='mack_mustang',loadout=copy(require('src.data').hulls.mack_mustang.loadout),armor=50,cargo={}}
  h.hangar[#h.hangar+1]=rec
  return rec
 end
 local function assign(o,id)
  local carrier={id=id,state='idle',ship={hull='mack_longhorn_carrier',carried={}}}
  local task=copy(o)
  if def.prepare(u,carrier,task,source,u.clock) then
   u.npcs[id]=carrier;carrier.task=task
   o.owner,o.state=id,'reserved'
  end
  return carrier
 end

 -- ordered: the fee only, the ship stays parked and marked
 local rec=stored()
 local order=assert(SD.orderOwned(u,source,rec,target))
 assert(order.fee>0 and u.credits==1e6-order.fee and rec.deliveryOrder==order.id and SD.orderOf(u,rec),'owned order did not charge the fee or mark the ship')
 assert(#Parking.claims(u,target)==1,'owned order did not claim parking at the far end')
 assert(not SD.orderOwned(u,source,rec,target),'one ship ordered twice')
 -- called off: fee back, unmarked
 assert(SD.cancelPlayer(u,order.id))
 assert(u.credits==1e6 and not rec.deliveryOrder and #Parking.claims(u,target)==0,'cancelled owned order kept the fee, mark or parking')

 -- collected and parked as yours at the far end
 order=assert(SD.orderOwned(u,source,rec,target))
 local offer=Tasks.state(u).offers[order.id]
 local a=assign(offer,'npc/owned-hauler')
 assert(a.task and offer.loaded and order.status=='in transit','hauler did not load the owned ship')
 assert(#(Stock.record(u,source).hangar)==0,'loaded ship still parked at the source')
 assert(Tasks.arrive(u,a,target,u.clock),'hauler could not unload the owned ship')
 local there=Stock.record(u,target).hangar
 assert(there and there[1] and there[1].hull=='mack_mustang' and not there[1].ownedDelivery and not there[1].delivery,'owned ship not parked at the far end')
 assert(order.status=='delivered' and there[1].lease and there[1].lease.landlord==target,'delivered owned ship kept its old lease')

 -- ordered from somewhere else: the ship is called to where you are
 local far=stored()
 local list=SD.ownedElsewhere(u,target,u.clock)
 assert(#list==1 and list[1].rec==far and list[1].source==source,'stored ship elsewhere not offered to bring here')
 local called=assert(SD.orderOwned(u,source,far,target))
 assert(far.deliveryOrder==called.id and #SD.ownedElsewhere(u,target,u.clock)==0,'called ship still offered')
 assert(SD.cancelPlayer(u,called.id))
 table.remove(Stock.record(u,source).hangar)

 -- lost with the hauler: resale value and the fee back, no more
 local rec2=stored()
 local before=u.credits
 local order2=assert(SD.orderOwned(u,source,rec2,target))
 local b=assign(Tasks.state(u).offers[order2.id],'npc/owned-lost')
 assert(b.task and order2.status=='in transit')
 b.state='dead'
 Tasks.release(u,b,'dead',u.clock)
 local value=Game.shipSellPrice(rec2)
 assert(order2.status=='lost' and u.credits==before+value,'lost owned ship not paid at resale value')
 assert(not Tasks.state(u).offers[order2.id] and #Parking.claims(u,target)==0,'lost owned delivery stayed on the board')

 -- an NPC's spare sent home on a hauler
 local A=require('src.npc_assets')
 local owner={id='npc/spare-owner',name='Owner',state='idle',credits=1e6,ship={hull='mack_longhorn_carrier'}}
 u.npcs[owner.id]=owner
 local tenant=assert(A.park(u,owner,source,{hull='mack_mustang',loadout={},cargo={}}))
 A.rehome(u,owner,target)
 local npcOffer
 for _,o in pairs(Tasks.state(u).offers) do if o.owned and o.npcOwner==owner.id then npcOffer=o end end
 assert(npcOffer and tenant.deliveryOrder==npcOffer.id and owner.credits<1e6,'rehome did not send the spare on a hauler')
 local c=assign(npcOffer,'npc/spare-hauler')
 assert(c.task and #A.shipsAt(u,owner,source)==0,'hauler did not take the spare')
 assert(Tasks.arrive(u,c,target,u.clock),'spare not unloaded at the new home')
 assert(#A.shipsAt(u,owner,target)==1,'spare not parked at the new home')
 print('ok  owned ship delivery: order, cancel, carry, loss and an NPC spare')
end
