-- One facility controller; recipe/facility definitions live in data/industry.lua.
local D=require('data.industry')
local I={}
function I.installations(key)
 local p=require('src.locations').byId[key]
 return p and p.facilities or {}
end
-- What the station is able to run (B-084): facility types its slots and
-- body allow (src/station_slots.lua).
function I.capabilities(key)
 local p=require('src.locations').byId[key]
 return p and require('src.station_slots').capabilities(p,p.area) or {}
end
function I.initial(key)
 local out=require('src.reserves').opening(key);local C=require('src.commodities')
 for _,recipe in ipairs(C.list) do if recipe.opening~=nil then out[recipe.item]=recipe.opening end end
 for id,installation in pairs(I.installations(key)) do
  for item,n in pairs(I.definition(id,installation).openingOutputs or {}) do out[item]=(out[item] or 0)+n end
  -- A new world opens with every factory already holding its working input
  -- buffer, so production starts at its running rate instead of ramping up.
  local def=I.definition(id,installation);local opening=def.openingInputs
  if not opening and def.policy=='profit' then
   opening={}
   for _,recipe in ipairs(def.recipes) do for _,input in ipairs(C.inputs(C.byId[recipe])) do
    opening[input.item]=installation.inputHours or def.inputHours or D.inputHours
   end end
  end
  for item,hours in pairs(opening or {}) do
   local maximum=0
   for _,recipe in ipairs(I.definition(id,installation).recipes) do
    for _,input in ipairs(C.inputs(C.byId[recipe])) do if input.item==item then maximum=math.max(maximum,input.n) end end
   end
   out[item]=(out[item] or 0)+installation.capacity*maximum*hours
  end
 end
 return out
end
-- A station's installations are its production lines. One installation
-- shares its capacity across every recipe its facility type makes; a
-- station that wants separate lines installs the type more than once under
-- different ids, each with type = the facility and recipes = the ones that
-- line makes (its own full capacity), e.g.
--   chemicals_fertilizer = { type = 'chemicals', recipes = { 'make_fertilizer' }, capacity = 160 }
local lines=setmetatable({},{__mode='k'})
function I.definition(id,installation)
 local def=assert(D.facilities[installation.type or id],'unknown facility '..id)
 if not installation.recipes then return def end
 local line=lines[installation]
 if line then return line end
 local allowed={};for _,r in ipairs(def.recipes) do allowed[r]=true end
 for _,r in ipairs(installation.recipes) do assert(allowed[r],('line %s: %s is not made by %s'):format(id,r,installation.type or id)) end
 line=setmetatable({recipes=installation.recipes},{__index=def})
 lines[installation]=line
 return line
end
-- Does this line share its capacity across several recipes?
function I.shared(id,installation) return #I.definition(id,installation).recipes>1 end
function I.state(u,key,id)
 u.facilities=u.facilities or {};local k=key..'|'..id
 if not u.facilities[k] then
  local installation=assert(I.installations(key)[id]);local def=I.definition(id,installation)
  local mix={};for _,recipe in ipairs(def.recipes) do mix[recipe]=1/#def.recipes end
  u.facilities[k]={mix=mix,profit={}}
 end
 return u.facilities[k]
end
-- After a load: drop the state of a facility that was moved or removed
-- since the save was made, and start a facility over whose recipes changed
-- (its mix would name lines it no longer runs). Content changes within a
-- save version, so this runs on every load.
function I.prune(u)
 for k,st in pairs(u.facilities or {}) do
  local key,id=k:match('^(.*)|([^|]+)$')
  local installation=key and I.installations(key)[id]
  if not installation then u.facilities[k]=nil
  else
   local def=I.definition(id,installation);local same=true;local n=0
   for recipe in pairs(st.mix or {}) do n=n+1 end
   for _,recipe in ipairs(def.recipes) do if not (st.mix or {})[recipe] then same=false end end
   if not same or n~=#def.recipes then u.facilities[k]=nil end
  end
 end
