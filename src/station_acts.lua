-- Things a station can do, or have done to it, for quests and scripted
-- moments to use. Nothing in the simulation calls these on its own: they
-- were built for station shakedowns (taken out, docs/backlog.md B-140)
-- and kept as parts.
--   Acts.callPolice  call the owner's police to the station, with when the
--                    first squad should get there
--   Acts.policeAt    the owner's police at the station now
--   Acts.handOver    goods off the station's shelves to a ship: out of the
--                    airlock as loose cargo when both are in the map, into
--                    the record's hold offline
--   Acts.eject       one good out of the airlock towards a ship
--   Acts.inReach     the station nearest the player within hailing range
--   Acts.hail        open a comms script (src/dialogs/<id>.lua) with a station
--   Acts.attack      set an NPC on a station: its guns go for it
--                    (src/security.lua S.target) until Acts.standDown
-- Docking bans live in src/npc_access.lua (Access.ban, Access.banned).
local T=require('src.tuning')
local L=require('src.locations')
local data=require('src.data')
local Hold=require('src.inventory.hold')
local Stats=require('src.stats')
local Acts={}

local function area(station) return L.get(station).area end

-- Call the station's faction police to it. Returns squads sent and when
-- the first of them should get there (clock), or nil.
function Acts.callPolice(game,station,reason,count)
 local Sq=require('src.squads');local G=require('src.travelgraph')
 local u=game.universe;local clock=u.clock or 0
 station=L.canonical(station)
 local st=u.squads
 local g=st and st.groups and st.groups['bg/police/'..Sq.system(area(station))]
 if not g then return 0 end
 local sent=Sq.call(game,g,station,clock,reason or 'station calls for help',count or 1)
 local eta
 for _,id in ipairs(g.squads or {}) do
  local q=Sq.get(u,id);local r=q and u.npcs[q.leader]
  if r and q.respond and L.canonical(q.respond.node)==station then
   local at=r.node or r.route and r.route[r.index]
   local t=at and (L.canonical(at)==station and 0 or G.meshTime(at,station,clock,r.speed or 600))
   if not t and at then local path=G.itinerary(at,station,clock);t=path and #path*120 end
   if t and (not eta or clock+t<eta) then eta=clock+t end
  end
 end
 return sent,eta
end

-- Police of the station's owner at the station now: records on it, or
-- flying the last leg and due within `within` seconds (default 20).
function Acts.policeAt(u,station,within)
 local Access=require('src.npc_access')
 station=L.canonical(station)
 local a=area(station);local owner=require('src.reputation').ofNode(station)
 for _,r in pairs(u.npcs or {}) do
  if r.state~='dead' and r.state~='escaped' and r.populationGroup=='patrol' and r.area==a
   and (not owner or r.affiliation==owner) and Access.defending(r,a) then
   local at=r.node or r.route and r.route[r.index]
   if at and L.canonical(at)==station and (r.state~='travel' or (r.arrive or 0)-(u.clock or 0)<(within or 20)) then return true end
  end
 end
 return false
end

-- Free volume in a ship's hold. who: {entity=e} or {record=r}.
local function room(who)
 if who.entity then
  local e=who.entity
  local used=0
  for id,n in pairs(e.cargo or {}) do used=used+(data.items[id] and data.items[id].volume or 1)*n end
  return math.max(0,(e.stats and e.stats.hold or 0)-used)
 end
 local r=who.record
 local cargo=r.ship.cargo or {}
 if r.ship.hold then cargo=Hold.totals(Hold.deserialize(r.ship.hold,function(id) return data.items[id]~=nil end)) end
 local used=0
 for id,n in pairs(cargo) do used=used+(data.items[id] and data.items[id].volume or 1)*n end
 return math.max(0,(Stats.compute(data.hulls[r.ship.hull],r.ship.loadout).hold or 0)-used)
end
Acts.room=room

-- The ship's entity and the station's, when both are in the map.
local function live(game,station,who)
 local e=who.entity or who.record and require('src.live_ships').find(game,who.record.id)
 if not e or e.dead or e.removed or not e.body or e.body:isDestroyed() then return end
 local st=game.locationEntity and game:locationEntity(station)
 if not st or not st.body or st.body:isDestroyed() then return end
 return e,st
end

