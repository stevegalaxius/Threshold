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
-- The first look, before any demand: would it pay at all ('pay' or
-- 'refuse'), and about what share. For picking a target and for the
-- player's view; the standoff itself (Shake.weigh) is what decides.
-- seen: a demander's guess at the station's guns instead of the true
-- figure (Shake.guess).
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

-- Call the station's faction police to it. Returns squads sent and when
-- the first of them should get there (clock), or nil.
local function callPolice(game,station,clock)
 local Sq=require('src.squads');local G=require('src.travelgraph')
 local u=game.universe
 local st=u.squads
 local g=st and st.groups and st.groups['bg/police/'..Sq.system(area(station))]
 if not g then return 0 end
 local sent=Sq.call(game,g,L.canonical(station),clock,'station threatened',1)
 local eta
 for _,id in ipairs(g.squads or {}) do
  local q=Sq.get(u,id);local r=q and u.npcs[q.leader]
  if r and q.respond and L.canonical(q.respond.node)==L.canonical(station) then
   local at=r.node or r.route and r.route[r.index]
   local t=at and (L.canonical(at)==L.canonical(station) and 0 or G.meshTime(at,station,clock,r.speed or 600))
   if not t and at then local path=G.itinerary(at,station,clock);t=path and #path*120 end
   if t and (not eta or clock+t<eta) then eta=clock+t end
  end
 end
 return sent,eta
end

-- Police of the station's owner at the station now (records on it, or
-- flying the last leg to it).
local function policeAt(u,station)
 local Access=require('src.npc_access')
 local a=area(station);local owner=require('src.reputation').ofNode(station)
 for _,r in pairs(u.npcs or {}) do
  if r.state~='dead' and r.state~='escaped' and r.populationGroup=='patrol' and r.area==a
   and (not owner or r.affiliation==owner) and Access.defending(r,a) then
   local at=r.node or r.route and r.route[r.index]
   if at and L.canonical(at)==station and (r.state~='travel' or (r.arrive or 0)-(u.clock or 0)<T.shakedownPoliceClose) then return true end
  end
 end
 return false
end

Shake.policeAt=policeAt

-- Standoffs ------------------------------------------------------------------
-- A demand is a standoff (u.standoffs[station], saved), not a single
-- answer: the station has until the deadline (T.shakedownWindow) to give
-- in, and weighs it again as things change (Shake.weigh):
--   guns   its own (with rounds in them) against the demander's
--   police how soon its called police get there, and whether they're here
--   pressure  what the demander's fire on it has done (Shake.hit), the
--          only thing the demander can do to make it give in faster
-- Its stance: 'pay' (gives in: the whole share), 'counter' (offers a
-- smaller cut now), 'stall' (help will come before the deadline: it
-- talks), 'refuse'. At the deadline a stall or a refusal is a refusal, a
-- counter the cut it offered, a pay the share. The demander can take a
-- counter, back off, or press it with fire. Online the player does this
-- through the comms (src/dialogs/shakedown.lua) and a live NPC by flying
-- at the station and shooting (src/security.lua S.target); offline
-- Shake.settle plays the same steps out at once.

local function demanderId(who) return who.entity and 'player' or who.record.id end
local function whoOf(game,so)
 if so.demander=='player' then return game.player and {entity=game.player} end
 local r=game.universe.npcs[so.demander]
 return r and r.state~='dead' and r.state~='escaped' and {record=r} or nil
end
Shake.whoOf=whoOf
function Shake.standoff(u,station) local s=u.standoffs and u.standoffs[L.canonical(station)];return s and not s.closed and s or nil end

-- The station's stance now, and the share it would hand over.
function Shake.weigh(game,so,who)
 local u=game.universe;local clock=u.clock or 0
 local station=so.station
 local p=L.byId[station]
 if (p.uses or {}).military then return 'refuse',0 end
 if Shake.policeAt(u,station) then return 'refuse',0 end
 local guns=require('src.encounters').stationDps(station,u)
 local ratio=guns/math.max(1,firepower(who))
 local firm=ratio/T.shakedownStandFirm          -- 0: no guns, 1: outguns the demander
 if firm>=1 then return 'refuse',0 end
 -- nerve: its guns, and help on the way before the deadline
 local help=so.policeAt and so.policeAt<=so.deadline
 local nerve=firm+(help and T.shakedownHelpNerve or 0)
 if so.pressure>=nerve then return 'pay',so.share end
 if help then return 'stall',0 end
 -- a cut, bigger the harder it's pressed
 local cut=so.share*(1-firm)*math.min(1,T.shakedownCounter+so.pressure)
 return 'counter',cut