end
-- An orders facility builds one job at a time. When it has none, it picks
-- the hull the lot is shortest of (ties go round-robin after the last
-- one built) among those with room on the lot, and sticks with it until
-- that ship rolls out, so a heavy hull is never starved by light ones.
function I.job(u,key,id,def)
 local state=I.state(u,key,id)
 local D,C=require('src.dealers'),require('src.commodities')
 local order=D.buildOrder(u,key)
 local currentProgress=state.recipes and state.recipes[state.selected]
 if order and (not currentProgress or (currentProgress.carry or 0)<=0) then
  for _,recipe in ipairs(def.recipes) do
   local output=C.byId[recipe].outputs[1]
   if output.hull==order.hull and D.room(u,key,order.hull,1)>0 then
    state.selected=recipe
    return recipe
   end
  end
 end
 -- keep the current job unless nowhere on the lot can take that hull
 local current=state.selected and C.byId[state.selected]
 if current and D.room(u,key,current.outputs[1].hull,1)>0 then return state.selected end
 if current and (state.recipes and state.recipes[state.selected] and (state.recipes[state.selected].carry or 0)>0) then return state.selected end
 local lot=D.state(u,key);local count={}
 for _,l in ipairs(lot and lot.lots or {}) do count[l.hull]=(count[l.hull] or 0)+1 end
 local start=0;for i,r in ipairs(def.recipes) do if r==state.last then start=i end end
 local best,bestN
 for k=1,#def.recipes do
  local r=def.recipes[(start+k-1)%#def.recipes+1];local c=C.byId[r]
  local hull=c and c.outputs and c.outputs[1].hull
  if hull and D.room(u,key,hull,1)>0 then
   local n=count[hull] or 0
   if not bestN or n<bestN then best,bestN=r,n end
  end
 end
 state.selected=best
 return best or def.recipes[1]
end
-- A finished ship frees its facility to pick the next job.
function I.finished(u,key,recipe)
 for id,installation in pairs(I.installations(key)) do
  local def=I.definition(id,installation)
  if def.policy=='orders' then for _,r in ipairs(def.recipes) do if r==recipe then
   local state=I.state(u,key,id);state.selected=nil;state.last=recipe
  end end end
 end
end
local function rawScale(u,key,c)
 for id,installation in pairs(I.installations(key)) do
  local def=I.definition(id,installation)
  for _,recipe in ipairs(def.recipes) do if recipe==c.id then
   if def.policy=='orders' then
    local selected=I.job(u,key,id,def)
    -- (room for one is all this asks: no need to plan the whole lot full)
    return selected==recipe and require('src.dealers').room(u,key,c.outputs[1].hull,1)>0 and 1 or 0,id
   end
   if def.policy=='profit' then return I.state(u,key,id).mix[recipe] or 0,id end
   if def.policy=='adaptive' then return (u.industry and u.industry[key] and u.industry[key][recipe] or 1)/#def.recipes,id end
   return 1/#def.recipes,id
  end end
 end
 return 0
end
-- A facility's share of its capacity, times what the world state has done
-- to it for good (a magnate's death: src/worldstate.lua).
function I.scale(u,key,c)
 local v,id=rawScale(u,key,c)
 if v>0 and u.worldstate then v=v*require('src.worldstate').mul(u,'output',key,id) end
 -- a drug a station takes runs with its crises (src/crisis.lua)
 if c.crisis then v=v*require('src.crisis').useScale(u,key,c) end
 return v
end
-- Short operating buffers follow allocated work and actual output room.
-- Idle profit facilities keep at most a starter batch per input, so missing
-- inputs cannot permanently prevent the first profitable recipe selection.
function I.inputPlan(u,key)
 local C,O=require('src.commodities'),require('src.industry_outputs')
 local plan={buffers={},rates={}}
 for id,installation in pairs(I.installations(key)) do
  local def=I.definition(id,installation)
  local hours=installation.inputHours or def.inputHours or D.inputHours
  local allocated,starter,rates={},{},{}
  for _,recipe in ipairs(def.recipes) do
   local c=C.byId[recipe]
   if #(C.inputs(c))>0 then
    local rate=(c.make[key] or 0)*I.scale(u,key,c)/(c.time or 1)
    if not c.foodIndependent then rate=rate*require('src.food').output(u,key) end
    -- (room past what the hours could make changes nothing below: asked
    -- only that far, a ship's parking plan stops there, B-095)
    local limit=math.max(1,math.ceil(rate*hours))
    local room=math.huge
    for _,output in ipairs(C.outputs(c)) do
     local n=O.room(u,key,c,output,limit)
     if c.consumption=='food' then n=n+require('src.food').rates(key)*hours/(output.n or 1) end
     room=math.min(room,n)
    end
    if room>0 then
     local work=math.min(room,rate*hours)
     for _,input in ipairs(C.inputs(c)) do
      allocated[input.item]=(allocated[input.item] or 0)+work*input.n
      rates[input.item]=(rates[input.item] or 0)+math.min(rate,room/hours)*input.n
      if def.policy=='profit' or rate>0 then starter[input.item]=math.max(starter[input.item] or 0,input.n) end
     end
    end
   end
  end
  for item,n in pairs(starter) do allocated[item]=math.max(allocated[item] or 0,n) end
  for item,n in pairs(allocated) do
   plan.buffers[item]=(plan.buffers[item] or 0)+n
   plan.rates[item]=(plan.rates[item] or 0)+math.max(rates[item] or 0,(starter[item] or 0)/hours)
  end
 end
 return plan
end
-- Execute whole batches. Input credits permit recipes to use fractions of a
-- cargo unit without fractional stock (e.g. one fertilizer feeds 20 food).
function I.produce(u,key,c,requested,progress,roomOverride)
 local S,C,E=require('src.stockpile'),require('src.commodities'),require('src.economy')
 progress.credit=progress.credit or {}
 local n=math.max(0,math.floor(requested+1e-9))
 for _,output in ipairs(C.outputs(c)) do
  if n>0 then
   local room=roomOverride and output.item==c.item and roomOverride or require('src.industry_outputs').room(u,key,c,output,n)
   n=math.min(n,room)
  end
 end
 for _,input in ipairs(C.inputs(c)) do
  local available=S.available(u,key,input.item)
  if progress.budget then available=math.min(available,progress.budget[input.item] or 0) end
  n=math.min(n,math.floor((available+(progress.credit[input.item] or 0))/input.n+1e-9))
 end
 for _,input in ipairs(C.inputs(c)) do
  local credit=progress.credit[input.item] or 0
  local spent=math.max(0,math.ceil(n*input.n-credit-1e-9))
  if spent>0 then assert(S.take(u,key,input.item,spent));E.consume(u,key,input.item,spent,true) end
  progress.credit[input.item]=credit+spent-n*input.n
 end
 for _,output in ipairs(C.outputs(c)) do
  if n>0 then require('src.industry_outputs').add(u,key,output,n,c) end
 end
 return n
end
function I.flow(u,key,c,m,dt,rate,roomOverride)
 local S,E=require('src.stockpile'),require('src.economy')
 m.recipes=m.recipes or {};local state=m.recipes[c.id] or {carry=0};m.recipes[c.id]=state
 local work=state.carry+math.abs(rate)*dt/3600/(c.time or 1)
 state.budget=m.inputBudget and m.inputBudget[c.id]
 local whole=math.floor(work+1e-9);local done
 if rate<0 then
  done=math.min(whole,S.available(u,key,c.item));assert(S.take(u,key,c.item,done));E.consume(u,key,c.item,done,true)
 else done=I.produce(u,key,c,whole,state,roomOverride) end
 -- Blocked time cannot accumulate into an instant burst after resupply.
 state.carry=done<whole and 0 or work-whole
 if rate>0 and not roomOverride then
  for _,output in ipairs(require('src.commodities').outputs(c)) do
   if require('src.industry_outputs').room(u,key,c,output,1)<1 then state.carry=0 end
  end
 end
 state.budget=nil
 return done
end
-- Scheduled station facilities run independently of visibility or stock reads.
function I.update(u,clock,stations,pause)
 local C=require('src.commodities');local Dealers=require('src.dealers')
 for i,key in ipairs(stations) do
  if pause and i>1 then pause() end
  Dealers.update(u,key,clock)
  require('src.stockpile').count(u,key,require('src.food').item)
  for id,installation in pairs(I.installations(key)) do
   local def=I.definition(id,installation)
   local scheduled=false
   for _,recipe in ipairs(def.recipes) do if C.byId[recipe].stockless then scheduled=true end end
   if scheduled then
    local state=I.state(u,key,id);local previous=state.at or clock;state.at=clock
    -- Select once for this interval. Completion clears the job for the next
    -- update; another recipe must not receive the same elapsed work.
    local selected=def.policy=='orders' and I.job(u,key,id,def)
    local total=0
    for _,recipe in ipairs(def.recipes) do
     local c=C.byId[recipe]
     if c.stockless and (not selected or recipe==selected) then
      local rate=installation.capacity*I.scale(u,key,c)*require('src.food').output(u,key)
      total=total+I.flow(u,key,c,state,math.max(0,clock-previous),rate)
     end
    end
    state.completed=(state.completed or 0)+total
   end
  end
 end
end
local function move(v,target,step) return target>v and math.min(target,v+step) or math.max(target,v-step) end
function I.allocate(u,clock,stations,market,dt,pause)
 local C,S,G,Transport=require('src.commodities'),require('src.stockpile'),require('src.travelgraph'),require('src.transport')
 local T,data=require('src.tuning'),require('src.data')
 for i,key in ipairs(stations) do
  if pause and i>1 then pause() end
  for id,installation in pairs(I.installations(key)) do
   local def=I.definition(id,installation)
   if def.policy=='profit' then
    local state=I.state(u,key,id);local best,weight=nil,{}
    for _,recipe in ipairs(def.recipes) do
     if pause then pause() end
     local c=C.byId[recipe];local revenue,cost,unmet=0,0,0
     for _,input in ipairs(C.inputs(c)) do cost=cost+market.price(u,key,input.item)*input.n end
     local outputs=C.outputs(c)
     for _,output in ipairs(outputs) do
      local value,demand=0,0
      local driven=true
      for _,bid in ipairs(market.state(u).bids[output.item] or {}) do
       if pause then pause(true) end
       if bid.target~=key
        and not require('src.reputation').embargoed(key,bid.target,output.item)
        and G.itinerary(key,bid.target,clock) then
        local amount=bid.amount
        local price=bid.price
        if driven then
         amount=math.min(amount,math.max(1,math.floor(30/data.items[output.item].volume)))
        end
        -- (a bid that pays the freight itself, an NPC base's, nets the maker its price)
        local unit=price
        if not bid.paysFreight then
         local quote=Transport.quote({source=key,target=bid.target,item=output.item,amount=amount},clock)
         unit=price-Transport.payment(quote)/amount
        end
        -- Most recipes have one output. Multi-output recipes are evaluated
        -- against their combined revenue below.
        local minimum=#outputs==1 and cost/output.n or 0
        if unit>minimum then
         value=value+unit*bid.amount
         demand=demand+bid.amount
        end
       end
      end
      -- Market bids already include unserved buyers. Existing goods on
      -- the shelf can fill those bids before scheduling another batch.
      local short=demand-S.count(u,key,output.item)
      if short>0 then
       local unit=value/demand
       unmet=unmet+short*unit
       revenue=revenue+unit*output.n
      end
     end
     local profit=(revenue-cost)/(c.time or 1);state.profit[recipe]=profit
     -- Unmet demand as the credits buyers are still waiting to pay for it.
     weight[recipe]=revenue>0 and profit>0 and unmet or 0
     if weight[recipe]>0 and (not best or profit>best) then best=profit end
    end
    -- Share time among every profitable good by how short its buyers are,
    -- so a multi-product factory rotates instead of only making the single
    -- best-margin item. Margin scales each share, so thin-margin goods with
    -- idle shelves cannot crowd out the goods buyers are paying most for.
    local target,total={},0
    for _,recipe in ipairs(def.recipes) do
     local w=weight[recipe]>0 and weight[recipe]*state.profit[recipe]/best or 0
     target[recipe]=w;total=total+w
    end
    for _,recipe in ipairs(def.recipes) do target[recipe]=total>0 and target[recipe]/total or 0 end
    local sum=0
    for _,recipe in ipairs(def.recipes) do state.mix[recipe]=move(state.mix[recipe] or 0,target[recipe],math.min(1,.05*dt/60));sum=sum+state.mix[recipe] end
    if sum>1 then for _,recipe in ipairs(def.recipes) do state.mix[recipe]=state.mix[recipe]/sum end end
   end
  end
 end
end
-- Player-facing reasons, derived from the same limits as the executor.
function I.status(u,key,id,c)
 local S,C,data=require('src.stockpile'),require('src.commodities'),require('src.data')
 local def=I.definition(id,I.installations(key)[id])
 if (c.use[key] or 0)>0 then return 'Consuming '..data.items[c.item].name end
 if def.policy=='orders' and I.job(u,key,id,def)~=c.id then
  local next=require('src.commodities').byId[I.job(u,key,id,def)]
  return 'Queued: building '..(next and require('src.data').hulls[next.outputs[1].hull].name or 'another hull')..' first'
 end
 for _,o in ipairs(C.outputs(c)) do
  if require('src.industry_outputs').room(u,key,c,o,1)<1 then
   if o.kind=='ship' then
    local state,dealer=require('src.dealers').state(u,key)
    if state and not require('src.dealers').buildsShips(key) and #state.lots>=(dealer.lots or 6) then return 'Paused: sales lot full' end
    return 'Paused: no suitable commercial parking (guest space reserved)'
   end
   return 'Paused: '..data.items[o.item].name..' storage full'
  end
 end
 if I.scale(u,key,c)<=0 then return 'Idle: no profitable customer demand' end
 local progress
 if c.stockless then progress=I.state(u,key,id).recipes
 else for _,shop in pairs(S.record(u,key).shops or {}) do if shop.recipes and shop.recipes[c.id] then progress=shop.recipes;break end end end
 for _,input in ipairs(C.inputs(c)) do
  if S.available(u,key,input.item)+((progress and progress[c.id] and progress[c.id].credit or {})[input.item] or 0)<input.n then
   local reserved=S.reserved(u,key,input.item)
   return ('Waiting for %s%s'):format(data.items[input.item].name,reserved>0 and ' (stock reserved for freight)' or '')
  end
 end
 local carry=progress and progress[c.id] and progress[c.id].carry or 0
 local label=c.stockless and 'Building '..data.hulls[c.outputs[1].hull].name or 'Producing'
 return ('%s: %.0f%% of next batch%s'):format(label,carry*100,require('src.food').output(u,key)<1 and ' (slowed by food shortage)' or '')
end
function I.panel(game,Slab)
 local L,C,S=require('src.locations'),require('src.commodities'),require('src.stockpile')
 local keys={};for key,p in pairs(L.byId) do if p.facilities then keys[#keys+1]=key end end;table.sort(keys)
 for _,key in ipairs(keys) do
  for id,installation in pairs(I.installations(key)) do
   local def=I.definition(id,installation)
   Slab.Text(L.get(key).name..' / '..id..(installation.surface and ' [surface]' or '')..': '..installation.capacity..' processing units/hour ('..def.policy..')')
   for _,recipe in ipairs(def.recipes) do
    local c=C.byId[recipe]
    if not c.stockless then S.count(game.universe,key,c.item) end
    Slab.Text('  '..I.status(game.universe,key,id,c))
    Slab.Text(('  %s: %.0f%% | margin %.2f / processing unit'):format(recipe,I.scale(game.universe,key,c)*100,def.policy=='profit' and I.state(game.universe,key,id).profit[recipe] or 0))
    for _,o in ipairs(C.outputs(c)) do if o.kind=='ship' then Slab.Text('    Ship output: '..require('src.data').hulls[o.hull].name..' -> dealership') else Slab.Text(('    %s: stock %d | price %.2f'):format(require('src.data').items[o.item].name,S.count(game.universe,key,o.item),require('src.markets').price(game.universe,key,o.item))) end end
    for _,input in ipairs(C.inputs(c)) do Slab.Text(('    Input %s: %d available / %d physical'):format(require('src.data').items[input.item].name,S.available(game.universe,key,input.item),S.count(game.universe,key,input.item))) end
   end
  end
 end
end
return I
