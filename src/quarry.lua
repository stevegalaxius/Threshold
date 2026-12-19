--[[
	Belt prospecting ('quarry' board work): ambitious miners leave the drills
	to cut ore out of the wild belt rock themselves.

	Only miners with ambition of T.prospectorAmbition or more take it; the
	rest stay on the drills (src/mining.lua). T.quarryCrews jobs stay open in
	each belt system (T.quarryAreas).

	A shift: the crew picks a station in the belt to sell to (any paying
	near the best), undocks there, flies out to a spot of its own in the
	belt's rock band and works it. Where rock round it is awake (near the
	player) it cuts it for real: loose ore first, then ore chips, then the
	biggest close rock; a drill, since only a drill gets plain ore out of a
	chip (src/rock_chips.lua). Elsewhere, and offline, the same work is a
	rate: T.quarryRate ore a second and now and then rare ore
	(T.quarryRarePerHour). Flying out and back are actions, so the offline
	track and a woken ship agree. The shift ends with a full hold or after
	T.quarryShift seconds; it flies back and sells at T.minerOrePay of the
	station's price.
]]
local L,T=require('src.locations'),require('src.tuning')
local data=require('src.data')
local Tasks,Hold=require('src.tasks'),require('src.inventory.hold')
local Actions=require('src.npc_actions')
local Operations=require('src.npc_operations')
local Ore=require('src.ore')
local Q={}

local function mix(area)
 local f=require('src.fields')[area]
 return f and f.mix or {}
end
-- The ore a belt gives: its plain rock's iron, or ice where ice leads.
function Q.item(area)
 local m=mix(area)
 return (m.ice or 0)>(m.rock or 0) and Ore.items.ice or Ore.items.rock
end


