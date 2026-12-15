-- Cycler berth demand: how many ships book each departure when berths are
-- unlimited, per loop (run in place of tests/fast.lua). Sizes `berths` in
-- data/cyclers.lua: aim above the busiest departures so few ships are
-- turned away to wait a whole cadence for the next hull.
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local CT=require('src.npc_cycler');local Cyclers=require('src.cyclers')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local berths=CT.berths
 -- (unlimited, so the count is the demand, not the cap)
 CT.berths=function() return 1e9 end
 local hours=require('tools.probes.hours')(3);local start=u.clock
 local peak={}
 local function sample()
  for k,n in pairs(u.cyclerBookings or {}) do if n>(peak[k] or 0) then peak[k]=n end end
 end
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then
   Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
  end
  if clock%30==0 then sample() end
 end
 sample()
 CT.berths=berths
 local by={}
 for k,n in pairs(peak) do
  local loop=k:match('^([^:]+):')
  by[loop]=by[loop] or {}
  table.insert(by[loop],n)
 end
 local total=0;for _ in pairs(u.npcs) do total=total+1 end
 print(('hours %d  npcs %d  (departures with no bookings are not counted)'):format(hours,total))
 print(('%-16s %5s %6s %5s %5s %5s %5s  %s'):format('loop','deps','mean','p50','p90','p99','max','berths now'))
 for _,Lp in ipairs(Cyclers.loops()) do
  local id=Lp.def.id;local t=by[id] or {}
  table.sort(t)
  local sum=0;for _,n in ipairs(t) do sum=sum+n end
  local function q(f) return #t>0 and t[math.max(1,math.ceil(#t*f))] or 0 end
  print(('%-16s %5d %6.1f %5d %5d %5d %5d  %d'):format(id,#t,#t>0 and sum/#t or 0,q(.5),q(.9),q(.99),t[#t] or 0,CT.berths(id)))
 end
end
