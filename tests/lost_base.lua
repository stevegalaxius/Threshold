-- A forward base lost while a ship rides a cycler out to it (B-125): the
-- ship goes on to the planet's trade station instead of stopping the game
-- on a place that's gone. Checked with the base lost while it waits for its
-- hull, aboard, and on its way in. Part of love . --test.
return function(g)
 local Sat=require('src.satellites');local Fields=require('src.fields');local T=require('src.tuning')
 local L=require('src.locations');local G=require('src.travelgraph');local A=require('src.alife')
 local CT=require('src.npc_cycler');local Ship=require('src.ship')
 local u=g.universe
 u.satellites=u.satellites or {}
 local from=L.station('mars','trade')
 local home=L.station('jupiter','trade')
 for k,when in ipairs({'wait','ride','home'}) do
  local id='npc/lost_base_sat'..k
  u.satellites[id]={id=id,field='space_jupiter',kind='fob',design=Sat.kinds.fob.design,name='Lost base',owner='player',placed=true,
   fixed=true,x=T.systemSpace.jupiter.orbits.callisto+Fields.callisto.radius+T.fobSpaceClear+3000,y=0,fuel=.2,fuelAt=u.clock,paidAt=u.clock,earned=0}
  Sat.syncNodes(u)
  local base=Fields.baseNodeId('jupiter',id)
  assert(L.byId[base],'the test base has no node')
  local route=assert(G.plan(from,base,u.clock),'no route out to the base')
  local r={id='npc/lost_base'..k,ship=Ship.record(g.player),speed=1200,home='mars',affiliation='estates',route=route,index=2,fuelClock=u.clock}
  r.ship.cargo={}
  u.npcs[r.id]=r
  for i,n in ipairs(route) do if n:match('^jupiter/cycler_stop') then r.index=i end end
  A.start(r,u.clock,r.index)
  assert(r.state=='transit' and r.transit.plan,'the ship is not on a cycler trip')
  local plan=r.transit.plan
  local seg;for _,s in ipairs(plan) do if s.kind==when or when=='home' and s.home then seg=s end end
  local at=math.max(u.clock,(seg.t0+seg.t1)/2)
  local was=CT.point(r,at)
  u.clock=at
  u.satellites[id]=nil
  Sat.syncNodes(u)
  assert(not L.byId[base],'the lost base kept its node')
  for _,n in ipairs(r.route) do assert(L.byId[n],when..': still routed to '..n) end
  assert(r.route[#r.route]==home,when..': not sent on to '..home..' but '..tostring(r.route[#r.route]))
  local now=CT.point(r,at)
  if was and now then assert((was.x-now.x)^2+(was.y-now.y)^2<100^2,when..': jumped when its base was lost') end
  -- on until it's in
  local stop=u.clock+3*3600
  while r.node~=home and u.clock<stop do u.clock=u.clock+5;A.advance(r,u.clock,u,g) end
  assert(r.node==home,when..': never got in to '..home)
  u.npcs[r.id]=nil
 end
 print('ok  lost base: ships riding out to it go on to the trade station (waiting, aboard and on the way in)')
end