end

-- Open a standoff: the demand is made, the police are called.
function Shake.open(game,station,who)
 local u=game.universe;local clock=u.clock or 0
 station=L.canonical(station)
 local ok,why=Shake.can(u,station,who)
 if not ok then return nil,why end
 local sent,eta=callPolice(game,station,clock)
 local so={station=station,demander=demanderId(who),share=T.shakedownShare,opened=clock,
  deadline=clock+T.shakedownWindow,pressure=0,police=sent,policeAt=eta}
 u.standoffs=u.standoffs or {};u.standoffs[station]=so
 u.shakedowns=u.shakedowns or {};u.shakedowns[station]=clock+T.shakedownCooldown
 if who.record then who.record.shakedown={station=station} end
 so.stance,so.offer=Shake.weigh(game,so,who)
 -- (a refusal is final at once: there's nothing to talk about)
 if so.stance=='refuse' then Shake.close(game,so,'refused') end
 require('src.alife_trace').note(who.record or {id='player'},clock,'shakedown',('demand at %s: %s, %d squads called'):format(station,so.stance,sent))
 return so
end

-- The demander's fire on the station (Game:damage): pressure on it.
function Shake.hit(game,station,source,amount)
 local u=game.universe
 local so=Shake.standoff(u,station)
 if not so or amount<=0 then return end
 local id=source and (source.isPlayer and 'player' or source.alifeId)
 if id~=so.demander then return end
 so.pressure=so.pressure+amount/T.shakedownPressure
 local who=whoOf(game,so)
 if who then so.stance,so.offer=Shake.weigh(game,so,who) end
end

-- The demander takes what is on offer now (a counter's cut, or the whole
-- share once it gives in).
function Shake.accept(game,so)
 if not so or so.closed then return end
 local who=whoOf(game,so)
 so.stance,so.offer=Shake.weigh(game,so,who)
 if so.stance=='pay' or so.stance=='counter' and so.offer>0 then return Shake.close(game,so,'paid',so.offer) end
 return Shake.close(game,so,'refused')
end
function Shake.backOff(game,so) if so and not so.closed then return Shake.close(game,so,'backed off') end end

-- At the deadline (or when the demander calls it): its stance decides.
function Shake.finish(game,so)
 if not so or so.closed then return end
 local who=whoOf(game,so)
 if not who then return Shake.close(game,so,'backed off') end
 so.stance,so.offer=Shake.weigh(game,so,who)
 if so.stance=='pay' or so.stance=='counter' and so.offer>0 then return Shake.close(game,so,'paid',so.offer) end
 return Shake.close(game,so,'refused')
end

-- Barred: a station won't let a ship that shook it down (or tried) dock
-- for T.shakedownBar. x: a record, an entity, or 'player'.
function Shake.barred(u,station,x)
 if not station or not u.shakeBarred then return false end
 local id=x=='player' and 'player' or type(x)=='table' and (x.isPlayer and 'player' or x.alifeId or x.id) or x
 local list=u.shakeBarred[L.canonical(station)]
 return list and id and (list[id] or 0)>(u.clock or 0) or false
end
local function bar(u,station,id)
 u.shakeBarred=u.shakeBarred or {}
 local list=u.shakeBarred[station] or {};u.shakeBarred[station]=list
 list[id]=(u.clock or 0)+T.shakedownBar
 -- (old bars go)
 for k,t in pairs(list) do if t<=(u.clock or 0) then list[k]=nil end end
end

-- The end of it: the tribute out, the consequences, the record.
function Shake.close(game,so,outcome,share)
 local u=game.universe;local clock=u.clock or 0
 local station=so.station
 so.closed=true;so.outcome=outcome
 local who=whoOf(game,so)
 local taken,total,loose={},0,false
 if outcome=='paid' and who then taken,total,loose=hand(game,station,who,share or so.share) end
 so.taken,so.total,so.loose=taken,total,loose
 if u.standoffs then u.standoffs[station]=nil end
 local r=who and who.record
 if r then r.shakedown=nil;r.shakedownDone={station=station,outcome=outcome,total=total,loose=loose} end
 local Rep=require('src.reputation')
 local owner=Rep.ofNode(station)
 -- the station remembers: no docking for a while, and (an NPC) a ship it
 -- counts as having attacked it, which its guns and police answer
 bar(u,station,so.demander)
 if r then require('src.aggression').record(u,r.id,station,area(station),clock,'shakedown',station) end
 if so.demander=='player' then
  -- (even backing off: the threat was made, and the station remembers)
  Rep.addHeat(u,station,T.shakedownHeat)
  Rep.addStanding(u,owner,-T.shakedownStanding)
 elseif r and r.wildcat and outcome=='paid' then require('src.wildcats').harm(u,r) end
 require('src.simulation_history').note(u,'shakedown',clock,area(station),{so.demander},
  {outcome=outcome,taken=taken,units=total,police=so.police,pressure=so.pressure},station)
 local name=L.get(station).name
 local N,Outlets=require('src.news'),require('data.outlets')
 local headline=outcome=='paid' and ('%s pays off armed raiders'):format(name)
  or outcome=='refused' and ('%s holds off armed raiders'):format(name)
  or ('Armed raiders threaten %s, then leave'):format(name)
 for _,o in ipairs(Outlets.order) do
  if N.covers(u,o,area(station)) then
   N.publish(u,{outlet=o,kind='site',area=area(station),station=station,headline=headline,
    fact='shakedown:'..station..':'..math.floor(so.opened)})
  end
 end
 require('src.alife_trace').note(r or {id='player'},clock,'shakedown',('%s at %s: %d units'):format(outcome,station,total))
 return outcome,taken,total,loose
end

-- Live standoffs each step: deadlines, a demander gone or out of reach.
function Shake.update(game)
 local u=game.universe
 for station,so in pairs(u.standoffs or {}) do
  if not so.closed then
   local who=whoOf(game,so)
   if not who then Shake.close(game,so,'backed off')
   elseif (u.clock or 0)>=so.deadline then Shake.finish(game,so)
   else
    so.stance,so.offer=Shake.weigh(game,so,who)
    -- (its police got there: that's the end of the talking)
    if so.stance=='refuse' then Shake.close(game,so,'refused')
    -- an NPC demander answers as offline (Shake.settle): it takes a pay
    -- or a good enough cut, backs off from a stall, and presses (its AI
    -- fires on the station: src/security.lua) for anything less
    elseif who.record and not who.record.shakedown then Shake.backOff(game,so)
    elseif who.record then
     if so.stance=='pay' or so.stance=='counter' and so.offer>=so.share*T.shakedownTakeCut then Shake.accept(game,so)
     elseif so.stance=='stall' then Shake.backOff(game,so) end
    end
   end
  end
 end
end

-- Offline: the same standoff played out at once. The demander (an NPC)
-- takes a counter worth T.shakedownTakeCut of the share or more; short of
-- that it presses, firing for the window (its fire, the station's
-- answering guns, under T.offlineStationAccuracy), unless the police
-- will be there first, in which case it gives up.
function Shake.settle(game,station,who)
 local so,why=Shake.open(game,station,who)
 if not so then return 'refused',{},0,false,why end
 if so.closed then return so.outcome,so.taken,so.total,so.loose end
 local u=game.universe
 if so.stance=='pay' then return Shake.close(game,so,'paid',so.share) end
 if so.stance=='counter' and so.offer>=so.share*T.shakedownTakeCut then return Shake.close(game,so,'paid',so.offer) end
 if so.stance=='stall' then return Shake.close(game,so,'backed off') end
 -- press: a window of fire both ways
 local E=require('src.encounters')
 local r=who.record
 local mine=firepower(who)*T.shakedownWindow*T.offlineStationAccuracy
 local theirs=E.stationDps(so.station,u)*T.shakedownWindow*T.offlineStationAccuracy
 require('src.station_arms').spend(u,so.station,T.shakedownWindow)
 if r and theirs>0 then
  r.ship.armor=math.max(1,(r.ship.armor or 1)-theirs*T.offlineCombatHit)
  require('src.aggression').record(u,r.id,so.station,area(so.station),u.clock or 0,'shakedown',so.station)
 end
 so.pressure=so.pressure+mine/T.shakedownPressure
 return Shake.finish(game,so)
end

-- Kept for callers that want it settled in one go (offline).
function Shake.demand(game,station,who) return Shake.settle(game,station,who) end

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
