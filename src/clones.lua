-- Clone bays (B-118). Cloning is a service anyone can buy, at the stations
-- that have a bay: every major research station and every freeport (src/world_layout.lua, entry.cloneBay). The player
-- and NPC pilots use the same bays, under the same rules:
--
--   * the fee (T.cloneFee) goes to the bay's station (src/accounts.lua)
--   * each revival uses one cell stock off the bay's shelf (made in the
--     Estates, data/industry.lua; the station orders it like any good)
--
-- An NPC pilot killed with at least the fee in the bank waits at its bay
-- with no ship (state 'cloning', off u.npcs, in u.cloneBay); a broke one
-- is gone for good. After T.cloneGrowTime, once the bay has a cell stock,
-- it needs a ship: a spare it keeps at the bay (src/npc_assets.lua), a
-- hull its faction issues (police), or the best one for its work it can
-- buy on a lot in the bay's area with its own money. Then it wakes docked
-- at the bay under the same id (so the same name, personality, history,
-- rank, goodwill and spares), pays the fee and goes back to work. A hire
-- rejoins the player's squad. One that can't get a ship within
-- T.cloneBayHold is gone for good. While it waits, its place in its
-- population is held for it (src/population.lua).
--
-- Freeports serve anyone. A raider can use only a freeport, in its own
-- system, so one with no freeport there dies for good; lawful pilots use
-- the labs too.
--
-- u.cloneBay = { [id] = { record, area, role, bay, at } }. Online and
-- offline share one path: the prune (src/alife_bodies.lua) and the
-- population update (C.update) run either way.
local T=require('src.tuning')
local L=require('src.locations')
local C={}
C.item='cell_stock'

-- What a clone keeps of itself. Everything else (ship, route, work in
-- hand, squad, a bounty on its head) comes fresh from the arrival.
C.keep={'captain','origin','ambition','aggression','independence','history',
 'rank','rankXp','workProfile','goodwill','assets','home','homeStation'}

local function stock() return require('src.stockpile') end
local errandStatus,stranded

function C.hasBay(id)
 local p=id and L.byId[id]
 return p~=nil and p.kind=='station' and p.cloneBay==true
end
local function freeport(id) local p=L.byId[id];return p.fullMarket==true or (p.uses~=nil and p.uses.pirateBase==true) end
local function outlaw(r)
 return r~=nil and (r.populationGroup=='pirate' or r.affiliation==require('src.reputation').CARTEL)
end
local function root(area) local m=require('src.fields').moons[area];return m and m.parent or area end

-- The bay a pilot (or the player, r nil) uses, from a station: that
-- station if it has one, else the first bay in the same area, then in the
-- same system, then anywhere. Raiders take only freeport bays in their
-- own system.
function C.bayFor(r,from)
 local raider=outlaw(r)
 local function ok(id) return C.hasBay(id) and (freeport(id) or not raider) end
 if from and ok(from) then return from end
 local here=from and L.byId[from];local area=here and here.area or (r and (r.home or r.area))
 local best,rank
 for id,p in pairs(L.byId) do
  if ok(id) and not p.accessOf then
   local k=(area and p.area==area) and 0 or (area and root(p.area)==root(area)) and 1 or 2
   if not best or k<rank or (k==rank and id<best) then best,rank=id,k end
  end
 end
 if raider and rank==2 and area then return nil end
 return best
end

-- Bay stock: true and one cell stock taken, or false (and the shortfall
-- counted as demand, so the station orders more).
function C.useStock(u,bay)
 local S,E=stock(),require('src.economy')
 if S.available(u,bay,C.item)>=1 then
  assert(S.take(u,bay,C.item,1));E.consume(u,bay,C.item,1)
  return true
 end
 E.demand(u,bay,C.item,1)
 return false
end

-- A dead pilot goes in and waits at its bay with no ship. False when it
-- can't (broke, or no bay for it). The fee is paid when it wakes.
function C.admit(u,r,clock)
 if not r.populationGroup or r.state~='dead' then return false end
 -- (only the lines a population sends: wildcat crews and notables have
 -- their own ends)
 if not require('src.population').templates[r.populationGroup] or r.wildcat or r.notable then return false end
 if (r.credits or 0)<T.cloneFee then return false end
 local bay=C.bayFor(r,r.homeStation)
 if not bay then return false end
 r.state='cloning'
 u.cloneBay=u.cloneBay or {}
 u.cloneBay[r.id]={record=r,area=require('src.population').where(r),role=r.populationGroup,bay=bay,at=clock}
 return true
