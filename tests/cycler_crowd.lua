-- A crowd catching one cycler (love . --cyclercrowd): sixteen ships leave
-- Io's station (no stop on the way: src/alife.lua start) for the same hull, woken round you, and
-- fly out, merge and board for real. Before each had a lane of its own
-- out (npc_cycler.lua spreadWay) and steered round traffic (ai.lua), they
-- flew it nose to tail and wrecked each other in collisions and exhaust.
-- Prints what they took; fails on a death or a ship that never boards.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local L=require('src.locations')
 local G=require('src.travelgraph')
 local A=require('src.alife')
 local CT=require('src.npc_cycler')
 local Ship=require('src.ship')
 local T=require('src.tuning')
 local N=tonumber(os.getenv("CROWD") or 16)
 _G.CROWD_LOG=os.getenv("CROWD_LOG")
 -- (CROWD_FROM=ring: the crowd leaving Providence's station down through
 -- the belt instead; CROWD_FROM=belt for Ceres)
 local P=os.getenv("CROWD_FROM") or 'jupiter'
 local start=({jupiter='io',ring='ring',belt='belt'})[P] or P
 local dest=P=='jupiter' and 'mars' or 'jupiter'
 local g=Game.new({field=P,preview=true})
 g.autosaveOff=true
 local b=g.player.body
 local R=g.arenaRadius
 b:setPosition(R+T.spaceHandoff+500,0);b:setLinearVelocity(0,0)
 for _=1,4 do
  g:step(1/120)
  if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
 end
 assert(g.fieldId==require('src.fields').spaceMap(P),'not out in '..P..' space: '..g.fieldId)
 local from,to=L.station(start,'trade'),L.station(dest,'trade')
 local route=assert(G.plan(from,to,1000),'no route '..start..' to '..dest)
 local at
 for i,id in ipairs(route) do if id:match('^'..dest..'/cycler_stop') then at=i end end
 -- (a departure with a short way out, as in tests/space_traffic.lua)
 local clock=g.universe.clock+5
 local t0
 for _=1,30 do
  local fx,fy=CT.fromAt({fromId=from},clock)
  local p=assert(CT.plan({id='npc/crowd1',speed=1200},P,dest,clock,fx,fy))
  local fly=p[2].t1-p[2].t0
  -- (room for the whole crowd to come out of the station first, one every
  -- couple of seconds, as they do leaving their stations: CT.hold)
  t0=p[3].m.ta-fly-3-2*N-T.cyclerDepartSpread
  if t0>=clock and fly<300 then break end
  clock=p[4].depart+1;t0=nil
 end
 assert(t0,'no departure from '..P..' with a short way out')
 g.universe.clock=t0
 g:step(1/120);g.pendingSpace=nil
 g.universe.npcs={};g.alifeOnline={}
 -- (every one of them on the one hull: the crowd is the point)
 local berths=CT.berths
 CT.berths=function() return N end
 local recs={}
 for i=1,N do
  local c={id='npc/crowd'..i,ship=Ship.record(g.player),speed=1200,affiliation='estates',route=route,index=at,fuelClock=t0,startAt=t0+2*(i-1),cyclerFrom=from}
  c.ship.cargo={};c.ship.fuelCharge=T.reactorFuelEnergy
  recs[i]=c
 end
 local function arrive()
  for _,c in ipairs(recs) do
   if not c.state and g.universe.clock>=c.startAt then
    g.universe.npcs[c.id]=c
    A.start(c,g.universe.clock,at)
   end
  end
 end
 arrive()
 local function rideOf(c) for _,s in ipairs(c.transit and c.transit.plan or {}) do if s.kind=='ride' then return s end end end
 local d0=assert(rideOf(recs[1]),"first ship has no ride: "..tostring(recs[1].state)).depart
 b=g.player.body
 -- (you're only here to keep the space awake: moved along beside the crowd,
 -- you can be put down inside a moon it passes, such as Io)
 g.player.invulnerable=true
 local w=assert(CT.sample(g,recs[1],t0))
 local wd=math.sqrt(w.x*w.x+w.y*w.y)
 b:setPosition(w.x+w.x/wd*12000,w.y+w.y/wd*12000)
 local bodies={}
 local function wake()
  local px,py=b:getPosition()
  arrive()
  for _,c in ipairs(recs) do
   if not bodies[c.id] and c.state=='transit' then
    g:alifeVisit(c.id,c,g.universe.clock,px,py,0,true)
    local e=g.alifeOnline[c.id]
    if e then bodies[c.id]={e=e,hp=e.armor,low=e.armor} end
   end
  end
 end
 wake()
 local crowd={};for _,c in ipairs(recs) do crowd[c.id]=true end
 local causes={}
 local off=require('src.events').on('hit',function(e,amount,source,cause)
  if os.getenv('CROWD_HITS') and e and e.alifeId and crowd[e.alifeId] and source and source.alifeId and cause=='ram' then
   local function d(o) local r=g.universe.npcs[o.alifeId];local plan=r.transit.plan;local s,i=CT.segment(plan,g.universe.clock);local x,y=o.body:getPosition();local vx,vy=o.body:getLinearVelocity();local m;for k=i,#plan do if plan[k].m then m=plan[k].m break end end
    return ('%s %s at %.0f,%.0f v%.0f,%.0f to %.0f,%.0f (%.0f s to go)'):format(o.alifeId,s.kind,x,y,vx,vy,m and m.x or 0,m and m.y or 0,s.t1-g.universe.clock) end
   print(('HIT %.0f %.1f  %s  <-  %s'):format(g.universe.clock-t0,amount,d(e),d(source)))
  end
  if e and e.alifeId and crowd[e.alifeId] then local sg=CT.segment(g.universe.npcs[e.alifeId].transit.plan,g.universe.clock);local k=(cause or 'hit')..'@'..math.floor((g.universe.clock-t0)/10)*10 ..'/'..sg.kind..'/'..(source and source.alifeId and crowd[source.alifeId] and CT.segment(g.universe.npcs[source.alifeId].transit.plan,g.universe.clock).kind or 'other');causes[k]=(causes[k] or 0)+amount end
 end)
 local steps,minGap,wash=0,math.huge,0
 while (next(g.alifeOnline) or g.universe.clock<t0+2*N) and steps<120*600 do
  if steps%12==0 then wake() end
  steps=steps+1
  g:step(1/120);g.pendingSpace=nil
  g:updateSpaceStaging()
  b=g.player.body
  -- keep pace beside the crowd, too far off to be swept aboard yourself
  local sx,sy,n=0,0,0
  local live={}
  for _,o in pairs(bodies) do
   local e=o.e
   if (e.removed or not g.alifeOnline[e.alifeId]) and not o.gone then
    o.gone=true
    local s=rideOf(g.universe.npcs[e.alifeId])
    if not (s and s.boarded) and os.getenv('CROWD_LOG') then
     local px,py=b:getPosition();local x,y=o.lx or 0,o.ly or 0
     print('  dropped',e.alifeId,g.universe.clock-t0,math.sqrt((x-px)^2+(y-py)^2),CT.describe(g.universe.npcs[e.alifeId],g.universe.clock))
    end
   end
   if not e.removed and e.body and not e.body:isDestroyed() and not e.dead then
    o.lx,o.ly=e.body:getPosition()
    local x,y=e.body:getPosition();sx,sy,n=sx+x,sy+y,n+1;live[#live+1]={x,y,e}
    if e.armor<o.low then o.low=e.armor end
   end
  end
  if _G.CROWD_LOG and steps%120==0 and g.universe.clock<t0+60 then
   local sx0,sy0=CT.stop(P,t0,0,0)
   for _,o in pairs(bodies) do local e=o.e if e.body and not e.body:isDestroyed() then
    local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
    print(('LOG %.0f %s %.0f %.0f v %.0f %.0f burn %.2f ang %.2f arm %.0f seg %s'):format(g.universe.clock-t0,e.alifeId,x-sx0,y-sy0,vx,vy,e.mainBurn or 0,e.body:getAngle(),e.armor,CT.segment(g.universe.npcs[e.alifeId].transit.plan,g.universe.clock).kind))
   end end
  end
  if steps%12==0 then
   for i=1,#live do for j=i+1,#live do
    local d=math.sqrt((live[i][1]-live[j][1])^2+(live[i][2]-live[j][2])^2)
    if d<minGap then minGap=d end
   end end
  end
  if n>0 then
   local cx,cy=sx/n,sy/n;local d=math.max(1,math.sqrt(cx*cx+cy*cy))
   b:setPosition(cx+cx/d*12000,cy+cy/d*12000);b:setLinearVelocity(0,0)
  end
  if steps%6==0 then local px,py=b:getPosition();g:updateTrafficBodies(g.universe.clock,px,py) end
 end
 require('src.events').off('hit',off)
 CT.berths=berths
 local same=0;for _,c in ipairs(recs) do if rideOf(c) and rideOf(c).depart==d0 then same=same+1 end end
 local dead,hurt,lost,boarded,woke=0,0,0,0,0
 for _,c in ipairs(recs) do
  local o=bodies[c.id]
  if o then
   woke=woke+1
   if o.e.dead then dead=dead+1 end
   if o.low<o.hp then hurt=hurt+1;lost=lost+(o.hp-o.low) end
  end
  -- (one that strayed out of range of you rides on offline: aboard by
  -- its plan when the hull leaves)
  local s=rideOf(c)
  if s and (s.boarded or s.depart==d0 and CT.point(c,s.depart-1) and CT.point(c,s.depart-1).aboard) then boarded=boarded+1 end
 end
 print(('cycler crowd: %d ships (%d on one departure, %d woken), %d boarded, %d dead, %d hurt (%.0f armour), by cause [%s], closest %.0f px, %.0f s'):format(
  N,same,woke,boarded,dead,hurt,lost,(function() local t={} for k,v in pairs(causes) do t[#t+1]=k..' '..math.floor(v) end return table.concat(t,', ') end)(),minGap,steps/120))
 for _,c in ipairs(recs) do local s=rideOf(c) if not (s and s.boarded) then print('  not aboard',c.id,c.state,CT.describe(c,g.universe.clock),s and s.depart==d0) end end
 assert(dead==0,'ships died catching a cycler in a crowd')
 assert(boarded>=same and same==N,'ships in the crowd never boarded')
end
