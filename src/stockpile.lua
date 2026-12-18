--[[
	Station stockpiles: one per shop. A station's market definition
	(data/markets.lua) lists its shops; each shop keeps its own count of
	goods (u.stations[key].shops[i].stock = { id = n }). The market shelf
	the player trades on is a view of that count (src/market.lua), and NPC
	hauling and mining take from and deliver to it (src/jobs.lua).

	  shopFor   NPC goods go to the first stocked shop that lists the
	            item, else the station's first shop.
	  seeding   a shop's stock starts at its full catalogue (max stacks of
	            each entry). A save from before stockpiles counts the stock
	            on its shelf instead, and the old per-station ore stock
	            (u.mining.stock) is folded in once.
	  unlimited the Supplies shop has no stockpile.

	Works on the universe table alone, so offline A-Life can use it.
]]
local data=require('src.data')
local L=require('src.locations')
local Shapes=require('src.inventory.shapes')
local Hold=require('src.inventory.hold')
local T=require('src.tuning')
local S={shopCache={},flowEvery=2,flowLate=10,flowed=0}

function S.key(st) return L.canonical(type(st)=='table' and st.key or st) end

function S.definition(st)
 if type(st)~='table' then st={key=st,locationId=st} end
 local place=st.locationId and L.byId[st.locationId]
 local id=place and place.marketId or st.marketId or st.def and st.def.marketId or require('src.world_layout').defaults.marketId
 return data.markets[id]
end

