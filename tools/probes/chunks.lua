-- Chunk probe: love . --probe chunks [--hours N] (default .15 h, live)
-- Flies the player beside each drill site in turn and counts drill chunks
-- that come into the map overlapping a ship, and ships that stay inside a
-- drill chunk for more than five seconds (Mining.unstickChunks should lift
-- any out within a scan). --save <path> replays a save file's map instead.
return function(game)
 local Fields=require('src.fields')
 local Mining=require('src.mining')
 local T=require('src.tuning')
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
 local popIns=0
 Mining.materialize=function(g)
  inMat=true
  local before={};for id in pairs(g.miningLive or {}) do before[id]=true end
  mat(g);inMat=false
  -- count scans each needed rock record was held back (not clear)
  g.blockedScans=g.blockedScans or {}
  local st=Mining.state(g.universe)
  for id,r in pairs(st.resources) do
   if r.kind=='rock' and r.area==g.fieldId and not g.miningLive[id] then
    local x,y=Mining.position(r,g.universe.clock)
    local px,py=g.player.body:getPosition()
    if (x-px)^2+(y-py)^2<3000^2 then g.blockedScans[id]=(g.blockedScans[id] or 0)+1 end
   end
  end
  -- a chunk that comes in on screen, away from its rail: "out of thin air"
  local px,py=g.player.body:getPosition()
  if follow and g.camera then px,py=g.camera.x,g.camera.y end
  local state=Mining.state(g.universe)
  for id,live in pairs(g.miningLive or {}) do
   local r=state.resources[id]
   if not before[id] and live.kind=='rock' and r and r.site then
    local site=state.sites[r.site]
    local x,y=live.object.body:getPosition()
    local nx,ny=math.cos(site.angle),math.sin(site.angle)
    local mx,my=site.x+nx*site.radius,site.y+ny*site.radius
    local fromRail=math.sqrt((x-mx)^2+(y-my)^2)
    if (x-px)^2+(y-py)^2<1800^2 and fromRail>T.drillRockMax*3+40+600 then
     popIns=popIns+1
     if popIns<=8 then print(('  pop-in %s %.0f px from its rail, %.0f from you, t=%.1f, held back %d scans'):format(id,fromRail,math.sqrt((x-px)^2+(y-py)^2),g.time or 0,(g.blockedScans or {})[id] or 0)) end
    end
   end
  end
 end
 game.spawnAsteroid=function(self,...)
  local e=orig(self,...)
  if inMat and e then spawned=spawned+1
   local o=overlapsShip(e)
   if o then onShip=onShip+1;print(('  chunk r=%.0f spawned on %s (%s)'):format(e.radius,tostring(o.alifeId or 'player'),o.hull and o.hull.id)) end
  end
  return e
 end
 local savePath,follow
 for i,a in ipairs(arg or {}) do if a=='--save' then savePath=arg[i+1] end;if a=='--follow' then follow=true end end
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
  -- --follow: watch a working miner from far off, as F6 does (the camera
  -- on the NPC, the player parked well away)
  local watched
  if follow then
   for id,e in pairs(game.alifeOnline or {}) do local r=u.npcs[id];if r and r.action and r.action.operation=='drill' then watched=e;break end end
   if watched then local wx,wy=watched.body:getPosition();game.player.body:setPosition(wx+9000,wy);game.player.body:setLinearVelocity(game:flowAt(wx+9000,wy));game.player.god=true end
   print('following',watched and watched.alifeId)
  end
  for i=1,math.floor(per*60) do
   if watched and not watched.removed and not watched.body:isDestroyed() then game.camera.x,game.camera.y=watched.body:getPosition() end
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
 print(('chunks materialized %d, on a ship %d, ships inside a chunk >5 s %d, chunks lifted off a ship %d, on-screen pop-ins away from a rail %d'):format(spawned,onShip,stuckShips,game.chunksUnstuck or 0,popIns))
end
