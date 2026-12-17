-- Shock probe: how well the economy absorbs losing a supplier.
--
-- Runs a fresh world offline, then shuts the biggest maker of one good
-- (capacity 0) for a while and turns it back on. Every half hour it prints
-- the good's stock against what stations want, and how many stations are
-- short. At the end it reports how deep the dip went and how many game
-- hours after the outage ended the good was back to where it started.
--
--   love . --probe shock [--hours N]
--   SHOCK_ITEM (default steel_plate)   the good whose maker is shut
--   SHOCK_AT   (default 2)             game hours before the outage
--   SHOCK_FOR  (default 3)             game hours it lasts; 0 means for good
--
-- This is the baseline for the station-industry rework (retooling, standing
-- orders): a sturdier economy recovers faster and dips less.
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Stock=require('src.stockpile');local L=require('src.locations');local Fields=require('src.fields')
 local I=require('src.industry');local C=require('src.commodities');local D=require('data.industry')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u
 local item=os.getenv('SHOCK_ITEM') or 'steel_plate'
 local at=(tonumber(os.getenv('SHOCK_AT') or '') or 2)*3600
 local span=(tonumber(os.getenv('SHOCK_FOR') or '') or 3)*3600
 local hours=require('tools.probes.hours')(12)

 -- the biggest installation with a recipe that makes the good
 local victim
 for key,p in pairs(L.byId) do
  for id,inst in pairs(p.facilities or {}) do
   local def=D.facilities[inst.type or id]
   for _,rid in ipairs(def and (inst.recipes or def.recipes) or {}) do
    local c=C.byId[rid]
    if c then for _,o in ipairs(C.outputs(c)) do
     if o.item==item and (inst.capacity or 0)>0 and (not victim or inst.capacity>victim.inst.capacity) then
      victim={key=key,id=id,inst=inst,capacity=inst.capacity}
     end
    end end
   end
  end
 end
 assert(victim,'nothing makes '..item)
 print(('shock: %s at %s (%s, capacity %g) off from hour %g for %s'):format(
  victim.id,L.get(victim.key).name,victim.key,victim.capacity,at/3600,span>0 and (span/3600)..' h' or 'good'))

 local stations={}
 for _,area in ipairs(Fields.list) do for _,st in ipairs(L.stations(area,'trade')) do stations[#stations+1]=st end end
 -- fill: stock against wants, capped at each want; cover: hours the whole
 -- world's stock lasts at the rate stations use it now
 local function sample()
  local have,want,short,stock,use=0,0,0,0,0
  for _,st in ipairs(stations) do
   stock=stock+Stock.count(u,st,item);use=use+(Econ.rate(u,st,item) or 0)
   local w=Econ.target(u,st,item) or 0
   if w>0 then
    local h=Stock.count(u,st,item);have=have+math.min(h,w);want=want+w
    if h<w then short=short+1 end
   end
  end
  return want>0 and have/want or 1,short,stock,use>0 and stock/use or math.huge
 end

 local start=u.clock
 local off,on=start+at,span>0 and start+at+span or math.huge
 local before,low,lowAt,back
 print('hour  fill  short  stock  cover(h)')
 for clock=start,start+hours*3600-1,5 do
  if clock==off then victim.inst.capacity=0 end
  if clock==on then victim.inst.capacity=victim.capacity end
  u.clock=clock;require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);require('src.quests').update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock) end
  if (clock-start)%1800==0 then
   local fill,short,stock,cover=sample()
   print(('%4.1f  %3.0f%%  %5d  %6d  %s'):format((clock-start)/3600,fill*100,short,stock,cover<1e6 and ('%.0f'):format(cover) or '-'))
   if clock<=off then before=fill end
   if clock>off and (not low or fill<low) then low,lowAt=fill,clock end
   if clock>=on and not back and before and fill>=before*.95 then back=clock end
  end
 end
 victim.inst.capacity=victim.capacity
 print(('fill before %.0f%%, lowest %.0f%% at hour %.1f'):format((before or 0)*100,(low or 0)*100,((lowAt or start)-start)/3600))
 if span>0 then
  print(back and ('recovered to 95%% of before %.1f h after the outage ended'):format((back-on)/3600)
   or 'not recovered by the end of the run')
 end
end
