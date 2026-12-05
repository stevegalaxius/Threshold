-- Online and offline twins of the same trip (design rule 2): a record left
-- offline and the same record woken and flown by the AI must end up in the
-- same place, going the same way. The two drifting apart is what turned
-- ships round when they woke near the player (B: flipping on wake).
return function()
 local Game,Ship=require('src.game'),require('src.ship')
 local A,L,G=require('src.alife'),require('src.locations'),require('src.travelgraph')
 local T=require('src.tuning')
 local game=Game.new({preview=true})
 game.autosaveOff=true
 local u=game.universe
 local hull=Ship.new(game,{hull='intaki_wisp'});local ship=Ship.record(hull);hull.body:destroy()
 ship.fuelCharge=T.reactorFuelEnergy;ship.fuelInitialized=true
 local legs=TWIN_LEGS or {
  {'station:earth_1','station:earth_5'},{'station:earth_5','station:earth_1'},
  {'station:earth_1','station:earth_3'},{'station:earth_3','station:earth_1'},
 }
 local secs=20
 for n,leg in ipairs(legs) do
  local clock=u.clock
  local speed=require('src.npc').travelSpeed(ship)
  local span=G.length(G.build('earth'),{from=leg[1],to=leg[2]},clock)/speed
  local r={id='npc/twin'..n,ship=ship,area='earth',home='earth',state='travel',
   route={leg[1],leg[2]},index=2,depart=clock-.3*span,speed=speed,spread=0,fuelClock=clock}
  r.arrive=r.depart+span
  u.npcs[r.id]=r
  local x0,y0=A.point(r,clock)
  local x1,y1=A.point(r,clock+secs)
  local e=assert(A.wake(game,r),'twin did not wake')
  game.alifeOnline[r.id]=e
  for _=1,secs*120 do
   if e.removed or e.dead then break end
   game:step(1/120)
  end
  local ex,ey=e.body:getPosition()
  local ox,oy=x1-x0,y1-y0
  local dot=(ex-x0)*ox+(ey-y0)*oy
  local miss=math.sqrt((ex-x1)^2+(ey-y1)^2)
  print(('    twin %s>%s: offline moved %.0f, online %.0f apart from it'):format(leg[1],leg[2],math.sqrt(ox*ox+oy*oy),miss))
  assert(dot>0,'online ship flew the other way from its offline track on '..leg[1]..' > '..leg[2])
  assert(miss<speed*secs*.15,'online ship ended far from its offline track on '..leg[1]..' > '..leg[2])
  -- and back: folded offline where it is, the track carries on from there
  A.capture(game,e,false);game:remove(e,true);game.alifeOnline[r.id]=nil
  local fx,fy=A.point(r,u.clock)
  assert(fx and (fx-ex)^2+(fy-ey)^2<1000^2,'folded record jumped off the live ship on '..leg[1]..' > '..leg[2])
  u.npcs[r.id]=nil
 end
 print('ok  online/offline twins: same trip, same way, close together')
end
