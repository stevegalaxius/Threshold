--[[
	Wreck hauling: big wrecks go to the breakers whole.

	Small salvage (loose cargo, broken-off pieces, stripped hulks) stays
	shooting work for the salvage board (src/salvager.lua). A dead ship that
	is still mostly in one piece is worth more whole: a hauler with a berth
	that fits its hull (src/berths.lua) clamps it on and flies it to a
	salvage yard, a station with role "salvage" in src/world_layout.lua.

	  * The board lists one "wreck_haul" offer per haulable wreck: a dead
	    ship's saved wreck (u.alifeWrecks), a husk saved with its area, or a
	    husk lying in the loaded map. Haulable: not a broken-off part, not
	    drilled, at least T.wreckHaulMinFrac of its hull still on, and some
	    hull design has a berth it fits.
	  * For T.wreckHaulGrace after it is listed, and while a hauler holds the
	    job, salvage crews leave it alone (WH.reserved). After that it is
	    fair game to shoot apart, as before.
	  * The hauler flies to the wreck's area, holds beside it for
	    T.wreckClampTime (operation "clamp", the same online and offline)
	    and it goes onto a berth as a ship record marked rec.wreck.
	  * At the yard it is sold: the hauler is paid the offer's value, the
	    cargo it still held goes into the yard's stock, and the hull is
	    either scrapped (steel plate, surviving modules) or, if it came in
	    intact (nothing shot off, nothing stripped), refurbished with a
	    T.refurbishChance chance and put on the yard's lot as a used ship.
]]
local Tasks=require('src.tasks')
local L=require('src.locations')
local G=require('src.travelgraph')
local T=require('src.tuning')
local data=require('src.data')
local Fields=require('src.fields')
local Berths=require('src.berths')
local Hold=require('src.inventory.hold')
local Actions=require('src.npc_actions')
local copy=require('src.persistence').copy

local WH={}

local function rand() return love and love.math and love.math.random() or math.random() end
local function stamp(origin,key)
 origin.wreckKey=origin.wreckKey or key
 return origin.wreckKey
end

