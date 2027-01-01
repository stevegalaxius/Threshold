--[[
	The goods economy: stations order what they run short of, and haulers
	fill the orders from whoever has it. Nothing here is a hand-set route or
	a fixed amount; it settles from what stations actually use.

	  usage     every station keeps a decaying per-hour rate of what it uses
	            up (E.consume): fuel sold at Supplies, a commodity's use, a
	            recipe's inputs. Hauling stock out is not use.
	  target    how much a station wants on hand: service-use reserves plus
	            short factory buffers for allocated work with output room,
	            and never below service floors. Historical factory usage
	            does not keep importing inputs into a blocked factory.
	  orders    every E.tick seconds, for every good and every trade
	            station alike: a station that makes the good keeps
	            E.reserveHours of its use and offers the rest; any other
	            station below its target buys back up to twice it, and offers
	            whatever it holds over twice it. Buyers are served neediest
	            first, each from the nearest station with enough spare, in
	            orders of up to E.lot. Unclaimed orders expire after E.expire
	            and are placed again, so they follow wherever the stock is.
	  prices    every good is price-driven (src/markets.lua): a station's
	            price floats with its own stock and what is on its way, a
	            maker makes what it has been selling, and an order is posted
	            only where the buyer's price beats the source's plus the haul.
	            There is no hub routing: a logistics hub is a station with
	            its own use like any other.
	  depots    the cartel's freeports (world_layout uses.pirateBase) hold a
	            stock of contraband to pass on (T.depotStock): the white
	            logistics hubs never warehouse drugs.
	  stats     E.stat counts what was made, used and hauled of each good,
	            for the economy test's hourly table.

	Works on the universe table alone, so it runs the same offline.
]]
local L=require('src.locations')
local Fields=require('src.fields')
local Tasks=require('src.tasks')
local Transport=require('src.transport')
local Stock=require('src.stockpile')
local C=require('src.commodities')
local Food=require('src.food')
local T=require('src.tuning')
local Dark=require('src.dark')
local Rep=require('src.reputation')
local Blockade=require('src.blockade')
local Crisis=require('src.crisis')
local E={scaleMin=0,scaleMax=4,scaleStep=.05,tick=60,lot=120,hours=2,halfLife=4*3600,expire=1200,reserveHours=1,scope='economy'}
local useLocalReserve={
 fertilizer=true,explosives=true,medical_supplies=true,water=true,[Food.item]=true,
 superconducting_coils=true,thermal_ceramics=true,
 industrial_plastics=true,siloxanes=true,composites=true,actuators=true,
}
-- Every trade station keeps at least this much of these on hand.
E.floor={deuterium_canister=40}
E.sliceFlows=6   -- stations caught up per piece of a spread update (E.spread)

-- Usage ----------------------------------------------------------------

local function record(u,key)
 local r=Stock.record(u,key);r.usage=r.usage or {};return r.usage
end
-- Running totals of what was made, used and hauled, by good.
function E.stat(u,kind,item,n)
 if not n or n<=0 then return end
 u.economyStats=u.economyStats or {}
 local t=u.economyStats[kind] or {};u.economyStats[kind]=t
 t[item]=(t[item] or 0)+n
end
-- Station credits (src/accounts.lua). Every credit a station pays
-- out (freight, buying from players) or takes in (selling to players) is
-- counted, per station and per game hour, so pay rates can be tuned
-- against the money they create. kind: 'freight', 'premium' (the scarcity
-- share of freight, also inside 'freight'), 'bought' (paid out), 'sold'
-- (taken in).
E.ledgerHours=48
function E.ledger(u,key,kind,n,item)
 if not n or n<=0 or not key then return end
 local book=u.economyLedger or {stations={},hours={}};u.economyLedger=book
 key=L.canonical(key)
 local s=book.stations[key] or {};book.stations[key]=s
 s[kind]=(s[kind] or 0)+n
 local hour=math.floor((u.clock or 0)/3600)
 local h=book.hours[hour]
 if not h then
  h={};book.hours[hour]=h
  for old in pairs(book.hours) do if old<=hour-E.ledgerHours then book.hours[old]=nil end end
 end
 h[kind]=(h[kind] or 0)+n
 if item then local byItem=h.items or {};h.items=byItem;local k=kind..':'..item;byItem[k]=(byItem[k] or 0)+n end
end
-- Net credits stations created in a game hour (paid out minus taken in).
function E.minted(u,hour)
 local h=u.economyLedger and u.economyLedger.hours[hour or math.floor((u.clock or 0)/3600)]
 if not h then return 0 end
 return (h.freight or 0)+(h.bought or 0)-(h.sold or 0)
end
function E.consume(u,key,item,n,industrial)
 if n<=0 or not u.clock then return end
 E.stat(u,'used',item,n)
 E.demand(u,key,item,n,industrial)
end
-- Demand a station saw for a good: what was used there, and what a buyer
-- came for and couldn't get off an empty shelf (src/supplies.lua). Counting
-- the second is what lets a lean shelf grow: without it a station that
-- runs out records no use and never orders more.
function E.demand(u,key,item,n,industrial)
 if n<=0 or not u.clock then return end
 local m=record(u,key);local e=m[item] or {rate=0,at=u.clock}
 local dt=math.max(0,u.clock-e.at)
 -- an exponentially weighted rate, in units an hour
 local k=math.exp(-dt/E.halfLife)
 -- Older usage ledgers did not distinguish factory inputs from service.
 local inputs=e.inputRate
 if inputs==nil then
  inputs=0
  for _,c in ipairs(C.list) do if (c.make[key] or 0)>0 then
   for _,input in ipairs(C.inputs(c)) do if input.item==item then inputs=e.rate end end
  end end
 end
 e.inputRate=inputs*k+(industrial and n*3600/E.halfLife or 0)
 e.rate=e.rate*k;e.at=u.clock
 e.rate=e.rate+n*3600/E.halfLife
 m[item]=e
