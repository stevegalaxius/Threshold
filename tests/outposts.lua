-- Outpost traffic (Fields.outposts, docs/world/station-roles.md): settlers
-- homed at every outpost's station, a ship short of fuel out near an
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

 -- Settlers: one population target per outpost with a station, and a
 -- new one is homed there.
 local outposts={}
 for id in pairs(Fields.outposts) do if #L.stations(id)>0 then outposts[#outposts+1]=id end end
 table.sort(outposts)
 assert(#outposts>=20,'outposts with stations: '..#outposts)
 for _,id in ipairs(outposts) do assert(P.target(id,'settler')==T.outpostSettlers,'no settlers wanted at '..id) end
 local area
 for _,id in ipairs(outposts) do if away(id) and not Fields.outposts[id].cartel then area=id;break end end
 local r=assert(P.spawn(g,area,'settler'),'no settler spawned at '..area)
 local home=L.stations(area)[1]
 assert(r.populationGroup=='settler' and r.homeStation==home,'settler not homed at '..home..' ('..tostring(r.homeStation)..')')
 local found=false
 for _,x in ipairs(H.residents(u,home)) do if x==r then found=true end end
 assert(found,'settler not among '..home..'\'s residents')
 print(('ok  outposts: settlers wanted at %d outposts; one homed at %s'):format(#outposts,home))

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
 local target=W.raidTargets(inst.home)[1]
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
 local w=W.crew(u,inst.id)[1]
 assert(W.outpostRaid(g,w,target),'no raid on '..target)
 assert(w.task and w.task.kind=='outpost_raid' and not w.garrison,'raider not out on the raid')
 assert(run(w,3000,function() return w.task and w.task.kind=='wildcat_home' end),
  'raid never reached '..target..' ('..tostring(w.state)..', '..tostring(w.taskStatus)..')')
 local took=0;for _,k in pairs(w.stolenCargo or {}) do took=took+k end
 assert(took>0,'nothing taken at '..target)
 assert(stocked()==before-took,('stock %d -> %d, raider holds %d'):format(before,stocked(),took))
 assert(#require('src.simulation_history').recent(u,{kind='outpost_raid',node=target},1)==1,'raid not in the history')
 assert(w.wildcat.homing,'raider not heading home')
 print(('ok  outposts: wildcats of %s robbed %s of %d units'):format(inst.home,target,took))
end
