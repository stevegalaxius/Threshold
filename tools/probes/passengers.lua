-- Short simulation check for passengers (run in place of tests/fast.lua).
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local P=require('src.passengers')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(3);local start=u.clock
 local storedMax,waitMax,longStored=0,0,{}
 local takenBy={}
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then
   Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock);P.update(u,clock)
   local s,w=0,0
   for _,r in pairs(u.npcs) do
    if P.config(r.homeStation) and r.node==r.homeStation and r.state=='docked' and not r.task then s=s+1 end;if r.waitingHomeBerth and P.config(r.homeStation) then w=w+1 end
    if r.task and r.task.kind=='passenger' then takenBy[r.id]=true end
   end
   storedMax=math.max(storedMax,s);waitMax=math.max(waitMax,w)
  end
 end
 local st=P.state(u)
 local open,res=0,0
 for _,o in ipairs(P.offers(u)) do if o.state=='available' then open=open+1 else res=res+1 end end
 local carriers=0;for _ in pairs(takenBy) do carriers=carriers+1 end
 local stuck=0;for _,t in pairs(longStored) do if t>=hours*3600-120 then stuck=stuck+1 end end
 print(('hours %d  posted %d  delivered %d  expired %d  fares %d  open %d  in progress %d'):format(hours,st.posted,st.delivered,st.expired,st.fares,open,res))
 print(('NPC carriers %d  parked at residential home max %d  waiting for home berth max %d  (unused %d)'):format(carriers,storedMax,waitMax,stuck))
 for _,id in ipairs(P.stations()) do print(id,'residents',#P.residents(u,id),'of',P.homes(id),'outstanding',P.outstanding(u,id),'cap',P.cap(id)) end
end