-- A station in the belt to sell to (and fly out from): any that pays
-- within T.quarryPriceSpread of the best, picked at random, so the crews
-- don't all crowd the one best buyer.
function Q.buyer(u,r,area,item,pick)
 local Access=require('src.npc_access')
 local list,best={},0
 for _,id in ipairs(L.stations(area,'trade')) do
  if Access.canDock(r,id,u) then
   local p=require('src.markets').price(u,id,item) or 0
   list[#list+1]={id=id,p=p};best=math.max(best,p)
  end
 end
 table.sort(list,function(a,b) return a.id<b.id end)
 local ok={}
 for _,s in ipairs(list) do if s.p>=best*(1-T.quarryPriceSpread) then ok[#ok+1]=s.id end end
 if #ok==0 then return end
 return pick and ok[love.math.random(#ok)] or ok[1]
end

-- Where to sell a shift's ore: the belt station that wants most of it, or
-- with none short of it, the one nearest the ship.
function Q.sellTo(ctx)
 local u,r,t=ctx.u,ctx.r,ctx.r.task
 local Access=require('src.npc_access');local M=require('src.markets')
 local x,y=Actions.actorPosition(ctx)
 local best,need,dist
 for _,id in ipairs(L.stations(t.area,'trade')) do
  if Access.canDock(r,id,u) then
   local n=M.need(u,id,t.item,M.depot(u,id,t.item))
   local sx,sy=L.position(id,ctx.clock)
   local d=x and (sx-x)^2+(sy-y)^2 or 0
   if not best or n>need or n==need and d<dist then best,need,dist=id,n,d end
  end
 end
 return best
end

-- Keep T.quarryCrews jobs posted in every belt system (old buoy-based
-- ones are dropped while nobody holds them).
function Q.seed(u)
 local offers=Tasks.state(u).offers
 for id,o in pairs(offers) do
  if o.kind=='quarry' and not o.owner and L.byId[o.target] and L.byId[o.target].kind~='station' then offers[id]=nil end
 end
 -- crews already on a buoy-based job (older saves) work from their buyer
 for _,r in pairs(u.npcs or {}) do
  local t=r.task
  if t and t.kind=='quarry' and L.byId[t.target] and L.byId[t.target].kind~='station' then t.target=t.source end
 end
 for _,area in ipairs(T.quarryAreas) do
  local station=L.station(area,'trade')
  local count=0
  for _,o in pairs(offers) do if o.kind=='quarry' and o.area==area then count=count+1 end end
  for _=count+1,station and T.quarryCrews or 0 do
   Tasks.post(u,{kind='quarry',source=station,target=station,area=area,item=Q.item(area),cooldown=0})
  end
 end
end

local function carried(r,t)
 local cargo=r.ship.cargo or {}
 return (cargo[t.item] or 0)-(t.retainedCargo or 0)
end

local function add(r,item,n,e)
 if e then return require('src.ship').addCargo(e,item,n) end -- awake: the live hold
 if r.ship.hold then
  local h=Hold.deserialize(r.ship.hold);n=Hold.add(h,item,n)
  r.ship.hold=Hold.serialize(h);r.ship.cargo=Hold.totals(h)
 else
  n=math.min(n,Operations.room(r,item));r.ship.cargo=r.ship.cargo or {}
  r.ship.cargo[item]=(r.ship.cargo[item] or 0)+n
 end
 return n
end

Tasks.register('quarry',{
 requires={capabilities={'cargo','drill'}},
 docks=function(r,id) return r.task.phase=='delivery' and L.canonical(id)==L.canonical(r.task.source) end,
 eligible=function(u,r,o,node)
  if r.populationGroup~='miner' and r.aiProfile~='miner' then return false end
  if (require('src.personality').ensure(r).ambition or 0)<T.prospectorAmbition then return false end
  if not L.byId[o.target] then return false end
  -- the same demand rule as the drills: not while the belt's stations
  -- are already full of this ore
  local buyer=Q.buyer(u,r,o.area,o.item)
  if not buyer then return false end
  local over=require('src.stockpile').count(u,buyer,o.item)-require('src.economy').target(u,buyer,o.item)
  if over>=require('src.markets').depot(u,buyer,o.item) then return false end
  return Operations.room(r,o.item)>0
 end,
 feasible=function(u,r,o,node,clock) return require('src.travelgraph').itinerary(node,o.target,clock)~=nil end,
 -- a keen prospector would rather cut its own rock than queue at a drill
 score=function() return 1 end,
 prepare=function(u,r,t)
  t.source=Q.buyer(u,r,t.area,t.item,true) or t.source
  t.target=t.source
  r.base=t.source
  t.retainedCargo=(r.ship.cargo or {})[t.item] or 0
  r.quarrySkip=nil
  t.phase='quarry';return true
 end,
 plan=function(t,node,clock) return require('src.travelgraph').itinerary(node,t.phase=='delivery' and t.source or t.target,clock) end,
 complete=function(u,r,t,node)
  if t.phase~='delivery' or node~=t.source then return false end
  require('src.mining').sellRare(u,r,node)
  local cargo=r.ship.cargo or {}
  local n=math.max(0,carried(r,t))
  if n<=0 then Tasks.release(u,r,'no ore found',u.clock);return false end
  -- quoted before the ore lands: the station pays full for what it still wanted
  local quote=require('src.markets').sellQuote(u,node,t.item,n,require('src.markets').depot(u,node,t.item))
  require('src.jobs').deliver(u,node,t.item,n);require('src.economy').stat(u,'made',t.item,n)
  local made=u.madeAt or {};u.madeAt=made;local k=L.canonical(node)..'|'..t.item;made[k]=(made[k] or 0)+n
  local pay=require('src.accounts').pay(u,node,math.floor(quote*T.minerOrePay+.5),'bought',t.item)
  pay=require('src.squads').cut(u,r,pay)
  r.credits=(r.credits or 0)+pay;r.miningEarnings=(r.miningEarnings or 0)+pay
  r.quarryEarnings=(r.quarryEarnings or 0)+pay
  cargo[t.item]=(cargo[t.item] or 0)-n
  if cargo[t.item]<=0 then cargo[t.item]=nil end
  if r.ship.hold then
   local h=Hold.deserialize(r.ship.hold,function(id)return data.items[id]~=nil end)
   Hold.sync(h,cargo);r.ship.hold=Hold.serialize(h)
  end
  return true
 end,
})

---------------------------------------------------------------- live rock

-- Rock worth cutting: ore-bearing belt rock (or ice), an ore chip, or rock
-- whose gold has been cut open. Never drill-site rock, never barren stone.
local function oreRock(o)
 if o.kind~='asteroid' or o.dead or o.removed or o.miningId or o.giant then return false end
 if not o.body or o.body:isDestroyed() then return false end
 if o.chip then return o.chip~='dust' end
 return o.ore or (o.rare and require('src.rock_chips').exposed(o)) or false
end
Q.oreRock=oreRock

Actions.registerTarget('orerock',{resolve=function(ctx,t)
 local game=ctx.game
 if not ctx.e or not game then return end
 if require('src.prospect').givenUp(ctx,'rock/'..t.id) then return {done=true,x=0,y=0} end
 for _,o in ipairs(game.entities) do
  if o.id==t.id then
   if not oreRock(o) then return {done=true,x=0,y=0} end
   local x,y=o.body:getPosition()
   local vx,vy=o.body:getLinearVelocity()
   return {entity=o,x=x,y=y,vx=vx,vy=vy,radius=o.radius}
  end
 end
end})

-- Close in nose-first and drill, firing only with a clear line to it.
Actions.registerOperation('quarry',{
 keepDistance=true,
 distance=function(ctx,target) return (target.radius or 0)+(ctx.e and ctx.e.noseX or 60)+25 end,
 inRange=function(ctx,target)
  local e=ctx.e;local x,y=e.body:getPosition()
  return math.sqrt((target.x-x)^2+(target.y-y)^2)<=(target.radius or 0)+(e.halfLength or 60)*1.6
 end,
 online=function(ctx,target)
  local e,rock=ctx.e,target.entity
  if not rock or not oreRock(rock) then return 'done' end
  local x,y=e.body:getPosition();local angle=e.body:getAngle()
  local diff=(math.atan2(target.y-y,target.x-x)-angle+math.pi)%(2*math.pi)-math.pi
  local hit=ctx.game:raycast(x+math.cos(angle)*e.halfLength,y+math.sin(angle)*e.halfLength,target.x,target.y,e)
  e.intent.aimX,e.intent.aimY=target.x,target.y
  e.intent.firePrimary=math.abs(diff)<.18 and (not hit or hit.entity==rock or oreRock(hit.entity))
  e.intent.targetDist=nil
  ctx.r.taskStatus='cutting ore'
  return 'running'
 end,
 offline=function() return 'done' end,
 missing=function() return 'done' end,
})

-- Where in the belt a crew works this shift: a point in the field's rock
-- band (or, a field with no band, its rocky middle), picked once a shift.
local function pickSpot(r,t,clock)
 local f=require('src.fields')[t.area] or {}
 local lo,hi
 if f.belt then lo,hi=f.belt[1],f.belt[2] else lo,hi=(f.radius or 20000)*.3,(f.radius or 20000)*.8 end
 local a=love.math.random()*math.pi*2
 local d=lo+(hi-lo)*love.math.random()
 t.spot={x=math.cos(a)*d,y=math.sin(a)*d}
 return t.spot
end
Actions.registerTarget('beltspot',{resolve=function(ctx,t)
 local r=ctx.u.npcs[t.id];local s=r and r.task and r.task.kind=='quarry' and r.task.spot
 if not s then return end
 return {x=s.x,y=s.y,vx=0,vy=0}
end})

-- Work the belt at the spot. Offline (and online with no awake rock in
-- reach: rock only has a body near the player) that's the rate; online
-- with live rock round it, nextAction picks the rock to cut instead.
local function rate(ctx,dt)
 local r,t=ctx.r,ctx.r.task
 t.yieldCarry=(t.yieldCarry or 0)+dt*T.quarryRate
 local n=math.floor(t.yieldCarry)
 if n>0 then t.yieldCarry=t.yieldCarry-n;add(r,t.item,n,ctx.e) end
 if love.math.random()<dt/3600*T.quarryRarePerHour then
  local m=mix(t.area)
  local rare=Ore.rare[(m.ice or 0)>(m.rock or 0) and 'ice' or 'rock']
  if Operations.room(r,rare)>0 then add(r,rare,1,ctx.e) end
 end
 r.taskStatus='prospecting'
end
local function done(ctx)
 local t=ctx.r.task
 local full=(ctx.e and require('src.ship').canFit(ctx.e,t.item,1) or Operations.room(ctx.r,t.item))<=0
 return full or ctx.clock>=(t.shiftEnd or math.huge)
end
Actions.registerOperation('belt',{
 distance=function() return 0 end,
 maxStep=60,
 offline=function(ctx,target,dt)
  rate(ctx,dt)
  return done(ctx) and 'done' or 'running'
 end,
 online=function(ctx,target,dt)
  if done(ctx) then return 'done' end
  -- live rock to cut: hand back to nextAction to pick it
  if ctx.clock>=(ctx.r.resourceScanAt or 0) then
   ctx.r.resourceScanAt=ctx.clock+T.miningScan
   if Q.liveTarget(ctx) then return 'done' end
  end
  rate(ctx,dt)
  return 'running'
 end,
})

-- Online: the best thing to cut or collect near the ship, or nil.
function Q.liveTarget(ctx)
 local e,game,t=ctx.e,ctx.game,ctx.r.task
 local x,y=e.body:getPosition()
 local range2=T.quarryRange^2
 local best,bestScore
 -- loose ore first: it's already cut
 for id,rec in pairs(require('src.jobs').state(ctx.u).resources) do
  if rec.kind=='loot' and not rec.site and rec.area==ctx.r.area and (rec.count or 0)>0 and (rec.item==t.item or Ore.isRare(rec.item)) then
   local target=Actions.targets.resource.resolve(ctx,{id=id})
   if target and not target.done and Actions.available(ctx,target) then
    local d=(target.x-x)^2+(target.y-y)^2
    if d<range2 and (not best or d<bestScore) then best,bestScore=id,d end
   end
  end
 end
 if best then return {kind='work',operation='collect',target={provider='resource',id=best,expected='loot'}} end
 -- then chips, then rock: big and close first
 for _,o in ipairs(game.entities) do
  if oreRock(o) and not (ctx.r.quarrySkip or {})['rock/'..o.id] then
   local ox,oy=o.body:getPosition()
   local d=(ox-x)^2+(oy-y)^2
   if d<range2 then
    local score=(o.chip and 1e6 or o.radius*o.radius)/(math.sqrt(d)+500)
    if not best or score>bestScore then best,bestScore=o,score end
   end
  end
 end
 if best then return {kind='work',operation='quarry',target={provider='orerock',id=best.id}} end
end

-- A shift: undock at the buyer, fly out to a spot in the belt, work there
-- (cutting live rock when it's awake round the ship), fly back and dock.
function Q.nextAction(ctx)
 local r,t=ctx.r,ctx.r.task
 if r.state~='idle' or r.node~=t.target then return end
 if t.phase=='delivery' then
  -- back alongside the station first (an approach, so the offline track
  -- and the woken ship agree), then in to dock
  if r.action and r.action.kind=='approach' then return r.action end
  if not t.home then
   t.home=true
   return {kind='approach',target={provider='location',id=t.source}}
  end
  require('src.npc').travel(ctx.game,r,t.source,ctx.clock)
  return
 end
 t.shiftEnd=t.shiftEnd or ctx.clock+T.quarryShift
 if not t.spot then pickSpot(r,t,ctx.clock) end
 if done(ctx) and not (r.action and r.action.kind=='work' and r.action.operation~='belt') then
  t.phase='delivery';t.home=nil;r.action=nil
  t.source=Q.sellTo(ctx) or t.source
  return Q.nextAction(ctx)
 end
 if r.action and r.action.kind=='work' then return r.action end
 if ctx.e and ctx.clock>=(r.resourceScanAt or 0) then
  r.resourceScanAt=ctx.clock+T.miningScan
  local spec=Q.liveTarget(ctx)
  if spec then return spec end
 end
 return {kind='work',operation='belt',target={provider='beltspot',id=r.id}}
end
Tasks.definitions.quarry.nextAction=Q.nextAction

return Q
