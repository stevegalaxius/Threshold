-- Miners: what NPC miners spend their time on and how their money spreads.
-- love . --probe miners [--hours N]
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Mining=require('src.mining')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(6);local start=u.clock
 local function miner(r) return r.populationGroup=='miner' or r.aiProfile=='miner' end
 local startCredits={}
 for id,r in pairs(u.npcs) do if miner(r) then startCredits[id]=r.credits or 0 end end
 local doing,samples={},0
 local siteFull,siteSamples={},0
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  Mining.produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then
   Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
   for id,r in pairs(u.npcs) do if miner(r) and r.state~='dead' then
    startCredits[id]=startCredits[id] or r.credits or 0
    local t=r.task;local k
    if not t then k=r.state=='docked' and 'docked, no task' or 'no task ('..tostring(r.state)..')'
    elseif t.kind=='mine' then
     if t.phase=='delivery' then k='mine: hauling home'
     elseif r.node==t.target and r.state=='idle' then k=(r.action and r.action.kind=='work') and 'mine: working rocks' or 'mine: waiting at drill'
     else k='mine: travelling' end
    elseif t.kind=='quarry' then
     if t.phase=='delivery' then k='quarry: going to sell'
     elseif r.node==t.target and r.state=='idle' then k='quarry: prospecting'
     else k='quarry: travelling' end
    else k='other: '..t.kind end
    doing[k]=(doing[k] or 0)+1;samples=samples+1
   end end
   siteSamples=siteSamples+1
   local counts={}
   for _,res in pairs(Mining.state(u).resources) do if res.site then counts[res.site]=(counts[res.site] or 0)+1 end end
   for id in pairs(Mining.state(u).sites) do if (counts[id] or 0)>=require('src.tuning').drillCap then siteFull[id]=(siteFull[id] or 0)+1 end end
  end
 end
 local gains,mined={},{}
 local n=0
 for id,c0 in pairs(startCredits) do local r=u.npcs[id]
  if r and r.state~='dead' then n=n+1;gains[#gains+1]=(r.credits or 0)-c0;mined[#mined+1]=r.miningEarnings or 0 end end
 table.sort(gains);table.sort(mined)
 local function q(t,p) return #t>0 and t[math.max(1,math.ceil(#t*p))] or 0 end
 local function gini(t) local s,w=0,0;for i,v in ipairs(t) do s=s+v;w=w+i*v end;if s<=0 then return 0 end;return (2*w)/(#t*s)-(#t+1)/#t end
 local qe,qo=0,0;for _,o in pairs(Tasks.state(u).offers) do if o.kind=="quarry" then qo=qo+1 end end;for id in pairs(startCredits) do local r=u.npcs[id];if r then qe=qe+(r.quarryEarnings or 0) end end
 print(('of it from belt prospecting %d cr'):format(qe)..(" (quarry offers %d)"):format(qo))
 local paid=0;for _,v in ipairs(mined) do paid=paid+v end
 print(('miners %d over %d h, paid for ore in total %d cr'):format(n,hours,paid))
 print(('credit change   min %d  p25 %d  median %d  p75 %d  p90 %d  max %d'):format(q(gains,0),q(gains,.25),q(gains,.5),q(gains,.75),q(gains,.9),q(gains,1)))
 local zero=0;for _,v in ipairs(mined) do if v<=0 then zero=zero+1 end end
 print(('mining earnings median %d  p90 %d  max %d  none at all %d  gini %.2f'):format(q(mined,.5),q(mined,.9),q(mined,1),zero,gini(mined)))
 local keys={};for k in pairs(doing) do keys[#keys+1]=k end
 table.sort(keys,function(a,b) return doing[a]>doing[b] end)
 print('time spent:')
 for _,k in ipairs(keys) do print(('  %5.1f%%  %s'):format(100*doing[k]/math.max(1,samples),k)) end
 local full,total=0,0
 for id in pairs(Mining.state(u).sites) do total=total+1;if (siteFull[id] or 0)>siteSamples/2 then full=full+1 end end
 print(('drill sites full (18 chunks waiting) over half the time: %d of %d'):format(full,total))
end
