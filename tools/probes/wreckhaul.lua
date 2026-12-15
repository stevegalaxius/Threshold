-- Wreck hauling (src/wreck_haul.lua), offline: how many whole wrecks go on
-- the board, how many a berth hauler takes, and what the yards do with
-- them. love . --probe wreckhaul [--hours N]
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local WH=require('src.wreck_haul');local data=require('src.data')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(6)
 local start=u.clock
 local seen,taken,carriers={},{},0
 for _,r in pairs(u.npcs) do if r.ship and data.hulls[r.ship.hull] and #(data.hulls[r.ship.hull].berths or {})>0 then carriers=carriers+1 end end
 local events=require('src.events');local hauled,sold=0,{}
 events.on('wreck_hauled',function() hauled=hauled+1 end)
 events.on('wreck_sold',function(node,hull,outcome) sold[outcome]=(sold[outcome] or 0)+1 end)
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  -- (offline fights leave the wrecks)
  require('src.encounters').update(game,clock)
  if clock%60==0 then
   Tasks.clean(u,clock);Econ.update(u,clock);require('src.population').update(game,clock)
   WH.refresh(u,clock,nil)
   for id,o in pairs(Tasks.state(u).offers) do
    if o.kind=='wreck_haul' then seen[o.wreck]=true;if o.owner then taken[o.wreck]=true end end
   end
  end
  if clock%3600==0 and clock>start then
   local n=0;for _ in pairs(seen) do n=n+1 end
   local t=0;for _ in pairs(taken) do t=t+1 end
   print(('t=%dh listed=%d taken=%d clamped=%d scrapped=%d refurbished=%d'):format((clock-start)/3600,n,t,hauled,sold.scrapped or 0,sold.refurbished or 0))
  end
 end
 local now=0;for _,r in pairs(u.npcs) do if r.ship and data.hulls[r.ship.hull] and #(data.hulls[r.ship.hull].berths or {})>0 then now=now+1 end end
 print(('berth haulers: %d at start, %d at end'):format(carriers,now))
 for node,s in pairs(u.salvageYards or {}) do print(('  %s bought %d, scrapped %d, refurbished %d'):format(node,s.bought,s.scrapped,s.refurbished)) end
end
