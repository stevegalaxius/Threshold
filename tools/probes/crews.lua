-- Crews (src/squads.lua): how many miner and hunter crews form over N game
-- hours, how big they get, quits and poaches, and what miners and hunters
-- have earned (founding needs T.crewFounderCredits).
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Squads=require('src.squads');local T=require('src.tuning')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(12);local start=u.clock
 local function report(h)
  local crews,members={miner=0,hunter=0},{miner=0,hunter=0}
  for _,q in pairs(Squads.state(u).squads) do
   if crews[q.kind] then crews[q.kind]=crews[q.kind]+1;members[q.kind]=members[q.kind]+#Squads.members(u,q) end
  end
  local cr={miner={},hunter={}};local rich={miner=0,hunter=0};local n={miner=0,hunter=0}
  for _,r in pairs(u.npcs) do
   local k=r.populationGroup
   if cr[k] and r.state~='dead' and not r.wildcat then n[k]=n[k]+1;cr[k][#cr[k]+1]=r.credits or 0
    if Squads.founder(r) then rich[k]=rich[k]+1 end end
  end
  local line=('h%-3d'):format(h)
  for _,k in ipairs({'miner','hunter'}) do
   table.sort(cr[k]);local med=cr[k][math.max(1,math.floor(#cr[k]/2))] or 0
   line=line..('  %s: %d ships, %d crews (%d in them), %d could found, credits median %d max %d'):format(k,n[k],crews[k],members[k],rich[k],med,cr[k][#cr[k]] or 0)
  end
  print(line)
 end
 report(0)
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  Squads.update(game,clock)
  if clock%60==0 then
   Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
  end
  if (clock-start)%7200==7195 then report(math.floor((clock-start+5)/3600)) end
 end
end
