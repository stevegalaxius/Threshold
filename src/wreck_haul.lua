--[[
	Whole wrecks: the hauling half of salvage work (src/salvager.lua).

	The salvage board lists every piece of salvage. A dead ship that is
	still mostly in one piece (not a broken-off part, not drilled, at least
	T.wreckHaulMinFrac of its hull on, and some hull design has a berth it
	fits) is listed as a whole wreck, bound for the nearest salvage yard (a
	station with role "salvage" in src/world_layout.lua).

	  * A salvage crew with a free berth that fits takes it whole: it holds
	    alongside for T.wreckClampTime (operation "clamp", the same online
	    and offline), the wreck goes on the berth as a ship record marked
	    rec.wreck, and the crew sells it to the yard.
	  * A crew without one shoots it apart for what spills, as with any
	    wreck, but only while no carrier that could take it works salvage
	    in that planet system (WH.leftForCarriers). With carriers about,
	    whole wrecks are theirs; with none, nothing piles up.
	  * The yard keeps its cargo and either scraps the hull (steel plate,
	    surviving modules) or, if it came in intact (nothing shot off or
	    stripped), refits it with a T.refurbishChance chance and puts it on
	    its lot as a used ship.
]]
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
 -- (your own wreck too: you can tractor it home, and a crew can haul it
 -- off before you do; only the shooters wait out your claim)
 local key
 if kind=='combat' then key='w:'..id
 elseif kind=='live' and record.alifeWreckId then key='w:'..record.alifeWreckId
 else key=stamp(origin,(kind=='objects' and 'o:' or 'l:')..area..':'..tostring(id)) end
 return {key=key,hull=hullId,area=area,frac=frac,intact=frac>=.999 and not record.shotSalvage,
  record=record,kind=kind,entity=kind=='live' and record or nil}
end

WH.describe=describe
-- The wreck behind a key, if it is still there. Its pose comes with it.
function WH.find(u,clock,game,key,area)
 local id=key:match('^w:(.+)$')
 -- (a merged moon's wrecks lie in, and are saved with, its planet's map)
 local map=Fields.mapOf(area)
 local loaded=game and game.fieldId==map and game.entities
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
 local a=not loaded and u.areas and u.areas[map]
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

-- What the yard pays for it: a share of the hull's stock price, less for
-- one that's missing pieces. Never less than its steel.
function WH.value(hullId,intact,frac)
 local hull=data.hulls[hullId]
 local price=require('src.dealers').price(hull,hull.loadout,1)
 local v=price*(intact and T.wreckHaulIntactRate or T.wreckHaulScrapRate*(frac or 1))
 local steel=require('src.game').wreckSteel(hull)*((data.items.steel_plate or {}).price or 0)
 return math.floor(math.max(v,steel))
end

