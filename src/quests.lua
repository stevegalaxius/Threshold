local Live=require('src.live_ships')
--[[
	Quests: player work generated from the simulation, kept in its own saved
	records (u.quests). A quest reads world state and acts on it only through
	the levers the simulation already uses (station stock, credits); it never
	reserves or owns a Tasks board offer, so the freight board's churn can't
	make it disappear.

	The board only carries work the freight board can't express: rescues,
	satellite and site jobs, ore contracts (src/ore_quests.lua). A station
	short of goods posts freight orders on the shared board (src/economy.lua),
	which the player takes like any NPC hauler; it posts no separate
	player-only delivery for them.

	Every generator posts the same record shape: kind, giver, item/amount
	or subject, reward, expiry.

	News hooks (src/news.lua, News.check / News.apply), on any quest record:
	  q.news       a condition: the offer is withdrawn once it's false
	  q.onDone     effects when it's completed (stories, shocks, standing)
	  q.onFailed   effects when it fails
]]
local L=require('src.locations')
local Fields=require('src.fields')
local Stock=require('src.stockpile')
local T=require('src.tuning')
local data=require('src.data')
local Q={}

function Q.state(u)
 u.quests=u.quests or {nextId=0,offers={},active={},next=0}
 return u.quests
end
local function stations()
 local list={}
 for _,area in ipairs(Fields.list) do for _,id in ipairs(L.stations(area,'trade')) do list[#list+1]=id end end
 return list
end
local function price(u,key,item) return require('src.markets').price(u,key,item) end
-- What makes two quests the same job: a site job's own key, else by kind.
local function takenKey(q) return q.key or q.kind=='rescue' and 'rescue|'..q.subject or q.giver..'|'..q.item end

-- Generators ---------------------------------------------------------------
-- Each one proposes candidate quests for a station; the arbiter below picks
-- which get posted. keep(u,q,clock) says whether an unaccepted offer still
-- stands; resolve(game,q,clock) settles an active one ('done'/'failed'/nil).
-- layer says which part of the world it reads (Q.LAYERS): the arbiter
-- rotates between layers so a board isn't five of one sort of job.
Q.generators={}
Q.order={'rescue'}
-- simulation: a record or place in a bad state (a stranded ship, a dying
--   satellite). economy: a flow gone wrong (a station short of ore, a drug
--   crisis). director: player attention, steering the world toward a
--   player who has been left alone (B-005); it speaks first when it fires.
Q.LAYERS={'director','simulation','economy'}
function Q.layer(kind) local g=Q.generators[kind];return g and g.layer or 'simulation' end
-- Kinds settled by handing goods over at the giver (Q.deliver).
Q.deliveries={}

-- Rescue: a real stranded record. The station nearest it posts the job;
-- it pays when the ship is no longer stranded while you are beside it, and
-- fails if someone else refuels it first, or it dies.
local function rescueGiver(r,clock)
 local A=require('src.alife');local x,y=A.point(r,clock)
 local best,bd
 for _,id in ipairs(L.stations(r.area,'trade')) do
  local px,py=L.position(id,clock);local d=x and (px-x)^2+(py-y)^2 or 0
  if not bd or d<bd then best,bd=id,d end
 end
 return best
end
Q.generators.rescue={
 label='Rescue',layer='simulation',
 keep=function(u,q,clock)
  local r=(u.npcs or {})[q.subject]
  return r and r.state~='dead' and r.state~='escaped' and r.fuelStatus=='stranded'
 end,
 propose=function(u,st,clock,ctx)
  local list=ctx.stranded[st]
  if not list then return {} end
  local out={}
  local Fuel,D=require('src.reactor_fuel'),require('src.distress')
  for _,r in ipairs(list) do
   if not ctx.taken['rescue|'..r.id] and clock-(r.strandedSince or clock)>=T.rescueMinAge then
    local amount=D.want(r)
    local reward=math.floor(T.rescueBase+amount*price(u,st,Fuel.item())*T.rescueFuelMultiple)
    out[#out+1]={kind='rescue',giver=st,subject=r.id,area=r.area,item=Fuel.item(),amount=amount,
     unit=math.ceil(reward/amount),name=(data.hulls[r.ship and r.ship.hull] or {}).name}
   end
  end
  table.sort(out,function(a,b) return a.subject<b.subject end)
  return out
 end,
 watch=function(game,q,clock)
  local e,_,ox,oy=Live.find(game,q.subject);local p=game.player
  if e and p and not p.dead and e.body and not e.body:isDestroyed() then
   local x,y=e.body:getPosition();x,y=x+ox,y+oy;local px,py=p.body:getPosition()
   if (x-px)^2+(y-py)^2<T.rescueRange^2 then q.near=clock end
  end
 end,
 resolve=function(game,q,clock)
  local r=(game.universe.npcs or {})[q.subject]
  if not r or r.state=='dead' or r.state=='escaped' then return 'failed','The stranded ship was lost' end
  if r.fuelStatus~='stranded' then
   if q.near and clock-q.near<=T.rescueCredit then return 'done','Rescue complete' end
   return 'failed','Someone else reached the stranded ship first'
  end
 end,
}

-- Rewards and reputation ------------------------------------------------------
local function rep() return require('src.reputation') end
function Q.attitude(u,station) return rep().stationAttitude(u,station) end
-- Hostile stations offer you nothing; the rest do.
function Q.willOffer(u,station) return not rep().hostile(Q.attitude(u,station)) end
local function settle(u,q,status,clock,game,text)
 local s=Q.state(u);s.active[q.id]=nil;q.state=status;s.last={id=q.id,status=status,clock=clock}
 local faction=rep().ofNode(q.giver)
 if status=='done' then
  if q.kind=='rescue' then
   local pay=require('src.accounts').pay(u,q.giver,q.unit*q.amount,'quest');u.credits=u.credits+pay;q.paid=pay
   rep().addGoodwill(u,(u.npcs or {})[q.subject],rep().T.goodwillRescue)
  end
  if Q.sites and Q.sites[q.kind] then local pay=require('src.accounts').pay(u,q.giver,q.unit*q.amount,'quest');u.credits=u.credits+pay;q.paid=pay end
  if not q.quiet then rep().addStanding(u,faction,T.questStanding) end
  if q.onDone then require('src.news').apply(u,q.onDone,{quest=q,game=game}) end
  require('src.events').emit('quest_completed',q)
 else
  if not q.quiet then rep().addStanding(u,faction,-T.questFailStanding) end
  if q.onFailed then require('src.news').apply(u,q.onFailed,{quest=q,game=game}) end
  require('src.events').emit('quest_failed',q)
 end
 if game and game.toast and q.kind=='rescue' then
  game:toast(status=='done' and ('Rescue complete: paid %d CR'):format(q.paid or 0) or 'Rescue failed',3)
 elseif game and game.toast and Q.sites and Q.sites[q.kind] then
  game:toast(status=='done' and ('%s: paid %d CR'):format(q.title,q.paid or 0) or (text or 'Job failed'),3)
 end
end
Q.settle=settle

-- Arbiter -----------------------------------------------------------------------
-- Per station: up to T.questSlots open offers, at most T.questKindMax of one
-- kind, each kind waits its cooldown after posting there.
-- Layers first: the director layer speaks first whenever it has something;
-- then a layer that isn't the one that posted last here, then that one.
-- A layer waits T.questLayerCooldown after posting at a station. Within a
-- layer, the kind posted last at the station goes after the others, and
-- weights (T.questWeights, or a location's questWeights) order the rest.
local function weight(st,kind)
 local place=L.byId[st]
 return (place and place.questWeights and place.questWeights[kind]) or T.questWeights[kind] or 1
end
local layerRank={};for i,name in ipairs(Q.LAYERS) do layerRank[name]=i end
local function arbitrate(u,st,clock,ctx,s)
 local cool=s.cooldown[st] or {};s.cooldown[st]=cool
 local layerCool=s.layerCooldown[st] or {};s.layerCooldown[st]=layerCool
 local open,count=ctx.perStation[st] or 0,ctx.perKind[st] or {}
 while open<T.questSlots do
  local kinds={}
  for _,kind in ipairs(Q.order) do
   if (count[kind] or 0)<((T.questKindMaxBy or {})[kind] or T.questKindMax) and clock>=(cool[kind] or 0)
    and clock>=(layerCool[Q.layer(kind)] or 0) then kinds[#kinds+1]=kind end
  end
  local lastLayer=s.lastLayer[st]
  local function rank(layer)
   if layer=='director' then return 0 end
   return (layer==lastLayer and 100 or 0)+(layerRank[layer] or 99)
  end
  table.sort(kinds,function(a,b)
   local ra,rb=rank(Q.layer(a)),rank(Q.layer(b))
   if ra~=rb then return ra<rb end
   -- (the kind posted last in its own layer, so the rotation between
   -- layers doesn't hide it)
   local last=s.lastInLayer[st] or {}
   local la,lb=a==last[Q.layer(a)],b==last[Q.layer(b)]
   if la~=lb then return lb end
   local wa,wb=weight(st,a),weight(st,b)
   if wa~=wb then return wa>wb end
   return a<b
  end)
  local posted=false
  for _,kind in ipairs(kinds) do
   local c=Q.generators[kind].propose(u,st,clock,ctx)[1]
   if c then
    s.nextId=s.nextId+1
    local id='quest/'..s.nextId
    c.id=id;c.age=nil;c.posted=clock;c.expires=clock+T.questOfferLife
    s.offers[id]=c
    ctx.taken[takenKey(c)]=true
    open=open+1;count[kind]=(count[kind] or 0)+1
    local layer=Q.layer(kind)
    cool[kind]=clock+(T.questCooldown[kind] or 0);s.lastKind[st]=kind
    layerCool[layer]=clock+((T.questLayerCooldown or {})[layer] or 0);s.lastLayer[st]=layer
    s.lastInLayer[st]=s.lastInLayer[st] or {};s.lastInLayer[st][layer]=kind
    posted=true;break
   end
  end
  if not posted then break end
 end
end

-- Settle active quests, withdraw stale offers, then let the arbiter post.
function Q.update(u,clock,game)
 local s=Q.state(u);s.cooldown=s.cooldown or {};s.lastKind=s.lastKind or {}
 s.layerCooldown=s.layerCooldown or {};s.lastLayer=s.lastLayer or {};s.lastInLayer=s.lastInLayer or {}
 if clock<(s.next or 0) then return end
 s.next=clock+T.questTick
 local ctx={taken={},perStation={},perKind={},stations=stations(),stranded={}}
 for id,q in pairs(s.active) do
  local g=Q.generators[q.kind]
  local status,text
  if g and g.resolve and game then status,text=g.resolve(game,q,clock) end
  -- (a kind since retired, like the old shortage deliveries: dropped
  -- from a loaded save without a penalty)
  if not g then s.active[id]=nil
  elseif status then settle(u,q,status,clock,game,text)
  elseif clock>q.deadline then settle(u,q,'failed',clock,game)
  else ctx.taken[takenKey(q)]=true end
 end
 for _,kind in ipairs(Q.order) do
  local g=Q.generators[kind]
  if g.prepare then g.prepare(u,clock,ctx) end
 end
 for id,q in pairs(s.offers) do
  local g=Q.generators[q.kind]
  if clock>q.expires or not g or not g.keep(u,q,clock) or q.news and not require('src.news').check(u,q.news) then s.offers[id]=nil
  else
   ctx.taken[takenKey(q)]=true
   ctx.perStation[q.giver]=(ctx.perStation[q.giver] or 0)+1
   local k=ctx.perKind[q.giver] or {};ctx.perKind[q.giver]=k;k[q.kind]=(k[q.kind] or 0)+1
  end
 end
 for id,r in pairs(u.npcs or {}) do
  if r.fuelStatus=='stranded' and r.area and r.state~='dead' and r.state~='escaped' then
   r.strandedSince=r.strandedSince or clock
   local st=rescueGiver(r,clock)
   if st then ctx.stranded[st]=ctx.stranded[st] or {};table.insert(ctx.stranded[st],r) end
  else r.strandedSince=nil end
 end
 for _,st in ipairs(ctx.stations) do arbitrate(u,st,clock,ctx,s) end
end
-- Every simulation tick: things that need a closer eye than once a minute.
function Q.watch(game,clock)
 for _,q in pairs(Q.state(game.universe).active) do
  local g=Q.generators[q.kind]
  if g and g.watch then g.watch(game,q,clock) end
 end
end

-- What the contracts screen shows: offers at this station, best paying first.
function Q.offersAt(u,station)
 local out={}
 if not Q.willOffer(u,station) then return out end
 for _,q in pairs(Q.state(u).offers) do if q.giver==station then out[#out+1]=q end end
 table.sort(out,function(a,b) return a.unit*a.amount>b.unit*b.amount or a.unit*a.amount==b.unit*b.amount and a.id<b.id end)
 return out
end
-- The system a station is in: its planet (a moon's station counts in its
-- planet's system).
function Q.system(station)
 local place=L.byId[station];if not place then return end
 local m=Fields.moons[place.area]
 return m and m.parent or place.area
end
-- The Jobs board: offers from every station in this station's system.
function Q.offersInSystem(u,station)
 local out={};local sys=Q.system(station)
 for _,q in pairs(Q.state(u).offers) do
  if Q.system(q.giver)==sys and Q.willOffer(u,q.giver) then out[#out+1]=q end
 end
 table.sort(out,function(a,b)
  if (a.giver==station)~=(b.giver==station) then return a.giver==station end
  return a.unit*a.amount>b.unit*b.amount or a.unit*a.amount==b.unit*b.amount and a.id<b.id
 end)
 return out
end
function Q.active(u)
 local out={}
 for _,q in pairs(Q.state(u).active) do out[#out+1]=q end
 table.sort(out,function(a,b) return a.deadline<b.deadline or a.deadline==b.deadline and a.id<b.id end)
 return out
end
-- game: needed for jobs that hand you gear (q.give) on accepting.
function Q.accept(u,id,clock,game)
 local s=Q.state(u);local q=s.offers[id]
 if not q then return nil,'Delivery no longer offered' end
 local n=0;for _ in pairs(s.active) do n=n+1 end
 if n>=T.questMaxActive then return nil,('You can hold %d jobs at once'):format(T.questMaxActive) end
 if not Q.willOffer(u,q.giver) then return nil,'This station will not work with you' end
 local site=Q.sites and Q.sites[q.kind]
 if site and site.busy and site.busy(u,q) then s.offers[id]=nil;return nil,'A hauler has already taken this job' end
 local why=site and site.refuse and site.refuse(u,q)
 if why then return nil,why end
 if q.give then
  local p=game and game.player
  if not p or require('src.ship').canFit(p,q.item,1)<1 then return nil,'No room in the hold for the '..(data.items[q.item].name or q.item) end
  require('src.ship').addCargo(p,q.item,1)
 end
 s.offers[id]=nil
 q.state='active';q.accepted=clock;q.deadline=clock+(q.kind=='rescue' and T.rescueDeadline or T.questDeadline);q.delivered=0
 s.active[id]=q
 if q.title then return true,'Accepted: '..q.title end
 if q.kind=='rescue' then return true,'Rescue accepted: bring fuel to the stranded '..(q.name or 'ship')..' in '..q.area end
 return true,'Delivery accepted: bring '..q.amount..' '..(data.items[q.item].name or q.item)..' here'
end
function Q.abandon(u,id,clock,game)
 local s=Q.state(u);local q=s.active[id]
 if not q then return nil,'No such delivery' end
 -- gear the job gave you goes back
 local p=game and game.player
 if q.give and p and (p.cargo[q.item] or 0)>0 then
  local Hold=require('src.inventory.hold')
  if p.hold then Hold.take(p.hold,q.item,1);p.cargo=Hold.totals(p.hold) else p.cargo[q.item]=p.cargo[q.item]-1;if p.cargo[q.item]<=0 then p.cargo[q.item]=nil end end
  require('src.ship').updateMass(p)
 end
 s.active[id]=nil;s.last={id=id,status='abandoned',clock=clock}
 rep().addStanding(u,rep().ofNode(q.giver),-T.questFailStanding)
 return true,'Job abandoned'
end
-- Hand over whatever part of the delivery the player carries, at the giver.
function Q.deliver(game,id,station)
 local u=game.universe;local s=Q.state(u);local q=s.active[id];local p=game.player
 if not q then return nil,'No such delivery' end
 if not Q.deliveries[q.kind] then return nil,'Not a delivery' end
 if station~=q.giver then return nil,'Dock at '..((L.byId[q.giver] or {}).name or q.giver)..' to deliver' end
 local have=p.cargo[q.item] or 0
 local n=math.min(have,q.amount-q.delivered)
 if n<1 then return nil,'No '..(data.items[q.item].name or q.item)..' aboard' end
 local Hold,Ship=require('src.inventory.hold'),require('src.ship')
 if p.hold then
  local got=Hold.take(p.hold,q.item,n);n=got or n;p.cargo=Hold.totals(p.hold)
 else p.cargo[q.item]=have-n;if p.cargo[q.item]<=0 then p.cargo[q.item]=nil end end
 Ship.updateMass(p)
 Stock.add(u,q.giver,q.item,n)
 local pay=require('src.accounts').pay(u,q.giver,n*q.unit,'quest')
 u.credits=u.credits+pay;q.delivered=q.delivered+n;q.paid=(q.paid or 0)+pay
 if q.delivered>=q.amount then settle(u,q,'done',u.clock,game) end
 return true,('Delivered %d: paid %d CR'):format(n,pay)
end
package.loaded['src.quests']=Q -- (the site jobs below require this module)
require('src.quest_sites')(Q)
require('src.sat_quests')
require('src.ore_quests')
require('src.crisis_quests')
return Q
