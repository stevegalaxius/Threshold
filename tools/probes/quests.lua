return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks');local Q=require('src.quests')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u
 local start=u.clock;local seen={}
 local hours=require('tools.probes.hours')(3)
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock;require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);Q.update(u,clock,game);require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
   local c={};local st=0
   for id,q in pairs(Q.state(u).offers) do c[q.kind]=(c[q.kind] or 0)+1;seen[id]=q.kind end
   for _,r in pairs(u.npcs) do if r.fuelStatus=='stranded' then st=st+1 end end
   if clock%1800==0 then print(('t=%dm open: delivery %d rescue %d · stranded ships %d'):format(math.floor((clock-start)/60),c.shortage_delivery or 0,c.rescue or 0,st)) end
  end
 end
 local tot={};for _,k in pairs(seen) do tot[k]=(tot[k] or 0)+1 end
 print('posted in '..hours..'h: delivery',tot.shortage_delivery or 0,'rescue',tot.rescue or 0)
end