end
function E.rate(u,key,item)
 local e=record(u,key)[item];if not e then return 0 end
 return e.rate*math.exp(-math.max(0,u.clock-e.at)/E.halfLife)
end

-- Who uses and who supplies what -----------------------------------------

local function tradeStations(area) return L.stations(area,'trade') end
local function supportsSupplies(id) return require('src.supplies').supports(id) end
-- How hard a station runs each recipe, against its authored rate: it
-- speeds up while buyers of what it makes go short and it ships all it
-- makes, and slows down while its own stock sits unwanted (E.adjust).
function E.scale(u,key,c) return require('src.industry').scale(u,key,c) end
-- How big a maker's own shelf is (it refills to half of it): hours of
-- what it has been selling (T.makerShelfHours), and never under one load a
-- buyer would take (E.minOrder), so a quiet plant can still fill an order.
-- At most T.makerShelfLots lots, or what its output bin holds. Sized in
-- lots alone, every plant held hundreds of units of a good nobody used.
function E.makerShelf(u,key,c)
 local t=(u.industry or {})[key] or {}
 local history=t.makerHistory and t.makerHistory[c.id]
 local sales=history and history.sales or (c.make[key] or 0)*(t[c.id] or 1)
 local half=math.max(E.minOrder(c.item),sales*T.makerShelfHours)
 return math.min(2*half,E.lot*T.makerShelfLots,(c.cap or math.huge)*.9)
end
-- What a station has been shipping out of a good it is supplied with
-- (made there or brought in by miners, u.madeAt), smoothed over
-- T.makerSalesHours: units an hour. Read lazily, at most once a minute.
function E.outflow(u,key,item)
 local all=u.supplyOutflow or {};u.supplyOutflow=all
 local k=key..'|'..item
 local h=all[k]
 local now=u.clock or 0
 local have=Stock.count(u,key,item)
 local made=(u.madeAt or {})[k] or 0
 if not h then h={at=now,have=have,made=made,rate=0};all[k]=h;return 0 end
 local dt=now-h.at
 if dt>=60 then
  local out=math.max(0,(made-h.made)-(have-h.have))*3600/dt
  h.rate=h.rate+(out-h.rate)*(1-math.exp(-dt/(T.makerSalesHours*3600)))
  h.at,h.have,h.made=now,have,made
 end
 return h.rate
end
-- The pile a supply depot (a drill's home, a belt station buying from
-- quarry crews) keeps past its own want for freight to draw on:
-- T.makerShelfHours of what it ships, never under two loads a buyer would
-- take, at most T.mineDepotM3 of it. Sized in a fixed volume alone, the
-- quarries held thousands of ore nobody was hauling away.
function E.supplyShelf(u,key,item)
 local d=require('src.data').items[item]
 local half=math.max(E.minOrder(item),E.outflow(u,key,item)*T.makerShelfHours)
 return math.floor(math.min(2*half,T.mineDepotM3/d.volume))