end
-- The record of a pilot waiting in a bay, or nil (a ship hauler bringing it
-- a hull looks it up like a live owner: src/ship_delivery.lua).
function C.record(u,id) local c=u.cloneBay and u.cloneBay[id];return c and c.record end
-- Waiting clones by population (area/role), so a stranger doesn't take the
-- place a clone is coming back to (src/population.lua).
function C.counts(u)
 local n={}
 for _,c in pairs(u.cloneBay or {}) do local k=c.area..'/'..c.role;n[k]=(n[k] or 0)+1 end
 return n
end

-- A ship for a waking clone, at its bay: a spare it keeps there, a hull its
-- faction issues (police), or the best one for its work it can buy on a lot
-- in the bay's area with its own money (less the fee). Returns ship, how.
local function shipFor(game,c)
 local u,r,bay=game.universe,c.record,c.bay
 local Assets=require('src.npc_assets')
 local spare=Assets.shipsAt(u,r,bay)[1]
 if spare then return Assets.unpark(u,r,bay,spare),{source='spare',hull=spare.hull} end
 local P=require('src.population');local def=P.templates[c.role]
 if not def then return end
 local area=L.get(bay).area
 local base=def.purchase and def.purchase(game,area) or require('src.npc_templates').purchase(c.role)
 local Rank=require('src.npc_rank')
 local policy=Rank.policy(base,r.rank or 'proficient')
 local Supply=require('src.npc_ship_supply')
 local owner=require('src.npc_access').owner(area)
 if policy.fleets and policy.fleets[owner or ''] and require('src.dealers').serviceYard(owner) then
  local ship,acq=Supply.fromYard(u,owner,policy,(policy.role or 'service')..'/'..area)
  if ship then return ship,acq end
 end
 policy.budget=math.min(policy.budget,(r.credits or 0)-T.cloneFee)
 if policy.budget<=0 then return end
 local D=require('src.dealers')
 local cand=D.purchaseCandidate(u,area,policy,false)
 if not cand then return end
 local lot=D.find(u,cand.station,cand.lot.id)
 if not lot or lot.playerOrder or lot.soldTo then return end
 local ship=D.ship(lot)
 if cand.loadout then
  local Stats,hull=require('src.stats'),require('src.data').hulls[ship.hull]
  local before=math.max(1,Stats.compute(hull,ship.loadout).armor or 1)
  ship.loadout=require('src.persistence').copy(cand.loadout)
  ship.armor=Stats.compute(hull,ship.loadout).armor*math.min(1,(ship.armor or before)/before)
 end
 local price=cand.price or lot.price
 D.take(u,cand.station,lot.id)
 r.credits=r.credits-price;r.shipSpent=(r.shipSpent or 0)+price
 require('src.accounts').receive(u,cand.station,price,'sold','ship:'..lot.hull)
 return ship,{source='bought',station=cand.station,hull=lot.hull,price=price}
end

