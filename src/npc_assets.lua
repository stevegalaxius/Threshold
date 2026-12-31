--[[
	NPC property: the hulls an A-Life record owns besides the one it flies.

	A parked NPC hull is a tenant of a station: a record in the station's
	u.stations[key].tenants list, parked in a hangar bay or on a mooring
	like any ship there (it takes real room: Game:stationRoster and the
	offline dealer_parking plan count it), drawn where it sits, and paying
	berth rent out of its owner's wallet (src/berth_rent.lua). It is not in
	the player's hangar list. A tenant record:

	  { hull, loadout, color, bay, mooring, lease,   -- as any parked ship
	    owner = npc id, ownerName, asset = n,        -- whose, and which one
	    ship = the NPC ship table it was flown as }

	The record keeps the ledger, r.assets = { ships = { { key, asset, hull } } },
	so the owner knows where its things are without scanning every station.
	(Bases and storage join it with NPC forward bases.)

	What NPCs do with them:
	  * buy a spare for other work: a captain with savings, docked at a
	    lot that has a hull able to do work its own ship can't (a drill,
	    guns, a hold, cabins, ship berths), buys it and parks it there.
	  * swap: a ship that has found no work for a while, docked where it
	    keeps a spare that opens work the board has, flies the spare and
	    parks the other in its place. Swaps cross roles: a hauler with a
	    mining hull parked at home mines when there's no freight.
	  * when the owner dies or can't pay the rent, the hull goes up for
	    sale on that station's lot (Rent.tick), like an impounded ship.
]]
local data=require('src.data')
local T=require('src.tuning')
local copy=require('src.persistence').copy
local A={}

local function stationRecord(u,key) return require('src.stockpile').record(u,key) end
function A.tenants(u,key)
 local rec=stationRecord(u,key)
 rec.tenants=rec.tenants or {}
 return rec.tenants
end
function A.ledger(r)
 r.assets=r.assets or {}
 r.assets.ships=r.assets.ships or {}
 return r.assets
