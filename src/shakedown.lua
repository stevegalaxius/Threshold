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
-- seen: a demander's guess at the station's guns instead of the true
-- figure (Shake.guess), for picking targets.
function Shake.answer(u,station,who,seen)
 local p=L.byId[L.canonical(station)]
 if not p or p.kind~='station' then return 'refuse',0 end
 if (p.uses or {}).military then return 'refuse',0 end
 local guns=seen or require('src.encounters').stationDps(station)
 local ratio=guns/math.max(1,who and firepower(who) or 1)
 if ratio>=T.shakedownStandFirm then return 'refuse',0 end
 return 'pay',T.shakedownShare*(1-ratio/T.shakedownStandFirm)
end

-- What a crew thinks a station's guns are worth: a turret count read off
-- the hull from a distance, so off by up to T.shakedownGuess either way,
-- the same mistake each time for one crew and station. It can pick a
-- station that then refuses.
function Shake.guess(station,r)
 local h=5381;local key=tostring(r and r.id)..'|'..L.canonical(station)
 for i=1,#key do h=(h*33+key:byte(i))%2147483647 end
 local off=((h%2001)/1000-1)*T.shakedownGuess
 return require('src.encounters').stationDps(station)*math.max(0,1+off)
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

-- Where the demander is, live: its entity (the player's, or a woken NPC's)
-- and the station's own, when both are in the map. Then the tribute is
-- real cargo pushed out of the station for the demander to pick up, as a
-- robbed ship jettisons (src/robbery.lua); otherwise (offline) it is the
-- instant handover the offline robbery makes (src/encounters.lua).
local function live(game,station,who)
 local e=who.entity or who.record and require('src.live_ships').find(game,who.record.id)
 if not e or e.dead or e.removed or not e.body or e.body:isDestroyed() then return end
 local st=game.locationEntity and game:locationEntity(station)
 if not st or not st.body or st.body:isDestroyed() then return end
 return e,st
end

-- Out of the station's airlock on the demander's side: loose cargo,
-- tagged stolen, anyone's to pick up.
local function eject(game,st,e,id,n,tag)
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

-- Offline: straight into the record's hold, tagged stolen.
local function stow(r,id,n,tag)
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

-- Off the shelves: up to `share` of each good (no ammunition), no more
-- than the demander's hold could take. Returns {item=n}, total, and
-- whether it went out as loose cargo (live) or into the hold (offline).
local function hand(game,station,who,share)
 local u=game.universe
 local S=require('src.stockpile')
 local owner=require('src.reputation').ofNode(station)
 local tag=owner and {kind='stolen',faction=owner} or nil
 local e,st=live(game,station,who)
 -- (the player is always live: no hold of theirs is filled from afar)
 if who.entity and not e then return {},0,false end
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
    local got=e and eject(game,st,e,id,k,tag) or stow(who.record,id,k,tag)
    if got<k then S.add(u,station,id,k-got,i) end
    if got>0 then taken[id]=(taken[id] or 0)+got;total=total+got;space=space-got*v end
   end
  end
 end
 return taken,total,e~=nil
end

-- Call the station's faction police to it. Returns squads sent.
local function callPolice(game,station,clock)
 local Sq=require('src.squads')
 local st=game.universe.squads
 local g=st and st.groups and st.groups['bg/police/'..Sq.system(area(station))]
 if not g then return 0 end
 return Sq.call(game,g,L.canonical(station),clock,'station threatened',1)
end

-- Make the demand. Returns outcome ('paid' or 'refused'), {item=n},
-- total, and loose (true: pushed out as cargo to collect, not stowed).
function Shake.demand(game,station,who)
 local u=game.universe;local clock=u.clock or 0
 station=L.canonical(station)
 local answer,share=Shake.answer(u,station,who)
 local taken,total,loose={},0,false
 if answer=='pay' then taken,total,loose=hand(game,station,who,share) end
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
 return outcome,taken,total,loose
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
