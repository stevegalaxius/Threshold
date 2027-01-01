local T=require('src.tuning')
-- Job access and police authority are independent of work preferences.
local data=require('src.data')
local L=require('src.locations')
local Rep=require('src.reputation')
local Dark=require('src.dark')
local A={}
function A.owner(area)
 local node=L.station(area,'trade')
 return node and Rep.ofNode(node) or Rep.ofArea(area)
end
function A.capabilities(r)
 local hold=data.hulls[r.ship.hull].hold or 0
 local c={cargo=hold>0,bulk=hold>=require('src.tuning').trunkMinHold,
  climate=require('src.ship').climateSpace(data.hulls[r.ship.hull],r.ship.loadout)>0,
  berths=#(data.hulls[r.ship.hull].berths or {})>0}   -- carries ships (src/berths.lua)
 for _,id in pairs(r.ship.loadout or {}) do
  local m=id and data.modules[id];local w=m and m.weapon
  if w then
   if w.kind=='drill' then c.drill=true
   elseif w.kind~='drone' then c.armed=true end
  end
 end
 return c
end
function A.authorized(r,kind,issuer,jurisdiction)
 if not r or not issuer or not jurisdiction then return false end
 for _,grant in ipairs(r.authorizations or {}) do
  if grant.kind==kind and grant.issuer==issuer and grant.jurisdiction==jurisdiction then return true end
 end
 return false
end
function A.policeGrant(r,area)
 if not r then return end
 for _,grant in ipairs(r.authorizations or {}) do
  if grant.kind=='police' and grant.issuer and grant.jurisdiction==area then return grant end
 end
end
function A.police(r,area) return A.policeGrant(r,area)~=nil end
-- Every port takes every ship, unless it has banned it: a hostile owner
-- overcharges instead (A.serviceMarkup), and the real risk is its patrols
-- on the way in (src/security.lua). A station bans a ship that shoots it
-- (Game:damage) for T.dockBanTime; quests can ban one too (A.ban). The
-- player is also refused where its standing is hostile (src/docking.lua).
-- who: a record, an entity, 'player' or an NPC id.
local function whoId(who)
 if who=='player' then return 'player' end
 if type(who)=='table' then return who.isPlayer and 'player' or who.alifeId or who.id end
 return who
end
function A.ban(u,station,who,seconds)
 local id=whoId(who);if not (u and station and id) then return end
 station=L.canonical(station)
 u.dockBans=u.dockBans or {}
 local list=u.dockBans[station] or {};u.dockBans[station]=list
 local now=u.clock or 0
 list[id]=math.max(list[id] or 0,now+(seconds or T.dockBanTime))
 -- (old bans go)
 for k,t in pairs(list) do if t<=now then list[k]=nil end end
end
function A.unban(u,station,who)
 local list=u and u.dockBans and u.dockBans[L.canonical(station)]
 if list then list[whoId(who)]=nil end
end
function A.banned(u,station,who)
 local list=u and station and u.dockBans and u.dockBans[L.canonical(station)]
 local id=list and whoId(who)
 return id~=nil and (list[id] or 0)>(u.clock or 0)
end
function A.canDock(r,id,u,purpose)
 u=u or require('src.supplies').universe
 return not A.banned(u,id,r)
end
-- What a station charges r for its services (fuel, ammo, rest), as a
-- factor: T.hostileServiceMarkup where the owner or the territory is
-- hostile to r's faction, 1 elsewhere. (The player's is its standing:
-- Rep.priceFactor.)
function A.serviceMarkup(u,r,id)
 local place=id and L.byId[id]
 if not place or not r or r.player then return 1 end
 local owner,territory=Rep.ofNode(L.canonical(id)),Rep.ofArea(place.area)
 if Rep.hostileToCrew(u,owner,r) or Rep.hostileToCrew(u,territory,r) then return require('src.tuning').hostileServiceMarkup end
 return 1
end

function A.canStop(r,id,u)
 local task=r.task
 local purpose=not r.service and not r.worldRecovery and task and task.kind=='fence'
  and L.canonical(task.target)==L.canonical(id) and 'fence'
 return A.canDock(r,id,u,purpose)
end

-- Interregional itineraries can require a parent grid as well as the two
-- endpoints. A sister-moon trip crosses directly. Hostile transit remains
-- possible, but an NPC prefers work that passes through fewer hostile grids.
function A.travelRisk(r,from,to,u)
 local a,b=L.byId[from],L.byId[to]
 local faction=Rep.crewFaction(r)
 if not a or not b or not faction then return 0 end
 local function hostile(area) return Rep.stance(Rep.ofArea(area),faction,u)=='hostile' and 1 or 0 end
 local origin,dest=a.area,b.area
 if origin==dest then return 0 end
 local moons=require('src.fields').moons
 local left,right=moons[origin],moons[dest]
 local risk=hostile(dest)
 if left and right and left.parent==right.parent then return risk end
 if left and left.parent~=dest then risk=risk+hostile(left.parent) end
 if right and right.parent~=origin then risk=risk+hostile(right.parent) end
 return risk
end

function A.jobRisk(r,from,offer,u)
 local pickup=offer.source or from
 return A.travelRisk(r,from,pickup,u)+A.travelRisk(r,pickup,offer.target,u)
end

-- Drugs bound for space that bans them (src/contraband.lua) are the
-- cartel's to run, and the odd reckless independent's (T.smugglerNerve).
function A.smuggling(u,offer)
 -- a blockade run across the cartel embargo (src/blockade.lua)
 if require('src.blockade').isRun(offer) then return true end
 local target=offer.target and L.byId[offer.target]
 if not target then return false end
 local power=Rep.ofNode(L.canonical(offer.target)) or Rep.ofArea(target.area)
 local C=require('src.contraband')
 if not C.bans(u,power) then return false end
 for _,line in ipairs(offer.manifest or {offer}) do
  if line.item and Rep.CONTRABAND[line.item] then return true end
 end
 return false
end
function A.smuggles(r,u)
 if Rep.cartelCrew(r) then return true end
 if r.wildcat or r.workProfile=='raider' then return false end
 local p=require('src.personality').ensure(r)
 return (p.aggression or 0)>=require('src.tuning').smugglerNerve
end
function A.eligible(r,offer,capabilities,u)
 if offer.kind and not r.player and A.smuggling(u,offer) and not A.smuggles(r,u) then return false end
 local req=offer.requires
 if not req then return true end
 for _,name in ipairs(req.capabilities or {}) do if not capabilities[name] then return false end end
 if req.authorization and not A.authorized(r,req.authorization,offer.issuer,offer.jurisdiction) then return false end
 return true
end
function A.raiding(r) return r and r.task and r.task.kind=='raid' and not r.service and not r.worldRecovery or false end
function A.defending(r,area)
 return A.police(r,area) or r and r.task and r.task.kind=='patrol' and r.task.jurisdiction==area or false
end
function A.civilian(r) return r and not A.raiding(r) and not A.defending(r,r.area) and not r.piracy or false end
return A