-- A station's storefronts: first the Quartermaster, which shelves what
-- every station trades (fuel, food, steel, chemicals, patch kits and anything its industry makes or uses), then any
-- storefronts its market data writes by category (shops = { ... }), each
-- with its own description. A market with a plain sells list has just the
-- Quartermaster, stocking that list too. Bare markets (satellites) keep
-- exactly what they list.
S.QUARTERMASTER={name='Quartermaster',description='Fuel, provisions and repair supplies.'}
-- Munitions a station's own captains have ordered (B-086): at a station that
-- neither makes munitions nor keeps a full market, the Armory shelves only
-- these. Rebuilt every economy minute from what the station uses
-- (S.refreshArmories), and part of the shop cache's key, so the shelf
-- follows the orders.
S.armoryOrders={}
local function ordered(key) return key and S.armoryOrders[key] or '' end
function S.refreshArmories(u)
 local Ammo=require('src.ammunition');local E=require('src.economy');local T=require('src.tuning')
 local fresh={}
 for key,p in pairs(L.byId) do if p.kind=='station' then
  local list={}
  for _,item in ipairs(Ammo.products) do
   if E.rate(u,key,item)>=T.armoryOrderRate then list[#list+1]=item end
  end
  if #list>0 then table.sort(list);fresh[key]=table.concat(list,',') end
 end end
 S.armoryOrders=fresh
end
-- Is this good on one of the station's shelves? The player and NPCs buy
-- only what's shelved.
function S.sells(st,item)
 for _,shop in ipairs(S.shops(st)) do for _,e in ipairs(shop.sells or {}) do if e[1]==item then return true end end end
 return false
end
-- (a station named by its id, the usual case, finds its list without
-- working out its market and key again: asked on every stock count, that
-- was a tenth of the economy tick, B-095. Kept in shopCache, so whatever
-- clears that clears this too.)
function S.shops(st)
 if type(st)=='string' then
  local fast=S.shopCache[st]
  if fast and fast.ordered==ordered(fast.key) then return fast.shops end
  local mk=S.definition(st);local key=S.key(st)
  local shops=S.shopsOf(st,mk,key)
  if type(key)=='string' then S.shopCache[st]={key=key,ordered=ordered(key),shops=shops} end
  return shops
 end
 return S.shopsOf(st,S.definition(st),S.key(st))
end
function S.shopsOf(st,mk,key)
 local cacheKey=key or mk
 if type(cacheKey)=='string' then cacheKey=cacheKey..'|'..ordered(cacheKey) end
 if S.shopCache[cacheKey] then return S.shopCache[cacheKey] end
 if mk and mk.bare then local shops={};for i,shop in ipairs(mk.shops or {}) do shops[i]=shop end;S.shopCache[cacheKey]=shops;return shops end
 local sells={}
 local qm={id='quartermaster',name=S.QUARTERMASTER.name,description=S.QUARTERMASTER.description,sells=sells}
 local shops={qm}
 local listed={}
 for _,shop in ipairs(mk and mk.shops or {}) do
  shops[#shops+1]=shop
  for _,e in ipairs(shop.sells or {}) do listed[e[1]]=true end
 end
 -- Munitions never go on the Quartermaster: they have their own Armory
 -- storefront, last (so older shop indices keep their place), at full
 -- markets and at stations that list or make munitions themselves.
 local Ammo=require('src.ammunition');local key=S.key(st)
 local armory={id='armory',name='Armory',description='Rounds, shells, missiles, torpedoes, drones and flare charges.',sells={}}
 local function shelve(item,n)
  if not item or listed[item] then return end
  listed[item]=true
  if Ammo.byItem[item] or item=='flare' then armory.sells[#armory.sells+1]={item,n or 0}
  else sells[#sells+1]={item,n or 0} end
 end
 local function shelveShop(shop) for _,e in ipairs(shop.sells or {}) do shelve(e[1],e[2]) end end
 -- the default general store's rounds don't make an armory: only a
 -- station's own catalogue does
 local general=data.markets['market:general']
 if mk and not mk.shops then
  for _,e in ipairs(mk.sells or {}) do
   if not (general and mk.sells==general.sells and (Ammo.byItem[e[1]] or e[1]=='flare')) then shelve(e[1],e[2]) end
  end
 end
 local full=key and require('src.station_services').fullMarket(key)
 local makesAmmo=false
 if key then for _,id in ipairs(Ammo.products) do if require('src.commodities').makes(key,id) then makesAmmo=true end end end
 shelve(require('src.reactor_fuel').item(),10)
 shelveShop(require('src.food').shop())
 shelveShop(require('src.repair_materials').shop())
 shelveShop(require('data.industry').shops.chemicals)
 if full or makesAmmo or not key then shelveShop(Ammo.shop())
 else for item in ordered(key):gmatch('[^,]+') do shelve(item,0) end end
 -- any new industry good gets a real shelf without changing market code
 -- (munitions only where there's an armory)
 for _,recipe in ipairs(require('src.commodities').list) do
  if recipe.storefront~=false then
   for _,output in ipairs(require('src.commodities').outputs(recipe)) do
    if not Ammo.byItem[output.item] or full or makesAmmo then shelve(output.item) end
   end
   for _,input in ipairs(require('src.commodities').inputs(recipe)) do
    if not Ammo.byItem[input.item] or full or makesAmmo then shelve(input.item) end
   end
  end
 end
 if #armory.sells>0 then shops[#shops+1]=armory end
 S.shopCache[cacheKey]=shops
 return shops
end

-- A station's storage grid size: its definition's storage = { w, h },
-- else the default.
function S.storageSize(key)
 local ok,def=pcall(function() return require('src.locations').stationDefinition(key) end)
 local s=ok and def and def.storage
 if s then return s[1] or s.w, s[2] or s.h end
 return T.storageW,T.storageH
end
function S.newStorage(key)
 local w,h=S.storageSize(key)
 return Hold.new({{key='storage',name='Station storage',w=w,h=h}})
end
function S.record(u,key)
 u.stations=u.stations or {}
 local r=u.stations[key]
 if not r then
  r={storage=S.newStorage(key),hangar={}}
  u.stations[key]=r
 end
 return r
end

function S.lists(shop,id)
 for _,e in ipairs(shop.sells or {}) do if e[1]==id then return true end end
 return false
end

-- Which shop an NPC's goods of this item go to and come from.
-- (asked on every stock count: remembered per shop list, which S.shops
-- builds once per station and replaces whenever its cache is cleared)
local shopIndex=setmetatable({},{__mode='k'})
function S.shopFor(st,id)
 local shops=S.shops(st)
 local index=shopIndex[shops];if not index then index={};shopIndex[shops]=index end
 local found=id~=nil and index[id]
 if found then return found end
 found=1
 for i,shop in ipairs(shops) do if not shop.unlimited and S.lists(shop,id) then found=i;break end end
 if id~=nil then index[id]=found end
 return found
end

local function shelfCount(hold,id)
 local n=0
 for _,g in ipairs(hold.grids) do for _,s in ipairs(g.stacks) do
  if s.id==id and not s.resale and not s.inner then n=n+s.n end
 end end
 return n
end

-- Saves from when every category had its own storefront: stock kept by a
-- storefront that no longer exists moves to the one that now shelves it.
-- Display shelves are rebuilt from stock (src/market.lua).
function S.foldShops(u,key,r,shops)
 r.shopsFolded=true
 local mk=S.definition(key)
 if mk and mk.bare then return end
 -- written storefronts used to come first: they move up one, behind the Quartermaster
 local written=mk and mk.shops and #mk.shops or 0
 local old,moved=r.shops,{}
 local new={}
 for i,m in pairs(old) do
  if type(i)=='number' and mk and mk.shops and i<=written then
   new[i+1]=m
  elseif type(i)=='number' and (i>written or not mk or not mk.shops) and not (i==1 and not (mk and mk.shops)) then
   local stock=m.stock or {}
   if not m.stock and m.hold then
    for _,g in ipairs(m.hold.grids) do for _,s in ipairs(g.stacks) do
     if not s.resale and not s.inner then stock[s.id]=(stock[s.id] or 0)+s.n end
    end end
   end
   for id,c in pairs(stock) do if data.items[id] and c>0 then moved[id]=(moved[id] or 0)+c end end
  else
   new[i]=m       -- a plain market's one storefront is now its Quartermaster
  end
 end
 r.shops=new
 if not next(moved) then return end
 for id,c in pairs(moved) do
  local j=S.shopFor(key,id)
  local m=r.shops[j]
  if m and m.stock then m.stock[id]=(m.stock[id] or 0)+c
  else r.pendingFold=r.pendingFold or {};r.pendingFold[id]=(r.pendingFold[id] or 0)+c end
 end
end

local opening={} -- stations being stocked to target right now (no re-entry)
-- Shop i's stock table, seeded the first time. nil for an unlimited shop.
function S.stock(u,st,i)
 local key=S.key(st);local shops=S.shops(type(st)=='table' and st or key)
 local shop=shops[i];if not shop or shop.unlimited then return nil end
 local r=S.record(u,key);r.shops=r.shops or {}
 if not r.shopsFolded then S.foldShops(u,key,r,shops) end
 local m=r.shops[i];if not m then m={next={}};r.shops[i]=m end
 if not m.stock then
  local stock={}
  if m.hold then
   for _,g in ipairs(m.hold.grids) do for _,s in ipairs(g.stacks) do
    if not s.resale and not s.inner then stock[s.id]=(stock[s.id] or 0)+s.n end
   end end
  else
   for _,e in ipairs(shop.sells or {}) do
    local _,_,cap=Shapes.of(e[1]);stock[e[1]]=(stock[e[1]] or 0)+e[2]*cap
   end
  end
  -- a station with Supplies opens with its fuel floor on hand
  local fuel=require('src.reactor_fuel').item();local floor=require('src.economy').floor[fuel]
  if floor and S.shopFor(key,fuel)==i and L.byId[key] and require('src.supplies').supports(key) then
   stock[fuel]=math.max(stock[fuel] or 0,floor*2)
  end
  -- a new world opens part-stocked (a quarter to three quarters, fixed per
  -- station and good), so stations are ordering from the first minutes
  if not m.hold then
   for id,n in pairs(stock) do
    local h=0;local k=key..'|'..id
    for c=1,#k do h=(h*31+k:byte(c))%1000003 end
    stock[id]=math.floor(n*(.25+.5*(h%1000)/999))
   end
   if S.shopFor(key,'food_crate')==i then stock.food_crate=require('src.food').initial(key) end
   if S.shopFor(key,'fertilizer')==i then stock.fertilizer=require('src.food').initialFertilizer(key) end
  end
  -- (stations only: a satellite's shelf opens with its part-stocked list)
  local initial=L.byId[key] and L.byId[key].kind=='station' and require('src.industry').initial(key) or {}
  for item,n in pairs(initial) do if S.shopFor(key,item)==i then stock[item]=n end end
  if S.shopFor(key,'explosives')==i then stock.explosives=nil end
  m.stock=stock
  -- A new world opens at equilibrium: every good a trade station keeps a
  -- target of is on hand at that target, so no buffer has to be filled
  -- while the economy is already running (src/economy_model.lua flags any
  -- good that opens short).
  if not m.hold and L.byId[key] and L.byId[key].kind=='station' and not opening[key] then
   opening[key]=true
   local E=require('src.economy')
   for _,item in ipairs(E.goods and E.goods() or {}) do
    if S.shopFor(key,item)==i then
     local want=E.target(u,key,item) or 0
     if want>(stock[item] or 0) then stock[item]=want end
    end
   end
   opening[key]=nil
  end
  if r.pendingFold then
   for id,c in pairs(r.pendingFold) do
    if S.shopFor(key,id)==i then stock[id]=(stock[id] or 0)+c;r.pendingFold[id]=nil end
   end
   if not next(r.pendingFold) then r.pendingFold=nil end
  end
 end
 if u.clock then S.flow(u,key,i,m) end
 return m.stock
end

-- Commodity production and use (src/commodities.lua), caught up to the
-- clock whenever the stock is looked at. Goods land in, and are used from,
-- the shop that holds them for NPCs (shopFor).
function S.flow(u,key,i,m)
 local place=L.byId[key];if not place or place.kind~='station' then return end
 local record=S.record(u,key)
 if record.productionBusy then return end
 -- Caught up within the last S.flowEvery seconds of game time (and every shop seeded by
 -- that pass): leave it. Stock is counted many times a step, by the economy
 -- and by every NPC weighing a job, and settling every recipe at every
 -- station on each count was most of the cost of looking. The time skipped
 -- isn't lost: the next pass runs from where the last one stopped.
 local since=record.productionAt and m.flowAt and u.clock-record.productionAt
 if since and since>=0 and since<S.flowEvery then return end
 -- Past that and still within S.flowLate, leave it to the director
 -- (src/director.lua), which catches every station up in turn, a few a
 -- step: a trader reading the board, or the drills, look at every station
 -- at once, and catching them up there and then made that a long step.
 -- (Rates are per hour: a few seconds make nothing.) Where the director
 -- isn't running, a station past S.flowLate is caught up by whoever looks.
 if since and since>=0 and since<S.flowLate and not S.directed then return end
 record.productionBusy=true
 local now=u.clock;local previous=record.productionAt or m.flowAt or now
 record.productionAt=now
 local shops={}
 for index,shop in ipairs(S.shops(key)) do
  if not shop.unlimited then S.stock(u,key,index);shops[index]=record.shops[index] end
 end
 for _,shop in pairs(shops) do shop.flowAt=now end
 local dt=math.max(0,now-previous)
 -- (every input of every recipe asks what's promised out of here: the
 -- freight board is sorted once for the lot, src/transport.lua)
 local Transport=dt>0 and require('src.transport')
 local opened=Transport and Transport.beginScan(u)
 if dt>0 then
  S.flowed=S.flowed+1
  local Food,C,I=require('src.food'),require('src.commodities'),require('src.industry')
  Food.flow(u,key,shops[S.shopFor(key,Food.item)],dt)
  -- station services: water, with what resting crews drink (src/station_needs.lua)
  if place.uses and place.uses.trade then require('src.station_needs').flowWater(u,key,shops[S.shopFor(key,'water')],dt) end
  if place.uses and place.uses.trade then
   local jobs,inputs={},{}
   for _,c in ipairs(C.list) do
    -- (only the recipes this station runs: asking how hard it runs each
    -- of the others was most of the cost of catching a station up)
    -- Ship assembly and consumption have separate executors. Scaling a
    -- ship recipe here would select a hull and plan parking just to skip it.
    local rate=0
    if not c.stockless and not c.consumption and not c.service then rate=C.rate(c,key) end
    if rate~=0 then rate=rate*I.scale(u,key,c) end
    if rate>0 and not c.foodIndependent then rate=rate*Food.output(u,key) end
    if rate~=0 then
     local shop=shops[S.shopFor(key,c.item)];shop.recipes=shop.recipes or {}
     local progress=shop.recipes[c.id] or {carry=0};shop.recipes[c.id]=progress
     local requested=math.floor((progress.carry or 0)+math.abs(rate)*dt/3600/(c.time or 1)+1e-9)
     for _,output in ipairs(C.outputs(c)) do if rate>0 and requested>0 then requested=math.min(requested,require('src.industry_outputs').room(u,key,c,output,requested)) end end
     if rate>0 then for _,input in ipairs(C.inputs(c)) do
      requested=math.min(requested,math.floor((S.available(u,key,input.item)+((progress.credit or {})[input.item] or 0))/input.n+1e-9))
     end end
     local job={c=c,shop=shop,rate=rate,requested=requested,budget={}}
     jobs[#jobs+1]=job
     if rate>0 then for _,input in ipairs(C.inputs(c)) do
      inputs[input.item]=inputs[input.item] or {}
      inputs[input.item][#inputs[input.item]+1]={job=job,need=math.max(0,math.ceil(requested*input.n-((progress.credit or {})[input.item] or 0)-1e-9))}
     end end
    end
   end
   -- Weighted fair sharing prevents recipe/shelf query order deciding who
   -- gets the last units. Allocate whole input units, with stable tie breaks.
   for item,requests in pairs(inputs) do
    local available=S.available(u,key,item);local total=0
    for _,request in ipairs(requests) do total=total+request.need end
    if total<=available then for _,request in ipairs(requests) do request.job.budget[item]=request.need end
    else
     local remaining=available
     for _,request in ipairs(requests) do request.given=0 end
     while remaining>0 do
      local best,score
      for _,request in ipairs(requests) do if request.given<request.need then
       local value=(request.given+1)/(request.job.c.inputWeight or 1)
       if not score or value<score or value==score and request.job.c.id<best.job.c.id then best,score=request,value end
      end end
      if not best then break end
      best.given=best.given+1;remaining=remaining-1
     end
     for _,request in ipairs(requests) do request.job.budget[item]=request.given end
    end
   end
   for _,job in ipairs(jobs) do
    job.shop.inputBudget=job.shop.inputBudget or {};job.shop.inputBudget[job.c.id]=job.budget
    I.flow(u,key,job.c,job.shop,dt,job.rate)
    job.shop.inputBudget=nil
   end
  end
 end
 if opened then Transport.endScan() end
 record.productionBusy=nil
end

function S.count(u,st,id,i)
 local stock=S.stock(u,st,i or S.shopFor(st,id))
 return stock and stock[id] or 0
end
-- Physical stock remains authoritative for storage; consumers see only
-- goods not committed to a freight pickup.
function S.reserved(u,st,id,except)
 local n=0;local key=S.key(st)
 -- (the same sum the freight board keeps sorted while it's being read)
 local Transport=package.loaded['src.transport']
 if Transport and Transport.scanning(u) then return Transport.reserved(u,key,id,except,false) end
 for _,o in pairs(u.tasks and u.tasks.offers or {}) do
  if o.order and o.source==key and o.item==id and not o.relay and not o.loaded and o.state~='available'
   and (not except or o.id~=except and o.manifestRoot~=except) then n=n+o.amount end
 end
 return n
end
function S.available(u,st,id,i,except)
 return math.max(0,S.count(u,st,id,i)-S.reserved(u,st,id,except))
end
function S.shelf(u,st,i)
 local stock=S.stock(u,st,i);if not stock then return end
 local result={}
 for id,n in pairs(stock) do result[id]=math.max(0,n-S.reserved(u,st,id)) end
 return result
end
function S.add(u,st,id,n,i)
 local stock=S.stock(u,st,i or S.shopFor(st,id))
 if not stock then return false end
 stock[id]=(stock[id] or 0)+n
 return true
end
function S.take(u,st,id,n,i,reservation)
 if n<=0 then return true end
 local stock=S.stock(u,st,i or S.shopFor(st,id))
 if not stock or S.available(u,st,id,i,reservation)<n then return false end
 stock[id]=stock[id]-n
 if stock[id]==0 then stock[id]=nil end
 return true
end

-- Make the shelf grid show what the stock holds, less what's out on the
-- trade grid (away = { id = n }). Only touches items whose count changed,
-- so stacks don't jump around.
function S.syncShelf(hold,stock,away)
 local ids={}
 for id in pairs(stock) do ids[id]=true end
 for _,g in ipairs(hold.grids) do for _,s in ipairs(g.stacks) do
  if not s.resale and not s.inner then ids[s.id]=true end
 end end
 local Grid=require('src.inventory.grid')
 for id in pairs(ids) do
  if data.items[id] then
   local want=math.max(0,(stock[id] or 0)-(away and away[id] or 0))
   -- fold a shelf from before unlimited stacks into one stack per item
   local first
   for _,g in ipairs(hold.grids) do for k=#g.stacks,1,-1 do
    local s=g.stacks[k]
    if s.id==id and not s.resale and not s.inner then
     if first then first.n=first.n+s.n;Grid.remove(g,s) else first=s end
    end
   end end
   local have=shelfCount(hold,id)
   if have>want then
    for _,g in ipairs(hold.grids) do for k=#g.stacks,1,-1 do
     local s=g.stacks[k]
     if have>want and s.id==id and not s.resale and not s.inner then
      local cut=math.min(s.n,have-want)
      if cut==s.n then Grid.remove(g,s) else s.n=s.n-cut end
      have=have-cut
     end
    end end
   end
   if have<want then
    -- the shelf stacks without limit: one stack per item, topped up
    local top
    for _,g in ipairs(hold.grids) do for _,s in ipairs(g.stacks) do
     if not top and s.id==id and not s.resale and not s.inner then top=s end
    end end
    if top then top.n=top.n+(want-have)
    else Hold.placeStack(hold,{id=id,n=want-have}) end
   end
  end
 end
end

return S