end
local function adjust(u,unmet,all)
 u.industry=u.industry or {}
 for _,c in ipairs(C.list) do
  if c.adaptive then
  for key in pairs(c.make) do
   local t=u.industry[key] or {};u.industry[key]=t
   local v=t[c.id] or 1
   local have=Stock.count(u,key,c.item)
   do
    -- the plant reads only its own sales. It makes what it
    -- has been selling (outflow, smoothed over T.makerSalesHours) plus
    -- enough to bring its shelf back to half of E.makerShelf in
    -- T.makerRestoreHours, easing E.scaleStep a minute toward that
    local rated=math.max(1,c.make[key] or 0)
    local now=u.clock or 0
    -- A station can run several adaptive recipes during the same tick.
    t.makerHistory=t.makerHistory or {}
    local history=t.makerHistory[c.id]
    if not history then
     history={sales=rated*v}
     t.makerHistory[c.id]=history
    end
    local total=(u.madeAt or {})[key..'|'..c.item] or 0
    if history.at and now>history.at then
     local dt=now-history.at
     -- what the plant really made (short inputs or a full shelf make less
     -- than its scale asks for), not rated*scale
     local made=total-history.madeTotal
     local out=math.max(0,made-(have-history.have))*3600/dt
     local a=1-math.exp(-dt/(T.makerSalesHours*3600))
     history.sales=history.sales+(out-history.sales)*a
    end
    history.at,history.have=now,have
    history.madeTotal=total
    -- plus what buyers it could have served at a paying price went without
    -- (E.update's missed), worked off over T.makerRestoreHours: sales alone
    -- are capped by the plant's own output, so they never call for more
    local lost=(u.economyMissed and u.economyMissed[key] or {})[c.item] or 0
    local shelf=E.makerShelf(u,key,c)
    local goal=(history.sales+(lost+shelf/2-have)/T.makerRestoreHours)/rated
    goal=math.max(E.scaleMin,math.min(E.scaleMax,goal))
    -- a plant with no buyers stops (scaleMin 0); it climbs back by at least
    -- E.scaleStep a minute, since a multiplicative step from 0 never moves
    v=v<goal and math.min(goal,math.max(v*(1+E.scaleStep),v+E.scaleStep)) or math.max(goal,v*(1-E.scaleStep))
   end
   t[c.id]=math.max(E.scaleMin,math.min(E.scaleMax,v))
  end
  end
 end
 for _,c in ipairs(C.list) do for key,rate in pairs(c.use) do
  local t=u.industry[key] or {};u.industry[key]=t
  local target=math.max(E.scaleMin,math.min(1,Stock.available(u,key,c.item)/math.max(1,rate*E.hours)))
  local v=t[c.id] or 1;t[c.id]=v+math.max(-E.scaleStep,math.min(E.scaleStep,target-v))
 end end
end
-- One planning snapshot per station and phase of the minute update.
local planning
-- Outside the update, plans are remembered for one clock reading: a fast
-- step asks for the same station's plan for every ship it moves.
local loose=setmetatable({},{__mode='k'})
local function inputPlan(u,key)
 if not planning or planning.u~=u then
  local c=loose[u]
  if not c or c.clock~=u.clock then c={clock=u.clock,plans={}};loose[u]=c end
  local plan=c.plans[key]
  if not plan then plan=require('src.industry').inputPlan(u,key);c.plans[key]=plan end
  return plan
 end
 local plan=planning.stations[key]
 if not plan then plan=require('src.industry').inputPlan(u,key);planning.stations[key]=plan end
 return plan
end
-- Materialize one station's inputs per slice before targets start reading
-- them across the whole network. Market allocation starts a new snapshot.
local function preparePlans(u,stations,pause)
 planning={u=u,stations={}}
 for _,key in ipairs(stations) do
  inputPlan(u,key)
  pause()
 end
end
local function capacityUse(u,key,item)
 local n=item==Food.item and Food.rates(key) or 0
 for _,c in ipairs(C.byItem(item)) do n=n+(c.use[key] or 0)*Crisis.useScale(u,key,c) end
 return n+(inputPlan(u,key).rates[item] or 0)
end
local function serviceUse(u,key,item)
 local e=record(u,key)[item];if not e then return 0 end
 local inputs=e.inputRate
 if inputs==nil then
  inputs=0
  for _,c in ipairs(C.list) do if (c.make[key] or 0)>0 then
   for _,input in ipairs(C.inputs(c)) do if input.item==item then inputs=e.rate end end
  end end
 end
 return math.max(0,e.rate-inputs)*math.exp(-math.max(0,u.clock-e.at)/E.halfLife)
end
-- A supplier keeps only E.reserveHours of its own use back: what it makes
-- is for shipping, and hoarding hours of local sales starves everyone else.
-- (the minute update asks this for every good at every station, many times
-- over: it remembers the answers until it's done, in memo)
local memo
local function makesNow(key,item)
 local place=L.byId[key];if not place then return false end
 if item==Food.item then local _,make=Food.rates(key);return make>0 end
 return C.makes(key,item)
end
local function makes(key,item)
 if not memo then return makesNow(key,item) end
 if item==Food.item or not L.byId[key] then return makesNow(key,item) end
 local makers=memo.makers
 if not makers then
  -- every recipe once: who makes each good
  makers={};memo.makers=makers
  for _,c in ipairs(C.list) do for _,output in ipairs(C.outputs(c)) do if output.item then
   local set=makers[output.item];if not set then set={};makers[output.item]=set end
   for maker,rate in pairs(c.make) do if rate>0 then set[maker]=true end end
  end end end
 end
 local set=makers[item]
 return set~=nil and set[key]==true
end
local target
function E.target(u,key,item,supplier)
 -- (inside an update phase the answer can't change: remembered per phase)
 if planning and planning.u==u then
  local t=planning.targets;if not t then t={};planning.targets=t end
  local k=key..'|'..item..(supplier and '|s' or '')
  local v=t[k]
  if v==nil then v=target(u,key,item,supplier);t[k]=v end
  return v
 end
 return target(u,key,item,supplier)
end
target=function(u,key,item,supplier)
 local use=serviceUse(u,key,item)
 if item==Food.item then use=math.max(use,(Food.rates(key))) end
 for _,c in ipairs(C.byItem(item)) do use=math.max(use,(c.use[key] or 0)*Crisis.useScale(u,key,c)) end
 -- a station in crisis keeps less of everything else (src/crisis.lua)
 use=use*Crisis.tradeScale(u,key,item)
 -- Keep a pickup-and-transit buffer for inputs whose use depends on
 -- currently allocated production. The buffer cannot shrink to zero
 -- just because the last batch was blocked by a shortage.
 local plan=inputPlan(u,key)
 local want=use*(supplier and E.reserveHours or E.hours)+(plan.buffers[item] or 0)
 if not supplier then
  local inputRate=math.max(plan.rates[item] or 0,E.rate(u,key,item)-use)
  want=want+inputRate*T.freightLeadTime/3600
 end
 if require('src.dealers').FRAMES[item] then return require('src.dealers').frameTarget(u,key,item) end
 local floor=E.floor[item]
 if floor and supportsSupplies(key) then want=math.max(want,floor) end
 want=math.max(want,require('src.reserves').minimum(key,item))
 -- tools for a retool under way here (src/retool.lua)
 want=math.max(want,require('src.retool').wants(u,key,item))
 local place=L.byId[key]
 if place then want=math.max(want,place.reserves and place.reserves[item] or 0) end
 -- A target rises at once but falls off slowly (half of it in
 -- T.targetFallHalfLife). The input part follows this minute's production
 -- plan, which flips as inputs come and go, and a target jumping 24, 4, 14,
 -- 6 from one tick to the next swung the price with it.
 if u and u.clock and not supplier and ((plan.buffers[item] or 0)>0 or (plan.rates[item] or 0)>0) then
  local peaks=u.targetPeaks or {};u.targetPeaks=peaks
  local k=key..'|'..item;local p=peaks[k]
  local held=p and p[1]*2^(-math.max(0,u.clock-p[2])/T.targetFallHalfLife) or 0
  if want>=held then if want>0 then peaks[k]={want,u.clock} end
  elseif held>=1 then want=held else peaks[k]=nil end
 end
 return math.ceil(want)
end
-- The goods that move: every commodity, its inputs, what the drills dig,
-- and reactor fuel. Every trade station can hold, sell and buy any of them;
-- nobody is listed by hand as a supplier or a user.
local function goods()
 if memo and memo.goods then return memo.goods end
 local set,list={},{}
 local function add(item) if item and not set[item] then set[item]=true;list[#list+1]=item end end
 for _,c in ipairs(C.list) do for _,output in ipairs(C.outputs(c)) do add(output.item) end;for _,input in ipairs(C.inputs(c)) do add(input.item) end end
 for _,item in pairs(require('src.ore').items) do add(item) end
 for _,item in pairs(require('src.ore').rare) do add(item) end
 add(require('src.reactor_fuel').item())
 add(Food.item)
 table.sort(list)
 if memo then memo.goods=list end
 return list
end
E.goods=goods
local function stations(food)
 local list={}
 for _,area in ipairs(Fields.list) do
  for _,id in ipairs(food and L.stations(area) or tradeStations(area)) do list[#list+1]=id end
 end
 return list
end

-- Distance between two stations, for picking the nearest supplier: the AU
-- between their planets (a moon counts as its planet), and 0 for the same.
local function root(area) local m=Fields.moons[area];return m and m.parent or area end
local function hubRoot(area) return root(area) end
E.hubRoot=hubRoot
local function distance(a,b,clock)
 local ra,rb=root(L.byId[a].area),root(L.byId[b].area)
 if ra==rb then return 0 end
 if not Fields.orbits[ra] or not Fields.orbits[rb] then return 50 end
 return Fields.distance(ra,rb,clock)
end
local function reachable(a,b,clock)
 return a~=b and require('src.travelgraph').itinerary(a,b,clock)~=nil
end


-- Contraband depots ---------------------------------------------------

-- The cartel's freeports (uses.pirateBase) warehouse contraband: they
-- keep T.depotStock of each drug to pass on, and sell all of it. A white
-- logistics hub never stocks drugs (it is a station like any other).
local function isDepot(key,item)
 if not Rep.CONTRABAND[item] then return false end
 local p=L.byId[key]
 return p~=nil and p.uses~=nil and p.uses.pirateBase==true
end
E.isDepot=isDepot
-- The logistics hub of a station's planet system, if it has one (a price
-- anchor for src/markets.lua; hubs route nothing).
local hubCache={}
function E.hubFor(id)
 if hubCache[id]~=nil then return hubCache[id] or nil end
 local p=L.byId[id];if not p then return end
 local r,best=root(p.area)
 for _,place in pairs(L.byId) do
  if place.kind=='station' and place.hub and root(place.area)==r and (not best or place.id<best) then best=place.id end
 end
 hubCache[id]=best or false
 return best
end
-- A station's measured service use of an item (units an hour, fading as it
-- goes stale): what src/economy_model.lua reads in live mode.
function E.serviceRate(u,key,item) return serviceUse(u,key,item) end
-- The smallest order worth posting for a good: one that pays a hauler at
-- least T.orderMinFreight over an AU, so cheap bulk (ore, ice) ships in big
-- lots and compact valuable goods in smaller ones; at least T.orderMinLoad
-- units and at most one ordinary lot (T.orderMaxVolume). A buyer's order
-- tops it up by a lot (E.orderLot): T.orderLotHours of its own use
-- (production inputs and service), never under the minimum.
local function orderCap(vol) return math.max(1,math.floor(T.orderMaxVolume/vol)) end
function E.minOrder(item)
 local d=require('src.data').items[item]
 local per=d.volume*(T.freightCreditsPerM3+T.freightCreditsPerM3AU)+(d.price or 0)*T.freightValueShare
 local n=math.ceil(math.max(0,T.orderMinFreight-T.freightHandling)/math.max(.01,per))
 return math.min(orderCap(d.volume),math.max(T.orderMinLoad,n))
end
-- What a buyer orders up to once it falls below its target (want): twice
-- the target, or the target and a lot on top. A maker keeps its target.
function E.orderLevel(u,key,item,want,producer)
 if producer or want<=0 then return want end
 -- a lot is at most T.orderLotTargetMul times the target itself: a
 -- station wanting 64 crates was ordering 400 on top and selling the glut
 -- back (B-046)
 return math.max(want*2,want+math.min(E.orderLot(u,key,item),want*T.orderLotTargetMul))
end
function E.orderLot(u,key,item)
 local vol=require('src.data').items[item].volume
 local rate=capacityUse(u,key,item)+serviceUse(u,key,item)
 return math.min(orderCap(vol),math.max(E.minOrder(item),math.ceil(rate*T.orderLotHours)))
end
-- What a station wants on hand: its own target, or a depot's stock.
local function hubTarget(u,key,item,supplier)
 local want=E.target(u,key,item,supplier)
 if isDepot(key,item) then want=math.max(want,T.depotStock) end
 return want
end
E.hubTarget=hubTarget
-- Is this station's want for the good a depot's buffer, not its own use?
E.isBuffer=isDepot

-- Shortage lifetime belongs to the destination, not a replaceable offer.
function E.shortageAge(u,key,item,clock)
 local at=(Stock.record(u,key).shortages or {})[item]
 return at and math.max(0,clock-at) or 0
end
function E.shortage(u,key,item,have,want,clock)
 local record=Stock.record(u,key);record.shortages=record.shortages or {}
 if want>0 and have<want then record.shortages[item]=record.shortages[item] or clock
 else record.shortages[item]=nil end
end
-- Orders -----------------------------------------------------------------

-- The minute update, whole. pause (optional) is called between its pieces
-- (a station, a good): see E.spread, which uses it to run one piece a step.
local function run(u,clock,pause)
 pause=pause or function() end
 memo={}
 local state=Tasks.state(u)
 Transport.refreshOffers(u,clock)
 require('src.salvager').refresh(u,clock) -- salvage listings follow the wrecks
 -- count what's ordered or on the way; an order nobody has taken in
 -- E.expire seconds is withdrawn, to be placed again from wherever the
 -- stock is now
 local committed={}
 for id,o in pairs(state.offers) do
  if o.layoutScope==E.scope then
   if o.state=='available' and clock-(o.placed or clock)>E.expire then state.offers[id]=nil
   else
    local k=o.target..'|'..o.item
    -- (only cargo actually loaded counts toward the price: an order merely
    -- claimed counted as stock on hand, so a bare shelf priced as full the
    -- moment someone took the job and swung back up if it was dropped, B-102)
    if o.state~='available' and o.loaded then committed[k]=(committed[k] or 0)+o.amount end
   end
  elseif o.relayScope==E.scope and o.loaded then
   local k=o.target..'|'..o.item
   committed[k]=(committed[k] or 0)+o.amount
  end
 end
 local reach={}
 local all=stations()
 local fences=Dark.fences()
 local inhabited=stations(true)
 require('src.industry').update(u,clock,inhabited,pause)
 pause()
 preparePlans(u,inhabited,pause)
 require('src.markets').update(u,clock,all,committed,pause)
 pause()
 preparePlans(u,inhabited,pause)
 -- Output bins may have filled since these orders were posted. Keep
 -- committed cargo, but release unclaimed excess rather than tying up sources.
 local levels,groups={},{}
 for _,o in pairs(state.offers) do
  if o.layoutScope==E.scope and o.state=='available' then
   local k=o.target..'|'..o.item
   if levels[k]==nil then
    levels[k]=0;groups[#groups+1]={key=k,target=o.target,item=o.item}
   end
  end
 end
 table.sort(groups,function(a,b)return a.key<b.key end)
 for i,g in ipairs(groups) do
  if (i-1)%8==0 then pause() end
  local producer=makes(g.target,g.item);local want=hubTarget(u,g.target,g.item,producer)
  levels[g.key]=E.orderLevel(u,g.target,g.item,want,producer)
 end
 pause()
 -- Claims, split loads and deliveries can arrive while targets are being
 -- calculated. Apply the limits in one pass over the current freight board.
 local remaining,availableOrders,claimed={},{},{}
 for id,o in pairs(state.offers) do if o.layoutScope==E.scope or o.relayScope==E.scope then
  local k=o.target..'|'..o.item
  if levels[k]~=nil then
   if o.state=='available' and not o.relay then availableOrders[#availableOrders+1]={id=id,o=o,key=k}
   else claimed[k]=(claimed[k] or 0)+o.amount end
  end
 end end
 table.sort(availableOrders,function(a,b)return tostring(a.id)<tostring(b.id) end)
 for _,entry in ipairs(availableOrders) do
  local o,k=entry.o,entry.key
  if remaining[k]==nil then
   local level=levels[k]
   remaining[k]=math.max(0,level-Stock.count(u,o.target,o.item)-(claimed[k] or 0))
  end
  local amount=math.min(o.amount,remaining[k])
  if amount<=0 then state.offers[entry.id]=nil else o.amount=amount;remaining[k]=remaining[k]-amount end
 end
 pause()
 local inbound,late={},{}
 for _,o in pairs(state.offers) do if o.layoutScope==E.scope or o.relayScope==E.scope then
  local k=o.target..'|'..o.item
  inbound[k]=(inbound[k] or 0)+o.amount
  if o.state=='reserved' and o.loaded then
   local eta=(o.loadedAt or clock)+Transport.duration(o,o.source,clock)
   local pilot=u.npcs and u.npcs[o.owner]
   if pilot and pilot.route and pilot.arrive then
    local due=require('src.queue').due(pilot)
    if pilot.route[pilot.index]==o.target then eta=due
    else eta=math.max(eta,due) end
   end
   if eta>clock then
    local delayed=late[k] or {amount=0,eta=eta};late[k]=delayed
    delayed.amount=delayed.amount+o.amount
    delayed.eta=math.min(delayed.eta,eta)
   end
  end
 end end
 -- what buyers wanted that no station could supply, by good
 local unmet={}
 -- price-driven goods: what each maker could have sold at a paying price
 -- to buyers that found no stock anywhere (missed[maker][item])
 local missed={}
 for _,item in ipairs(goods()) do
  -- One rule for every good. A station that makes it keeps E.reserveHours
  -- of its own use and offers the rest. Any other station wants E.hours of
  -- its use; below that it buys back up to twice that, and anything over
  -- twice that is spare (a mine, a quarry, a hub that collected stock).
  local spare,buyers={},{}
  local participants=item==Food.item and inhabited or all
  -- what each source has promised to freight of this good (as
  -- Transport.reserved with open orders), summed in one pass over the
  -- board: asked station by station it was the slowest part of the update
  local promised={}
  for _,o in pairs(state.offers) do
   if o.item==item and o.order and o.source and not o.loaded then promised[o.source]=(promised[o.source] or 0)+(o.amount or 0) end
  end
  -- Cached routes and current stock can still hide costly dealer target checks.
  for i,s in ipairs(participants) do
   pause(i%8~=0)
   local count=Stock.count(u,s,item)
   local have=math.max(0,count-(promised[s] or 0))
   local producer=makes(s,item)
   local want=hubTarget(u,s,item,producer)
   E.shortage(u,s,item,count,want,clock)
   -- (a buyer orders up to a full lot over its target: a few hours of its
   -- own use, so the fleet moves the same goods in fewer, fuller trips)
   local level=E.orderLevel(u,s,item,want,producer)
   -- A maker keeps E.reserveHours of its own use (want) and offers the
   -- rest; one that also feeds its own plants keeps its reorder level.
   -- (Holding a full lot back as well left a slow maker, a titanium
   -- refinery making 40 an hour, sitting on its whole output while every
   -- buyer went short. A depot's stock is all for passing on.)
   local reserve=(producer and not useLocalReserve[item]) and want or level
   spare[s]=have-(isDepot(s,item) and 0 or reserve)
   local coming=have+(inbound[s..'|'..item] or 0)
   if want>0 and coming<want then
    local rate=math.max(capacityUse(u,s,item),E.rate(u,s,item))
    local lowCover=(count==0 or rate>0 and count*3600/rate<=T.freightLeadTime)
    buyers[#buyers+1]={c=s,short=level-coming,need=want-coming,fill=coming/want,lowCover=lowCover}
   elseif want>0 then
    local delayed=late[s..'|'..item]
    if delayed then
     local usage=math.max(capacityUse(u,s,item),E.rate(u,s,item))
     local gap=math.min(want,math.ceil(usage*(delayed.eta-clock)/3600)-math.max(0,coming-delayed.amount))
     if gap>0 then
      gap=math.min(want,math.max(T.orderMinLoad,gap))
      buyers[#buyers+1]={c=s,short=gap,need=gap,fill=0,lowCover=true,bridgeETA=delayed.eta}
     end
    end
   end
  end
  -- neediest first: the emptiest shelf against its target gets first call
  table.sort(buyers,function(a,b) return a.fill<b.fill or a.fill==b.fill and a.c<b.c end)
  -- Two passes: first every buyer fills from sources that pay at its
  -- price, then a shortage bid may fund what's still short. A source across
  -- the cartel embargo competes like any other, its cost marked up for
  -- the lane's risk (a blockade run, src/blockade.lua).
  for pass=1,2 do
  for _,entry in ipairs(buyers) do
   local c,short=entry.c,entry.left or entry.short;local need=entry.need
   -- a source waits until it can spare a full lot (E.orderLot) before it
   -- ships: a trickle of spare stock posted every minute filled the board
   -- with orders of a few cubic metres. Food, water and fuel take any part
   -- load once their shelf is bare.
   local critical=item==Food.item or item=='water' or item==require('src.reactor_fuel').item()
   -- (the gate is the volume floor alone: waiting for hours of use would
   -- leave a steady consumer dry while its supplier saves the lot up)
   -- Any bare shelf takes a part load too: a slow maker that can never
   -- spare a whole lot (composites, siloxanes, a small ice well) would
   -- otherwise hold its stock while every buyer sits empty.
   local minLot=(entry.lowCover or Stock.count(u,c,item)==0) and T.orderMinLoad or E.minOrder(item)
   local starving=E.shortageAge(u,c,item,clock)>=T.unmetShortageAge
   while short>0 do
    local best,bestScore
    local fallback,fallbackBid,fallbackAmount,fallbackRun
    local bestRun
    for _,s in ipairs(participants) do
     local need=minLot
     -- a buyer short for T.unmetShortageAge takes a smaller lot: cheap,
     -- compact goods (ammunition) have value-based lots bigger than any
     -- maker's shelf, so otherwise no order was ever posted
     if starving then need=math.min(need,math.max(T.orderMinLoad,E.lot)) end
     local early=not entry.bridgeETA or (L.byId[s].area==L.byId[c].area and clock+180<entry.bridgeETA)
     local run=Rep.embargoed(s,c,item)
     if early and s~=c and spare[s]>=math.min(need,short) and not (isDepot(s,item) and isDepot(c,item)) then
      local k=s..'>'..c
      if reach[k]==nil then reach[k]=reachable(s,c,clock) end
      if reach[k] then
       -- a run's cost carries its risk: the hotter the lane, the less it pays
       local risk=run and Blockade.risk(u,s,c) or 0
       local crossing=risk*T.runRiskAU
       local score=(distance(s,c,clock)+crossing)*100-spare[s]
       local Chemicals=require('src.markets')
       if Chemicals.items[item] or Chemicals.floats(c,item) then
        local amount=math.min(math.max(1,math.floor(30/require('src.data').items[item].volume)),short,spare[s])
        score=Transport.goodsPrice(u,s,item)+Transport.payment(Transport.quote({source=s,target=c,item=item,amount=amount},clock))/amount-spare[s]*1e-6
        if run then score=score*Blockade.markup(risk) end
       end
       -- a price-driven good moves only where it pays: the buyer's price
       -- must beat the source's price plus the haul (score, landed cost)
       -- An empty buyer can fund the cheapest reachable shipment at
       -- landed cost when its ordinary stock-based bid is too low.
       if entry.lowCover and short==entry.short and score>=Chemicals.price(u,c,item) then
        local volume=require('src.data').items[item].volume
        local amount=math.min(short,spare[s],math.floor(math.min(30,T.orderMaxVolume)/volume))
        local quote=Transport.quote({source=s,target=c,item=item,amount=amount},clock)
        local landed=Transport.goodsPrice(u,s,item)+Transport.payment(quote)/amount
        if run then landed=landed*Blockade.markup(risk) end
        local bid=math.floor(landed*100+1)/100
        if (not fallbackBid or bid<fallbackBid)
         and require('src.accounts').spendable(u,c)>=math.ceil(bid*amount) then
         fallback,fallbackBid,fallbackAmount,fallbackRun=s,bid,amount,run and risk or nil
        end
       end
       local priced=Chemicals.items[item] or Chemicals.floats(c,item)
       local pays=score<Chemicals.price(u,c,item)
       -- a run goes only where the buyer's price beats its cost, risk
       -- included; goods with no market price aren't worth the risk
       if run then pays=priced and score<Chemicals.price(u,c,item) end
       if pays and (not bestScore or score<bestScore) then best,bestScore,bestRun=s,score,run and risk or nil end
      end
     end
    end
    local shortageBid
    if not best and pass==2 and fallback then best,shortageBid,bestRun=fallback,fallbackBid,fallbackRun end
    if not best and pass==1 then break end
    if not best then
     -- only real scarcity counts: spare stock that just can't reach this
     -- buyer is a hauling problem, not a reason to make or dig more
     local anywhere=false
     for _,s in ipairs(participants) do if s~=c and spare[s]>=math.min(T.orderMinLoad,short) then anywhere=true;break end end
     -- counted against its target, not the reorder level
     if not anywhere then unmet[item]=(unmet[item] or 0)+math.max(0,need-(entry.short-short));entry.unmet=true end
     -- a price-driven maker can't see a sale it never made, so the buyer's
     -- shortfall is charged to the cheapest maker that could reach it at a
     -- paying landed price, whatever that maker has on its shelf
     if not entry.bridgeETA then
      local Chemicals=require('src.markets')
      local bid=Chemicals.price(u,c,item)
      local amount=math.min(math.max(1,math.floor(30/require('src.data').items[item].volume)),short)
      -- split across every maker that could serve it at a profit, by its
      -- margin and by the headroom it has left: the cheapest plant alone
      -- took all of it and ran to E.scaleMax while the others idled
      local weights,sum={},0
      for _,r in ipairs(C.list) do if r.item==item then for m,rate in pairs(r.make) do
       if rate>0 and m~=c and L.byId[m] then
        local k=m..'>'..c
        if reach[k]==nil then reach[k]=reachable(m,c,clock) end
        if reach[k] then
         local landed=Chemicals.price(u,m,item)+Transport.payment(Transport.quote({source=m,target=c,item=item,amount=amount},clock))/amount
         local scale=((u.industry or {})[m] or {})[r.id] or 1
         local w=(bid-landed)*math.max(0,E.scaleMax-scale)
         if w>0 then weights[m]=(weights[m] or 0)+w;sum=sum+w end
        end
       end
      end end end
      for m,w in pairs(weights) do
       local row=missed[m] or {};missed[m]=row
       row[item]=(row[item] or 0)+short*w/sum
      end
     end
     break
    end
    local vol=require('src.data').items[item].volume
    local n=math.min(math.max(1,math.floor(T.orderMaxVolume/vol)),short,spare[best])
    if shortageBid then n=math.min(n,fallbackAmount) end
    -- a bare shelf before a low one
    local priority=Stock.count(u,c,item)==0 and 1 or 0
    local production=capacityUse(u,c,item)>0
    local urgency=(critical and 3 or production and 2 or 1)*math.max(0,1-entry.fill)
    if entry.lowCover then urgency=math.max(urgency,1.5) end
    Tasks.post(u,Transport.quote({kind='transport',source=best,target=c,item=item,amount=n,stocked=true,shortageBid=shortageBid,
     layoutScope=E.scope,order=true,priority=priority,urgency=urgency,cooldown=30,placed=clock,npcClaimAt=clock+T.freightListingSeconds,
     -- moved by a trader who buys it and sells it on (src/transport.lua),
     -- not by a courier the buyer pays
     trade=true,
     -- a blockade run: only smugglers take it, and it pays for its risk
     run=bestRun and true or nil,runRisk=bestRun},clock,u))
    spare[best]=spare[best]-n;short=short-n
   end
   entry.left=short
  end
  end
  -- A consumer short for T.unmetShortageAge counts as unmet even with spare
  -- stock elsewhere: stock that isn't arriving is no use to it, so its
  -- makers aren't throttled to the floor while it starves.
  for _,entry in ipairs(buyers) do
   -- (real consumers only: a depot's want is a buffer, and counting it as
   -- unmet would run the labs flat out for stock nobody burns)
   local buffer=isDepot(entry.c,item)
   if not entry.unmet and not buffer and E.shortageAge(u,entry.c,item,clock)>=T.unmetShortageAge then
    unmet[item]=(unmet[item] or 0)+math.max(0,entry.need)
   end
  end
  -- Fences: each buys the loot pirates sold at the cartel's stations (up
  -- to T.fenceStock m3 a good), from the one holding most. A fence's stock over its own needs is spare like any white station's,
  -- so the passes above sell it on into the white network.
  for _,f in ipairs(fences) do if spare[f]~=nil then
   local vol=require('src.data').items[item].volume
   -- ordinary lots for any runner, not bulk trunk runs nobody took
   local lot=math.max(1,math.floor(T.orderMaxVolume/vol))
   local room=math.floor(T.fenceStock/vol)-Stock.count(u,f,item)-(inbound[f..'|'..item] or 0)
   while room>=math.min(T.orderMinLoad,lot) do
    local best,most
    for _,s in ipairs(participants) do if Dark.isHaven(L.byId[s].area) then
     local loot=(Stock.record(u,s).loot or {})[item] or 0
     local excess=math.min(loot,spare[s])
     if excess>=math.min(T.orderMinLoad,lot) and (not most or excess>most) then
      local k=s..'>'..f
      if reach[k]==nil then reach[k]=reachable(s,f,clock) end
      if reach[k] then best,most=s,excess end
     end
    end end
    if not best then break end
    -- a full bulk load per run
    local n=math.min(lot,room,most)
    Tasks.post(u,Transport.quote({kind='transport',source=best,target=f,item=item,amount=n,stocked=true,
     layoutScope=E.scope,order=true,priority=0,urgency=1,cooldown=30,placed=clock,npcClaimAt=clock+T.freightListingSeconds},clock,u))
    spare[best]=spare[best]-n;room=room-n
    local loot=Stock.record(u,best).loot;loot[item]=loot[item]-n
    if loot[item]<=0 then loot[item]=nil end
   end
  end end
  pause()
 end
 u.economyUnmet=unmet
 u.economyMissed=missed
 adjust(u,unmet,all)
 -- the speculators read the prices this update settled (with a planning
 -- snapshot of their own: without one every target they ask for worked out
 -- its station's whole input plan again, dealer lot and all)
 planning={u=u,stations={}}
 require('src.merchants').update(u,clock,pause)
 planning=nil;memo=nil
end
-- All of it now (tests, forced catch-ups).
function E.update(u,clock)
 E.finish(u)
 if clock<(u.economyNext or 0) then return end
 u.economyNext=clock+E.tick
 require('src.retool').update(u,clock)
 Stock.refreshArmories(u)
 require('src.station_arms').refillAll(u)
 require('src.npc_assets').stockBases(u)
 run(u,clock)
end
-- The same update a piece a step. All at once it was the longest step of
-- every minute by far (every good at every station): a hitch you could set
-- your watch by. E.spread starts it when it's due, E.pump runs the next
-- piece (Game:updateALife calls it every step), E.finish runs what's left
-- (before a save, or anything else that needs the books closed). Between
-- pieces the planning snapshots are put away, so everyone else reads live
-- numbers as usual. (Kept outside the universe table: a coroutine can't be
-- saved, and a universe that's dropped takes its half-done update with it.)
local spreading=setmetatable({},{__mode='k'})
local function resume(u,job)
 planning,memo=job.planning,job.memo
 local ok,err=coroutine.resume(job.co)
 job.planning,job.memo=planning,memo
 planning,memo=nil,nil
 if not ok then spreading[u]=nil;error(debug.traceback(job.co,tostring(err)),0) end
 if coroutine.status(job.co)=='dead' then spreading[u]=nil end
end
function E.spread(u,clock)
 if spreading[u] then return E.pump(u) end
 if clock<(u.economyNext or 0) then return end
 u.economyNext=clock+E.tick
 require('src.retool').update(u,clock)
 Stock.refreshArmories(u)
 require('src.station_arms').refillAll(u)
 require('src.npc_assets').stockBases(u)
 -- A piece ends at each station or good, and sooner (pause(true), asked
 -- inside the long loops) once it has done real work: planned a route or
 -- caught up a few stations' production. Counted, not timed, so the same
 -- game always splits the same way.
 local G=require('src.travelgraph')
 local plans,flows=G.planned,Stock.flowed
 local function pause(soft)
  if soft and G.planned==plans and Stock.flowed-flows<E.sliceFlows then return end
  coroutine.yield()
  plans,flows=G.planned,Stock.flowed
 end
 local job={co=coroutine.create(function() run(u,clock,pause) end)}
 spreading[u]=job
 resume(u,job)
end
function E.pump(u)
 local job=spreading[u]
 if job then resume(u,job) end
end
function E.finish(u)
 while spreading[u] do resume(u,spreading[u]) end
end
function E.spreading(u) return spreading[u]~=nil end

return E
