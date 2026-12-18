-- love . --probe econtick [--hours N]: the economy's minute tick
-- (Economy.update) after an offline warm-up, timed and sampled by LuaJIT's
-- profiler: where the tick's time goes, by line, innermost and with callers.
return function(game)
 local prof=require('jit.profile')
 local A,E,u=require('src.alife'),require('src.economy'),game.universe
 game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(.5)
 local start=u.clock
 local self,incl,ticks,tickT={},{},0,0
 local on=false
 prof.start('i1',function(th)
  if not on then return end
  local s=prof.dumpstack(th,'pl;',-12)
  local first=true;local seen={}
  for f in s:gmatch('[^;]+') do
   if not seen[f] then seen[f]=true;incl[f]=(incl[f] or 0)+1 end
  end
  local prev
  for f in s:gmatch('[^;]+') do
   if prev and (f:match('stockpile.lua:35%d') or f:match('dealers.lua:2[23]%d')) then local k='caller of '..f..' <- '..prev;incl[k]=(incl[k] or 0)+1 end
   prev=f
  end
  local leaf=s:match('([^;]+);$')
  if leaf then self[leaf]=(self[leaf] or 0)+1 end
 end)
 for clock=start,start+hours*3600,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then
   require('src.tasks').clean(u,clock)
   local t0=love.timer.getTime();on=true
   E.update(u,clock)
   on=false;tickT=tickT+love.timer.getTime()-t0;ticks=ticks+1
   require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
  end
 end
 prof.stop()
 -- (a fingerprint of the world after the run: a speed-up must leave it the same)
 local sum,keys=0,{}
 for key in pairs(u.stations or {}) do keys[#keys+1]=key end;table.sort(keys)
 local S=require('src.stockpile')
 for i,key in ipairs(keys) do for _,shop in ipairs(S.shops(key)) do for _,e in ipairs(shop.sells or {}) do sum=(sum+S.count(u,key,e[1])*(i%97+1))%1e9 end end end
 local offers=0;for _ in pairs(u.tasks and u.tasks.offers or {}) do offers=offers+1 end
 print(('[econtick] world fingerprint %d, %d offers, %d lots'):format(sum,offers,(function() local n=0 for _,d in pairs(u.dealers or {}) do n=n+#(d.lots or {}) end return n end)()))
 print(('[econtick] %d ticks, %.0f ms each'):format(ticks,tickT/ticks*1000))
 for _,t in ipairs({{'self',self},{'incl',incl}}) do
  local L={};for k,v in pairs(t[2]) do L[#L+1]={k,v} end;table.sort(L,function(a,b) return a[2]>b[2] end)
  print('  '..t[1]..':')
  for i=1,math.min(30,#L) do print(('   %5d  %s'):format(L[i][2],L[i][1])) end
 end
end
