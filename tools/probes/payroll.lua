-- love . --probe payroll [--hours N]: can each faction pay its police?
-- Runs the world offline with the squads' upkeep (which pays police wages,
-- src/squads.lua) and prints, per faction, its police, the wages asked and
-- paid, the tax it took in and its account at the start and end.
return function(game)
 local A,E,u=require('src.alife'),require('src.economy'),game.universe
 local Acc,S,T=require('src.accounts'),require('src.squads'),require('src.tuning')
 game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(2)
 local asked,paid={},{}
 local pay=Acc.factionPay
 Acc.factionPay=function(uu,f,n)
  local got=pay(uu,f,n)
  if f then asked[f]=(asked[f] or 0)+n;paid[f]=(paid[f] or 0)+got end
  return got
 end
 local function balances()
  local b={}
  for id,v in pairs(Acc.state(u)) do local f=id:match('^faction:(.+)');if f then b[f]=v end end
  return b
 end
 local start=u.clock
 S.update(game,start)
 local b0=balances()
 for clock=start,start+hours*3600,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  S.update(game,clock)
  if clock%60==0 then
   require('src.tasks').clean(u,clock);E.update(u,clock)
   require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
  end
 end
 local b1=balances()
 local police={}
 local st=S.state(u)
 for _,r in pairs(u.npcs) do
  if not r.dead and r.battlegroup and (r.squad or r.flagship) then
   local g=st.groups[r.battlegroup];local f=g and g.faction or '?'
   police[f]=(police[f] or 0)+1
  end
 end
 print(('[payroll] %.1f h, police wage %d/h, faction floor %d'):format(hours,T.policeWage,T.factionFloor))
 print(('  %-14s %6s %12s %12s %12s %12s'):format('faction','police','wages/h','paid/h','start','end'))
 local fs={}
 for f in pairs(b1) do fs[#fs+1]=f end
 for f in pairs(police) do if not b1[f] then fs[#fs+1]=f end end
 table.sort(fs)
 for _,f in ipairs(fs) do
  print(('  %-14s %6d %12.0f %12.0f %12.0f %12.0f'):format(f,police[f] or 0,(asked[f] or 0)/hours,(paid[f] or 0)/hours,b0[f] or 0,b1[f] or 0))
 end
end
