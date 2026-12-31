-- Shakedowns: one rule for anyone, NPC or player, who threatens a station
-- for tribute. The demander has to be armed and at the station. The
-- station decides at once (Shake.answer): a military post, or one whose
-- guns outmatch the demander's, refuses; a weaker one pays, handing over
-- a share of what is on its shelves (up to T.shakedownShare, less the
-- better it is armed), as much as the demander's hold takes. Paid or not,
-- it calls its faction's police to the station (src/squads.lua S.call), and the demander gets heat there and loses
-- standing with the station's owner, so the police come for it.
--
-- Wildcats do it to the outposts of their planet (src/wildcats.lua
-- W.outpostRaid); the player does it by hailing a station with C when no
-- ship is in range (the comms script in src/dialogs/shakedown.lua).
local T=require('src.tuning')
local L=require('src.locations')
local data=require('src.data')
local Hold=require('src.inventory.hold')
local Stats=require('src.stats')
local Shake={}

local function area(station) return L.get(station).area end

-- Damage per second a demander brings: an NPC's as the offline fights
-- count it (src/encounters.lua E.profile), the player's from its guns.
local function firepower(who)
 if who.record then return require('src.encounters').profile(who.record).dps end
 local dps=0
 for _,sw in ipairs(who.entity.weapons or {}) do
  local w=sw.w or sw.module and sw.module.weapon
  if w and w.kind~='drone' then
   local hit=w.damage or 0
   local ammo=sw.module and w.kind~='laser' and data.ammoFor(sw.module)
   if ammo and data.items[ammo] and data.items[ammo].shot then hit=data.items[ammo].shot.damage end
   dps=dps+(w.fireRate or 1)*hit
  end
 end
 return dps
end
Shake.firepower=firepower

-- 'pay' or 'refuse', and the share of its shelves it hands over. The
-- station weighs its own guns (src/station_arms.lua) against the
-- demander's: armed to the teeth it refuses, weakly armed it pays, the
-- less the better armed it is. A military post never pays. The same
-- answer whoever asks.
function Shake.answer(u,station,who)
 local p=L.byId[L.canonical(station)]
 if not p or p.kind~='station' then return 'refuse',0 end
 if (p.uses or {}).military then return 'refuse',0 end
 local guns=require('src.encounters').stationDps(station)
 local ratio=guns/math.max(1,who and firepower(who) or 1)
 if ratio>=T.shakedownStandFirm then return 'refuse',0 end
 return 'pay',T.shakedownShare*(1-ratio/T.shakedownStandFirm)
end

