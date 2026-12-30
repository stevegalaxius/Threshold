-- Clone bays for NPC pilots (B-118). Cloning is a service anyone can buy:
-- a pilot killed with T.cloneFee in the bank pays it and waits in its
-- home's clone bay; the next time its population sends someone to the same
-- area and line of work, it is that pilot, under the same id (so the same
-- name, personality, history and goodwill), in a new ship got the way any
-- arrival gets one (src/npc_ship_supply.lua). A broke pilot is gone for
-- good, and the newcomer is a stranger as before.
--
-- The bay is u.cloneBay = { [id] = { record, area, role, at } }. Waiting
-- clones are off u.npcs, so the dead still leave the gap that brings an
-- arrival (src/population.lua). Online and offline are the same path: the
-- prune (src/alife_bodies.lua) and the population timers run either way.
local T=require('src.tuning')
local C={}

-- What a clone keeps of itself. Everything else (ship, route, work in
-- hand, squad, a bounty on its head) comes fresh from the arrival.
C.keep={'captain','origin','ambition','aggression','independence','history',
 'rank','rankXp','workProfile','goodwill','assets'}

function C.admit(u,r,clock)
 if not r.populationGroup or r.state~='dead' then return false end
 if (r.credits or 0)<T.cloneFee then return false end
 -- counted where its population counts it (a raider at its base's area)
 local area=require('src.population').where(r)
 if not area then return false end
 r.credits=r.credits-T.cloneFee
 u.cloneBay=u.cloneBay or {}
 u.cloneBay[r.id]={record=r,area=area,role=r.populationGroup,at=clock}
 return true
end

-- The oldest clone waiting for this area and role, or nil. Lapsed ones
-- (T.cloneBayHold) are dropped on the way.
function C.waiting(u,area,role,clock)
 local best
 for id,c in pairs(u.cloneBay or {}) do
  if clock-c.at>T.cloneBayHold then u.cloneBay[id]=nil
  elseif c.area==area and c.role==role and (not best or c.at<best.at or (c.at==best.at and id<best.record.id)) then best=c end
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

-- Carry the clone's self onto the freshly made record r and empty its
-- place in the bay.
function C.restore(u,r,c)
 local old=c.record
 for _,k in ipairs(C.keep) do if old[k]~=nil then r[k]=old[k] end end
 -- its own money, not an arrival's pocket money
 r.credits=old.credits
 r.cloned=(old.cloned or 0)+1
 u.cloneBay[old.id]=nil
 require('src.simulation_history').note(u,'npc_cloned',u.clock,r.area,{r.id},{fee=T.cloneFee},r.homeStation)
end

return C
