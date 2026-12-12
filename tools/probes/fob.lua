-- Forward bases out in system space: puts one of the player's bases past
-- Callisto in Jupiter's space, orders goods and a refuel out to it, and
-- fast-forwards the world offline, printing how each order gets on (who
-- took it, where they are, when it lands).
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Sat=require('src.satellites');local Fields=require('src.fields');local T=require('src.tuning')
 local B=require('src.buy_orders');local L=require('src.locations')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(3)
 local d=T.systemSpace.jupiter.orbits.callisto+Fields.callisto.radius+T.fobSpaceClear+3000
 u.satSeq=(u.satSeq or 0)+1
 local id=('player_sat_%d'):format(u.satSeq)
 local r={id=id,field='space_jupiter',kind='fob',design=Sat.kinds.fob.design,name='Probe base',owner='player',placed=true,
  fixed=true,x=d,y=0,fuel=0.2,fuelAt=u.clock,paidAt=u.clock,earned=0}
 u.satellites=u.satellites or {};u.satellites[id]=r
 Sat.syncNodes(u)
 local node=Sat.node(r)
 print('base node:',node)
 u.credits=1e7
 local item=B.catalogue(u,node,u.clock)[1]
 local o,why=B.place(u,item,5,nil,'storage',u.clock,id)
 print('buy order:',o and (o.amount..' '..item..' from '..o.source) or why)
 print('refuel ordered:',tostring(Sat.orderRefuel(u,id)))
 local start=u.clock
 local function status()
  local t=o and Tasks.state(u).offers[o.taskId]
  local carrier=t and t.owner and u.npcs[t.owner]
  local where=carrier and (carrier.node or '?')..' '..(carrier.state or '')..' '..(carrier.taskStatus or '') or ''
  local ref=require('src.sat_jobs').offer(u,'satrefuel',id)
  local rh=ref and ref.owner and u.npcs[ref.owner]
  return ('order %s %s | refuel %s fuel %.2f %s'):format(o and B.status(u,o) or '-',where,ref and (ref.owner and 'taken' or 'open') or 'done',Sat.fuel(u,r),rh and ((rh.node or '?')..' '..(rh.taskStatus or '')) or '')
 end
 local landed
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,n in pairs(u.npcs) do A.advance(n,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);Sat.tick(u);require('src.arbiter').update(u,clock);require('src.population').update(game,clock) end
  if clock%600==0 then print(('t=%3dm  %s'):format(math.floor((clock-start)/60),status())) end
  if o and o.done=='delivered' and not landed then landed=clock;print(('goods landed after %d min'):format(math.floor((clock-start)/60))) end
 end
 local got=require('src.inventory.hold').totals(require('src.stalls').storage(u,'sat:'..id))[item] or 0
 print(('in the base locker: %d %s; fuel %.2f; lost %s'):format(got,item,Sat.fuel(u,r),tostring(r.lost)))
end
