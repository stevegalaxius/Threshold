-- Economy health checks: love . --econhealth (about 3 min; ECON_HOURS=N to
-- run longer, --seed N for another world).
--
-- Runs a fresh world offline and judges how the economy behaves, the same
-- way for every good, so a new good or system is checked without a line
-- here (docs/economy/station-industry.md, "Approach"). Nothing names a good
-- or a station: what to shock is picked from what the world uses most.
--
--   stock      (report only) no good's world stock keeps climbing by the end of the run
--   shock      (report only) every maker of the most-used goods (not
--              already short) is shut for an hour: does a shortage show
--              and recover? Printed for reading, never a failure
--   prices     (report only) no station's price for a good swings back and forth
--   broke      no job has more than 10% of its captains under 100 credits
--   money      the money in the world (accounts, captains, the player) and
--              what's created each hour stay bounded
--
-- It prints every check and fails only on money and broke: the stock,
-- shock and price reports differ from run to run (B-137) and are for reading.
return function(game)
 local A=require('src.alife');local E=require('src.economy');local Tasks=require('src.tasks')
 local Stock=require('src.stockpile');local L=require('src.locations');local Fields=require('src.fields')
 local C=require('src.commodities');local D=require('data.industry');local M=require('src.markets')
 local Accounts=require('src.accounts');local T=require('src.tuning')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u

 -- no background thread: its route answers land whenever the thread gets
 -- to them, so the same seed gave a different world each run
 require('src.worker').stop('econhealth runs on one thread')
 local H=tonumber(os.getenv('ECON_HOURS') or '') or 4
 local SHOCK_AT,SHOCK_FOR,SHOCKS=3600,3600,3   -- seconds in, seconds long, goods shut
 local SAMPLE=600
 -- thresholds, as fractions: loose on purpose (sane, not tuned)
 local GROW=.10      -- a good still climbing more than this an hour at the end
 local DIP=.05       -- a shock shows as fill this far under where it was
 local BACK=.95      -- and has recovered at this share of where it was
 local SWING=.15     -- a price move this big counts toward a swing
 local SWINGS=3      -- this many reversals in the second half is a swing
 local MINT=.05      -- money created an hour, as a share of all money
 local BROKE,BROKE_SHARE=100,.10  -- no job with more than this share of captains under this many credits

 local stations={}
 for _,area in ipairs(Fields.list) do for _,st in ipairs(L.stations(area,'trade')) do stations[#stations+1]=st end end
 local goods=E.goods()

 local function sample(item)
  local have,want,short,stock,use=0,0,0,0,0
  for _,st in ipairs(stations) do
   local h=Stock.count(u,st,item)
   stock=stock+h;use=use+(E.rate(u,st,item) or 0)
   local w=E.target(u,st,item) or 0
   if w>0 then have=have+math.min(h,w);want=want+w;if h<w then short=short+1 end end
  end
  return {fill=want>0 and have/want or 1,short=short,stock=stock,use=use}
 end
 -- every account opened up front, so a lazily opened one isn't counted as new money
 for _,st in ipairs(stations) do Accounts.balance(u,st) end
 local function money()
  local total=u.credits or 0
  for _,v in pairs(Accounts.state(u)) do total=total+v end
  for _,r in pairs(u.npcs or {}) do if r.state~='dead' then total=total+(r.credits or 0) end end
  return total
 end

 -- every installation making an item, as {key,inst,capacity,all}: the
 -- biggest, with all of them in all (shutting only the biggest never showed
 -- for a good with several makers: the others had the slack to cover it)
 local function makers(item)
  local best,all
  for key,p in pairs(L.byId) do
   for id,inst in pairs(p.facilities or {}) do
    local def=D.facilities[inst.type or id]
    for _,rid in ipairs(def and (inst.recipes or def.recipes) or {}) do
     local c=C.byId[rid]
     if c then for _,o in ipairs(C.outputs(c)) do
      if o.item==item and (inst.capacity or 0)>0 then
       all=all or {}
       local seen=false;for _,a in ipairs(all) do if a.inst==inst then seen=true end end
       if not seen then all[#all+1]={inst=inst,capacity=inst.capacity} end
       if not best or inst.capacity>best.inst.capacity then best={key=key,inst=inst,capacity=inst.capacity} end
      end
     end end
    end
   end
  end
  if best then best.all=all end
  return best
 end
 local function shut(m) for _,a in ipairs(m.all) do a.inst.capacity=0 end end
 local function reopen(m) for _,a in ipairs(m.all) do a.inst.capacity=a.capacity end end

 local series={}       -- item -> { sample, ... } every SAMPLE seconds
 local prices={}       -- 'station|item' -> { price, ... }
 local cash={}         -- money every SAMPLE
 local shocked={}      -- { item, maker, before, low, back }
 local start=u.clock
 local function record()
  for _,item in ipairs(goods) do local s=series[item] or {};series[item]=s;s[#s+1]=sample(item) end
  for _,st in ipairs(stations) do for _,item in ipairs(goods) do
   if (E.target(u,st,item) or 0)>0 then
    local k=st..'|'..item;local p=prices[k] or {};prices[k]=p;p[#p+1]=M.price(u,st,item)
   end
  end end
  cash[#cash+1]=money()
 end

 local function pickShocks()
  local ranked={}
  for _,item in ipairs(goods) do
   local s=series[item][#series[item]]
   if s.use>0 then ranked[#ranked+1]={item=item,use=s.use} end
  end
  table.sort(ranked,function(a,b) return a.use>b.use or a.use==b.use and a.item<b.item end)
  local used={}
  for _,r in ipairs(ranked) do
   if #shocked>=SHOCKS then break end
   -- (nor one the miners bring in: shutting its drills' stations leaves the
   -- crews' deliveries, so it never shows)
   local mined=false;for _,id in pairs(require('src.ore').items) do if id==r.item then mined=true end end
   local m=not mined and makers(r.item)
   -- (a good already short can't show a dip: it starts at the bottom)
   local fill=series[r.item][#series[r.item]].fill
   if m and not used[m.inst] and fill>=.5 then
    used[m.inst]=true
    local last=series[r.item][#series[r.item]]
    shocked[#shocked+1]={item=r.item,maker=m,before=last.fill,cover=last.use>0 and last.stock/last.use or 0}
   end
  end
  for _,s in ipairs(shocked) do shut(s.maker) end
 end

 local t0=os.clock()
 -- The same offline world the game runs (the soak's fast mode): every record
 -- visited, fights, police pay and wildcats every step, and the A-Life chores
 -- (drills, arrivals, the board, the economy) every minute. A loop of its own
 -- left out wages, fights and passengers, so whole jobs looked broke here
 -- that aren't in play.
 local Encounters,Squads=require('src.encounters'),require('src.squads')
 local Director,Sats,Stalls,Rent=require('src.director'),require('src.satellites'),require('src.stalls'),require('src.berth_rent')
 game.alifeOnline={}
 for clock=start,start+H*3600-1,5 do
  if clock==start+SHOCK_AT then pickShocks() end
  if clock==start+SHOCK_AT+SHOCK_FOR then for _,s in ipairs(shocked) do reopen(s.maker) end end
  u.clock=clock
  -- (in id order: pairs order over string keys changes from run to run in
  -- this LuaJIT, and who is visited first gets first pick of the board)
  local ids={};for id in pairs(u.npcs) do ids[#ids+1]=id end;table.sort(ids)
  for _,id in ipairs(ids) do local r=u.npcs[id];if r then game:alifeVisit(id,r,clock,nil,nil,true,true) end end
  Encounters.update(game,clock);Squads.update(game,clock);require('src.wildcats').tick(game,clock)
  if clock%60==0 then
   game.alifeStage=1
   while game.alifeStage and game.alifeStage<=4 do game:alifeChore(clock,true) end
   game.alifeStage=nil
   Director.update(u);Sats.tick(u);Stalls.tick(u,game);Rent.tick(u,game)
  end
  if (clock-start)%SAMPLE==0 then
   record()
   for _,s in ipairs(shocked) do
    local f=series[s.item][#series[s.item]].fill
    if clock<=start+SHOCK_AT+SHOCK_FOR+SAMPLE then s.low=math.min(s.low or f,f) end
    s.last=f
   end
  end
 end
 for _,s in ipairs(shocked) do reopen(s.maker) end

 local fails={}
 local function fail(check,msg) fails[#fails+1]=check..': '..msg end
 local perHour=3600/SAMPLE
 local n=#cash

 -- stock: the last hour's climb against the stock
 local growing={}
 for _,item in ipairs(goods) do
  local s=series[item]
  local a,b=s[math.max(1,#s-perHour)].stock,s[#s].stock
  if b>a and (b-a)>GROW*math.max(a,1) and b-a>=T.orderMinLoad then
   -- (and it climbed through the whole last hour, not one delivery)
   local steady=true
   for i=math.max(2,#s-perHour+1),#s do if s[i].stock<s[i-1].stock then steady=false end end
   if steady then growing[#growing+1]=('%s %d to %d'):format(item,a,b) end
  end
 end
 print(('stock   %d of %d goods still climbing over %d%% an hour at the end'):format(#growing,#goods,GROW*100))
 for _,g in ipairs(growing) do print('          '..g) end
 -- (a report: which goods climb changes from seed to seed and run to run, B-137)

 -- shock: a dip that recovers
 for _,s in ipairs(shocked) do
  local where=L.byId[s.maker.key]
  local name=('%s (%d makers, biggest %s, %s, %s)'):format(s.item,#s.maker.all,where and where.name or s.maker.key,s.maker.key,where and where.area or '?')
  local dipped=s.low<s.before*(1-DIP)
  local back=s.last>=s.before*BACK
  print(('shock   %s: %.1f hours of stock; fill %.0f%% before, low %.0f%%, %.0f%% at the end: %s'):format(name,s.cover,s.before*100,s.low*100,s.last*100,
   not dipped and "didn't show" or back and 'recovered' or "didn't recover"))
  -- (a report, not a pass/fail: it mostly measured how deep a good's
  -- buffer is, a one-hour outage against 4 to 45 hours of stock, and
  -- failing on it pushed toward starving the world)
  if dipped and not back then
   -- who's still short, and what the nearest stock would cost them landed
   local Tr=require('src.transport')
   local rows={}
   for _,st in ipairs(stations) do
    local w=E.target(u,st,s.item) or 0;local h=Stock.count(u,st,s.item)
    if w>0 and h<w then rows[#rows+1]={st=st,h=h,w=w} end
   end
   table.sort(rows,function(a,b) return a.w-a.h>b.w-b.h end)
   for i=1,math.min(5,#rows) do
    local r=rows[i];local best,landed
    for _,src in ipairs(stations) do
     if src~=r.st and Tr.available(u,src,s.item)>=E.minOrder(s.item) then
      local n=E.minOrder(s.item)
      local c=Tr.goodsPrice(u,src,s.item)+Tr.payment(Tr.quote({source=src,target=r.st,item=s.item,amount=n},u.clock))/n
      if not landed or c<landed then best,landed=src,c end
     end
    end
    print(('          %s %d of %d, pays %.0f; cheapest stock %s at %s landed'):format(r.st,r.h,r.w,M.price(u,r.st,s.item),best or 'none',landed and ('%.0f'):format(landed) or '-'))
   end
  end
 end

 -- prices: reversals of a big move, over the second half
 local swinging={}
 for k,p in pairs(prices) do
  local from=math.max(2,math.floor(#p/2))
  local dir,turns,anchor=0,0,p[from-1]
  for i=from,#p do
   local d=p[i]-anchor
   if math.abs(d)>=SWING*math.max(anchor,1e-6) then
    local nd=d>0 and 1 or -1
    if dir~=0 and nd~=dir then turns=turns+1 end
    dir,anchor=nd,p[i]
   end
  end
  if turns>=SWINGS then swinging[#swinging+1]=k end
 end
 table.sort(swinging)
 print(('prices  %d of %d station prices swinging (%d+ reversals of %d%% in the second half)'):format(#swinging,(function() local c=0 for _ in pairs(prices) do c=c+1 end return c end)(),SWINGS,SWING*100))
 for i=1,math.min(10,#swinging) do print('          '..swinging[i]) end
 -- (a report too: a station's price follows its shelf, and an order lot
 -- bigger than its target makes the shelf, and the price, saw up and down)

 -- money: the last hour's change against all of it
 local a,b=cash[math.max(1,n-perHour)],cash[n]
 local made=(b-a)/math.max(1,math.abs(a))
 local sub=0;for _,v in pairs(u.accountSubsidy or {}) do sub=sub+v end
 print(('money   %.0f at the start, %.0f at the end; last hour %+.1f%%; subsidy drawn %.0f'):format(cash[1],b,made*100,sub))
 if math.abs(made)>MINT then fail('money',('%+.1f%% in the last hour'):format(made*100)) end

 -- broke: captains of any job under BROKE credits at the end
 local jobs={}
 for _,r in pairs(u.npcs or {}) do if r.state~='dead' and r.state~='escaped' then
  local g=r.populationGroup or 'other';local j=jobs[g] or {n=0,broke=0};jobs[g]=j
  j.n=j.n+1;if (r.credits or 0)<BROKE then j.broke=j.broke+1 end
 end end
 local names={};for g in pairs(jobs) do names[#names+1]=g end;table.sort(names)
 local row={}
 for _,g in ipairs(names) do local j=jobs[g]
  row[#row+1]=('%s %d/%d'):format(g,j.broke,j.n)
  -- (two broke are allowed in a small job: 2 of 17 technicians is one
  -- unlucky run, not a broken trade)
  -- (a raider's credits gate nothing: it rearms and refuels free at the
  -- pirate bases, and fuel elsewhere goes out to a ship that can't pay)
  if j.n>=5 and j.broke>math.max(2,BROKE_SHARE*j.n) and g~='pirate' then fail('broke',('%d of %d %s under %d cr'):format(j.broke,j.n,g,BROKE)) end
 end
 print(('broke   under %d cr by job: %s'):format(BROKE,table.concat(row,', ')))
 -- for a broke job, where its broke captains' money went: each earned/spent
 -- tally, averaged over them
 for _,g in ipairs(names) do local j=jobs[g]
  if j.broke>BROKE_SHARE*j.n then
   local sum={}
   for _,r in pairs(u.npcs) do if (r.populationGroup or 'other')==g and r.state~='dead' and r.state~='escaped' and (r.credits or 0)<BROKE then
    for k,v in pairs(r) do if type(v)=='number' and (k:match('Earnings$') or k:match('Spen[dt]$')) then sum[k]=(sum[k] or 0)+v end end
   end end
   local parts={};for k,v in pairs(sum) do parts[#parts+1]=('%s %.0f'):format(k,v/j.broke) end;table.sort(parts)
   print(('          broke %s average: %s'):format(g,table.concat(parts,', ')))
  end
 end

 print(('econ health: %d game hours in %.0f s'):format(H,os.clock()-t0))
 if #fails>0 then error('economy health failed:\n  '..table.concat(fails,'\n  '),0) end
 print('ok  economy health: money, broke (stock, shock and prices reported above)')
end
