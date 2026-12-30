-- Clone bays (B-118). Cloning is a service anyone can buy, at the stations
-- that have a bay: every major research station and every freeport (src/world_layout.lua, entry.cloneBay). The player
-- and NPC pilots use the same bays, under the same rules:
--
--   * the fee (T.cloneFee) goes to the bay's station (src/accounts.lua)
--   * each revival uses one cell stock off the bay's shelf (made in the
--     Estates, data/industry.lua; the station orders it like any good)
--
-- An NPC pilot killed with the fee in the bank pays its bay and waits
-- there; a broke one is gone for good. A waiting clone comes back when
-- its population next sends someone to the same area and line of work
-- (src/population.lua) and its bay has stock: that arrival is the pilot,
-- under the same id (so the same name, personality, history and
-- goodwill), in a new ship got the way any arrival gets one. A bay out of
-- stock holds its clones until stock comes in or T.cloneBayHold runs out.
--
-- Freeports serve anyone. A raider can use only a freeport, in its own
-- system, so one with no freeport there dies for good; lawful pilots use
-- the labs too.
--
-- The bay is u.cloneBay = { [id] = { record, area, role, bay, at } }.
-- Waiting clones are off u.npcs, so the dead still leave the gap that
-- brings an arrival. Online and offline share one path: the prune
-- (src/alife_bodies.lua) and the population timers run either way.
local T=require('src.tuning')
local L=require('src.locations')
local C={}
C.item='cell_stock'

-- What a clone keeps of itself. Everything else (ship, route, work in
-- hand, squad, a bounty on its head) comes fresh from the arrival.
C.keep={'captain','origin','ambition','aggression','independence','history',
 'rank','rankXp','workProfile','goodwill','assets'}

local function stock() return require('src.stockpile') end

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

-- A dead pilot goes in: pays its bay the fee and waits. False when it
-- can't (broke, or no bay for it).
function C.admit(u,r,clock)
 if not r.populationGroup or r.state~='dead' then return false end
 if (r.credits or 0)<T.cloneFee then return false end
 local bay=C.bayFor(r,r.homeStation)
 if not bay then return false end
 r.credits=r.credits-T.cloneFee
 require('src.accounts').receive(u,bay,T.cloneFee,'sold','clone')
 u.cloneBay=u.cloneBay or {}
 u.cloneBay[r.id]={record=r,area=require('src.population').where(r),role=r.populationGroup,bay=bay,at=clock}
 return true
end

-- The oldest clone waiting for this area and role, or nil. Lapsed ones
-- (T.cloneBayHold) are dropped on the way; a bay with no stock keeps its
-- clones waiting (and counts the shortfall).
function C.waiting(u,area,role,clock)
 local best
 for id,c in pairs(u.cloneBay or {}) do
  if clock-c.at>T.cloneBayHold then u.cloneBay[id]=nil
  elseif c.area==area and c.role==role and (not best or c.at<best.at or (c.at==best.at and id<best.record.id)) then best=c end
 end
 if best and stock().available(u,best.bay,C.item)<1 then
  require('src.economy').demand(u,best.bay,C.item,1)
  return nil
 end
 return best
end

-- The id for a new record: the waiting clone's while one is being made
-- (game.arrivalClone, set by P.spawn), otherwise the next fresh one.
function C.nextId(game)
 local c=game.arrivalClone
 if c and not c.used then c.used=true;return c.record.id end
 local u=game.universe
 u.nextNpcId=u.nextNpcId+1
 return 'npc/'..u.nextNpcId
end

-- Carry the clone's self onto the freshly made record r, use the bay's
-- stock and empty its place in the bay.
function C.restore(u,r,c)
 local old=c.record
 for _,k in ipairs(C.keep) do if old[k]~=nil then r[k]=old[k] end end
 -- its own money, not an arrival's pocket money
 r.credits=old.credits
 r.cloned=(old.cloned or 0)+1
 C.useStock(u,c.bay)
 u.cloneBay[old.id]=nil
 require('src.simulation_history').note(u,'npc_cloned',u.clock,r.area,{r.id},{fee=T.cloneFee,bay=c.bay},c.bay)
end

return C