-- The yard a wreck at station `from` goes to: the one fewest legs away.
-- (cache: a table kept for one board refresh)
function WH.nearestYard(from,clock,cache)
 cache=cache or {}
 if cache[from]~=nil then return cache[from] or nil end
 local best,legs
 for _,yard in ipairs(WH.yards()) do
  local route=yard==from and {from} or G.itinerary(from,yard,clock)
  if route and (not legs or #route<legs) then best,legs=yard,#route end
 end
 cache[from]=best or false
 return best
end

-- Carriers: NPC ships that work salvage with a berth that takes hullId,
-- by planet system. Counted once a game instant.
local carrierAt,carrierCache
local function systemOfRecord(r)
 local area=r.area or (L.byId[r.node or ''] or {}).area
 return area and Fields.systemOf(area)
end
function WH.carrierIn(u,system,hullId,clock)
 if carrierAt~=clock or carrierCache.u~=u then
  carrierAt,carrierCache=clock,{u=u,by={}}
  local W=require('src.work_preferences')
  for _,r in pairs(u.npcs or {}) do
   local hull=r.ship and data.hulls[r.ship.hull]
   if hull and hull.berths and #hull.berths>0 and r.state~='dead' and r.state~='escaped' and W.weight(r,'salvage')>0 then
    local sys=systemOfRecord(r)
    if sys then local list=carrierCache.by[sys] or {};carrierCache.by[sys]=list;list[#list+1]=hull end
   end
  end
 end
 for _,hull in ipairs(carrierCache.by[system] or {}) do
  for _,b in ipairs(hull.berths) do if Berths.fitsSize(b,hullId) then return true end end
 end
 return false
end
-- Should a crew that can't carry this wreck leave it alone? Yes while it is
-- a whole wreck some carrier working salvage in its system could take.
function WH.leftForCarriers(u,record,area,clock)
 if not record or not area then return false end
 local kind=record.ship and 'combat' or record.body and 'live' or 'objects'
 local w=describe(kind,record,area,record.id)
 if not w or w.frac<T.wreckHaulMinFrac then return false end
 return WH.carrierIn(u,Fields.systemOf(area),w.hull,clock)
end
-- The loaded map, for whole wrecks lying in it (set from the map's A-Life
-- chores, src/alife_game.lua; the salvage board itself only has the universe).
-- A map open beside it (src/side_maps.lua) runs the same chores, so only
-- the map you're in counts: the board would flip between the two.
WH.scene=setmetatable({},{__mode='v'})
function WH.tick(game)
 if game.sideScene or game.preview then return end
 WH.scene.game=game
end
-- The yard ------------------------------------------------------------------
-- The parts counter: modules stripped off scrapped hulls wait in the yard's
-- record (u.salvageYards[node].parts, saved, so it fills whether or not
-- anyone is docked) and go on the yard's shelf as used parts when the
-- market is opened (WH.stockCounter). They sell at T.partsCounterRate of
-- list (Game.buyPrice) and leave after T.partsCounterTime.
function WH.yardRecord(u,node)
 u.salvageYards=u.salvageYards or {}
 local s=u.salvageYards[node] or {bought=0,scrapped=0,refurbished=0}
 u.salvageYards[node]=s
 return s
end
function WH.addPart(u,node,id,n,clock)
 local s=WH.yardRecord(u,node)
 s.parts=s.parts or {}
 s.parts[#s.parts+1]={id=id,n=n,till=(clock or u.clock or 0)+T.partsCounterTime}
 while #s.parts>T.partsCounterMax do table.remove(s.parts,1) end
end
-- Is this stack on a yard's shelf priced as a used part?
function WH.usedPart(key,s)
 return s.resale and data.modules[s.id] and key and WH.isYard(key) or false
end
-- Move the yard's waiting parts onto its shelf (hold), dropping any whose
-- time ran out. A part that doesn't fit stays in the record for next time.
function WH.stockCounter(u,node,hold)
 local s=u.salvageYards and u.salvageYards[node]
 if not (s and s.parts) then return end
 local keep={}
 for _,p in ipairs(s.parts) do
  if p.till>(u.clock or 0) and not Hold.placeStack(hold,{id=p.id,n=p.n,resale=p.till}) then keep[#keep+1]=p end
 end
 s.parts=#keep>0 and keep or nil
end
-- A wreck rec (a ship record marked rec.wreck) sold to yard station `node`.
-- Returns what became of it: 'refurbished' (on the lot) or 'scrapped'.
function WH.process(u,node,rec,clock,game)
 local Stock=require('src.stockpile')
 local markets=require('src.markets').items
 local shelf
 local function stock(id,n)
  if n<=0 or not data.items[id] then return end
  if id=='steel_plate' or markets[id] then Stock.add(u,node,id,n)
  elseif data.modules[id] then WH.addPart(u,node,id,n,clock)
  elseif game and game.stationMarket then
   shelf=shelf or game:stationMarket({key=node,locationId=node},1).hold
   Hold.placeStack(shelf,{id=id,n=n,resale=clock+T.resaleTime})
  end
 end
 -- (an NPC's berth keeps a saved hold, the player's a live one)
 local live=rec.hold and rec.hold.grids and rec.hold.grids[1] and rec.hold.grids[1].cells
 local h=live and rec.hold or rec.hold and Hold.deserialize(rec.hold)
 -- the cargo still aboard: bought cheap (T.wreckCargoRate of list price)
 local cargoPay=0
 for id,n in pairs(h and Hold.totals(h) or rec.cargo or {}) do
  stock(id,n)
  local d=data.items[id];if d then cargoPay=cargoPay+(d.price or 0)*n*T.wreckCargoRate end
 end
 cargoPay=math.floor(cargoPay)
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
  -- the rest of the hull broken down: goods per tonne from T.wreckScrap
  -- (rough numbers; the economy can tune them)
  for id,per in pairs(T.wreckScrap) do stock(id,math.floor((hull and hull.mass or 80)*per)) end
  -- modules still fitted when it died: each has the usual chance to survive
  for _,id in pairs(rec.loadout or {}) do if id and rand()<T.moduleSalvage then stock(id,1) end end
 end
 local s=WH.yardRecord(u,node)
 s.bought=s.bought+1;s[outcome]=s[outcome]+1
 require('src.events').emit('wreck_sold',node,rec.hull,outcome)
 return outcome,cargoPay
end

-- The job -----------------------------------------------------------------------
local function carrierOf(r) return {hull=data.hulls[r.ship.hull],carried=r.ship.carried or {}} end
-- Keep a hauler that is awake in step with its record's berths, in
-- whichever map has it: the one given, or the loaded map and those beside
-- it. (Folding a live ship back into its record copies its berths over the
-- record's, so a wreck left on the live ship would come back.)
local function mirror(game,r)
 local Live=require('src.live_ships')
 local seen={}
 local function sync(e)
  if not e or e.removed or seen[e] then return end
  seen[e]=true
  e.carried=r.ship.carried and copy(r.ship.carried) or nil
  require('src.ship').updateMass(e)
 end
 for _,g in ipairs({game or false,WH.scene.game or false}) do
  if g then
   if g.alifeOnline then sync((Live.find(g,r.id))) end
   for _,e in ipairs(g.entities or {}) do if e.alifeId==r.id then sync(e) end end
  end
 end
end
WH.mirror=mirror
-- Take wreck rec off r's berths (the record's and the live ship's).
local function unload(game,r,slot)
 local carried=r.ship.carried
 if not (carried and carried[slot]) then return end
 carried[slot]=nil
 if not next(carried) then r.ship.carried=nil end
 mirror(game,r)
end
WH.unload=unload
-- A wreck on a berth whose haul is no job this ship still holds would hold
-- that berth for good (a save from before wrecks were taken off the live
-- ship too): it goes, lost with the job it came with.
function WH.dropOrphans(game,r)
 local carried=r.ship and r.ship.carried
 if not carried then return end
 local Agenda=require('src.npc_agenda')
 for slot,rec in pairs(carried) do
  if rec.wreck and not (rec.haul and Agenda.holds(r,rec.haul)) then unload(game,r,slot) end
 end
end

-- Take the wreck off the map onto a free berth. True once it's aboard.
-- Wreck w (WH.find or WH.whole) off the map, as a ship record for a berth
-- (rec.wreck set, drawn dull). game: the map it may lie in.
function WH.takeOff(game,u,w)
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
 ship.wreck={intact=w.intact,frac=w.frac,key=w.key,color=copy(c),value=WH.value(w.hull,w.intact,w.frac)}
 ship.color={(c[1] or .6)*.5,(c[2] or .6)*.5,(c[3] or .6)*.5}
 -- what fire it can still soak up on the berth before it's knocked off
 local hull=data.hulls[w.hull]
 ship.armor=require('src.stats').compute(hull,hull.loadout).armor*T.huskToughness*(w.frac or 1)
 return ship
end
-- A husk in game's map that is a whole wreck (one a berth can take), or nil.
function WH.whole(game,e)
 local w=e and e.kind=='husk' and describe('live',e,e.body and not e.body:isDestroyed() and game:areaAt(e.body:getPosition()) or game.fieldId,e.id)
 if w and w.frac>=T.wreckHaulMinFrac then return w end
end
local function clamp(ctx,w)
 local u,r,t=ctx.u,ctx.r,ctx.r.task
 local game=ctx.game or {universe=u}
 local e=ctx.e
 local slot=Berths.free(e or carrierOf(r),w.hull)
 if not slot then return false,'no free berth fits the wreck' end
 local rec=w.record
 local ship=WH.takeOff(game,u,w)
 ship.haul=t.id
 -- what fits of its cargo comes into the crew's own hold first, to sell at
 -- a market for more than the yard pays for it
 if ship.hold then
  Actions.recordOperation(ctx,function()
   if not r.ship.hold then return end
   local dest=Hold.deserialize(r.ship.hold);local src=Hold.deserialize(ship.hold)
   local Loot,Scavenge=require('src.loot'),require('src.scavenge')
   for _=1,200 do
    local n,id=Loot.takeStack(dest,src)
    if not n or n<=0 then break end
    Scavenge.took(r,id,n,ctx.clock)
   end
   r.ship.hold=Hold.serialize(dest);r.ship.cargo=Hold.totals(dest)
   ship.hold=Hold.serialize(src)
  end)
 end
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

-- The player sells wreck rec off berth `slot` to yard station st (docked
-- there). Same price and scrap or refit as for a crew. Returns the pay.
function WH.sellPlayer(game,st,slot)
 local p,u=game.player,game.universe
 local rec=p.carried and p.carried[slot]
 if not (rec and rec.wreck) then return nil,'NO WRECK ON THAT BERTH' end
 local key=require('src.stockpile').key(st)
 if not WH.isYard(key) then return nil,'ONLY A SALVAGE YARD BUYS WRECKS' end
 local _,cargoPay=WH.process(u,key,rec,u.clock,game)
 p.carried[slot]=nil
 require('src.ship').updateMass(p)
 local pay=require('src.accounts').pay(u,key,(rec.wreck.value or 0)+cargoPay,'bought')
 u.credits=(u.credits or 0)+pay
 return pay
end

-- The salvage job's whole-wreck path (src/salvager.lua calls these when
-- its task has t.haul set) --------------------------------------------------
WH.carrierOf=carrierOf
function WH.onBerth(r,t)
 local rec=t.berth and (r.ship.carried or {})[t.berth]
 return rec and rec.haul==t.id and rec or nil
end
-- Out in the wreck's area: go and clamp it on.
function WH.nextAction(ctx)
 local r,t=ctx.r,ctx.r.task
 if t.phase~='collecting' or r.state=='docked' or r.area~=t.pieceArea then return end
 -- (not mid-crossing: a gate or driver leg rewrites the route under it)
 if r.state~='travel' and r.state~='idle' or not (r.route and r.route[r.index]) then return end
 local kind=L.get(r.route[r.index]).kind
 if kind=='moon_gate' or kind=='driver' then return end
 if r.action and r.action.kind=='work' then return r.action end
 r.taskStatus='flying out to a wreck'
 return {kind='work',operation='clamp',target={provider='wreck',id=t.piece,area=t.pieceArea}}
end
-- Clamped on: off to the yard. Out in space it turns for the yard at once;
-- docked, or with no way there from where it is, it sets off from its next
-- stop (WH.continue).
function WH.toYard(ctx)
 local r,t=ctx.r,ctx.r.task
 if t.phase~='loaded' then return end
 local game=ctx.game or {universe=ctx.u}
 t.phase='selling';t.target=t.yard
 r.salvageGoal=t.yard;r.salvageReturn=true
 r.taskStatus='hauling a wreck to the breakers'
 if r.state=='docked' then return end
 if require('src.npc').travel(game,r,t.yard,ctx.clock) then t.route=copy(r.route);return end
 -- (no way from here: dock where it was going, and try from there)
 local stop=r.route and r.route[#r.route]
 if stop and L.get(stop).kind=='station' then r.salvageGoal=stop end
 r.taskStatus='no route to the breakers'
end
-- Docked short of the yard with a wreck aboard: the route on from here. With
-- none for T.wreckHaulGiveUp, the job ends and the wreck is lost with it.
function WH.continue(c)
 local u,r,t=c.u,c.r,c.r.task
 if not t or not t.haul or (t.phase~='loaded' and t.phase~='selling') then return end
 local node=L.canonical(c.node)
 if node==L.canonical(t.yard) then return end
 local clock=c.clock
 local Access=require('src.npc_access')
 local route=L.byId[t.yard or ''] and Access.canStop(r,t.yard,u) and G.live(node,t.yard,clock)
 if route then
  if #route==1 then route[2]=route[1] end
  t.phase='selling';t.target=t.yard;t.route=copy(route);t.strandedSince=nil
  r.salvageGoal=t.yard;r.salvageReturn=true
  r.taskStatus='hauling a wreck to the breakers'
  return {route=route}
 end
 t.strandedSince=t.strandedSince or clock
 if clock-t.strandedSince>=T.wreckHaulGiveUp then
  require('src.tasks').release(u,r,'no route to the breakers',clock)
  return {wait=T.alifeLocalTick}
 end
 r.taskStatus='no route to the breakers'
 return {wait=T.freightStallTime}
end
-- Docked: at the yard it sells; back at the local station without the
-- wreck it goes out again a few times, then gives up.
function WH.complete(u,r,t,station,clock,game)
 if t.settled then return true end
 if t.phase=='collecting' then
  t.tries=(t.tries or 0)+1
  if t.tries>3 or not WH.find(u,clock,game,t.piece,t.pieceArea) then require('src.tasks').release(u,r,'wreck not found',clock) end
  return false
 end
 if L.canonical(station)~=L.canonical(t.yard) then return false end
 local rec=WH.onBerth(r,t)
 if not rec then require('src.tasks').release(u,r,'wreck lost',clock);return false end
 local _,cargoPay=WH.process(u,L.canonical(station),rec,clock,game)
 unload(game,r,t.berth)
 local pay=require('src.accounts').pay(u,L.canonical(station),(t.value or 0)+cargoPay,'bought')
 r.credits=(r.credits or 0)+pay
 r.salvageEarnings=(r.salvageEarnings or 0)+pay
 r.salvageReturn,r.salvageGoal=nil,nil
 -- what it took from the wreck's hold sells at a trade station, at the
 -- full salvage rate, not the yard's scrap price (src/salvager.lua)
 t.haul=nil;t.settled=nil
 local yard=L.canonical(station)
 local area=L.byId[yard].area
 local root=Fields.moons[area] and Fields.moons[area].parent or area
 local Access=require('src.npc_access')
 -- the nearest market that isn't the yard: here, the moon's planet, or
 -- the planet whose space it's in
 local target
 for _,a in ipairs({area,root,Fields.systemOf(area)}) do
  for _,id in ipairs(a and L.stations(a,'trade') or {}) do
   if not target and id~=yard and not WH.isYard(id) and Access.canDock(r,id,u) then target=id end
  end
 end
 if not target then local home=require('src.npc_home').get(r);if home and Access.canDock(r,home,u) then target=home end end
 local route=target and target~=yard and G.itinerary(yard,target,clock)
 if not next(r.salvageCargo or {}) or not route then
  -- nothing to sell, or nowhere else to sell it: the yard's market takes it
  if next(r.salvageCargo or {}) then require('src.salvager').sell(game,r,yard,clock) end
  t.settled=true
  return true
 end
 t.target,t.route,t.phase=target,route,'selling'
 r.salvageGoal,r.salvageReturn=target,true
 r.taskStatus='taking wreck cargo to market'
 return false
end

return WH
