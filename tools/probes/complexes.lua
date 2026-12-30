-- How the NPC crews get on with the complexes behind the gates
-- (src/deadspace.lua): contracts signed, crews gone in, how far they got, who
-- died, and how each complex ended.
return function(game)
 local A=require('src.alife');local Tasks=require('src.tasks');local D=require('src.deadspace');local W=require('src.wildcats')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(3)
 local start=u.clock;local n=0
 local seen,ended={},{}
 local hunters=0;for _,r in pairs(u.npcs) do if r.workProfile=='bounty_hunter' then hunters=hunters+1 end end
 local cost=0
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock;require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  local t=os.clock();W.tick(game,clock);D.tick(game,clock);cost=cost+os.clock()-t;n=n+1
  for _,inst in pairs(require('src.sites').list(u)) do if inst.deep and not seen[inst.id] then seen[inst.id]=inst;inst.probeSize=W.posted(u,inst.id) end end
  if clock%60==0 then require('src.population').schedule(game,clock);Tasks.clean(u,clock);require('src.economy').update(u,clock);require('src.quests').update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock) end
 end
 local total,signed,entered,cleared,lost,late=0,0,0,0,0,0
 local ids={};for id in pairs(seen) do ids[#ids+1]=id end;table.sort(ids)
 for _,id in ipairs(ids) do
  local i=seen[id];total=total+1
  local line={}
  for holder,c in pairs(i.crews) do
   signed=signed+1;if c.entered then entered=entered+1 end;lost=lost+c.lost
   local m=0;for _ in pairs(c.members) do m=m+1 end
   line[#line+1]=('%s x%d%s kills %d lost %d%s'):format(holder,m,c.entered and (' in after %dm'):format((c.entered-c.at)/60) or ' never in',c.kills,c.lost,c.off and ' off' or '')
  end
  if i.clearedBy then cleared=cleared+1 end
  print(('%s at %s: crew %d, %s; %s'):format(id,i.home,i.probeSize,i.clearedBy and ('cleared by '..i.clearedBy..' after '..math.floor((i.clearedAt-i.spawned)/60)..'m') or i.done and 'closed' or 'open',table.concat(line,' | ')))
 end
 local now=0;for _,r in pairs(u.npcs) do if r.workProfile=='bounty_hunter' then now=now+1 end end
 print(('%d complexes, %d crews signed on, %d went in, %d cleared by a crew, %d hunters lost; %d hunters at the start, %d now; %.2f ms a tick'):format(total,signed,entered,cleared,lost,hunters,now,cost/n*1000))
end
