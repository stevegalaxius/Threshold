-- love . --probe slowsteps [--hours N]: what the sim is doing in its slow
-- steps (over 8 ms), by LuaJIT's sampling profiler: the samples of each
-- step are kept only if the step was slow, and summed by function (with
-- its caller) over the run. For finding stutters, B-095.
return function(game)
 local Ship=require('src.ship')
 local prof=require('jit.profile')
 local hours=require('tools.probes.hours')(.1)
 local Worker=require('src.worker');Worker.start()
 local now=love.timer.getTime
 local buf={}
 prof.start('i1',function(th,n,vm)
  buf[#buf+1]=prof.dumpstack(th,'pl;',-6)
 end)
 for _,map in ipairs({'ring','belt','jupiter','saturn'}) do
  game:loadField(map,{player=Ship.record(game.player)})
  game.player.invulnerable=true
  local leaf,stack,slowT,nslow={}, {},0,0
  for _=1,math.floor(hours*3600*120/4) do
   buf={}
   local t0=now();Worker.update();game:step(1/120);local d=now()-t0
   if d>0.008 then
    nslow=nslow+1;slowT=slowT+d
    for _,s in ipairs(buf) do
     -- innermost frames last; count each distinct frame once per sample
     local seen={}
     for f in s:gmatch('[^;]+') do if not seen[f] then seen[f]=true;stack[f]=(stack[f] or 0)+1 end end
    end
   end
  end
  local L={};for k,v in pairs(stack) do L[#L+1]={k,v} end;table.sort(L,function(a,b) return a[2]>b[2] end)
  print(('[slowsteps] %s: %d slow steps, %.0f ms'):format(map,nslow,slowT*1000))
  for i=1,math.min(30,#L) do print(('   %5d  %s'):format(L[i][2],L[i][1])) end
 end
 prof.stop()
end
