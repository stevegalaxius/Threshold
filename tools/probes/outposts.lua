-- love . --probe outposts [--hours N]: traffic at the outposts (Fields.outposts).
-- Runs the world offline and prints, per outpost station, the NPCs homed
-- there, docked visits, refuel stops and wildcat raids on it.
return function(game)
 local A,E,u=require('src.alife'),require('src.economy'),game.universe
 local Fields,L=require('src.fields'),require('src.locations')
 game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(1)
 -- (shakedowns: each demand and how it ended)
 local Shake=require('src.shakedown')
 local demands,ends,open0,close0={},{},Shake.open,Shake.close
 Shake.open=function(g,st,who,...) local k=(who and who.record and who.record.wildcat) and 'wildcat' or 'other';demands[k]=(demands[k] or 0)+1;return open0(g,st,who,...) end
 Shake.close=function(g,st,outcome,...) ends[outcome or '?']=(ends[outcome or '?'] or 0)+1;return close0(g,st,outcome,...) end
 local outpost={}
 for id in pairs(Fields.outposts) do for _,s in ipairs(L.stations(id)) do outpost[L.canonical(s)]=id end end
 local visits,fuel,seen={},{},{}
 local start=u.clock
 for clock=start,start+hours*3600,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  for id,r in pairs(u.npcs) do
   local at=r.state=='docked' and r.node and L.canonical(r.node)
   if at and outpost[at] and seen[id]~=at then visits[at]=(visits[at] or 0)+1
    if r.service and r.service.need=='fuel' then fuel[at]=(fuel[at] or 0)+1 end end
   seen[id]=at or nil
  end
  if clock%60==0 then
   require('src.tasks').clean(u,clock);E.update(u,clock)
   require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
  end
 end
 local homes={}
 for _,r in pairs(u.npcs) do if r.state~='dead' and r.homeStation and outpost[L.canonical(r.homeStation)] then homes[L.canonical(r.homeStation)]=(homes[L.canonical(r.homeStation)] or 0)+1 end end
 local ids={};for s in pairs(outpost) do ids[#ids+1]=s end;table.sort(ids)
 print(('[outposts] %.1f h'):format(hours))
 local wild=0;for _,r in pairs(u.npcs) do if r.wildcat and r.state~='dead' then wild=wild+1 end end
 local function list(t) local o={};for k,n in pairs(t) do o[#o+1]=k..' '..n end;table.sort(o);return table.concat(o,', ') end
 print(('  shakedowns: %s; ended: %s; %d wildcats alive'):format(list(demands),list(ends),wild))
 for _,s in ipairs(ids) do print(('  %-24s homes %3d visits %4d fuel %3d'):format(s,homes[s] or 0,visits[s] or 0,fuel[s] or 0)) end
end