-- A clone wakes: a fresh record of its line of work (its population's
-- create, under its own id), with its self carried over, in the ship it
-- got, docked at its bay.
local function wake(game,c,ship,acquisition,clock)
 local u,old,bay=game.universe,c.record,c.bay
 local P=require('src.population');local def=P.templates[c.role]
 game.arrivalShip=ship;game.arrivalClone={record=old}
 -- made in its own population's area (a miner needs that area's drill
 -- sites), then docked at the bay
 local area=c.area
 local nodes=def.nodes and def.nodes(game,area) or {}
 local node=L.get(bay).area==area and bay or nodes[1] or bay
 local ok,r=pcall(def.create,game,area,node,clock)
 local used=game.arrivalClone.used
 game.arrivalShip=nil;game.arrivalClone=nil
 if not ok then error(r) end
 if not r or not used or r.id~=old.id then
  -- (no work for it right now: the ship waits at the bay as its spare)
  if r and r.id~=old.id then u.npcs[r.id]=nil end
  require('src.npc_assets').park(u,old,bay,ship)
  return nil
 end
 for _,k in ipairs(C.keep) do if old[k]~=nil then r[k]=old[k] end end
 -- (a home that's gone while it waited, a forward base that came down
 -- with no one fuelling it, say: it keeps the one it was just given)
 for _,k in ipairs({'homeStation','home'}) do
  local v=old[k];if v and not (L.byId[v] or require('src.fields')[v]) then r[k]=nil end
 end
 if not r.homeStation then require('src.npc_home').choose(u,r) end
 r.credits=old.credits-T.cloneFee
 r.cloned=(old.cloned or 0)+1
 r.ship=ship;r.speed=require('src.npc').travelSpeed(ship)
 r.shipAcquisition=acquisition
 if def.provision then def.provision(game,r) end
 require('src.supplies').provision(r)
 r.spawnedAt=clock;r.offset,r.pose,r.transit=nil,nil,nil
 -- awake at the bay: docked there, its work chosen from there
 r.route={bay,bay};r.index=1
 require('src.npc').beginDocked(r,bay,clock,u,0)
 -- in the courtesy shuttle: off to the ship it's going for
 if acquisition.errand then
  r.task={id='ship_errand/'..r.id..'/'..clock,kind='ship_errand',target=acquisition.errand.station,
   lot=acquisition.errand.lot,made=clock}
  r.taskWorker=true;errandStatus(r)
 end
 -- a hire remembers who it flies for (src/squads.lua)
 local Squads=require('src.squads')
 local sid=old.hireSquad or old.squad
 local q=sid==Squads.PLAYER and Squads.playerSquad(u,true) or sid and Squads.state(u).squads[sid]
 if q and q.payer=='player' and #Squads.members(u,q)<q.size then
  r.hireWage,r.hireOrder,r.loyalty,r.hireLost=old.hireWage,old.hireOrder,old.loyalty,nil
  Squads.join(u,q,r)
 end
 require('src.accounts').receive(u,bay,T.cloneFee,'sold','clone')
 C.useStock(u,bay)
 require('src.simulation_history').note(u,'npc_cloned',clock,r.area,{r.id},{fee=T.cloneFee,bay=bay,hull=ship.hull,how=acquisition.source},bay)
 return r
end

