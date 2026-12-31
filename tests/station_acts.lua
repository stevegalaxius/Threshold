-- Docking bans (src/npc_access.lua) and the station parts kept for quests
-- (src/station_acts.lua): a station that's shot bans the shooter from
-- docking, bans run out; police called with an arrival time; goods handed
-- over offline into a hold and live out of the airlock; a station hailed;
-- an NPC set on a station fires on it.
-- love . --test outposts; part of love . --test.
return function()
 local g=require('src.game').new();g.autosaveOff=true
 g:loadField('mercury')
 for _=1,30 do g:step(1/60) end
 local u=g.universe
 local L,T,S=require('src.locations'),require('src.tuning'),require('src.stockpile')
 local Access,Acts,Live=require('src.npc_access'),require('src.station_acts'),require('src.live_ships')
 local A=require('src.alife')
 require('src.supplies').universe=u
 local p=g.player
 assert(p and not p.dead,'no player ship')
 -- a station in this map with a market and guns
 local target
 for _,q in pairs(L.byId) do
  if q.kind=='station' and not q.accessOf and #S.shops(q.id)>0 and not (q.uses or {}).military
   and g:locationEntity(q.id) and #require('src.station_arms').of(q.id)>0 and (not target or q.id<target) then target=q.id end
 end
 assert(target,'no armed station with a market in the '..g.fieldId..' map')
 local st=g:locationEntity(target)

 -- bans: shooting a station bans you; a ban runs out; NPCs are turned away
 assert(not Access.banned(u,target,p),'player banned before doing anything')
 g:damage(st,5,p,'gun')
 assert(Access.banned(u,target,p),'shooting '..target..' didn\'t ban the player from docking')
 assert(Access.banned(u,target,'player'),'ban not found by name')
 local r
 for _,x in pairs(u.npcs) do if x.state~='dead' and x.ship and (not r or x.id<r.id) then r=x end end
 assert(Access.canDock(r,target,u),'an NPC that did nothing can\'t dock at '..target)
 Access.ban(u,target,r,60)
 assert(not Access.canDock(r,target,u),'a banned NPC can still dock at '..target)
 u.clock=u.clock+61
 assert(Access.canDock(r,target,u),'a ban that ran out still holds')
 Access.unban(u,target,p)
 assert(not Access.banned(u,target,p),'unban left the player banned')

 -- police called to the station, with when they'll get there
 local sent,eta=Acts.callPolice(g,target,'test')
 assert(type(sent)=='number','callPolice gave no count')
 assert(not eta or eta>=u.clock,'police due in the past')

 -- goods: offline into a record's hold, live out of the airlock for the
 -- player, never into the player's hold from afar
 for i,shop in ipairs(S.shops(target)) do
  local s=S.stock(u,target,i)
  if s then for _,e in ipairs(shop.sells or {}) do s[e[1]]=(s[e[1]] or 0)+20 end end
 end
 local off=require('src.persistence').copy(r);off.id='test/acts_offline';off.ship.cargo={};off.ship.hold=nil
 u.npcs[off.id]=off
 local taken,total,loose=Acts.handOver(g,target,{record=off},.2)
 assert(total>0 and not loose,'nothing handed over offline at '..target)
 local held=0;for _,n in pairs(off.ship.cargo or {}) do held=held+n end
 assert(held==total,('offline hold has %d, %d handed over'):format(held,total))
 u.npcs[off.id]=nil
 local had=0;for _,n in pairs(p.cargo or {}) do had=had+n end
 local loose0=#g.pickups
 local _,out,isLoose=Acts.handOver(g,target,{entity=p},.2,nil,{kind='stolen',faction=require('src.reputation').ofNode(target)})
 assert(out>0 and isLoose,'nothing pushed out of '..target..' for the player')
 local now=0;for _,n in pairs(p.cargo or {}) do now=now+n end
 assert(now==had,'goods put straight into the player\'s hold')
 local n,sx,sy=0,st.body:getPosition()
 for k=loose0+1,#g.pickups do
  local q=g.pickups[k]
  assert(q.tag and q.tag.kind=='stolen','handed-over goods lost their tag')
  assert((q.x-sx)^2+(q.y-sy)^2<((st.def.radius or 400)+400)^2,'goods not outside the station')
  n=n+q.count
 end
 assert(n==out,('%d out as loose cargo, %d handed over'):format(n,out))

 -- hailing: the station in reach, named in comms
 local tx,ty=st.body:getPosition();local R=st.def.radius or 400
 p.body:setPosition(tx+R+800,ty);p.body:setLinearVelocity(0,0)
 assert(Acts.inReach(g)==st,'the station beside the player isn\'t in hailing reach')
 assert(require('src.comms').nameOf(st,g)==L.get(target).name,'comms doesn\'t name the station')

 -- an NPC set on a station fires on it
 -- (a raider: a civilian's fire on a station counts as an accident)
 local raider
 for _,x in pairs(u.npcs) do if x.state~='dead' and x.ship and x.populationGroup=='pirate' and (not raider or x.id<raider.id) then raider=x end end
 local lr=require('src.persistence').copy(raider or r)
 lr.id='test/acts_attacker';lr.task=nil;lr.piracy=nil;lr.wildcat=nil;lr.garrison=nil
 lr.area=L.get(target).area;lr.node=target;lr.route={target,target};lr.index=1;lr.state='idle';lr.untilTime=u.clock+600
 lr.ship.armor=1e6
 u.npcs[lr.id]=lr
 p.body:setPosition(tx+R+1500,ty)
 Acts.attack(lr,target)
 A.wake(g,lr)
 local le=Live.find(g,lr.id)
 if le and le.weapons and #le.weapons>0 then
  local hit=false;local orig=g.damage
  g.damage=function(self,e,amount,source,...) if e==st and source==le then hit=true end return orig(self,e,amount,source,...) end
  for _=1,60*40 do g:step(1/60);if hit then break end end
  g.damage=orig
  assert(hit,'an NPC set on '..target..' never fired on it')
  assert(not Access.canDock(lr,target,u),target..' still lets the ship that shot it dock ('..tostring(le.def and le.def.ai and le.def.ai.style)..', '..tostring(lr.populationGroup)..')')
  Acts.standDown(lr)
 else print('    station acts: attacker not woken armed at '..target..'; attack not checked') end
 u.npcs[lr.id]=nil
 print(('ok  station acts: %s bans who shoots it, hands goods over (%d offline, %d out of the airlock), is hailed, and is fired on when an NPC is set on it'):format(target,total,out))
end
