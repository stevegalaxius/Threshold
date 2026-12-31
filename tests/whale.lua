-- The whale at Joint Research Station (Pluto): solid in exactly its drawn shape, turning, and gone round.
--
-- quick (in the fast suite): it's built in Pluto's map with nothing inside
-- it, straight across the planet from Milliways, a ship flown at it is
-- stopped, nothing puts a base on it, and the way to the station from
-- a place beyond the whale goes round it with no map loaded.
-- love . --whaletest: that, and real ships flown there and back, small and
-- large, with no damage from it.
local M={}
local T,Fields=require('src.tuning'),require('src.fields')
local L,Ship=require('src.locations'),require('src.ship')
local LAB='station:joint_1'

local function leg(g,hull,from,to)
 local clock=g.universe.clock
 local ship=Ship.record(g.player)
 if hull then
  local def=assert(require('src.data').hulls[hull],hull)
  local fit={};for k,v in pairs(def.loadout or {}) do fit[k]=v end
  ship={hull=hull,loadout=fit,armor=require('src.stats').compute(def,fit).armor}
 end
 ship.cargo={};ship.fuelCharge=T.reactorFuelEnergy
 local r={id='npc/whale',ship=ship,speed=require('src.npc').travelSpeed(ship),affiliation='providence',
  route={from,to},index=1,fuelClock=clock,state='docked',area=from==LAB and 'joint' or from:match('^(.-)/'),node=from}
 g.universe.npcs[r.id]=r
 require('src.alife').start(r,clock,2)
 return r
end

local function world()
 local g=require('src.game').new();g.autosaveOff=true
 g:loadField('joint',{player=Ship.record(g.player)})
 g.player.invulnerable=true
 local whale
 for _,e in ipairs(g.entities) do if e.role=='whale' then assert(not whale,'two whales');whale=e end end
 return g,assert(whale,'no whale at Joint Research Station')
end

