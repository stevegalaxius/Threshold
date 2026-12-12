-- Chunk probe: love . --probe chunks [--hours N] (default .15 h, live)
-- Flies the player beside each drill site in turn and counts drill chunks
-- that come into the map overlapping a ship, and ships that stay inside a
-- drill chunk for more than five seconds (Mining.unstickChunks should lift
-- any out within a scan). --save <path> replays a save file's map instead.
return function(game)
 local Fields=require('src.fields')
 local Mining=require('src.mining')
 local hours=require('tools.probes.hours')(.15)
 local function overlapsShip(e)
  local hit
  for _,o in ipairs(game.entities) do
   if o.kind=='ship' and o~=e and o.body and not o.body:isDestroyed() then
    for _,fa in ipairs(e.body:getFixtures()) do
     for _,fb in ipairs(o.body:getFixtures()) do
      if not fa:isSensor() and not fb:isSensor() then
       -- deep, not touching: either centre inside the other's fixture
       local ex,ey=e.body:getPosition();local ox,oy=o.body:getPosition()
       if fb:testPoint(ex,ey) or fa:testPoint(ox,oy) then hit=o end
      end
     end
    end
   end
  end
  return hit
 end
 local areas={}
 for id,f in pairs(Fields) do if type(f)=='table' and f.drillIds and #f.drillIds>0 then areas[#areas+1]=id end end
 table.sort(areas)
 local spawned,onShip,stuckShips=0,0,0
 local orig=game.spawnAsteroid
 local inMat=false
 local mat=Mining.materialize

 Mining.materialize=function(g) inMat=true;mat(g);inMat=false end
 game.spawnAsteroid=function(self,...)
  local e=orig(self,...)
  if inMat and e then spawned=spawned+1
   local o=overlapsShip(e)
   if o then onShip=onShip+1;print(('  chunk r=%.0f spawned on %s (%s)'):format(e.radius,tostring(o.alifeId or 'player'),o.hull and o.hull.id)) end
  end
  return e
 end
 local savePath
 for i,a in ipairs(arg or {}) do if a=='--save' then savePath=arg[i+1] end end
 local runs=math.min(#areas,4)
 if savePath then runs=1 end
 local per=math.max(60,hours*3600/runs)
 for k=1,runs do
  local area=areas[k]
  if savePath then
   local Save=require('src.save')
   local f=assert(io.open(savePath,'rb'));local src=f:read('*a');f:close()
   game:loadState(Save.upgrade(assert(Save.decode(src))))
   area=game.fieldId
  else game:loadField(area) end
  local u=game.universe
  local site=not savePath and Mining.state(u).sites[Fields[area].drillIds[1]]
  if site and game.player then
   local nx,ny=math.cos(site.angle),math.sin(site.angle)
   game.player.body:setPosition(site.x+nx*(site.radius+1500)+ny*900,site.y+ny*(site.radius+1500)-nx*900)
   game.player.body:setLinearVelocity(game:flowAt(game.player.body:getPosition()))
   game.player.god=true
  end
  local inside={}
  for i=1,math.floor(per*60) do
   game:step(1/60)
   if i%30==0 then
    for _,e in ipairs(game.entities) do
     if e.kind=='asteroid' and e.miningId and e.body and not e.body:isDestroyed() then
      local o=overlapsShip(e)
      if o then inside[o]=(inside[o] or 0)+.5 end
     end
    end
   end
  end
  local n=0
  for o,t in pairs(inside) do if t>5 then n=n+1;local r=game.universe.npcs[o.alifeId];local vx,vy=o.body:getLinearVelocity()
    print(('  %s: %s (%s) inside a chunk %.0f s, action %s, speed %.0f, spin %.2f'):format(area,tostring(o.alifeId),o.hull and o.hull.id,t,
     tostring(r and r.action and (r.action.kind..'/'..tostring(r.action.operation))),math.sqrt(vx*vx+vy*vy),o.body:getAngularVelocity())) end end
  stuckShips=stuckShips+n
  print(('%s: %d s live'):format(area,per))
 end
 print(('chunks materialized %d, on a ship %d, ships inside a chunk >5 s %d, chunks lifted off a ship %d'):format(spawned,onShip,stuckShips,game.chunksUnstuck or 0))
end
