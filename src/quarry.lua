--[[
	Belt prospecting ('quarry' board work): ambitious miners leave the drills
	to cut ore out of the wild belt rock themselves.

	A quarry job sends a miner to a trade buoy out in a belt system
	(T.quarryAreas). Only miners with ambition of T.prospectorAmbition or more
	take it; the rest stay on the drills (src/mining.lua).

	Online it works the live belt round the buoy: loose ore first, then ore
	chips, then whole ore rock, the biggest close ones first (a gold core it
	cuts into is a windfall; rare ore is sold too). Drills, not guns: only
	a drill gets plain ore out of a chip (src/rock_chips.lua).

	Offline there's no live rock, so the same shift yields ore at
	T.quarryRate units a second of work, and now and then a unit of rare
	ore (T.quarryRarePerHour).

	Online, where no rock round it is awake (rock only has a body near the
	player), it works the sleeping belt at the offline rate. A shift ends
	with a full hold or after T.quarryShift seconds. The ore goes to whichever
	trade station in the belt pays most for it, at T.minerOrePay of its price.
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

function Q.buoys(area)
 local list={}
 for id,l in pairs(L.byId) do if l.area==area and l.kind=='buoy' then list[#list+1]=id end end
 table.sort(list)
 return list
end

-- The station in the belt that pays most for the ore (and lets this ship dock).
function Q.buyer(u,r,area,item)
 local Access=require('src.npc_access')
 local best,price
 for _,id in ipairs(L.stations(area,'trade')) do
  if Access.canDock(r,id,u) then
   local p=require('src.markets').price(u,id,item) or 0
   if not best or p>price or p==price and id<best then best,price=id,p end
  end
 end
 return best,price
end

-- Keep T.quarryCrewsPerBuoy jobs posted at every buoy in the belt systems.
function Q.seed(u)
 local offers=Tasks.state(u).offers
 for _,area in ipairs(T.quarryAreas) do
  for _,buoy in ipairs(Q.buoys(area)) do
   local count=0
   for _,o in pairs(offers) do if o.kind=='quarry' and o.target==buoy then count=count+1 end end
   for _=count+1,T.quarryCrewsPerBuoy do
    Tasks.post(u,{kind='quarry',source=buoy,target=buoy,area=area,item=Q.item(area),cooldown=0})
   end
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
  if over*data.items[o.item].volume>=T.mineDepotM3 then return false end
  return Operations.room(r,o.item)>0
 end,
 feasible=function(u,r,o,node,clock) return require('src.travelgraph').itinerary(node,o.target,clock)~=nil end,
 -- a keen prospector would rather cut its own rock than queue at a drill
 score=function() return 1 end,
 prepare=function(u,r,t)
  t.source=Q.buyer(u,r,t.area,t.item) or t.source
  r.base=t.source
  t.retainedCargo=(r.ship.cargo or {})[t.item] or 0
  t.phase='quarry';return true
 end,
 plan=function(t,node,clock) return require('src.travelgraph').itinerary(node,t.phase=='delivery' and t.source or t.target,clock) end,
 complete=function(u,r,t,node)
  if t.phase~='delivery' or node~=t.source then return false end
  require('src.mining').sellRare(u,r,node)
  local cargo=r.ship.cargo or {}
  local n=math.max(0,carried(r,t))
  if n<=0 then Tasks.release(u,r,'no ore found',u.clock);return false end
  require('src.jobs').deliver(u,node,t.item,n);require('src.economy').stat(u,'made',t.item,n)
  local pay=require('src.accounts').pay(u,node,math.floor(require('src.markets').price(u,node,t.item)*n*T.minerOrePay+.5),'bought',t.item)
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

local function goSell(ctx)
 local r=ctx.r;r.task.phase='delivery';r.task.idleSince=nil
 return require('src.npc').travel(ctx.game,r,r.task.source,ctx.clock)
end

-- Each crew waits and works at its own spot in the belt, not parked on the
-- buoy with every other crew (woken there, they all overlapped: a thousand
-- contacts a step, and they scattered as you came near).
local function spotOf(r)
 local t=r.task
 if not t.spot then
  local id=tostring(r.id or '');local n=0
  for i=1,#id do n=n+id:byte(i)*i*7 end
  local a=n*2.399963;local d=T.quarryRange*(.25+.5*((n*.618034)%1))
  t.spot={x=math.cos(a)*d,y=math.sin(a)*d}
 end
 return t.spot
end
Actions.registerTarget('quarryspot',{resolve=function(ctx,t)
 local r=ctx.u.npcs[t.id];if not r or not r.task or r.task.kind~='quarry' then return end
 local x,y=L.position(r.task.target,ctx.clock);local vx,vy=L.velocity(r.task.target,ctx.clock)
 local s=spotOf(r)
 return {x=x+s.x,y=y+s.y,vx=vx,vy=vy}
end})

local function hold(r,clock)
 -- offline the record sits at its spot (where its ship wakes)
 local sp=spotOf(r);r.offset={x=sp.x,y=sp.y}
 return {kind='hold',key='quarry-wait/'..r.resourceScanAt,target={provider='quarryspot',id=r.id},untilTime=r.resourceScanAt}
end

-- Online: the best thing to cut or collect near the ship, or nil.
local function liveTarget(ctx)
 local e,game,t=ctx.e,ctx.game,ctx.r.task
 local x,y=e.body:getPosition()
 local range2=T.quarryRange^2
 local best,bestScore,spec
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
  if oreRock(o) then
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

function Q.nextAction(ctx)
 local r,t=ctx.r,ctx.r.task
 if t.phase=='delivery' or r.state~='idle' or r.node~=t.target then return end
 t.shiftEnd=t.shiftEnd or ctx.clock+T.quarryShift
 local full=(ctx.e and require('src.ship').canFit(ctx.e,t.item,1) or Operations.room(r,t.item))<=0
 if full or ctx.clock>=t.shiftEnd then goSell(ctx);return end
 if r.action and r.action.kind=='work' then return r.action end
 if ctx.clock<(r.resourceScanAt or 0) then return hold(r,ctx.clock) end
 local last=r.quarryWorkedAt or ctx.clock
 r.resourceScanAt=ctx.clock+T.miningScan
 if ctx.e then
  local spec=liveTarget(ctx)
  if spec then return spec end
  -- no awake rock in reach: the belt round it is asleep (rock only has a
  -- body near the player), so it works that rock the offline way
 end
 -- offline: the shift's work as a rate, the occasional rare find
 local dt=math.max(0,math.min(ctx.clock-last,T.miningScan*4))
 r.quarryWorkedAt=ctx.clock
 t.yieldCarry=(t.yieldCarry or 0)+dt*T.quarryRate
 local n=math.floor(t.yieldCarry)
 if n>0 then t.yieldCarry=t.yieldCarry-n;add(r,t.item,n,ctx.e) end
 if love.math.random()<dt/3600*T.quarryRarePerHour then
  local m=mix(t.area)
  local rare=Ore.rare[(m.ice or 0)>(m.rock or 0) and 'ice' or 'rock']
  if Operations.room(r,rare)>0 then add(r,rare,1,ctx.e) end
 end
 r.taskStatus='cutting ore'
 return hold(r,ctx.clock)
end
Tasks.definitions.quarry.nextAction=Q.nextAction

return Q
