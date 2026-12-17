-- One world per planet, first slice (T.mergedPlanetSpace): Jupiter's map
-- holds its system space. Flying out past its edge is no crossing; Io is
-- still a bubble you cross into and back out of, into Jupiter's map.
return function()
 local T,Fields=require('src.tuning'),require('src.fields')
 local was=T.mergedPlanetSpace
 T.mergedPlanetSpace=true
 local ok,err=pcall(function()
  local g=require("src.game").new();g.autosaveOff=true
  g:loadField('jupiter',{player=require('src.ship').record(g.player)})
  assert(g.fieldId=='jupiter' and g.space and g.space.core,'Jupiter\'s map has no space built round it')
  assert(g.arenaRadius==Fields.jupiter.radius,'the planet map lost its own radius')
  local rocksOut=0
  for _,e in ipairs(g.sleepers or {}) do local x,y=g:sleeperPos(e) if x*x+y*y>Fields.jupiter.radius^2 then rocksOut=rocksOut+1 end end
  assert(rocksOut>100,'no space rock out past Jupiter\'s edge: '..rocksOut)
  -- out past the edge, coasting: still Jupiter's map
  local R=Fields.jupiter.radius
  g.player.body:setPosition(R+5000,0);g.player.body:setLinearVelocity(300,0)
  for _=1,240 do g:step(1/120) end
  assert(g.fieldId=='jupiter','flying out of Jupiter\'s map crossed into '..g.fieldId)
  -- a save out here is Jupiter's map, where you are
  local state=g:saveState()
  local sx,sy=state.player.at.x,state.player.at.y
  assert(state.field=='jupiter' and sx*sx+sy*sy>R*R,'a save out past Jupiter\'s edge not written as Jupiter\'s map where you are')
  -- a wreck out here stays in this map's physics
  local px,py=g.player.body:getPosition()
  local husk=assert(g:spawnHusk(g.player,px+3000,py,0,0,0,0),'no husk')
  g:exchangeEdgeObjects()
  assert(not husk.removed and husk.body:getWorld()==g.world,'a wreck past Jupiter\'s edge left its map')
  local snap=g:captureArea()
  local kept=false
  for _,o in ipairs(snap.objects or {}) do if o.kind=='husk' and math.abs((o.x or 0)-(px+3000))<50 then kept=true end end
  assert(kept,'Jupiter\'s map did not keep its wreck out past the edge')
  -- into Io's bubble and back out
  local cx,cy=Fields.bodyCenter('io',g.universe.clock)
  local ux,uy=cx/math.sqrt(cx*cx+cy*cy),cy/math.sqrt(cx*cx+cy*cy)
  local ior=Fields.io.radius
  g.player.body:setPosition(cx-ux*(ior+2000),cy-uy*(ior+2000));g.player.body:setLinearVelocity(ux*1500,uy*1500)
  local t=0
  if Fields.mergedMoon('io') then
   -- (Io built into Jupiter's map too, T.mergedMoons: flying in is no
   -- crossing either, and its stations are here)
   while g:areaAt(g.player.body:getPosition())~='io' and t<20*120 do g:step(1/120);g:frame(1/120,0,0);t=t+1 end
   assert(g.fieldId=='jupiter' and g:areaAt(g.player.body:getPosition())=='io','did not fly into Io in Jupiter\'s map: '..g.fieldId)
   local L=require('src.locations')
   local sid=L.station('io','trade')
   local st=assert(g:locationEntity(sid),'Io\'s trade station is not in Jupiter\'s map')
   local sx,sy=st.body:getPosition()
   assert((sx-cx)^2+(sy-cy)^2<ior*ior,'Io\'s trade station is not inside Io\'s map')
   assert(g:wellAt(cx,cy)~=g.well,'Io has no well of its own')
   -- Io's satellites circle Io, at their slots round it: each the same
   -- way from Io's centre as its slot says (a buoy's news satellite was
   -- pushed out from Jupiter instead, up to 2k off its place)
   local Sat=require('src.satellites')
   local n=0
   for _,e in ipairs(g.entities) do
    local r=e.sat and not e.removed and Sat.get(g.universe,e.sat)
    if r and r.field=='io' then
     local x,y=e.body:getPosition()
     local tx,ty=Sat.slotPoint(g.universe,r,g.universe.clock)
     assert(tx and (x-cx-tx)^2+(y-cy-ty)^2<300^2,('%s is %.0f px off its slot round Io'):format(r.id,math.sqrt((x-cx-(tx or 0))^2+(y-cy-(ty or 0))^2)))
     n=n+1
    end
   end
   assert(n>0,'Io has no satellites in Jupiter\'s map')
  else
  while g.fieldId~='io' and t<20*120 do g:step(1/120);g:frame(1/120,0,0);t=t+1 end
  assert(g.fieldId=='io','did not cross into Io from Jupiter\'s map')
  local trail=g.spaceTrail
  assert(trail and trail.scene.fieldId=='jupiter' and trail.scene.space.core,'Io\'s surroundings are not Jupiter\'s map')
  g.player.body:setLinearVelocity(-ux*1500,-uy*1500)
  t=0
  while g.fieldId~='jupiter' and t<40*120 do g:step(1/120);g:frame(1/120,0,0);t=t+1 end
  assert(g.fieldId=='jupiter' and g.space and g.space.core,'did not cross back out of Io into Jupiter\'s map: '..g.fieldId)
  local px,py=g.player.body:getPosition()
  assert((px-cx)^2+(py-cy)^2>(ior)^2*0.8,'out of Io, not where Io\'s edge is')
  end
 end)
 T.mergedPlanetSpace=was
 if not ok then error(err,0) end
 -- Outposts are regions of their planet's map too (T.mergedOutposts):
 -- each loads as that map, its station there at its place.
 if T.mergedOutposts then
  local L=require('src.locations')
  local n=0
  for id,o in pairs(Fields.outposts) do
   if Fields.mergedMoon(id) then
    local og=require('src.game').new({field=id,preview=true});og.autosaveOff=true
    assert(og.fieldId==o.parent,id..' did not load as '..o.parent..'\'s map: '..tostring(og.fieldId))
    for _,sid in ipairs(Fields[id].stationIds or {}) do
     local x,y=L.position(sid,og.universe.clock)
     assert(og:areaAt(x,y)==id,sid..' is not inside '..id..' in '..o.parent..'\'s map')
     assert(og:locationEntity(sid,x,y),sid..' was not built in '..o.parent..'\'s map')
    end
    n=n+1
   end
  end
  print(('ok  merged outposts: %d outposts load as regions of their planet\'s map'):format(n))
 end
 print('ok  merged planet space: Jupiter\'s map holds its space, out past its edge is no crossing, Io crossed into and back out')
end
