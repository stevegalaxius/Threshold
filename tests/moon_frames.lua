-- Moons built into their planet's map (T.mergedMoons) sit far off its
-- middle. Anything that measures "round the planet" has to do it round the
-- moon there: legs, waits, drill sites, loot, satellites, bases.
return function(g)
 local T,Fields,L=require('src.tuning'),require('src.fields'),require('src.locations')
 if not T.mergedMoons then return end
 local G,Q,R=require('src.travelgraph'),require('src.queue'),require('src.dock_room')
 local Actions,Sat=require('src.npc_actions'),require('src.satellites')
 local moons,legs,waits,bases=0,0,0,0
 local function out(area,x,y) local cx,cy=Fields.center(area);return math.sqrt((x-cx)^2+(y-cy)^2) end
 for _,area in ipairs(Fields.list) do
  local F=Fields[area]
  if Fields.mergedMoon(area) and F.planetR then
   moons=moons+1
   local cx,cy=Fields.center(area);local PR,ER=F.planetR,F.radius
   assert(Fields.areaAt(Fields.mapOf(area),cx+PR,cy)==area,area..': its own surface is not in it')
   -- legs go round the moon, never through it or off toward the planet
   local graph=G.build(area)
   for _,a in ipairs(F.buoyIds or {}) do for _,b in ipairs(F.buoyIds or {}) do if a~=b then
    legs=legs+1
    for i=0,10 do
     local x,y=G.point(graph,{from=a,to=b},i/10,0)
     local d=out(area,x,y)
     assert(d>PR and d<ER*1.2,('%s: the leg %s to %s passes %d px from its middle'):format(area,a,b,d))
    end
   end end end
   -- an offline job across the moon goes round it
   local r={id='npc/1',area=area}
   for i=0,10 do
    local x,y=Actions.arcPoint(r,cx+PR*1.8,cy,cx-PR*1.8,cy+50,i/10)
    assert(out(area,x,y)>PR,area..': an offline job flies through the moon')
   end
   assert(F.surfaceMine or Actions.sinking(r,cx+PR+50,cy),area..': cargo by the surface not seen as sinking')
   -- ships waiting at a station wait on its outer side
   for _,id in ipairs(F.stationIds or {}) do
    waits=waits+1
    local sx,sy=L.position(id,0);local d=out(area,sx,sy)
    local hx,hy=Q.holdPoint({id='npc/1',route={id,id},index=1},0,1,3)
    assert(d<PR*.1 or out(area,hx,hy)>d,id..': the queue runs into the moon')
    local w={id='npc/1'};R.holdOutside({npcs={}},w,id,0)
    assert(d<PR*.1 or out(area,sx+w.offset.x,sy+w.offset.y)>d,id..': a berth wait is on the moon\'s side')
   end
   if #(F.buoyIds or {})>0 then
    local anchor,ox,oy,dr=require('src.npc_assets').baseSpot({baseSeed=1,satellites={}},area)
    if anchor then
     bases=bases+1
     local x,y=Sat.slotPoint({},{anchor=anchor,ox=ox,oy=oy,dr=dr},0)
     local d=math.sqrt(x*x+y*y);assert(d>PR and d<ER,area..': a base spot off the moon')
    end
   end
  end
 end
 assert(moons>0 and legs>0 and waits>0,'no merged moon to check')
 assert(bases>0,'no base spot found at any moon')
 -- in the live map: Phobos in Mars's
 g:loadField('mars')
 local u=g.universe
 local cx,cy=Fields.center('phobos');local PR=Fields.phobos.planetR
 local px,py=cx+PR*2,cy
 assert(not Sat.spaceOf(g,px,py),'Phobos orbit taken for open space')
 local Loose,Mining=require('src.loose'),require('src.mining')
 local p={x=px,y=py,vx=0,vy=0,item='steel_plate',count=1}
 local id=assert(Loose.adopt(g,p),'no loot record')
 local rec=Loose.records(u)[id]
 local x,y=Loose.mapPosition(rec,u.clock)
 assert(rec.area=='phobos' and (x-px)^2+(y-py)^2<1,'loot dropped at Phobos is recorded at '..tostring(rec.area))
 Loose.records(u)[id]=nil;g.miningLive[id]=nil
 local rock={id='test/moon',area='phobos',kind='rock',x=PR*2,y=0,vx=0,vy=0,radius=40,clock=u.clock}
 Mining.state(u).resources[rock.id]=rock
 local t=Actions.targets.resource.resolve({u=u,clock=u.clock,r={area='phobos'}},{id=rock.id})
 assert(t and (t.x-px)^2+(t.y-py)^2<1,'an offline miner is sent off Phobos to its rock')
 Mining.state(u).resources[rock.id]=nil
 for sid,site in pairs(Mining.state(u).sites) do
  if site.home and site.planet then
   local hx,hy=L.localPosition(site.home,0)
   assert(math.cos(site.angle-math.atan2(hy-site.y,hx-site.x))<-.99,sid..': the rig is not opposite its station')
  end
 end
 print(('ok  moon frames: %d merged moons, %d legs round them, %d station waits, %d base spots'):format(moons,legs,waits,bases))
end
