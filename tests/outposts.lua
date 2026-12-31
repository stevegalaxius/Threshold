-- Outpost traffic (Fields.outposts, docs/world/station-roles.md): NPCs of
-- every planet living at its outposts, a ship short of fuel out near an
-- outpost refuelling there rather than flying back to its planet, and a
-- wildcat robbing an outpost of its planet and taking the goods home.
-- love . --test outposts; part of love . --test.
return function()
 local g=require('src.game').new();g.autosaveOff=true
 g:loadField('mercury')
 for _=1,30 do g:step(1/60) end
 local u=g.universe
 local A,L,Fields,T=require('src.alife'),require('src.locations'),require('src.fields'),require('src.tuning')
 local P,H,U=require('src.population'),require('src.npc_home'),require('src.upkeep')
 local G,S,W=require('src.travelgraph'),require('src.stockpile'),require('src.wildcats')
 require('src.supplies').universe=u
 -- (offline, one record at a time, as the world runs it)
 local function run(r,seconds,done)
  local start=u.clock
  for clock=start,start+seconds,2 do
   u.clock=clock
   A.advance(r,clock,u,g)
   if done() then return true end
  end
 end
 local away=function(area) return Fields.systemOf(area)~='mercury' end

 -- Homes: any NPC of a planet can live at its outposts, a few to each
 -- (T.outpostHomes), and the world seeds them there on its own.
 local outposts={}
 for id in pairs(Fields.outposts) do if #L.stations(id)>0 then outposts[#outposts+1]=id end end
 table.sort(outposts)
 assert(#outposts>=20,'outposts with stations: '..#outposts)
 local lived,over=0,{}
 for _,id in ipairs(outposts) do
  local n=0
  for _,st in ipairs(L.stations(id)) do
   local list=H.residents(u,st);n=n+#list
   local uses=L.byId[st].uses or {}
   -- (a station of the kind a crew homes at anyway is no outpost home: no cap)
   if not (uses.trade or uses.mining or uses.pirateBase) and #list>math.max(T.outpostHomes,require('src.passengers').homes(st)) then
    local g={};for _,x in ipairs(list) do g[#g+1]=tostring(x.populationGroup)..'/'..tostring(x.home) end
    over[#over+1]=st..' ('..table.concat(g,' ')..')'
   end
   for _,x in ipairs(list) do assert(x.populationGroup~='patrol','police homed at outpost '..st) end
  end
  if n>0 then lived=lived+1 end
 end
 assert(#over==0,'outposts over their homes: '..table.concat(over,', '))
 assert(lived>=#outposts/2,('NPCs live at only %d of %d outposts'):format(lived,#outposts))
 -- a new hauler of a planet with a free outpost home takes it
 local area
 for _,id in ipairs(outposts) do
  local st=L.stations(id)[1]
  if away(id) and not Fields.outposts[id].cartel and #H.residents(u,st)<T.outpostHomes then area=id;break end
 end
 local home=area and L.stations(area)[1]
 if home then
  -- (the planet's other free outpost homes filled first, so this is the one)
  local planet=Fields.moons[area].parent
  local def=require('src.data').npcProfiles.hauler
  local r={id='test/outpost_home',home=planet,area=planet,populationGroup='hauler',homePurpose='trade',state='idle',
   node=Fields[planet].locations[1].id,ship={hull=def.hull,loadout={}}}
  local blocked={}
  for _,m in ipairs(Fields.moonsOf(planet)) do
   if Fields.moons[m].outpost and m~=area then for _,st in ipairs(L.stations(m)) do
    for k=#H.residents(u,st)+1,T.outpostHomes do
     local f={id='test/filler/'..st..k,state='idle',ship=r.ship,homeStation=st,homeDistributed=true};u.npcs[f.id]=f;blocked[#blocked+1]=f.id
    end
   end end
  end
  H.choose(u,r)
  for _,id in ipairs(blocked) do u.npcs[id]=nil end
  assert(r.homeStation==home,'new hauler of '..planet..' homed at '..tostring(r.homeStation)..', not the free outpost home at '..home)
 end
 print(('ok  outposts: NPCs live at %d of %d outposts%s'):format(lived,#outposts,home and ('; a new hauler took a home at '..home) or ''))

 -- Refuel: a node of a planet nearer one of its outposts than any of
 -- the planet's stations; a ship there low on fuel books the outpost.
 local Supplies=require('src.supplies')
 local pick
 for _,id in ipairs(outposts) do
  local planet=Fields.moons[id].parent
  if away(id) and Fields[planet] then
   local st=L.stations(id)[1]
   for _,place in ipairs(Fields[planet].locations or {}) do
    local d=Supplies.supports(st) and G.meshTime(place.id,st,u.clock,600)
    if d then
     local near=true
     for _,other in ipairs(L.stations(planet)) do
      local e=Supplies.supports(other) and G.meshTime(place.id,other,u.clock,600)
      if e and e<=d then near=false;break end
     end
     if near and (not pick or d<pick.d) then pick={node=place.id,station=st,planet=planet,d=d} end
    end
   end
  end
 end
 assert(pick,'no planet node is nearer an outpost than the planet\'s stations')
 local s=A.createTrader(g,pick.planet,u.nextNpcId+1)
 local Fuel=require('src.reactor_fuel')
 s.task,s.action,s.service,s.encounter=nil,nil,nil,nil
 s.state,s.area,s.node,s.route,s.index,s.untilTime='idle',pick.planet,pick.node,{pick.node,pick.node},1,u.clock+3600
 Fuel.withRecord(s,function(e,stats)
  e.cargo[Fuel.item()]=0;if e.hold then require('src.inventory.hold').take(e.hold,Fuel.item(),999);e.cargo=require('src.inventory.hold').totals(e.hold) end
  e.fuelCharge=stats.powerOut*T.reactorFuelReserveSeconds*T.npcFuelLow*.5
 end)
 s.fuelClock=u.clock;s.nextServiceAt=nil
 assert(Fuel.condition(s)=='low','test ship not low on fuel: '..tostring(Fuel.condition(s)))
 assert(U.plan(s,u.clock,nil,u),'no fuel stop planned')
 assert(s.service.station==L.canonical(pick.station),'fuel stop at '..tostring(s.service.station)..', not the outpost '..pick.station)
 -- (stocked, so the stop isn't waiting on a delivery)
 for i in ipairs(S.shops(pick.station)) do local st=S.stock(u,pick.station,i);if st and S.sells(pick.station,Fuel.item()) then st[Fuel.item()]=(st[Fuel.item()] or 0)+50 end end
 assert(run(s,pick.d*3+600,function() return s.state=='docked' and L.canonical(s.node)==L.canonical(pick.station) end),
  'never docked at '..pick.station..' for fuel ('..tostring(s.state)..' at '..tostring(s.node or s.route[s.index])..')')
 assert(run(s,600,function() return Fuel.condition(s)=='normal' end),'not refuelled at '..pick.station)
 print(('ok  outposts: ship low on fuel at %s refuelled at %s'):format(pick.node,pick.station))

 -- Raid: a wildcat crew of a planet with a station to rob flies there,
 -- takes goods off its shelves and heads home with them.
 local Sites=require('src.sites')
 local inst
 for _,h in ipairs(Sites.homes()) do
  if away(h) and #W.raidTargets(h)>0 and Sites.freeHideout(u,h) then inst=Sites.spawn(u,'wildcat_hideout',{home=h});if inst then break end end
 end
 assert(inst,'no wildcat site on a planet with an outpost to rob')
 local w=W.crew(u,inst.id)[1]
 local Shake=require('src.shakedown')
 -- the softest outpost there: the one that would hand over the most
 local target,share
 for _,x in ipairs(W.raidTargets(inst.home)) do
  local a,sh=Shake.answer(u,x,{record=w})
  if a=='pay' and (not share or sh>share) then target,share=x,sh end
 end
 assert(target,'no outpost of '..inst.home..' would pay a wildcat')
 for _,x in ipairs(W.raidTargets(inst.home)) do
  local p=L.byId[x];assert(not (p.uses or {}).military and not (p.uses or {}).pirateBase,'raid target '..x..' is a military post or haven')
 end
 -- something on the shelves to take
 local function stocked()
  local n=0
  for i in ipairs(S.shops(target)) do for id,k in pairs(S.stock(u,target,i) or {}) do if not require('src.data').items[id].shot then n=n+k end end end
  return n
 end
 for i,shop in ipairs(S.shops(target)) do
  local st=S.stock(u,target,i)
  if st then for _,e in ipairs(shop.sells or {}) do st[e[1]]=(st[e[1]] or 0)+20 end end
 end
 local before=stocked()
 assert(before>0,target..' has nothing on its shelves')
 assert(W.outpostRaid(g,w,target),'no raid on '..target)
 assert(w.task and w.task.kind=='outpost_raid' and not w.garrison,'raider not out on the raid')
 assert(run(w,3000,function() return w.task and w.task.kind=='wildcat_home' end),
  'raid never reached '..target..' ('..tostring(w.state)..', '..tostring(w.taskStatus)..')')
 local took=0;for _,k in pairs(w.stolenCargo or {}) do took=took+k end
 assert(took>0,'nothing taken at '..target)
 assert(stocked()==before-took,('stock %d -> %d, raider holds %d'):format(before,stocked(),took))
 assert(#require('src.simulation_history').recent(u,{kind='shakedown',node=target},1)==1,'raid not in the history')
 assert(w.wildcat.homing,'raider not heading home')
 assert(not require('src.npc_access').canDock(w,target,u),'the wildcat can still dock at '..target..' after shaking it down')
 print(('ok  outposts: wildcats of %s robbed %s of %d units'):format(inst.home,target,took))

 -- The player's shakedown: the same rule. A station that pays pushes its
 -- tribute out as loose cargo for the player to pick up (nothing lands in
 -- the hold by itself), the player gets heat there and loses standing,
 -- and the police are called; a military post refuses. Both through the comms
 -- script the player gets by hailing a station.
 local Comms,Rep=require('src.comms'),require('src.reputation')
 local p=g.player
 assert(p and not p.dead,'no player ship')
 -- (the softest station for the player's guns: it may not be the wildcats')
 local best
 for _,place in pairs(L.byId) do
  if place.kind=='station' and not place.accessOf and #S.shops(place.id)>0 and g:locationEntity(place.id) then
   local a,sh=Shake.answer(u,place.id,{entity=p})
   if a=='pay' and (not best or sh>best or sh==best and place.id<target) then target,best=place.id,sh end
  end
 end
 assert(best,'no station in the '..g.fieldId..' map would pay the player')
 u.shakedowns[target]=nil
 assert(Shake.can(u,target,{entity=p}),'player can\'t shake down '..target)
 for i,shop in ipairs(S.shops(target)) do
  local st=S.stock(u,target,i)
  if st then for _,e in ipairs(shop.sells or {}) do st[e[1]]=(st[e[1]] or 0)+20 end end
 end
 local owner=Rep.ofNode(target);local standing=Rep.standing(u,owner)
 local had=0;for _,n in pairs(p.cargo or {}) do had=had+n end
 local st=g:locationEntity(target)
 local loose0=#g.pickups
 local ch=Comms.open(g,'shakedown',st,p,{station=target,quiet=true})
 Comms.choose(ch,1)
 -- an unarmed station gives in (or plays for time while its police come)
 assert(ch.node=='givingIn' or ch.node=='stall' or ch.node=='counter','demand at '..target..' went to '..tostring(ch.node))
 local so=ch.v.so
 assert(so and Shake.standoff(u,target)==so,'no standoff at '..target)
 assert(so.police>0 or not u.squads,'no police called to '..target)
 if ch.node~='givingIn' then
  -- fire on it: the pressure makes it give in, unless its police are here
  Shake.hit(g,target,p,T.shakedownPressure*3)
  Comms.update(g)
 end
 assert(ch.node=='givingIn','pressed station '..target..' still at '..tostring(ch.node)..' ('..tostring(so.stance)..')')
 Comms.choose(ch,1)
 assert(ch.node=='paid','shakedown of '..target..' went to '..tostring(ch.node))
 local now=0;for _,n in pairs(p.cargo or {}) do now=now+n end
 assert(now==had,('player hold %d -> %d: goods put straight in the hold'):format(had,now))
 local out,sx,sy=0,st.body:getPosition()
 for k=loose0+1,#g.pickups do
  local q=g.pickups[k]
  assert(q.tag and q.tag.kind=='stolen','tribute not tagged stolen')
  assert((q.x-sx)^2+(q.y-sy)^2<((st.def.radius or 400)+400)^2,'tribute not outside the station')
  out=out+q.count
 end
 assert(out>0 and out==ch.v.total,('%d units out as loose cargo, station said %s'):format(out,tostring(ch.v.total)))
 assert(Rep.heat(u,target)>0,'no heat on the player at '..target)
 assert(not owner or Rep.standing(u,owner)<standing,'no standing lost with '..tostring(owner))
 assert(not Shake.can(u,target,{entity=p}),'shaken down twice in a row')
 assert(Shake.barred(u,target,p),target..' still lets the player dock after the shakedown')
 local post
 for id,m in pairs(Fields.moons) do
  if m.outpost then for _,x in ipairs(L.stations(id)) do if (L.byId[x].uses or {}).military then post=x end end end
  if post then break end
 end
 assert(post,'no military outpost')
 ch=Comms.open(g,'shakedown',{kind='station',locationId=post},p,{station=post,quiet=true})
 Comms.choose(ch,1)
 assert(ch.node=='refused','military post '..post..' went to '..tostring(ch.node))
 -- a station armed to the teeth that isn't a military post refuses too,
 -- and calls the police just the same
 local Arms,E=require('src.station_arms'),require('src.encounters')
 local strong
 for _,place in pairs(L.byId) do
  if place.kind=='station' and not place.accessOf and not (place.uses or {}).military and Shake.answer(u,place.id,{entity=p})=='refuse' then
   if not strong or place.id<strong then strong=place.id end
  end
 end
 assert(strong,'no civilian station outguns the player')
 ch=Comms.open(g,'shakedown',{kind='station',locationId=strong},p,{station=strong,quiet=true})
 Comms.choose(ch,1)
 assert(ch.node=='refused','well-armed '..strong..' went to '..tostring(ch.node))
 assert(#require('src.simulation_history').recent(u,{kind='shakedown',node=strong},1)==1,'refusal not in the history')
 -- guns are each station's own: two stations of one design armed differently
 local byLayout,differ={},nil
 for _,place in pairs(L.byId) do
  if place.kind=='station' and not place.accessOf and place.layout then
   local other=byLayout[place.layout]
   if other and (#Arms.of(other)~=#Arms.of(place.id) or E.stationDps(other)~=E.stationDps(place.id)) then differ={other,place.id};break end
   byLayout[place.layout]=place.id
  end
 end
 assert(differ,'every station of a design is armed the same')
 -- the guns fire real rounds: offline fire empties the magazine, an
 -- empty gun counts for nothing, and the refill takes rounds off the
 -- station's own shelves (or asks for them when there are none)
 local gunned
 for _,place in pairs(L.byId) do
  if place.kind=='station' and not place.accessOf and next(Arms.wants(place.id)) and (not gunned or place.id<gunned) then gunned=place.id end
 end
 assert(gunned,'no station has a gun that fires rounds')
 local mag=Arms.magazine(u,gunned)
 local full=E.stationDps(gunned,u)
 assert(full>0,'armed station '..gunned..' has no dps')
 -- (the cap: no station out of line, and its turrets slow enough to outrun)
 for id,p in pairs(L.byId) do if p.kind=='station' then
  assert(Arms.dps(id)<=T.stationDpsMax,id..' has '..Arms.dps(id)..' dps, over the cap')
  for _,g in ipairs(Arms.of(id)) do assert(g.turn<=T.stationTurretTurn,id..' turns its turrets too fast') end
 end end
 for _=1,1000 do Arms.spend(u,gunned,10) end
 for a,n in pairs(mag) do assert(n==0,'magazine of '..gunned..' still holds '..n..' '..a) end
 assert(E.stationDps(gunned,u)<full,'empty guns still count at '..gunned)
 local Econ=require('src.economy')
 local item=next(Arms.wants(gunned))
 local before=Econ.rate(u,gunned,item)
 Arms.refill(u,gunned)
 assert(Econ.rate(u,gunned,item)>before,'an empty magazine at '..gunned..' asked nobody for '..item)
 -- the standoff itself: a station armed but weaker than the player
 -- offers a cut, fire on it grows the cut until it gives in; one whose
 -- police will get there before the deadline stalls, and at the deadline
 -- that is a refusal; backing off still leaves heat
 local mid
 for _,place in pairs(L.byId) do
  if place.kind=='station' and not place.accessOf and not (place.uses or {}).military and #S.shops(place.id)>0 then
   local d=E.stationDps(place.id,u)
   if d>0 and d<Shake.firepower({entity=p})*T.shakedownStandFirm and (not mid or place.id<mid) then mid=place.id end
  end
 end
 assert(mid,'no station armed but weaker than the player')
 u.shakedowns[mid]=nil
 local s1=assert(Shake.open(g,mid,{entity=p}),'no standoff at '..mid)
 s1.policeAt=nil;s1.stance,s1.offer=Shake.weigh(g,s1,{entity=p})
 assert(s1.stance=='counter' and s1.offer>0 and s1.offer<s1.share,('%s: %s, offer %.2f of %.2f'):format(mid,s1.stance,s1.offer,s1.share))
 local first=s1.offer
 Shake.hit(g,mid,p,T.shakedownPressure*.1)
 assert(s1.stance=='pay' or s1.offer>first,'fire on '..mid..' didn\'t grow its offer')
 Shake.hit(g,mid,p,T.shakedownPressure*3)
 assert(s1.stance=='pay','pressed '..mid..' never gave in ('..s1.stance..')')
 Shake.backOff(g,s1)
 assert(s1.closed and s1.outcome=='backed off' and Rep.heat(u,mid)>0,'backing off left no mark at '..mid)
 u.shakedowns[mid]=nil
 local s2=assert(Shake.open(g,mid,{entity=p}))
 s2.policeAt=u.clock+T.shakedownWindow*.5;s2.stance=Shake.weigh(g,s2,{entity=p})
 assert(s2.stance=='stall','with police coming, '..mid..' is at '..s2.stance)
 u.clock=s2.deadline+1;Shake.update(g)
 assert(s2.closed and s2.outcome=='refused','a stall at the deadline ended '..tostring(s2.outcome))
 -- live: an NPC demander presses a station by flying at it and firing
 -- (src/security.lua S.target), and the station's own guns answer
 local Live=require('src.live_ships')
 local lr=require('src.persistence').copy(w)
 lr.id='test/live_wildcat';lr.wildcat=nil;lr.garrison=nil;lr.task=nil;lr.piracy=nil;lr.shakedown=nil;lr.shakedownDone=nil
 -- (an armed station in this map that won't simply give in: it counters,
 -- and the demander, wanting it all, presses)
 local place
 for _,q in pairs(L.byId) do
  if q.kind=='station' and not q.accessOf and not (q.uses or {}).military and g:locationEntity(q.id) and E.stationDps(q.id,u)>0 and (not place or q.id<place) then place=q.id end
 end
 local saved={T.shakedownStandFirm,T.shakedownTakeCut}
 T.shakedownStandFirm,T.shakedownTakeCut=1e6,2
 -- (no police in the way: this is about the fire)
 local savedPolice=Shake.policeAt;Shake.policeAt=function() return false end
 local lx,ly=L.position(place,u.clock)
 lr.area=L.get(place).area;lr.node=place;lr.route={place,place};lr.index=1;lr.state='idle';lr.untilTime=u.clock+600
 lr.ship.armor=1e6
 u.npcs[lr.id]=lr
 u.shakedowns[place]=nil
 -- (the player beside the station, so the ship stays awake there)
 local pst=place and g:locationEntity(place)
 if pst then
  local tx,ty=pst.body:getPosition();local R=(pst.def.radius or 400)
  p.body:setPosition(tx+R+1500,ty);p.body:setLinearVelocity(0,0)
 end
 A.wake(g,lr)
 local le=place and Live.find(g,lr.id)
 if le then
  local s3=assert(Shake.open(g,place,{record=lr}))
  s3.policeAt=nil
  local Sec=require('src.security');local calls=0;local orig=Sec.target
  Sec.target=function(gg,ee) if ee==le then calls=calls+1 end return orig(gg,ee) end
  local thinks=0;local AIm=require('src.ai');local ot=AIm.think
  AIm.think=function(gg,ee,dt) if ee==le then thinks=thinks+1 end return ot(gg,ee,dt) end
  for _=1,60*40 do g:step(1/60);if s3.closed or s3.pressure>0 then break end end
  Sec.target=orig;AIm.think=ot
  assert(s3.pressure>0,'live demander never fired on '..place..' ('..tostring(le.combatTarget and le.combatTarget.kind)..')')
  print(('ok  outposts: a live NPC pressed %s with fire (pressure %.2f, %s)'):format(place,s3.pressure,s3.closed and s3.outcome or s3.stance))
  if not s3.closed then Shake.backOff(g,s3) end
 else print('    outposts: live demander not woken at '..place..'; live pressing not checked') end
 u.npcs[lr.id]=nil
 T.shakedownStandFirm,T.shakedownTakeCut=saved[1],saved[2]
 Shake.policeAt=savedPolice
 print(('ok  outposts: the player shook down %s; %s (military) and %s (%.0f dps) refused; %s and %s share a design, not guns'):format(target,post,strong,E.stationDps(strong),differ[1],differ[2]))
end