-- Out of the station's airlock on the ship's side: loose cargo, anyone's
-- to pick up. tag: a cargo tag ({kind='stolen',faction=...}) or nil.
function Acts.eject(game,st,e,id,n,tag)
 local sx,sy=st.body:getPosition();local ex,ey=e.body:getPosition()
 local a=math.atan2(ey-sy,ex-sx)
 local R=(st.def and st.def.radius or 400)+150
 local x,y=sx+math.cos(a)*R,sy+math.sin(a)*R
 local spread=(love.math.random()-.5)*.6
 local pickup=game:pickupView(x,y,id,n,math.cos(a+spread)*40,math.sin(a+spread)*40)
 pickup.tag=tag
 require('src.loose').adopt(game,pickup)
 return n
end

-- Offline: straight into the record's hold.
local function stow(r,id,n,tag)
 if r.ship.hold then
  local h=Hold.deserialize(r.ship.hold,function(x) return data.items[x]~=nil end)
  n=Hold.add(h,id,n,tag and {tag=tag} or nil)
  r.ship.hold=Hold.serialize(h);r.ship.cargo=Hold.totals(h)
 else
  r.ship.cargo=r.ship.cargo or {};r.ship.cargo[id]=(r.ship.cargo[id] or 0)+n
 end
 if tag and tag.kind=='stolen' and n>0 then r.stolenCargo=r.stolenCargo or {};r.stolenCargo[id]=(r.stolenCargo[id] or 0)+n end
 return n
end

-- Goods off the station's shelves to a ship: `share` (0..1) of each good
-- (no ammunition), or the counts in `goods` ({item=n}), no more than the
-- ship's hold could take. Live they go out of the airlock as loose cargo
-- for the ship to pick up; offline into the record's hold. The player is
-- never handed anything from afar. Returns {item=n}, total, and whether
-- it went out as loose cargo.
function Acts.handOver(game,station,who,share,goods,tag)
 local u=game.universe
 local S=require('src.stockpile')
 station=L.canonical(station)
 local e,st=live(game,station,who)
 if who.entity and not e then return {},0,false end
 local space=room(who)
 local taken,total={},0
 for i in ipairs(S.shops(station)) do
  local stock=S.stock(u,station,i)
  local ids={};for id in pairs(goods or stock or {}) do if data.items[id] and not data.items[id].shot then ids[#ids+1]=id end end
  table.sort(ids)
  for _,id in ipairs(ids) do
   local v=math.max(.001,data.items[id].volume or 1)
   local want=goods and (goods[id]-(taken[id] or 0)) or math.floor(S.available(u,station,id,i)*(share or 0))
   local k=math.min(want,S.available(u,station,id,i),math.floor(space/v))
   if k>0 and S.take(u,station,id,k,i) then
    local got=e and Acts.eject(game,st,e,id,k,tag) or stow(who.record,id,k,tag)
    if got<k then S.add(u,station,id,k-got,i) end
    if got>0 then taken[id]=(taken[id] or 0)+got;total=total+got;space=space-got*v end
   end
  end
 end
 return taken,total,e~=nil
end

-- The station nearest the player's ship within hailing range.
function Acts.inReach(game)
 local p=game.player
 if not p or p.dead or not p.body or p.body:isDestroyed() or game.state=='docked' then return nil end
 local px,py=p.body:getPosition()
 local best,bd
 for _,e in ipairs(game.entities) do
  if e.kind=='station' and e.locationId and e.body and not e.body:isDestroyed() then
   local x,y=e.body:getPosition();local d=(x-px)^2+(y-py)^2
   if d<=(T.hailRange+(e.radius or 0))^2 and (not bd or d<bd) then best,bd=e,d end
  end
 end
 return best
end
-- Open a comms script with a station (an entity, or nil for the one in
-- reach). ctx is passed to the script, with ctx.station set.
function Acts.hail(game,script,st,ctx)
 st=st or Acts.inReach(game)
 if not st then return nil,'no station in hailing range' end
 ctx=ctx or {};ctx.station=ctx.station or L.canonical(st.locationId)
 return require('src.comms').open(game,script,st,game.player,ctx)
end

-- Set an NPC record on a station: while r.attackStation is set, a live
-- ship of it makes the station its target and fires on it.
function Acts.attack(r,station) r.attackStation=L.canonical(station) end
function Acts.standDown(r) r.attackStation=nil end

return Acts