-- A place out beyond the whale (as a forward base's node is), with the whale
-- on the straight way in to the station.
local function beyond(g)
 local w=Fields.joint.whale
 local lx,ly=L.position(LAB,g.universe.clock)
 local d=math.sqrt(w.x^2+w.y^2)
 Fields.setBaseNodes({{'whaletest','pluto',lx+w.x/d*24000,ly+w.y/d*24000,'Beyond the whale'}})
 -- (the new place changes the layout: routes are checked against it now,
 -- not once the ships below are off)
 require('src.alife').seed(g)
 return Fields.baseNodeId('pluto','whaletest')
end

local function quick()
 local g,whale=world()
 local wx,wy=whale.body:getPosition()
 assert(whale.body:getType()=='kinematic' and whale.invulnerable,'the whale can be pushed or hurt')
 assert(math.abs(whale.body:getAngularVelocity()-T.whaleSpin)<1e-9,'the whale does not turn')
 assert(g:areaAt(wx,wy)=='joint','the whale is not at Joint Research Station')
 local cx,cy=Fields.center('joint')
 -- (Milliways and the whale's outpost: the same way out, on opposite sides)
 local mx,my=Fields.center('milliways')
 assert(math.abs(cx+mx)<1 and math.abs(cy+my)<1,'the whale is not straight across Pluto from Milliways')
 local shape=require('data.whale.shape')
 local fixtures=whale.body:getFixtures()
 -- what it collides with is what's drawn: the same points, every one
 assert(#fixtures==1+#shape.tips,'the whale collides with something other than its drawn shape')
 local drawn={shape.outline};for _,t in ipairs(shape.tips) do drawn[#drawn+1]=t end
 for k,f in ipairs(fixtures) do
  local pts={f:getShape():getPoints()}
  -- (a loop's points come back with its first repeated at the end)
  local want
  for _,d in ipairs(drawn) do
   if (#pts==#d or #pts==#d+2) and math.abs(pts[1]-d[1])<1e-3 and math.abs(pts[2]-d[2])<1e-3 then want=d end
  end
  assert(want,'a collision edge with no drawn shape to match')
  for i=1,#want do assert(math.abs(pts[i]-want[i])<1e-3,'a collision point off its drawn one') end
 end
 local function poly(p,x,y)
  local c=false;local j=#p-1
  for i=1,#p,2 do
   if (p[i+1]>y)~=(p[j+1]>y) and x<(p[j]-p[i])*(y-p[i+1])/(p[j+1]-p[i+1])+p[i] then c=not c end
   j=i
  end
  return c
 end
 -- inside its drawn shape, wherever it has turned to
 local function inside(x,y)
  local lx,ly=whale.body:getLocalPoint(x,y)
  for _,d in ipairs(drawn) do if poly(d,lx,ly) then return true end end
  return false
 end
 -- the circle it turns in holds every point of it
 for _,d in ipairs(drawn) do for i=1,#d,2 do
  assert(Fields.inWhale('joint',wx-cx+d[i],wy-cy+d[i+1],1),'a part of the whale sticks out of the circle routes avoid')
 end end
 -- nothing laid or put up inside it
 for _,e in ipairs(g.entities) do
  if e~=whale and e.body and not e.removed then assert(not inside(e.body:getPosition()),e.kind..' inside the whale') end
 end
 local Assets=require('src.npc_assets')
 local n=0
 for _=1,60 do
  local anchor,ox,oy=Assets.baseSpot(g.universe,'joint')
  if anchor then
   local ax,ay=L.localPosition(anchor,0)
   assert(not Fields.inWhale('joint',ax+ox,ay+oy,0),'a base spot is on the whale');n=n+1
  end
 end
 assert(n>0,'no room for a base at Joint Research Station')
 -- solid at its very edge: ships flown hard at it from all round stop on
 -- the drawn line, not short of it and not in it
 local b=g.player.body
 local o=shape.outline
 local function edge(x,y)
  local lx,ly=whale.body:getLocalPoint(x,y);local best=1e9
  for _,d in ipairs(drawn) do for i=1,#d,2 do local j=(i+1)%#d+1
   local ax,ay,dx,dy=d[i],d[i+1],d[j]-d[i],d[j+1]-d[i+1]
   local t=math.max(0,math.min(1,((lx-ax)*dx+(ly-ay)*dy)/(dx*dx+dy*dy+1e-9)))
   best=math.min(best,math.sqrt((ax+dx*t-lx)^2+(ay+dy*t-ly)^2)) end end
  return best
 end
 local worst,runs=0,0
 for k=1,#o,24 do
  local j=(k+1)%#o+1
  local ox,oy=whale.body:getWorldPoint((o[k]+o[j])/2,(o[k+1]+o[j+1])/2)
  -- (straight out from the edge there: its normal, to the outside)
  local ex,ey=whale.body:getWorldVector(o[j]-o[k],o[j+1]-o[k+1])
  local l=math.sqrt(ex*ex+ey*ey);local nx,ny=ey/l,-ex/l
  if inside(ox+nx*4,oy+ny*4) then nx,ny=-nx,-ny end
  local clear=true
  for d=8,900,8 do if inside(ox+nx*d,oy+ny*d) then clear=false break end end
  if clear then
  b:setPosition(ox+nx*900,oy+ny*900);b:setAngle(math.atan2(-ny,-nx));b:setAngularVelocity(0);b:setLinearVelocity(-nx*1500,-ny*1500)
  local touched,since
  for _=1,240 do
   -- (once it's hit, held gently against it, so it's measured at rest and
   -- not partway into the bounce)
   if since then since=since+1;b:setLinearVelocity(-nx*40,-ny*40);b:setAngularVelocity(0) end
   -- (only the physics: the hit is all Box2D, and stepping the whole
   -- Pluto map for each of the fifty runs was most of this check's time)
   g.world:update(1/120)
   local x,y=b:getPosition()
   assert(not inside(x,y),'a ship flew into the whale')
   for _,c in ipairs(b:getContacts()) do
    if c:isTouching() then local fa,fb=c:getFixtures()
     if fa:getBody()==whale.body or fb:getBody()==whale.body then
      -- (the contact point is on both: the hull's edge and the whale's)
      local px,py=c:getPositions()
      if px then since=since or 0;if since>30 then touched=true;worst=math.max(worst,edge(px,py)) end end
     end end
   end
  end
  if touched then runs=runs+1 end
  end
 end
 -- (one whole step after the runs: the beyond-the-whale place below
 -- needs the map stepped once to be known)
 g:step(1/120)
 assert(runs>0,'no ship ever touched the whale')
 assert(worst<1.5,('a ship stopped %.1f px off the whale\'s drawn edge'):format(worst))
 -- round it with no map: every point of the way
 local A=require('src.alife')
 local far=beyond(g)
 for _,pair in ipairs({{far,LAB},{LAB,far}}) do
  local r=leg(g,nil,pair[1],pair[2])
  assert(r.state=='travel','no leg from '..pair[1]..' to '..pair[2])
  local way=assert(r.navWay,'no way on the mesh from '..pair[1]..' to '..pair[2])
  for k=0,400 do
   local x,y=A.point(r,r.depart+(r.arrive-r.depart)*k/400)
   assert(not inside(x,y),('the way from %s runs through the whale at %d%% (%d points)'):format(pair[1],k/4,#way.pts))
  end
  g.universe.npcs[r.id]=nil
 end
 print(('ok  whale: solid along its drawn edge (%d runs, contacts within %.1f px), turning, clear inside, %d base spots off it, the way to the research station goes round'):format(runs,worst,n))
 return g,whale,far
end
M.quick=function() quick();Fields.setBaseNodes({}) end

local function fly(g,whale,hull,from,to)
 local A=require('src.alife')
 local r=leg(g,hull,from,to)
 local clock=g.universe.clock
 local way=assert(r.navWay)
 local p=g.player.body
 local x0,y0=A.point(r,clock+1)
 p:setPosition(x0+1500,y0);p:setLinearVelocity(0,0)
 g:alifeVisit(r.id,r,clock,x0+1500,y0,0,true)
 local e=assert(g.alifeOnline[r.id],'ship not woken')
 local hits,steps,near=0,0,false
 local limit=240*120   -- (a short leg from a standing start, and the docking after it)
 while steps<limit do
  steps=steps+1;g:step(1/120)
  e=g.alifeOnline[r.id] or e
  assert(not e.dead,hull..' died on its way past the whale')
  if e.removed or e.body:isDestroyed() then break end
  for _,c in ipairs(e.body:getContacts()) do
   if c:isTouching() then
    local a,b=c:getFixtures()
    if a:getBody()==whale.body or b:getBody()==whale.body then hits=hits+1 end
   end
  end
  local x,y=e.body:getPosition()
  local vx,vy=e.body:getLinearVelocity()
  -- (watched from off to the side, where the whale isn't in the way)
  p:setPosition(x+(x>whale.body:getX() and 1500 or -1500),y);p:setLinearVelocity(vx,vy)
  local tx,ty=L.position(to,g.universe.clock)
  if not near and (x-tx)^2+(y-ty)^2<3500^2 then near=steps/120 end
  if near and (to~=LAB or e.dockState or r.state=='docked') then break end
 end
 assert(near,('%s never got from %s to %s in %.0f s (leg %.0f s)'):format(hull,from,to,steps/120,way.time))
 assert(hits==0,('%s touched the whale for %d steps'):format(hull,hits))
 print(('  %s, %s to %s: near in %.0f s (the way says %.0f s), %s after %.0f s'):format(hull,from,to,near,way.time,
  to~=LAB and 'there' or (e.dockState or r.state=='docked') and 'docked' or 'not docked',steps/120))
 if not e.removed then g:remove(e,true) end
 g.alifeOnline[r.id]=nil;g.universe.npcs[r.id]=nil
end

return setmetatable(M,{__call=function()
 local g,whale,far=quick()
 for _,hull in ipairs({'intaki_wisp','ferrous_freighter','mack_longhorn'}) do
  fly(g,whale,hull,far,LAB);fly(g,whale,hull,LAB,far)
 end
 Fields.setBaseNodes({})
 print('ok  whale: three hulls flown round it both ways, none touching it')
end})
