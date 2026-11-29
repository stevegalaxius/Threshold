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

-- Park ship (an NPC ship table) at station key for r. Returns the tenant
-- record, or nil when there's no room for it there.
function A.park(u,r,key,ship)
 local hull=data.hulls[ship.hull];if not hull then return end
 local L=require('src.locations')
 if not (L.byId[key] and L.byId[key].kind=='station') or L.canonical(key)~=key then return end
 local spot=require('src.dealer_parking').plan(u,key,ship.hull,1,nil,true)[1]
 if not spot then return end
 local ledger=A.ledger(r)
 ledger.seq=(ledger.seq or 0)+1
 local rec={hull=ship.hull,loadout=copy(ship.loadout),color=copy(ship.color),paint=ship.paint,armor=ship.armor,
  bay=spot.bay,mooring=spot.mooring,owner=r.id,ownerName=r.name or r.label,asset=ledger.seq,ship=copy(ship)}
 local list=A.tenants(u,key)
 list[#list+1]=rec
 ledger.ships[#ledger.ships+1]={key=key,asset=rec.asset,hull=rec.hull}
 require('src.berth_rent').lease(u,key,rec)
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
 if not A.park(u,r,key,parked) then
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
 if #(r.assets and r.assets.ships or {})>=T.npcSpareHulls then return end
 local budget=(r.credits or 0)-T.npcSpareReserve
 if budget<=0 then return end
 local D=require('src.dealers');local def=D.def(key)
 if not def or def.service then return end
 local Refit=require('src.npc_refit')
 local best,bestScore
 for _,lot in ipairs(D.lots(u,key)) do
  if not lot.playerOrder and not lot.playerDelivery and lot.price<=budget and data.hulls[lot.hull] then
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
 local rec=A.park(u,r,key,ship)
 if not rec then return end
 D.take(u,key,best.id)
 r.credits=r.credits-best.price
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
 local L=require('src.locations')
 local key=ctx.node and L.canonical(ctx.node)
 if not (key and L.byId[key] and L.byId[key].kind=='station') then return false end
 -- (an NPC keeps its spares at home, and swaps there)
 if require('src.npc_home').get(r,u)~=key then return false end
 if (r.assetCheckAt or 0)>clock then return false end
 r.assetCheckAt=clock+T.npcAssetCheck
 local idle=r.stuckSince and clock-r.stuckSince>=T.npcSwapIdle
 local changed=false
 if idle then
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

return A