-- Every so often (from P.update): lapse clones held too long, grow the
-- rest, and wake those whose bay has cell stock and who have a ship.
function C.update(game,clock)
 local u=game.universe
 if not (u.cloneBay or u.cloneShuttles) or clock<(u.cloneBayNext or 0) then return end
 u.cloneBayNext=clock+T.cloneBayTick
 if u.cloneShuttles then stranded(game,clock) end
 local ids={};for id in pairs(u.cloneBay or {}) do ids[#ids+1]=id end;table.sort(ids)
 for _,id in ipairs(ids) do
  local c=u.cloneBay[id]
  if clock-c.at>T.cloneBayHold then u.cloneBay[id]=nil
  elseif clock-c.at>=T.cloneGrowTime then
   if stock().available(u,c.bay,C.item)<1 then require('src.economy').demand(u,c.bay,C.item,1)
   else
    local ship,how=shipFor(game,c)
    if not ship then ship,how=C.shuttle(game,c) end
    if ship then
     u.cloneBay[id]=nil
     if not wake(game,c,ship,how,clock) then u.cloneBay[id]=c end
    end
   end
  end
 end
end

-- The courtesy shuttle (T.starterHull), as the player gets: a clone with
-- no ship at its bay flies it to one. It is the bay's, not the pilot's:
-- issuedBy marks it, so it's never parked as a spare or sold, and once the
-- pilot has its ship the shuttle goes back to the bay that issued it.
local function shuttleShip(bay)
 local data=require('src.data');local hull=data.hulls[T.starterHull]
 local loadout=require('src.persistence').copy(hull.loadout)
 return {hull=hull.id,loadout=loadout,cargo={},armor=require('src.stats').compute(hull,loadout).armor,issuedBy=bay}
end
C.isShuttle=function(ship) return ship~=nil and ship.issuedBy~=nil end
-- Where a pilot without a ship at its bay goes for one: the nearest
-- station where it keeps a spare, else the nearest lot in the bay's
-- system with a hull for its work it can afford. Returns { station, lot },
-- or nil (it works in the shuttle until it can buy one).
local function errandFor(game,c)
 local u,r,bay=game.universe,c.record,c.bay
 local G=require('src.travelgraph')
 local best,len
 local function consider(station,lot)
  local route=station==bay and {bay} or G.live(bay,station,u.clock)
  if route and (not len or #route<len) then best,len={station=station,lot=lot},#route end
 end
 for _,s in ipairs(require('src.npc_assets').ships(u,r)) do
  if not s.key:match('^sat:') then consider(s.key) end
 end
 if best then return best end
 local P=require('src.population');local def=P.templates[c.role]
 if not def then return end
 local Rank=require('src.npc_rank')
 local area=L.get(bay).area
 local base=def.purchase and def.purchase(game,area) or require('src.npc_templates').purchase(c.role)
 local policy=Rank.policy(base,r.rank or 'proficient')
 policy.budget=math.min(policy.budget,(r.credits or 0)-T.cloneFee)
 if policy.budget<=0 then return end
 local D=require('src.dealers')
 local Fields=require('src.fields')
 for _,a in ipairs(Fields.list) do
  if root(a)==root(area) and a~=area then
   local cand=D.purchaseCandidate(u,a,policy,false)
   if cand and not cand.loadout then consider(cand.station,cand.lot.id) end
  end
 end
 return best
end
-- The shuttle fitted for its line of work: as issued if that can do it (a
-- hauler's hold), else refitted with what the work needs (a miner's drill
-- in place of the gun), the modules at list price out of the pilot's own
-- money. Returns ship, cost, or nil when even refitted it can't.
local function fitShuttle(game,role,area,bay,credits)
 -- (the job's own needs, not its buying rules: a hauler's purchase may
 -- name the hulls it buys, and the shuttle is none of them)
 local ok,policy=pcall(require('src.npc_templates').purchase,role)
 if not ok or not policy then return end
 local ship=shuttleShip(bay)
 local p={};for k,v in pairs(policy) do p[k]=v end
 p.budget=math.max(0,credits or math.huge)
 local loadout,price=require('src.npc_ship_supply').refit(game.universe,area,{hull=ship.hull,loadout=ship.loadout,price=0},p)
 if not loadout then return end
 ship.loadout=loadout
 ship.armor=require('src.stats').compute(require('src.data').hulls[ship.hull],loadout).armor
 return ship,price
end
local function worksInShuttle(game,role,area) return fitShuttle(game,role,area,nil)~=nil end
C.worksInShuttle=worksInShuttle
-- The shuttle for a clone with no ship at its bay: given when there's a
-- ship to fetch, or the shuttle can do its work. Otherwise it keeps
-- waiting in the bay (a lot may restock) until T.cloneBayHold.
function C.shuttle(game,c)
 if not require('src.data').hulls[T.starterHull] then return end
 game.universe.cloneShuttles=true
 local errand=errandFor(game,c)
 if errand then return shuttleShip(c.bay),{source='shuttle',hull=T.starterHull,errand=errand} end
 local ship,cost=fitShuttle(game,c.role,L.get(c.bay).area,c.bay,(c.record.credits or 0)-T.cloneFee)
 if not ship then return end
 -- the refit's modules are the pilot's to keep (the hull goes back)
 if cost>0 then
  c.record.credits=c.record.credits-cost
  require('src.accounts').receive(game.universe,c.bay,cost,'sold','refit:'..T.starterHull)
 end
 return ship,{source='shuttle',hull=T.starterHull,refit=cost>0 and cost or nil}
end
-- Pilots flying a shuttle with no errand (it failed: the spare was sold,
-- the lot bought by someone else, no route): look again for a ship from
-- where they are. One whose work the shuttle can't do and that finds none
-- within T.cloneBayHold of waking is gone for good, as if it had lapsed in
-- the bay.
stranded=function(game,clock)
 local u=game.universe
 for _,r in pairs(u.npcs) do
  if r.ship and r.ship.issuedBy and r.state~='dead' and r.state~='escaped' and not (r.task and r.task.kind=='ship_errand') then
   local at=r.node and L.byId[L.canonical(r.node)]
   if at and at.kind=='station' and (r.state=='docked' or r.state=='idle') then
    local errand=errandFor(game,{record=r,bay=at.id,role=r.populationGroup})
    if errand then
     if r.task then require('src.tasks').release(u,r,'off to fetch a ship',clock) end
     r.task={id='ship_errand/'..r.id..'/'..clock,kind='ship_errand',target=errand.station,lot=errand.lot,made=clock}
     r.taskWorker=true;errandStatus(r)
    elseif not worksInShuttle(game,r.populationGroup,at.area) and clock-(r.spawnedAt or clock)>T.cloneBayHold
     and not require('src.live_ships').awake(game,r.id) then
     -- (gone: the shuttle back to its bay, the record pruned like any loss)
     r.cloneLapsed=true;r.state='escaped'
     require('src.simulation_history').note(u,'npc_clone_lapsed',clock,r.area,{r.id},{},at.id)
    end
   end
  end
 end
end
errandStatus=function(r)
 local t=r.task;local p=L.byId[t.target]
 r.taskStatus=(t.lot and 'clone: buying a ship at ' or 'clone: fetching its ship at ')..(p and p.name or t.target)
end
-- At the errand's station: into the spare kept there, or the lot bought.
-- The shuttle goes back to its bay. Returns true when r has its ship.
local function takeShip(u,r,t,key)
 local Assets=require('src.npc_assets')
 local ship,how
 if t.lot then
  local D=require('src.dealers')
  local lot=D.find(u,key,t.lot)
  if lot and not lot.playerOrder and not lot.soldTo and (r.credits or 0)>=lot.price then
   D.take(u,key,lot.id)
   r.credits=r.credits-lot.price
   require('src.accounts').receive(u,key,lot.price,'sold','ship:'..lot.hull)
   ship,how=D.ship(lot),{source='bought',station=key,hull=lot.hull,price=lot.price}
  end
 else
  local spare=Assets.shipsAt(u,r,key)[1]
  if spare then ship,how=Assets.unpark(u,r,key,spare),{source='spare',hull=spare.hull} end
 end
 if not ship then return false end
 r.ship=ship;r.speed=require('src.npc').travelSpeed(ship)
 r.shipAcquisition=how
 require('src.supplies').provision(r)
 require('src.simulation_history').note(u,'npc_clone_ship',u.clock,r.area,{r.id},how,key)
 return true
end
require('src.tasks').register('ship_errand',{
 docks=function(r,id) return L.canonical(id)==L.canonical(r.task.target) end,
 stay=function() return 2 end,
 plan=function(t,station,clock) return require('src.travelgraph').live(station,t.target,clock) end,
 continue=function(c)
  local r,t,u=c.r,c.r.task,c.u
  local Tasks=require('src.tasks')
  if c.clock-(t.made or c.clock)>T.cloneBayHold then Tasks.release(u,r,'errand too old',c.clock);return nil end
  local here=L.canonical(c.node)
  if here~=L.canonical(t.target) then
   local path=require('src.travelgraph').live(c.node,t.target,c.clock)
   if not path then Tasks.release(u,r,'no route',c.clock);return nil end
   if #path>1 then errandStatus(r);return {route=path} end
  end
  local got=takeShip(u,r,t,here)
  Tasks.release(u,r,got and 'completed' or 'ship gone',c.clock)
  if got and c.e and c.game then
   -- the live ship is the shuttle: wake the record in its new one
   if r.docking then r.docking.mooring=nil end
   c.game:remove(c.e,true)
   require('src.alife').wake(c.game,r)
   return {wait=1}
  end
  return nil
 end,
 complete=function() return false end,
})

-- The id for a new record: the waiting clone's while one is being made
-- (game.arrivalClone, set while a clone wakes), otherwise the next fresh one.
function C.nextId(game)
 local c=game.arrivalClone
 if c and not c.used then c.used=true;return c.record.id end
 local u=game.universe
 u.nextNpcId=u.nextNpcId+1
 return 'npc/'..u.nextNpcId
end


return C