end
-- r's parked hulls: a list of { key, rec } (rec the tenant record).
function A.ships(u,r)
 local out={}
 for _,entry in ipairs(r.assets and r.assets.ships or {}) do
  for _,rec in ipairs(A.tenants(u,entry.key)) do
   if rec.owner==r.id and rec.asset==entry.asset then out[#out+1]={key=entry.key,rec=rec};break end
  end
 end
 return out
end
function A.shipsAt(u,r,key)
 local out={}
 for _,s in ipairs(A.ships(u,r)) do if s.key==key then out[#out+1]=s.rec end end
 return out
end

-- r's home moved: the spares it kept at stations go with it,
-- parked at the new home where they fit (at a base they stay put); one
-- that doesn't fit, or with no home to go to, is sold.
function A.rehome(u,r,to)
 -- (A.forfeit: the sale less rent owed, never left where its owner can't
 -- dock or swap)
 for _,s in ipairs(A.ships(u,r)) do
  if s.key~=to and not s.key:match('^sat:') and not s.rec.deliveryOrder then
   local L=require('src.locations')
   -- a hauler takes it there when one can (src/ship_delivery.lua);
   -- moved straight over, or sold, only when none can
   local SD=require('src.ship_delivery')
   if not (to and SD.orderNpcSpare(u,r,s.key,s.rec,to)) then
    local fits=to and L.byId[to] and L.byId[to].kind=='station' and L.canonical(to)==to
     and require('src.dealer_parking').plan(u,to,s.rec.hull,1,nil,true)[1]
    if fits then A.park(u,r,to,A.unpark(u,r,s.key,s.rec))
    else A.forfeit(u,s.key,s.rec,'rehomed') end
   end
  end
 end
end
-- Park ship (an NPC ship table) at station key for r. Returns the tenant
-- record, or nil when there's no room for it there.
local function baseOf(u,key)
 return key:sub(1,4)=='sat:' and require('src.satellites').get(u,key:sub(5)) or nil
end
function A.park(u,r,key,ship)
 local hull=data.hulls[ship.hull];if not hull then return end
 local L=require('src.locations')
 local spot
 local base=baseOf(u,key)
 if base then
  -- the owner's own base: on a free mooring it fits, no rent
  if base.lost or base.owner~=r.id then return end
  local berth=require('src.satellites').freeMooring(base,A.tenants(u,key),ship.hull)
  if not berth then return end
  spot={fobBerth=berth}
 else
  if not (L.byId[key] and L.byId[key].kind=='station') or L.canonical(key)~=key then return end
  spot=require('src.dealer_parking').plan(u,key,ship.hull,1,nil,true)[1]
  if not spot then return end
 end
 local ledger=A.ledger(r)
 ledger.seq=(ledger.seq or 0)+1
 local rec={hull=ship.hull,loadout=copy(ship.loadout),color=copy(ship.color),paint=ship.paint,armor=ship.armor,
  bay=spot.bay,mooring=spot.mooring,fobBerth=spot.fobBerth,owner=r.id,ownerName=r.name or r.label,asset=ledger.seq,ship=copy(ship)}
 local list=A.tenants(u,key)
 list[#list+1]=rec
 ledger.ships[#ledger.ships+1]={key=key,asset=rec.asset,hull=rec.hull}
 if not base then require('src.berth_rent').lease(u,key,rec) end
 return rec
end
-- Take tenant rec off station key (and r's ledger). Returns its ship table.
function A.unpark(u,r,key,rec)
 local list=A.tenants(u,key)
 for i=#list,1,-1 do if list[i]==rec then table.remove(list,i) end end
 local ships=r and r.assets and r.assets.ships or {}
 for i=#ships,1,-1 do if ships[i].key==key and ships[i].asset==rec.asset then table.remove(ships,i) end end
 return rec.ship
end
-- A tenant whose owner is gone, or who can't pay: the station sells it.
function A.forfeit(u,key,rec,why)
 local r=u.npcs and u.npcs[rec.owner]
 A.unpark(u,r,key,rec)
 local credit=0
 if require('src.dealers').resell(u,key,{hull=rec.hull,loadout=rec.loadout,armor=rec.armor,color=rec.color}) then
  credit=math.max(0,require('src.game').shipSellPrice(rec)-require('src.berth_rent').owed(rec))
 end
 if r and r.state~='dead' and r.state~='escaped' then r.credits=(r.credits or 0)+credit end
 require('src.simulation_history').note(u,'npc_hull_forfeit',u.clock,require('src.locations').get(key).area,{rec.owner},{hull=rec.hull,why=why},key)
end
-- Whether an owner still holds its property.
function A.owns(u,rec)
 local r=u.npcs and u.npcs[rec.owner]
 return r and r.state~='dead' and r.state~='escaped' and r or nil
end

-- Work ------------------------------------------------------------------------

local function capabilitiesOf(ship)
 return require('src.npc_access').capabilities({ship=ship})
end
-- How much of r's work the board has open for a ship: the sum of r's work
-- weights over the kinds it has an open offer it could take. (A ship-sized
-- look at the board, not a choice: Tasks.choose still picks the job.)
function A.workFor(u,r,ship,clock)
 local Tasks,Access,Work=require('src.tasks'),require('src.npc_access'),require('src.work_preferences')
 local saved=r.ship;r.ship=ship
 local caps=capabilitiesOf(ship)
 local seen,score={},0
 for _,o in pairs(Tasks.state(u).offers) do
  local kind=o.kind
  if kind and not seen[kind] and o.state=='available' and Tasks.npcMayClaim(u,o,clock) then
   local def=Tasks.definitions[kind]
   local w=Work.weight(r,kind) or 0
   if def and w>0 and Access.eligible(r,def,caps) and Access.eligible(r,o,caps,u) then seen[kind]=true;score=score+w end
  end
 end
 r.ship=saved
 return score
end
-- What r's ship can do that `other` can't (a capability name), or nil.
local function opens(ship,other)
 local a,b=capabilitiesOf(ship),capabilitiesOf(other)
 for name,v in pairs(a) do if v and not b[name] then return name end end
end

-- Swap r into its spare rec parked at key; its ship parks in the spare's
-- place. Its cargo moves across, so a spare that can't hold it all isn't
-- flown. Returns true when swapped.
function A.swap(u,r,key,rec,clock)
 local Refit=require('src.npc_refit')
 local spare=rec.ship
 -- (one waiting for a hauler to take it home stays put)
 if rec.deliveryOrder then return false end
 local hull=data.hulls[spare.hull];if not hull then return false end
 local hold=Refit.moveHold(r,hull,spare.loadout)
 if not hold then return false end
 local old=r.ship
 A.unpark(u,r,key,rec)
 -- the ship you came in takes the room the spare leaves (its cargo
 -- moves across once it has a place)
 local parked={}
 for k,v in pairs(old) do parked[k]=v end
 parked.hold,parked.cargo,parked.carried=nil,{},nil
 r.ship=spare
 -- (a clone bay's courtesy shuttle isn't the pilot's to keep: it goes back
 -- to the bay, src/clones.lua)
 if not old.issuedBy and not A.park(u,r,key,parked) then
  -- no room after all: undo
  r.ship=old
  local list=A.tenants(u,key);list[#list+1]=rec
  local ledger=A.ledger(r);ledger.ships[#ledger.ships+1]={key=key,asset=rec.asset,hull=rec.hull}
  return false
 end
 local Hold=require('src.inventory.hold')
 if old.hold then spare.hold=Hold.serialize(hold) else spare.hold=nil end
 spare.cargo=Hold.totals(hold)
 r.lastHullSwap={from=old.hull,to=spare.hull,at=key,clock=clock}
 r.stuckSince=nil
 require('src.simulation_history').note(u,'npc_hull_swap',clock,r.area,{r.id},r.lastHullSwap,key)
 return true
end

-- Buy a spare off this station's lot: a hull that can do work r's own
-- ship can't, that r has work for, within its savings. Returns the tenant.
function A.buySpare(u,r,key,clock)
 if #(r.assets and r.assets.ships or {})+A.pendingDeliveries(u,r)>=T.npcSpareHulls then return end
 local budget=(r.credits or 0)-T.npcSpareReserve
 if budget<=0 then return end
 local D=require('src.dealers');local def=D.def(key)
 if not def or def.service then return end
 local Refit=require('src.npc_refit')
 local best,bestScore
 for _,lot in ipairs(D.lots(u,key)) do
  if not lot.playerOrder and not lot.soldTo and lot.price<=budget and data.hulls[lot.hull] then
   local ship=D.ship(lot)
   local s=require('src.stats').compute(data.hulls[lot.hull],lot.loadout)
   if s.thrust>0 and s.powerOut>0 and opens(ship,r.ship) then
    local score=A.workFor(u,r,ship,clock)
    if score>0 and (not best or score>bestScore or score==bestScore and lot.price<best.price) then best,bestScore=lot,score end
   end
  end
 end
 if not best then return end
 local ship=D.ship(best);ship.armor=best.armor
 -- an independent captain has it flown out to its base by a ship hauler
 -- (src/ship_delivery.lua SD.orderNpc); the rest park it here at home
 local base=A.base(u,r)
 if base then
  local order=require('src.ship_delivery').orderNpc(u,r,key,best,base.id)
  if order then
   require('src.simulation_history').note(u,'npc_hull_bought',clock,r.area,{r.id},{hull=best.hull,price=best.price,to=base.id},key)
  end
  return order
 end
 -- away from home: a hauler brings it to the home station; if none can
 -- (no carrier fits, no route, no parking there) it parks here instead
 local L=require('src.locations')
 local home=r.homeStation and L.canonical(r.homeStation)
 if home and home~=key and L.byId[home] and L.byId[home].kind=='station' then
  local order=require('src.ship_delivery').orderNpc(u,r,key,best,nil,home)
  if order then
   require('src.simulation_history').note(u,'npc_hull_bought',clock,r.area,{r.id},{hull=best.hull,price=best.price,to=home},key)
   return order
  end
 end
 local rec=A.park(u,r,key,ship)
 if not rec then return end
 D.take(u,key,best.id)
 r.credits=r.credits-best.price;r.shipSpent=(r.shipSpent or 0)+best.price
 require('src.accounts').receive(u,key,best.price,'sold','ship:'..best.hull)
 require('src.simulation_history').note(u,'npc_hull_bought',clock,r.area,{r.id},{hull=best.hull,price=best.price},key)
 return rec
end

-- At a station, between jobs (from N.decide): swap into a spare kept here
-- when it opens work the ship can't do, or buy one. Returns true when the
-- ship changed (online, its live ship is replaced: the caller stops).
function A.consider(ctx)
 local u,r,clock=ctx.u,ctx.r,ctx.clock
 if r.task or (r.agenda and #r.agenda>0) or r.squad or r.wildcat or r.service or not r.ship then return false end
 if r.ship.carried and next(r.ship.carried) then return false end
 if A.baseVisit(ctx) then return true end
 local L=require('src.locations')
 local key=ctx.node and L.canonical(ctx.node)
 if not (key and L.byId[key] and L.byId[key].kind=='station') then return false end
 local independent=A.independent(r)
 -- (a captain that isn't independent keeps its spares at home, and swaps
 -- there; an independent one keeps them at its base, A.baseVisit)
 if not independent and require('src.npc_home').get(r,u)~=key then return false end
 if (r.assetCheckAt or 0)>clock then return false end
 r.assetCheckAt=clock+T.npcAssetCheck
 if independent and not A.base(u,r) then
  if (r.credits or 0)>=T.npcBaseSavings then
   local route=A.planBase(ctx)
   if route then return require('src.npc').go(r,route,clock,ctx) end
  end
  return false
 end
 local idle=r.stuckSince and clock-r.stuckSince>=T.npcSwapIdle
 local changed=false
 if idle and not independent then
  local spares=A.shipsAt(u,r,key)
  if #spares>0 then
   local now=A.workFor(u,r,r.ship,clock)
   local pick,score
   for _,rec in ipairs(spares) do
    local s=A.workFor(u,r,rec.ship,clock)
    if s>now and (not pick or s>score) then pick,score=rec,s end
   end
   if pick then changed=A.swap(u,r,key,pick,clock) end
  end
 end
 if not changed and (r.credits or 0)>T.npcSpareSavings and love.math.random()<T.npcSpareChance then
  A.buySpare(u,r,key,clock)
 end
 if changed and ctx.e and ctx.game then
  -- the live ship is the old hull: wake the record in its new one
  local game,e=ctx.game,ctx.e
  if r.docking then r.docking.mooring=nil end
  game:remove(e,true)
  require('src.alife').wake(game,r)
 end
 return changed
end

-- Forward bases ----------------------------------------------------------------
--
-- An independent captain (personality independence >= T.npcBaseIndependence)
-- keeps its property at a forward base of its own rather than a station
-- hangar: a satellite record of kind "fob" with owner = its id, held off a
-- node of its field (r.anchor, r.ox, r.oy: Sat.slotPoint), with the same
-- locker and moorings a player's has (its spares are tenants of station
-- key "sat:<id>", on rec.fobBerth). Areas cap how many NPC bases they hold
-- (T.npcBaseCaps): few in civilized space, many out past it. Some are up
-- at game start (A.seedBases); after that a captain with the savings buys
-- a kit and puts one up where it's working (A.buyBase). Its owner pays to
-- keep it fuelled (A.baseUpkeep); a base whose owner is gone runs dry and
-- comes down, and a destroyed one spills its locker (Sat.fobLost).

-- Criminals: wildcats, and the cartel's own (raiders, and crews who signed
-- with it: src/reputation.lua crewFaction).
function A.criminal(r)
 return r.wildcat or r.workProfile=='raider' or r.workProfile=='wildcat'
  or require('src.reputation').cartelCrew(r) or false
end
function A.independent(r)
 -- criminals don't keep bases of their own: raiders and dark runners live
 -- at the cartel's freeports, and a wildcat crew's base comes with its
 -- site (src/wildcats.lua)
 if A.criminal(r) then return false end
 return require('src.personality').independence(r)>=T.npcBaseIndependence
end
-- r's base (its record), if it has one standing.
function A.base(u,r)
 for _,id in ipairs(r.assets and r.assets.bases or {}) do
  local s=require('src.satellites').get(u,id)
  if s and not s.lost and s.owner==r.id then return s end
 end
end
function A.baseCap(area)
 local caps=T.npcBaseCaps
 return caps.frontier[area] or caps.civilized
end
function A.basesIn(u,area)
 local n=0
 for _,s in pairs(u.satellites or {}) do
  if s.kind=='fob' and s.field==area and not s.lost and s.owner and s.owner~='player' then n=n+1 end
 end
 return n
end
local function rng(u)
 u.baseSeed=((u.baseSeed or 917)*48271)%2147483647
 return u.baseSeed/2147483647
end
-- A spot for a base in area: off one of its nodes, well clear of every
-- station, buoy and satellite there, out of the lanes. anchor, ox, oy or nil.
function A.baseSpot(u,area)
 local Fields,L,Sat=require('src.fields'),require('src.locations'),require('src.satellites')
 local F=Fields[area];if not F then return end
 local nodes={}
 for _,id in ipairs(F.buoyIds or {}) do nodes[#nodes+1]=id end
 for _,id in ipairs(F.stationIds or {}) do nodes[#nodes+1]=id end
 if #nodes==0 and F.holdingId then nodes[1]=F.holdingId end
 if #nodes==0 then return end
 for _=1,24 do
  local anchor=nodes[1+math.floor(rng(u)*#nodes)]
  local a=rng(u)*math.pi*2;local d=T.npcBaseOffMin+rng(u)*(T.npcBaseOffMax-T.npcBaseOffMin)
  local ox,oy=math.cos(a)*d,math.sin(a)*d
  -- round a planet it rides above or below its anchor's orbit (dr), so it
  -- stays out of the station orbit as the anchor goes round; elsewhere a
  -- fixed offset
  local dr
  if F.planetR then dr=(rng(u)<.5 and -1 or 1)*d;ox,oy=nil,nil end
  local ok=true
  for k=0,7 do
   local clock=k*1500
   -- (all round its own body, as Sat.slotPoint is: in map coordinates every
   -- spot at a merged moon looked far past the moon's edge)
   local ax,ay=L.localPosition(anchor,clock);local x,y
   if dr then local m=math.max(1,math.sqrt(ax*ax+ay*ay));x,y=ax*(m+dr)/m,ay*(m+dr)/m
   else x,y=ax+ox,ay+oy end
   if F.planetR and x*x+y*y<(F.planetR*1.3)^2 then ok=false;break end
   -- the player's orbit rules too (Sat.badOrbit): inside the map's edge,
   -- out of the station orbit itself
   local d=math.sqrt(x*x+y*y)
   if d>(F.radius or 10000)-600 or Sat.onTrack(F,d) then ok=false;break end
   for _,id in ipairs(nodes) do
    local nx,ny=L.localPosition(id,clock)
    if (nx-x)^2+(ny-y)^2<T.npcBaseClear^2 then ok=false;break end
   end
   if ok and Fields.inWhale(area,x,y,T.npcBaseClear) then ok=false end
   if not ok then break end
   for _,s in pairs(u.satellites or {}) do
    if s.field==area and not s.lost then
     local sx,sy=Sat.slotPoint(u,s,clock)
     if sx and (sx-x)^2+(sy-y)^2<(Sat.minGap*2)^2 then ok=false;break end
    end
   end
   if not ok then break end
  end
  if ok then return anchor,ox,oy,dr end
 end
end
-- A spot for a base out in planet's system space, anywhere a player could
-- put one (Sat.spaceSpotWhy), kept well apart from the others out there.
-- x, y on the moons' wheel (clock 0), or nil.
function A.spaceBaseSpot(u,planet)
 local Fields,Sat=require('src.fields'),require('src.satellites')
 local sys=T.systemSpace[planet];local F=Fields[planet]
 if not sys or not F or not Fields['space_'..planet] then return end
 local lo,hi=F.radius+T.fobSpaceClear,sys.radius-T.fobSpaceClear
 if hi<=lo then return end
 for _=1,24 do
  local a=rng(u)*math.pi*2;local d=lo+rng(u)*(hi-lo)
  local x,y=math.cos(a)*d,math.sin(a)*d
  if not Sat.spaceSpotWhy(u,planet,x,y,T.npcBaseSpaceGap) then return Sat.toWheel(planet,x,y,u.clock or 0) end
 end
end
local function baseName(r)
 local p=r.workProfile
 if p=='industrial' then return 'Mining camp' end
 return 'Private base'
end
-- Put a base up for r in area. Returns its record, or nil.
-- Whether r may put a base up in area. A faction's space needs its leave,
-- as the player needs Friendly standing (Sat.canDeploy). NPCs keep no
-- standing of their own, so it's affiliation: the faction's own crews
-- (Rep.crewFaction: a raider homed at a cartel station flies for the
-- cartel), or crews of a power friendly with it. An unaffiliated captain
-- or wildcat puts its base up only outside the major powers' space.
function A.allowedIn(u,r,area)
 local Rep=require('src.reputation')
 local f=Rep.ofArea(area)
 -- only the major powers enforce their space (Rep.FACTIONS major): the
 -- belt, the Shoals and the lesser holdings are open to whoever
 if not (f and Rep.FACTIONS[f] and Rep.FACTIONS[f].major) then return true end
 local crew=Rep.crewFaction(r)
 return crew~=nil and (crew==f or Rep.stance(f,crew,u)=='friendly')
end
function A.deployBase(u,r,area,clock)
 if A.base(u,r) or not A.allowedIn(u,r,area) then return end
 local Sat=require('src.satellites')
 -- out in the system space round area's planet, as often as not (like
 -- the player's own; with a node of its own there, Sat.syncNodes), or off
 -- a node inside the map
 local planet=require('src.fields').systemOf(area)
 local space=planet and 'space_'..planet
 local wx,wy
 if space and require('src.fields')[space] and rng(u)<T.npcBaseSpaceShare and A.basesIn(u,space)<T.npcBaseSpaceCap then
  wx,wy=A.spaceBaseSpot(u,planet)
 end
 local anchor,ox,oy,dr
 if not wx then
  if A.basesIn(u,area)>=A.baseCap(area) then return end
  anchor,ox,oy,dr=A.baseSpot(u,area)
  if not anchor then return end
 end
 u.satSeq=(u.satSeq or 0)+1
 local id=('npc_base_%d'):format(u.satSeq)
 local s={id=id,field=area,kind='fob',design=Sat.kinds.fob.design,owner=r.id,placed=true,
  name=('%s %d'):format(baseName(r),u.satSeq),anchor=anchor,ox=ox,oy=oy,dr=dr,fuel=1,fuelAt=clock or u.clock or 0}
 if wx then s.field,s.fixed,s.wheel,s.x,s.y=space,true,true,wx,wy end
 u.satellites=u.satellites or {}
 u.satellites[id]=s
 if wx then Sat.syncNodes(u) end
 local ledger=A.ledger(r);ledger.bases=ledger.bases or {}
 ledger.bases[#ledger.bases+1]=id
 require('src.stockpile').record(u,'sat:'..id)
 return s
end
-- Buy a kit and put it up in area (the kit's price, wherever it's docked).
function A.buyBase(u,r,area,clock)
 local price=(data.items.fob_kit and data.items.fob_kit.price) or 45000
 if (r.credits or 0)<price+T.npcSpareReserve then return end
 local s=A.deployBase(u,r,area,clock)
 if not s then return end
 r.credits=r.credits-price
 require('src.simulation_history').note(u,'npc_base_deployed',clock,area,{r.id},{sat=s.id},nil)
 return s
end
-- Low on fuel: its owner pays to top it up; a base with no owner (or a
-- broke one) is left to run dry.
function A.baseUpkeep(u,s)
 -- a wildcat site's hideout: its crew keeps it fuelled while the site's open
 if s.site then require('src.satellites').refuel(u,s.id,nil);return true end
 local r=u.npcs and u.npcs[s.owner]
 if not r or r.state=='dead' or r.state=='escaped' or (r.credits or 0)<T.npcBaseUpkeep then return false end
 r.credits=r.credits-T.npcBaseUpkeep
 require('src.satellites').refuel(u,s.id,r.id)
 return true
end

-- Out at its base, between jobs: swap into a spare moored there that opens
-- work, flying out to the base and back (src/sat_stop.lua "basevisit").
function A.baseVisit(ctx)
 local u,r,clock=ctx.u,ctx.r,ctx.clock
 if r.action and r.action.operation=='basevisit' then return true end
 if r.state~='idle' or not r.area then return false end
 if (r.baseVisitAt or 0)>clock then return false end
 local s=A.base(u,r)
 -- (its base in this map, or out in the system space round it)
 local F=s and require('src.fields')[s.field]
 if not s or s.field~=r.area and not (F and F.space and require('src.fields').systemOf(r.area)==F.space) then return false end
 -- between jobs and low on munitions its base has in stock: rearm there
 -- first, as at any shelf (B-086)
 local rearm=require('src.supplies').lockerWaiting(r,u,'sat:'..s.id)
 local stuck=r.stuckSince and clock-r.stuckSince>=T.npcSwapIdle
 if not rearm and not stuck then return false end
 r.baseVisitAt=clock+T.npcAssetCheck
 local pick,score
 if stuck then
  local spares=A.tenants(u,'sat:'..s.id)
  local now=A.workFor(u,r,r.ship,clock)
  for _,rec in ipairs(spares) do
   if rec.owner==r.id then
    local v=A.workFor(u,r,rec.ship,clock)
    if v>now and (not pick or v>score) then pick,score=rec,v end
   end
  end
 end
 if not pick and not rearm then return false end
 local Stop=require('src.sat_stop')
 local spec=Stop.freeBerth(ctx,s,'basevisit')
 if not spec then return false end
 local Actions=require('src.npc_actions')
 local a=Actions.request(ctx,spec);a.fromJob=true
 r.baseSwap=pick and pick.asset
 r.taskStatus=(pick and 'flying out to ' or 'flying out to rearm at ')..s.name
 Actions.step(ctx)
 return true
end
require('src.sat_stop').register('basevisit',{
 stay=function() return T.npcBaseStay end,
 missing='base gone',
 effect=function(ctx,target)
  local u,r=ctx.u,ctx.r
  local s=target.sat
  local key='sat:'..s.id
  -- whatever brought it out, it takes on the munitions its orders left
  -- in the locker (src/supplies.lua)
  local rearmed=require('src.supplies').fromLocker(r,u,key,ctx.e)
  local pick
  for _,rec in ipairs(A.tenants(u,key)) do if rec.owner==r.id and rec.asset==r.baseSwap then pick=rec end end
  if not r.baseSwap then return rearmed>0 and 'done' or 'failed','nothing in the locker' end
  r.baseSwap=nil
  if not pick then return 'failed','spare gone' end
  if not A.swap(u,r,key,pick,ctx.clock) then return 'failed','no swap' end
  if ctx.e and ctx.game then
   local game,e=ctx.game,ctx.e
   game:remove(e,true)
   require('src.alife').wake(game,r)
  end
  return 'done'
 end,
})

-- What a base keeps for its owner: munition -> rounds (T.npcBaseStockLoads
-- of what the captain's ship and its spares there carry). Returns the owner
-- too, or nil when there's nobody to keep stock for.
function A.baseStock(u,s)
 local r=u.npcs and u.npcs[s.owner]
 if not r or r.state=='dead' or r.state=='escaped' or not r.ship then return nil end
 local Sup,Ammo=require('src.supplies'),require('src.ammunition')
 local want={}
 local function add(owner) for id,n in pairs(Sup.targets(owner)) do if Ammo.byItem[id] then want[id]=(want[id] or 0)+n end end end
 add(r)
 for _,rec in ipairs(A.tenants(u,'sat:'..s.id)) do if rec.owner==r.id and rec.ship then add({ship=rec.ship}) end end
 for id,n in pairs(want) do want[id]=math.ceil(n*T.npcBaseStockLoads) end
 return r,want
end
-- A base keeps munitions for its owner's ships (B-086): for each round the
-- captain's ship and its spares there carry, T.npcBaseStockLoads of their
-- reserve in the locker, counting what's already on its way. The shortfall
-- goes out as the captain's buy orders (src/buy_orders.lua B.placeNpc),
-- as many as it takes; haulers fill them off the one freight board. The
-- captain rearms from the locker whenever it's at the base (A.baseVisit).
function A.stockBase(u,s)
 local r,want=A.baseStock(u,s)
 if not r then return end
 local B=require('src.buy_orders')
 local locker=require('src.stalls').storage(u,'sat:'..s.id)
 local coming=B.inbound(u,s.id)
 local Hold=require('src.inventory.hold')
 for id,n in pairs(want) do
  local short=n-Hold.count(locker,id)-(coming[id] or 0)
  -- (a reorder once it's down by half a reserve, not every round fired)
  if short>=math.max(1,math.ceil(n/T.npcBaseStockLoads/2)) then B.placeNpc(u,r,id,short,s.id) end
 end
end
-- What the NPC bases still lack after their orders, as market bids
-- (src/markets.lua C.update): the shortfall no station could spare goes to
-- the good's makers like a station's would, or a base's demand never
-- reached the chain and a lone small plant stayed small. The captain pays
-- list price at the maker and the freight on top (BuyOrders.quote), so the
-- bid pays the maker list price wherever the base is.
function A.baseBids(u)
 local out={}
 local B,Hold=require('src.buy_orders'),require('src.inventory.hold')
 for _,s in pairs(u.satellites or {}) do
  if s.kind=='fob' and not s.lost and s.owner and s.owner~='player' then
   local r,want=A.baseStock(u,s)
   local target=r and require('src.ship_delivery').fobTarget(u,s.id)
   if target then
    local locker=require('src.stalls').storage(u,'sat:'..s.id)
    local coming=B.inbound(u,s.id)
    local budget=(r.credits or 0)-T.npcBaseOrderReserve
    for id,n in pairs(want) do
     local short=n-Hold.count(locker,id)-(coming[id] or 0)
     -- (only what the captain can pay for: a broke captain's want isn't a
     -- buyer, and makers that ran for it only piled stock up)
     local price=require('src.data').items[id].price or 0
     local afford=price>0 and math.floor(math.max(0,budget)/price) or short
     short=math.min(short,afford)
     if short>0 then out[#out+1]={target=target,item=id,amount=short,price=price,paysFreight=true};budget=budget-short*price end
    end
   end
  end
 end
 return out
end
function A.stockBases(u)
 local clock=u.clock or 0
 if (u.npcBaseStockAt or 0)>clock then return end
 u.npcBaseStockAt=clock+T.npcAssetCheck
 for _,s in pairs(u.satellites or {}) do
  if s.kind=='fob' and not s.lost and s.owner and s.owner~='player' then A.stockBase(u,s) end
 end
end

-- Game start: some of each area's bases already up, owned by the most
-- independent captains living or working there. (A wildcat crew's
-- hideout comes with its site: src/wildcats.lua W.makeBase.)
-- Some crews (faction couriers, technicians) join the world after it
-- starts, so seeding goes on for T.npcBaseSeedWindow (from Sat.tick),
-- topping each area up to its share as builders turn up.
function A.seedBases(u)
 local clock=u.clock or 0
 if u.npcBasesSeedDone then return end
 if not u.npcBasesSeeded then u.npcBasesSeeded=clock end
 if type(u.npcBasesSeeded)~='number' or clock>u.npcBasesSeeded+T.npcBaseSeedWindow then u.npcBasesSeedDone=true;return end
 local L=require('src.locations')
 local Pers=require('src.personality')
 local byArea={}
 for _,r in pairs(u.npcs or {}) do
  if r.state~='dead' and r.ship and not r.squad and not r.garrison and A.independent(r) then
   local home=r.homeStation and L.byId[r.homeStation]
   local area=r.area or home and home.area
   if area then byArea[area]=byArea[area] or {};table.insert(byArea[area],r) end
  end
 end
 -- the rest of the most independent captains, wherever they live: an
 -- area with too few of its own gets its bases from them (a base far from
 -- home is what an independent captain wants anyway)
 local spare={}
 for _,r in pairs(u.npcs or {}) do
  if r.state~='dead' and r.ship and not r.squad and not r.garrison and r.workProfile~='local_police' and not A.criminal(r) then spare[#spare+1]=r end
 end
 table.sort(spare,function(a,b) return Pers.independence(a)>Pers.independence(b) or Pers.independence(a)==Pers.independence(b) and a.id<b.id end)
 local areas={};for a in pairs(T.npcBaseCaps.frontier) do areas[#areas+1]=a end
 table.sort(areas)
 for _,area in ipairs(areas) do
  if require('src.fields')[area] then
   local list={}
   for _,c in ipairs(byArea[area] or {}) do if A.allowedIn(u,c,area) then list[#list+1]=c end end
   table.sort(list,function(a,b) return Pers.independence(a)>Pers.independence(b) or Pers.independence(a)==Pers.independence(b) and a.id<b.id end)
   local want=math.floor(A.baseCap(area)*T.npcBaseSeedShare+.5)
   local placed,i,tries=A.basesIn(u,area),1,0
   while placed<want and tries<want*4 do
    tries=tries+1
    local r=list[i];i=i+1
    -- the most independent captain left that may build here (in a major
    -- power's space, one of its own crews: A.allowedIn)
    if not r then
     for k=1,#spare do
      local c=spare[k]
      if c and not A.base(u,c) and A.allowedIn(u,c,area) then r=c;spare[k]=false;break end
     end
    end
    if not r then break end
    if not A.base(u,r) then
     local s=A.deployBase(u,r,area,u.clock or 0)
     if s then
      placed=placed+1
     end
    end
   end
  end
 end
end
-- The base errand (a self-assigned job, kind base_errand) -----------------------------------------------------

-- Ship deliveries r has on order, still to come.
function A.pendingDeliveries(u,r)
 local n=0
 local offers=require('src.tasks').state(u).offers
 for id,o in pairs(offers) do
  if o.kind=='ship_delivery' and o.npcOwner==r.id then
   -- one no hauler took in time: called off, the money back
   if o.state=='available' and (u.clock or 0)-(o.placed or 0)>T.npcDeliveryWait then
    offers[id]=nil
    if o.owned then
     -- its own spare, still parked where it was: only the fee back
     for _,rec in ipairs(A.tenants(u,o.source)) do if rec.deliveryOrder==id then rec.deliveryOrder=nil end end
     r.credits=(r.credits or 0)+(o.npcFee or 0)
    else
     local lot=require('src.dealers').find(u,o.source,o.lot)
     if lot and lot.soldTo==id then lot.soldTo=nil end
     r.credits=(r.credits or 0)+(o.price or 0)+(o.npcFee or 0)
     require('src.accounts').pay(u,o.source,o.price or 0,'bought','ship:'..tostring(o.hull))
    end
   else n=n+1 end
  end
 end
 return n
end

-- Stations that sell the forward base kit (data/markets.lua).
function A.kitSellers()
 if A.sellers then return A.sellers end
 local L,Stock=require('src.locations'),require('src.stockpile')
 local out={}
 for id,place in pairs(L.byId) do
  if place.kind=='station' and L.canonical(id)==id then
   local ok,shops=pcall(Stock.shops,id)
   for _,shop in ipairs(ok and shops or {}) do
    if Stock.lists(shop,'fob_kit') then out[#out+1]=id;break end
   end
  end
 end
 table.sort(out)
 A.sellers=out
 return out
end
-- Where r should put a base up: here if it's an area with room (out past
-- civilized space first), else the nearest frontier area with room.
local function baseArea(u,r,from,clock)
 local G=require('src.travelgraph')
 local frontier=T.npcBaseCaps.frontier
 if r.area and A.allowedIn(u,r,r.area) and A.basesIn(u,r.area)<A.baseCap(r.area) and require('src.fields')[r.area] then return r.area end
 local best,len
 local areas={};for a in pairs(frontier) do areas[#areas+1]=a end
 table.sort(areas)
 for _,area in ipairs(areas) do
  if require('src.fields')[area] and A.allowedIn(u,r,area) and A.basesIn(u,area)<A.baseCap(area) then
   local _,node=require('src.sat_jobs').places(area)
   local route=node and G.live(from,node,clock)
   if route and (not len or #route<len) then best,len=area,#route end
  end
 end
 return best
end
-- The base errand: an ordinary job the captain gives itself, run by the
-- same task and route code as board work (src/tasks.lua, N.controller).
-- Phase pickup: dock at the seller and buy a kit. Phase delivery: fly out
-- to where the base goes and put it up.
local function buyKit(u,r,at)
 local price=(data.items.fob_kit and data.items.fob_kit.price) or 45000
 if (r.credits or 0)<price+T.npcSpareReserve then return false,'cannot afford the kit' end
 if require('src.npc_operations').room(r,'fob_kit')<1 then return false,'no room for the kit' end
 if not require('src.stockpile').take(u,at,'fob_kit',1) then return false,'kit sold out' end
 r.credits=r.credits-price
 require('src.accounts').receive(u,at,price,'sold','fob_kit')
 require('src.transport').carry(r,'fob_kit',1)
 return true
end
A.buyKit=buyKit
-- As long as the player's own deploy: the kit's use time (data/items.lua).
function A.deployTime()
 local use=data.items.fob_kit and data.items.fob_kit.use
 return use and use.cast or 5
end
local function stopOf(t) return t.phase=='pickup' and t.source or t.target end
local function errandStatus(r)
 local L=require('src.locations');local t=r.task
 local id=stopOf(t)
 r.taskStatus=(t.phase=='pickup' and 'forward base: buying a kit at ' or 'forward base: putting it up at ')..(L.byId[id] and L.byId[id].name or id)
end
-- Give r the base errand: the nearest seller with a kit in stock, then
-- where the base goes. Returns the route to take, or nil.
function A.planBase(ctx)
 local u,r,clock=ctx.u,ctx.r,ctx.clock
 local L,G,Stock=require('src.locations'),require('src.travelgraph'),require('src.stockpile')
 local from=ctx.node and L.canonical(ctx.node);if not from then return nil end
 local seller,len
 for _,id in ipairs(A.kitSellers()) do
  if Stock.available(u,id,'fob_kit')>0 and require('src.npc_access').canDock(r,id,u) then
   local route=id==from and {from} or G.live(from,id,clock)
   if route and (not len or #route<len) then seller,len=id,#route end
  end
 end
 if not seller then return nil end
 local area=baseArea(u,r,seller,clock);if not area then return nil end
 local _,node=require('src.sat_jobs').places(area);if not node then return nil end
 r.task={id='base_errand/'..r.id..'/'..clock,kind='base_errand',phase='pickup',source=seller,target=node,area=area,made=clock}
 r.taskWorker=true
 -- docked at the seller already: buy here and set off
 if seller==from then
  local ok,why=buyKit(u,r,seller)
  if not ok then require('src.tasks').release(u,r,why,clock);return nil end
  r.task.kitAboard=true;r.task.phase='delivery'
 end
 errandStatus(r)
 local route=G.live(from,stopOf(r.task),clock)
 if not route then require('src.tasks').release(u,r,'no route',clock);return nil end
 return route
end
require('src.tasks').register('base_errand',{
 docks=function(r,id)
  local t=r.task
  return t.phase=='pickup' and require('src.locations').canonical(id)==require('src.locations').canonical(t.source)
 end,
 stay=function() return 2 end,
 plan=function(t,station,clock)
  return require('src.travelgraph').live(station,stopOf(t),clock)
 end,
 continue=function(c)
  local L=require('src.locations')
  local r,t=c.r,c.r.task
  if c.clock-(t.made or c.clock)>T.npcPlanLife then
   require('src.tasks').release(c.u,r,'errand too old',c.clock);return nil
  end
  -- out at the spot, putting the base up (A.deployTime)
  if t.deployAt then
   if c.clock<t.deployAt then return {wait=math.min(5,t.deployAt-c.clock)} end
   local u=c.u
   local s=A.deployBase(u,r,t.area,c.clock)
   if not s then require('src.tasks').release(u,r,'no room for a base in '..t.area,c.clock);return nil end
   require('src.transport').carry(r,'fob_kit',-1);t.kitAboard=nil
   require('src.simulation_history').note(u,'npc_base_deployed',c.clock,t.area,{r.id},{sat=s.id},nil)
   require('src.tasks').release(u,r,'completed',c.clock)
   return nil
  end
  if L.canonical(c.node)~=L.canonical(stopOf(t)) then
   local path=require('src.travelgraph').live(c.node,stopOf(t),c.clock)
   if not path then require('src.tasks').release(c.u,r,'no route',c.clock);return nil end
   if #path>1 then errandStatus(r);return {route=path} end
  end
  return {wait=2}
 end,
 complete=function(u,r,t,node,clock)
  local L=require('src.locations')
  node=L.canonical(node)
  if t.phase=='pickup' then
   if node~=L.canonical(t.source) then return false end
   local ok,why=buyKit(u,r,t.source)
   if not ok then require('src.tasks').release(u,r,why,clock);return false end
   t.kitAboard=true;t.phase='delivery';errandStatus(r)
   return false
  end
  if node~=L.canonical(t.target) then return false end
  if not t.kitAboard then require('src.tasks').release(u,r,'no kit',clock);return false end
  -- the base takes time to put up: the job's continue finishes it
  t.deployAt=t.deployAt or clock+A.deployTime()
  r.taskStatus='forward base: putting it up'
  return false
 end,
 -- given up with the kit still aboard: it's sold back at its price
 -- (the money back, the kit off the books) so the hold isn't left
 -- holding a job's cargo with no job
 release=function(u,r,t,reason)
  if t.kitAboard then
   require('src.transport').carry(r,'fob_kit',-1);t.kitAboard=nil
   r.credits=(r.credits or 0)+((data.items.fob_kit and data.items.fob_kit.price) or 45000)
  end
 end,
})

return A
