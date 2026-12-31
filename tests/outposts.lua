-- Outpost traffic (Fields.outposts, docs/world/station-roles.md): NPCs of
-- every planet living at its outposts, a ship short of fuel out near an
-- outpost refuelling there rather than flying back to its planet, and the
-- station guns (src/station_arms.lua): capped, slow, each station's own,
-- firing real rounds.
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

 -- Station guns (src/station_arms.lua).
 local Arms,E=require('src.station_arms'),require('src.encounters')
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
 print(('ok  outposts: station guns under %d dps; %s and %s share a design, not guns; magazines empty and refill'):format(T.stationDpsMax,differ[1],differ[2]))
end