-- Salvage yards -------------------------------------------------------------
local yardList
function WH.yards()
 if not yardList then
  yardList={}
  for _,list in pairs(require('src.world_layout').stations) do
   for _,s in ipairs(list) do if s.role=='salvage' and L.byId[s.id] then yardList[#yardList+1]=s.id end end
  end
  table.sort(yardList)
 end
 return yardList
end
function WH.isYard(key)
 key=L.canonical(key)
 for _,id in ipairs(WH.yards()) do if id==key then return true end end
 return false
end

-- Berth haulers a planet wants for wreck hauling: one on each planet
-- whose system has a salvage yard (src/ship_delivery.lua adds it to the
-- hauler population's ship-mover target).
function WH.berthsWanted(area)
 local f=Fields[area]
 if not f or f.instance or f.transit or Fields.moons[area] or not L.station(area,'trade') then return 0 end
 local system=Fields.systemOf(area)
 for _,yard in ipairs(WH.yards()) do
  if Fields.systemOf(L.byId[yard].area)==system then return 1 end
 end
 return 0
end

-- Which hulls some carrier design can take on a berth (cached: data only).
local fitCache={}
function WH.carriable(hullId)
 if fitCache[hullId]==nil then
  local ok=false
  for _,hull in pairs(data.hulls) do
   for _,b in ipairs(hull.berths or {}) do if Berths.fitsSize(b,hullId) then ok=true break end end
   if ok then break end
  end
  fitCache[hullId]=ok
 end
 return fitCache[hullId]
end

-- Wrecks ------------------------------------------------------------------------
-- How much of a wreck's hull is still on (0..1), from its saved or live
-- pieces; a hull built in one part is whole until it is drilled.
local function remaining(hull,pieces,live)
 if not pieces or not hull.parts or #hull.parts<2 then return 1 end
 local total,left=0,0
 for _,part in ipairs(hull.parts) do total=total+(part.area or 0) end
 for _,pc in ipairs(pieces) do
  local part=live and pc.part or hull.parts[pc.part]
  if part then left=left+(part.area or 0) end
 end
 return total>0 and math.min(1,left/total) or 1
end

-- A wreck in any of its three shapes, described the same way:
-- {key, hull, area, frac, intact, record, kind, entity}. nil if it isn't a
-- dead ship's hull that could go on a berth.
local function describe(kind,record,area,id)
 local hullId,frac,origin
 if record.part or record.drilled or record.placed or record.sat then return end
 if kind=='combat' then
  if record.design or record.container or not record.ship then return end
  hullId=record.ship.hull;frac=1;origin=record
 elseif kind=='objects' then
  if record.kind~='husk' or record.source~='hull' or not record.origin then return end
  hullId=record.hull;origin=record.origin
  frac=data.hulls[hullId] and remaining(data.hulls[hullId],record.pieces,false)
 else
  if record.kind~='husk' or not record.origin or not record.hull or data.hulls[record.hull.id]~=record.hull then return end
  if record.dead or record.removed or not record.body or record.body:isDestroyed() then return end
  hullId=record.hull.id;origin=record.origin
  frac=remaining(record.hull,record.pieces,true)
 end
 local hull=data.hulls[hullId]
 if not hull or (hull.berths and #hull.berths>0) or not WH.carriable(hullId) then return end
 -- (your own wreck is yours to come back for)
 if record.origin and record.origin.player then return end
 local key
 if kind=='combat' then key='w:'..id
 elseif kind=='live' and record.alifeWreckId then key='w:'..record.alifeWreckId
 else key=stamp(origin,(kind=='objects' and 'o:' or 'l:')..area..':'..tostring(id)) end
 return {key=key,hull=hullId,area=area,frac=frac,intact=frac>=.999 and not record.shotSalvage,
  record=record,kind=kind,entity=kind=='live' and record or nil}
end

-- Every haulable wreck: saved ones, and those lying in game's loaded map.
function WH.wrecks(u,clock,game)
 local list={}
 local function add(w) if w and w.frac>=T.wreckHaulMinFrac then list[#list+1]=w end end
 for id,w in pairs(u.alifeWrecks or {}) do
  if clock<(w.expires or 0) and w.area then add(describe('combat',w,w.area,id)) end
 end
 local loaded=game and game.fieldId
 for area,a in pairs(u.areas or {}) do
  if area~=loaded then for _,o in ipairs(a.objects or {}) do add(describe('objects',o,area,o.id)) end end
 end
 if loaded and game.entities then
  for _,e in ipairs(game.entities) do if e.kind=='husk' then add(describe('live',e,loaded,e.id)) end end
 end
 table.sort(list,function(a,b) return a.key<b.key end)
 return list
end

-- The wreck behind a key, if it is still there. Its pose comes with it.
function WH.find(u,clock,game,key,area)
 local id=key:match('^w:(.+)$')
 local loaded=game and game.fieldId==area and game.entities
 if loaded then
  for _,e in ipairs(game.entities) do
   if e.kind=='husk' and (id and e.alifeWreckId==id or e.origin and e.origin.wreckKey==key) then
    local w=describe('live',e,area,e.id)
    if w then
     w.x,w.y=e.body:getPosition();w.vx,w.vy=e.body:getLinearVelocity();w.radius=e.radius or e.halfLength
     return w
    end
   end
  end
 end
 if id and u.alifeWrecks and u.alifeWrecks[id] then
  local rec=u.alifeWrecks[id]
  if clock>=(rec.expires or 0) then return end
  local w=describe('combat',rec,rec.area,id)
  if w then
   w.x,w.y=G.wreckPoint(rec,clock);w.vx,w.vy=0,0
   w.radius=data.hulls[w.hull].radius or 60
   return w
  end
  return
 end
 local a=not loaded and u.areas and u.areas[area]
 for i,o in ipairs(a and a.objects or {}) do
  if o.origin and o.origin.wreckKey==key then
   local w=describe('objects',o,area,o.id)
   if w then
    local pose=require('src.persistence').advanceRecord(o,math.max(0,clock-(a.capturedAt or clock)))
    w.x,w.y,w.vx,w.vy=pose.x,pose.y,pose.vx or 0,pose.vy or 0
    w.radius=o.radius or 60;w.list,w.index=a.objects,i
    return w
   end
  end
 end
end

-- Salvage crews keep off a wreck the haulers may still want, or have taken.
local function holdOf(record) return record and (record.origin and record.origin.haulHold or record.haulHold) end
function WH.reserved(record,clock)
 local until_=holdOf(record)
 return until_~=nil and (clock or 0)<until_
end
local function setHold(w,untilTime)
 local target=w.kind=='combat' and w.record or w.record.origin
 if target then target.haulHold=math.max(target.haulHold or 0,untilTime) end
end

-- What the yard pays for it: a share of the hull's stock price, less for
-- one that's missing pieces. Never less than its steel.
function WH.value(hullId,intact,frac)
 local hull=data.hulls[hullId]
 local price=require('src.dealers').price(hull,hull.loadout,1)
 local v=price*(intact and T.wreckHaulIntactRate or T.wreckHaulScrapRate*(frac or 1))
 local steel=require('src.game').wreckSteel(hull)*((data.items.steel_plate or {}).price or 0)
 return math.floor(math.max(v,steel))
end

-- Board ---------------------------------------------------------------------------
-- The yard a wreck in area goes to: the one fewest legs away.
local function nearestYard(from,clock,cache)
 if cache[from]~=nil then return cache[from] or nil end
 local best,legs
 for _,yard in ipairs(WH.yards()) do
  local route=yard==from and {from} or G.itinerary(from,yard,clock)
  if route and (not legs or #route<legs) then best,legs=yard,#route end
 end
 cache[from]=best or false
 return best
end
local function rootOf(area) return Fields.moons[area] and Fields.moons[area].parent or area end
local function pickupNode(area)
 local f=Fields[area];if not f or f.instance then return end
 return L.station(area,'trade') or L.stations(area)[1] or L.station(rootOf(area),'trade')
end
function WH.refresh(u,clock,game)
 local specs,yards={}, {}
 for _,w in ipairs(WH.wrecks(u,clock,game)) do
  local source=pickupNode(w.area)
  local yard=source and nearestYard(source,clock,yards)
  if yard then
   -- first seen: the shooters give the haulers a head start
   local seen=(w.kind=='combat' and w.record or w.record.origin)
   seen.haulSeen=seen.haulSeen or clock
   setHold(w,seen.haulSeen+T.wreckHaulGrace)
   specs[#specs+1]={kind='wreck_haul',source=source,target=yard,item=w.key,wreck=w.key,hull=w.hull,
    pieceArea=w.area,intact=w.intact or nil,frac=w.frac,value=WH.value(w.hull,w.intact,w.frac),
    cooldown=120,requires={capabilities={'berths'}}}
  end
 end
 Tasks.sync(u,'wreck_haul',specs,function(o) return o.kind=='wreck_haul' end)
 local now={};for _,s in ipairs(specs) do now[s.wreck]=s end
 for _,o in pairs(Tasks.state(u).offers) do
  local s=o.kind=='wreck_haul' and now[o.wreck]
  if s then o.value,o.intact,o.frac=s.value,s.intact,s.frac end
 end
end
-- Once a game minute, from the map's A-Life chores (src/alife_game.lua).
function WH.tick(game,clock)
 local u=game.universe
 if clock<(u.wreckHaulRefresh or 0) then return end
 u.wreckHaulRefresh=clock+60
 WH.refresh(u,clock,game)
end

-- The yard ------------------------------------------------------------------
-- A wreck rec (a ship record marked rec.wreck) sold to yard station `node`.
-- Returns what became of it: 'refurbished' (on the lot) or 'scrapped'.
function WH.process(u,node,rec,clock,game)
 local Stock=require('src.stockpile')
 local markets=require('src.markets').items
 local shelf
 local function stock(id,n)
  if n<=0 or not data.items[id] then return end
  if id=='steel_plate' or markets[id] then Stock.add(u,node,id,n)
  elseif game and game.stationMarket then
   shelf=shelf or game:stationMarket({key=node,locationId=node},1).hold
   Hold.placeStack(shelf,{id=id,n=n,resale=clock+T.resaleTime})
  end
 end
 local h=rec.hold and Hold.deserialize(rec.hold)
 for id,n in pairs(h and Hold.totals(h) or rec.cargo or {}) do stock(id,n) end
 local hull=data.hulls[rec.hull]
 local w=rec.wreck or {}
 local outcome='scrapped'
 if w.intact and rand()<T.refurbishChance then
  local full=require('src.stats').compute(hull,hull.loadout).armor
  local lot=require('src.dealers').resell(u,node,{hull=rec.hull,loadout=copy(hull.loadout),armor=full*T.refurbishCondition,color=w.color})
  if lot then lot.refurbished=true;lot.trim='refurbished';lot.trimName='Refurbished';outcome='refurbished' end
 end
 if outcome=='scrapped' then
  stock('steel_plate',require('src.game').wreckSteel(hull))
  -- modules still fitted when it died: each has the usual chance to survive
  for _,id in pairs(rec.loadout or {}) do if id and rand()<T.moduleSalvage then stock(id,1) end end
 end
 local s=u.salvageYards and u.salvageYards[node] or {bought=0,scrapped=0,refurbished=0}
 u.salvageYards=u.salvageYards or {};u.salvageYards[node]=s
 s.bought=s.bought+1;s[outcome]=s[outcome]+1
 require('src.events').emit('wreck_sold',node,rec.hull,outcome)
 return outcome
end

-- The job -----------------------------------------------------------------------
local function carrierOf(r) return {hull=data.hulls[r.ship.hull],carried=r.ship.carried or {}} end
-- Keep a hauler awake in the scene in step with its record's berths.
local function mirror(game,r)
 for _,e in ipairs(game and game.entities or {}) do
  if e.alifeId==r.id and not e.removed then
   e.carried=r.ship.carried and copy(r.ship.carried) or nil
   require('src.ship').updateMass(e)
  end
 end
end
WH.mirror=mirror

-- Take the wreck off the map onto a free berth. True once it's aboard.
local function clamp(ctx,w)
 local u,r,t=ctx.u,ctx.r,ctx.r.task
 local game=ctx.game or {universe=u}
 local e=ctx.e
 local slot=Berths.free(e or carrierOf(r),w.hull)
 if not slot then return false,'no free berth fits the wreck' end
 local rec=w.record
 local ship={hull=w.hull,loadout={},cargo={},armor=0}
 if w.kind=='combat' then
  local s=rec.ship
  ship.hold=rec.lootHold or s.hold;ship.cargo=not ship.hold and copy(s.cargo or {}) or {}
  -- (modules not yet rolled: the yard rolls them if it scraps the hull)
  if not rec.lootHold then ship.loadout=copy(s.loadout or {}) end
  ship.color=copy(s.color)
  u.alifeWrecks[w.key:sub(3)]=nil
 elseif w.kind=='objects' then
  ship.hold=rec.hold;ship.color=copy(rec.color)
  table.remove(w.list,w.index)
 else
  ship.hold=rec.hold and Hold.serialize(rec.hold);ship.color=copy(rec.color)
  game:remove(rec)
 end
 -- drawn dull on the berth: a dead hull, not a ship for sale
 local c=ship.color or {.6,.6,.6}
 ship.wreck={intact=w.intact,frac=w.frac,key=w.key,color=copy(c)}
 ship.color={(c[1] or .6)*.5,(c[2] or .6)*.5,(c[3] or .6)*.5}
 ship.haul=t.id
 if e then
  e.carried=e.carried or {};e.carried[slot]=ship
  require('src.ship').updateMass(e)
  r.ship.carried=copy(e.carried)
 else
  r.ship.carried=r.ship.carried or {};r.ship.carried[slot]=ship
  mirror(game,r)
 end
 t.berth=slot;t.phase='loaded'
 require('src.wreck_bounty').cleared(game,e or r,rec,w.area,w.list)
 require('src.events').emit('wreck_hauled',r,w.key,w.hull)
 return true
end

Actions.registerTarget('wreck',{resolve=function(ctx,t)
 local w=WH.find(ctx.u,ctx.clock,ctx.game,t.id,t.area)
 if not w then return end
 return {record=w.record,source=w,entity=w.entity,
  x=w.x,y=w.y,vx=w.vx,vy=w.vy,radius=w.radius or 0,wreck=w}
end})

local function work(ctx,target,dt,a)
 a.progress=(a.progress or 0)+dt
 ctx.r.taskStatus='clamping a wreck'
 if a.progress<T.wreckClampTime then return 'running' end
 local ok,reason=clamp(ctx,target.wreck)
 if not ok then return 'failed',reason end
 a.clamped=true
 return 'done'
end
Actions.registerOperation('clamp',{
 distance=function(ctx,target) return (target.radius or 0)+(ctx.e and ctx.e.halfLength or 0)+40 end,
 inRange=function(ctx,target)
  local Ship=require('src.ship')
  return Ship.distanceTo(ctx.e,target.x,target.y)-(target.radius or 0)<=Ship.tractorRange(ctx.e)+(ctx.e.halfLength or 0)
 end,
 online=function(ctx,target,dt,a)
  -- a live wreck clamps once the hauler holds alongside it
  ctx.e.intent.tractor=false
  return work(ctx,target,dt,a)
 end,
 offline=work,
 missing=function(ctx,a) if a.clamped then return 'done' end return 'failed','wreck gone' end,
})

-- Back on the route once the wreck is aboard: on to the yard.
local function toYard(ctx)
 local r,t=ctx.r,ctx.r.task
 if not t or t.phase~='loaded' then return end
 local game=ctx.game or {universe=ctx.u}
 t.phase='delivery'
 r.taskStatus='hauling a wreck to the breakers'
 if r.state=='docked' then return end
 if not require('src.npc').travel(game,r,t.target,ctx.clock) then
  r.taskStatus='no route to the breakers'
 else t.route=copy(r.route) end
end

local function onBerth(r,t)
 local rec=t.berth and (r.ship.carried or {})[t.berth]
 return rec and rec.haul==t.id and rec or nil
end

Tasks.register('wreck_haul',{
 requires={capabilities={'berths'}},
 docks=function(r,id)
  local t=r.task;if not t then return false end
  if t.phase=='delivery' or t.phase=='loaded' then return L.canonical(id)==L.canonical(t.target) end
  return L.canonical(id)==L.canonical(t.source)
 end,
 stay=function() return T.salvagerStay end,
 before=toYard,
 nextAction=function(ctx)
  local r,t=ctx.r,ctx.r.task
  if not t or t.phase~='pickup' or r.state=='docked' or r.area~=t.pieceArea then return end
  -- (not mid-crossing: a cycler or gate leg rewrites the route under it)
  if r.state~='travel' and r.state~='idle' or not (r.route and r.route[r.index]) then return end
  local kind=L.get(r.route[r.index]).kind
  if kind=='moon_gate' or kind=='driver' then return end
  if r.action and r.action.kind=='work' then return r.action end
  r.taskStatus='flying out to a wreck'
  return {kind='work',operation='clamp',target={provider='wreck',id=t.wreck,area=t.pieceArea}}
 end,
 actionEnded=function(ctx,a,status,reason)
  if a.operation~='clamp' then return end
  -- (once it's aboard, before() sends the hauler on to the yard)
  if status=='failed' then Tasks.release(ctx.u,ctx.r,reason or 'wreck gone',ctx.clock) end
 end,
 eligible=function(u,r,o,station)
  if not (L.byId[o.source] and L.byId[o.target] and L.byId[station]) then return false end
  -- haulers already in the wreck's planet system go for it (like the
  -- salvage board): a trip out by cycler would find it long gone
  if rootOf(L.byId[station].area)~=rootOf(o.pieceArea) then return false end
  return Berths.free(carrierOf(r),o.hull)~=nil
 end,
 feasible=function(u,r,o,station,clock)
  return (station==o.source or G.itinerary(station,o.source,clock)~=nil) and (o.source==o.target or G.itinerary(o.source,o.target,clock)~=nil)
 end,
 score=function(u,r,o,station,clock)
  local d=require('src.transport').duration(o,station,clock) or 600
  return (o.value or 0)/math.max(60,d)*100-(L.byId[station] and L.byId[station].area==o.pieceArea and 0 or 50)
 end,
 prepare=function(u,r,t,station,clock)
  t.route=station==t.source and {station,station} or G.live(station,t.source,clock)
  if not t.route then return false end
  if #t.route==1 then t.route[2]=t.route[1] end
  t.phase='pickup';t.tries=0
  -- held for this hauler: shooters keep off, and a saved wreck keeps
  -- until it gets there
  local w=WH.find(u,clock,nil,t.wreck,t.pieceArea)
  if w then
   setHold(w,clock+T.wreckHaulHold)
   if w.kind=='combat' then w.record.expires=math.max(w.record.expires or 0,clock+T.wreckHaulHold) end
  end
  return true
 end,
 plan=function(t,station,clock)
  if t.phase=='pickup' then return copy(t.route) end
  return G.itinerary(station,t.target,clock)
 end,
 complete=function(u,r,t,station,clock,game)
  if t.settled then return true end
  if t.phase=='pickup' then
   -- docked at the pickup node without the wreck: it goes back out for it
   -- a few times, then gives up
   t.tries=(t.tries or 0)+1
   if t.tries>3 or not WH.find(u,clock,game,t.wreck,t.pieceArea) then Tasks.release(u,r,'wreck not found',clock) end
   return false
  end
  if t.phase=='loaded' then t.phase='delivery' end
  if L.canonical(station)~=L.canonical(t.target) then return false end
  local rec=onBerth(r,t)
  if not rec then Tasks.release(u,r,'wreck lost',clock);return false end
  WH.process(u,L.canonical(station),rec,clock,game)
  r.ship.carried[t.berth]=nil
  if not next(r.ship.carried) then r.ship.carried=nil end
  mirror(game,r)
  local pay=require('src.accounts').pay(u,L.canonical(station),t.value or 0,'bought')
  r.credits=(r.credits or 0)+pay
  r.salvageEarnings=(r.salvageEarnings or 0)+pay
  t.settled=true
  return true
 end,
 release=function(u,r,t,reason)
  -- a wreck dropped off the board mid-trip is lost with the berth, or
  -- stays where it lies for the next hauler (its hold runs out)
  if t.phase~='pickup' and not t.settled then
   local rec=onBerth(r,t)
   if rec and r.state~='dead' then r.ship.carried[t.berth]=nil;if not next(r.ship.carried) then r.ship.carried=nil end end
  end
  local o=Tasks.state(u).offers[t.id]
  if o and t.phase~='pickup' then Tasks.state(u).offers[t.id]=nil end
 end,
})

return WH
