-- love . --probe navframes [--hours N]: where a sim step's time goes in the
-- maps open to the nav mesh, and how much of it is nav searches (SF.way,
-- SN.path, SN.route, mesh rebuild steps). Prints each map's step times and
-- the slow steps (over 8 ms) with the searches inside them. B-095.
return function(game)
 local Ship=require('src.ship')
 local SN,SF=require('src.space_nav'),require('src.space_flight')
 local hours=require('tools.probes.hours')(.03)
 local now=love.timer.getTime
 local slowT,slowBy
 local nav,depth={by={}},0
 local function wrap(tbl,name,label)
  local f=tbl[name]
  tbl[name]=function(...)
   if depth>0 then return f(...) end
   depth=depth+1;local t0=now()
   local r={f(...)}
   depth=depth-1;local d=now()-t0
   nav.t=nav.t+d;nav[label]=(nav[label] or 0)+d;nav.n=nav.n+1
   local i=debug.getinfo(2,'Sl');local w=label..' '..i.short_src..':'..i.currentline
   if i.short_src:match('npc_cycler') then local j=debug.getinfo(4,'Sl') if j then w=w..' via '..j.short_src..':'..j.currentline end end
   nav.by[w]=(nav.by[w] or 0)+d
   if d>nav.worst then nav.worst,nav.worstOf=d,label..' from '..(function() local i=debug.getinfo(3,'Sl') return i.short_src..':'..i.currentline end)() end
   return unpack(r,1,4)
  end
 end
 local CTm=require('src.npc_cycler');wrap(CTm,'plan','CT.plan');wrap(CTm,'hold','CT.hold')
 wrap(SF,'way','SF.way');wrap(SN,'route','SN.route');wrap(SN,'path','SN.path');wrap(SN,'step','SN.step')
 local prof={}
 local Game=getmetatable(game).__index
 for k,f in pairs(Game) do if type(f)=='function' and k~='step' then
  local function out(t0,...) prof[k]=(prof[k] or 0)+now()-t0 return ... end
  Game[k]=function(...) return out(now(),f(...)) end end end
 local function top() local L={} for k,v in pairs(prof) do if v>0.002 then L[#L+1]={k,v} end end table.sort(L,function(a,b) return a[2]>b[2] end)
  local o={} for i=1,math.min(4,#L) do o[i]=('%s %.1f'):format(L[i][1],L[i][2]*1000) end return table.concat(o,', ') end
 -- (the route thread on, as in a game; NOTHREAD=1 to search inline)
 local Worker=require('src.worker')
 if not os.getenv('NOTHREAD') then Worker.start() end
 local maps={'earth','ring','belt','jupiter','saturn'}
 for _,map in ipairs(maps) do
  game:loadField(map,{player=Ship.record(game.player)})
  game.player.invulnerable=true
  local steps,slow,times,navAll,navSlow={},0,{},0,0
  local byLabel={};slowT=0;slowBy={}
  local n=math.floor(hours*3600*120/#maps)
  for i=1,n do
   nav.t,nav.n,nav.worst=0,0,0
   for k in pairs(prof) do prof[k]=nil end local t0=now();Worker.update();game:step(1/120);local d=now()-t0
   times[#times+1]=d;navAll=navAll+nav.t
   local lastNav={}
   for k,v in pairs(nav) do if type(v)=='number' and k:match('%.') then byLabel[k]=(byLabel[k] or 0)+v;lastNav[k]=v;nav[k]=nil end end
   if d>0.008 then slow=slow+1;navSlow=navSlow+nav.t;slowT=(slowT or 0)+d
    for k,v in pairs(lastNav) do if k:match('^CT') then slowBy[k]=(slowBy[k] or 0)+v end end
    for k,v in pairs(prof) do slowBy[k]=(slowBy[k] or 0)+v end
    if slow<=8 then print(('  slow step %.1f ms, nav %.1f ms in %d calls, worst %.1f ms %s | %s'):format(d*1000,nav.t*1000,nav.n,nav.worst*1000,tostring(nav.worstOf),top())) end
   end
  end
  table.sort(times)
  local tot=0;for _,t in ipairs(times) do tot=tot+t end
  local q=function(p) return times[math.max(1,math.floor(#times*p))]*1000 end
  local L={};for k,v in pairs(byLabel) do L[#L+1]=('%s %.0f ms'):format(k,v*1000) end
  local B={};for k,v in pairs(nav.by) do B[#B+1]={k,v} end;table.sort(B,function(a,b) return a[2]>b[2] end)
  for i=1,math.min(5,#B) do print(('    on the main thread: %-50s %6.1f ms'):format(B[i][1],B[i][2]*1000)) end
  nav.by={}
  local S={};for k,v in pairs(slowBy) do S[#S+1]={k,v} end;table.sort(S,function(a,b) return a[2]>b[2] end)
  local o={};for i=1,math.min(8,#S) do o[i]=('%s %.0f'):format(S[i][1],S[i][2]*1000) end
  print(('    slow steps: %.0f ms in all, %.0f ms of it nav searches; by Game method (nested, ms): %s'):format(slowT*1000,navSlow*1000,table.concat(o,', ')))
  print(('[navframes] %-8s %d steps  mean %.2f  p50 %.2f  p99 %.2f  max %.1f ms  >8ms %d  nav %.1f%% of all, %.0f%% of slow steps  (%s)'):format(
   map,#times,tot/#times*1000,q(.5),q(.99),times[#times]*1000,slow,navAll/tot*100,0,table.concat(L,', ')))
 end
end