-- Can `who` make a demand of station? who = {record=r} or {entity=e} (the
-- player's ship). Returns true, or false and why.
function Shake.can(u,station,who)
 local p=L.byId[L.canonical(station)]
 if not p or p.kind~='station' then return false,'not a station' end
 local Access=require('src.npc_access')
 if who.record then
  if not Access.capabilities(who.record).armed then return false,'unarmed' end
 else
  local e=who.entity
  local armed=false
  for _,w in ipairs(e.weapons or {}) do if w then armed=true;break end end
  if not armed then return false,'unarmed' end
 end
 if (u.shakedowns or {})[L.canonical(station)] and u.clock<u.shakedowns[L.canonical(station)] then return false,'already shaken down' end
 return true
end

-- Free volume in the demander's hold.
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

-- Into the demander's hold, tagged stolen from the station's owner.
-- Returns how many fitted.
local function give(game,who,id,n,tag)
 if who.entity then return require('src.ship').addCargo(who.entity,id,n,tag) end
 local r=who.record
 if r.ship.hold then
  local h=Hold.deserialize(r.ship.hold,function(x) return data.items[x]~=nil end)
  n=Hold.add(h,id,n,tag and {tag=tag} or nil)
  r.ship.hold=Hold.serialize(h);r.ship.cargo=Hold.totals(h)
 else
  r.ship.cargo=r.ship.cargo or {};r.ship.cargo[id]=(r.ship.cargo[id] or 0)+n
 end
 if n>0 then r.stolenCargo=r.stolenCargo or {};r.stolenCargo[id]=(r.stolenCargo[id] or 0)+n end
 return n
end

-- Off the shelves: T.shakedownShare of each good (no ammunition), hold
-- allowing. Returns {item=n}, total.
local function hand(game,station,who,share)
 local u=game.universe
 local S=require('src.stockpile')
 local owner=require('src.reputation').ofNode(station)
 local tag=owner and {kind='stolen',faction=owner} or nil
 local space=room(who)
 local taken,total={},0
 for i in ipairs(S.shops(station)) do
  local stock=S.stock(u,station,i)
  local ids={};for id in pairs(stock or {}) do if data.items[id] and not data.items[id].shot then ids[#ids+1]=id end end
  table.sort(ids)
  for _,id in ipairs(ids) do
   local v=math.max(.001,data.items[id].volume or 1)
   local k=math.min(math.floor(S.available(u,station,id,i)*share),math.floor(space/v))
   if k>0 and S.take(u,station,id,k,i) then
    local got=give(game,who,id,k,tag)
    if got<k then S.add(u,station,id,k-got,i) end
    if got>0 then taken[id]=(taken[id] or 0)+got;total=total+got;space=space-got*v end
   end
  end
 end
 return taken,total
end

-- Call the station's faction police to it. Returns squads sent.
local function callPolice(game,station,clock)
 local Sq=require('src.squads')
 local st=game.universe.squads
 local g=st and st.groups and st.groups['bg/police/'..Sq.system(area(station))]
 if not g then return 0 end
 return Sq.call(game,g,L.canonical(station),clock,'station threatened',1)
end

-- Make the demand. Returns outcome ('paid' or 'refused'), {item=n}, total.
function Shake.demand(game,station,who)
 local u=game.universe;local clock=u.clock or 0
 station=L.canonical(station)
 local answer,share=Shake.answer(u,station,who)
 local taken,total={},0
 if answer=='pay' then taken,total=hand(game,station,who,share) end
 local outcome=answer=='pay' and 'paid' or 'refused'
 u.shakedowns=u.shakedowns or {};u.shakedowns[station]=clock+T.shakedownCooldown
 local Rep=require('src.reputation')
 local owner=Rep.ofNode(station)
 local id
 if who.entity then
  id='player'
  Rep.addHeat(u,station,T.shakedownHeat)
  Rep.addStanding(u,owner,-T.shakedownStanding)
 else
  id=who.record.id
  if who.record.wildcat then require('src.wildcats').harm(u,who.record) end
 end
 local sent=callPolice(game,station,clock)
 require('src.simulation_history').note(u,'shakedown',clock,area(station),{id},{outcome=outcome,taken=taken,units=total,police=sent},station)
 local name=L.get(station).name
 local N,Outlets=require('src.news'),require('data.outlets')
 for _,o in ipairs(Outlets.order) do
  if N.covers(u,o,area(station)) then
   N.publish(u,{outlet=o,kind='site',area=area(station),station=station,
    headline=outcome=='paid' and ('%s pays off armed raiders'):format(name) or ('%s holds off armed raiders'):format(name),
    fact='shakedown:'..station..':'..math.floor(clock)})
  end
 end
 require('src.alife_trace').note(who.record or {id='player'},clock,'shakedown',('%s at %s: %d units, %d squads called'):format(outcome,station,total,sent))
 return outcome,taken,total
end

-- The player's side: the station nearest the ship within hailing range.
function Shake.stationInReach(game)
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
function Shake.hail(game)
 local st=Shake.stationInReach(game)
 if not st then return nil,'no ship or station in hailing range' end
 return require('src.comms').open(game,'shakedown',st,game.player,{station=L.canonical(st.locationId),quiet=true})
end

return Shake
