-- The whale at Joint Research Station (Pluto): solid, still, and gone round.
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
 assert(whale.body:getType()=='static' and whale.invulnerable,'the whale can be moved or hurt')
 assert(g:areaAt(wx,wy)=='joint','the whale is not at Joint Research Station')
 local cx,cy=Fields.center('joint')
 -- (Milliways and the whale's outpost: the same way out, on opposite sides)
 local mx,my=Fields.center('milliways')
 assert(math.abs(cx+mx)<1 and math.abs(cy+my)<1,'the whale is not straight across Pluto from Milliways')
 local fixtures=whale.body:getFixtures()
 assert(#fixtures>50,'the whale has holes in it: '..#fixtures)
 local function inside(x,y) for _,f in ipairs(fixtures) do if f:testPoint(x,y) then return true end end return false end
 -- its circles (what routes go round) hold all of its solid outline
 local solid=require('data.whale.shape').solid
 for i=1,#solid,2 do
  assert(Fields.inWhale('joint',wx-cx+solid[i],wy-cy+solid[i+1],10),'a part of the whale sticks out of the circles routes avoid')
 end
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
 -- solid: flown straight at its back, a ship stops there
 local b=g.player.body
 b:setPosition(wx,wy-2600);b:setLinearVelocity(0,900)
 for _=1,360 do g:step(1/120);assert(not inside(b:getPosition()),'a ship flew into the whale') end
 local _,y=b:getPosition()
 assert(y<wy-900,'a ship passed through the whale')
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
 print(('ok  whale: solid (%d pieces), clear inside, %d base spots off it, the way to the research station goes round'):format(#fixtures,n))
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
