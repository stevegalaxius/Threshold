local Live=require('src.live_ships')
-- Player-facing regional map. Its camera is independent of the flight camera.
local Fields = require('src.fields')
local Locations = require('src.locations')
local HUD = require('src.hud')
local Kit = require('src.ui.kit')
local Graph = require('src.travelgraph')
local Map = {}
local lg = love.graphics
local colors = {
 station={.55,.92,1}, buoy={.5,.65,.75}, driver={1,.75,.3},
 moon_gate={.7,.65,1}, billboard={.95,.8,.45}, ship={.65,.75,.8}, husk={.65,.65,.65}, satellite={.6,.75,.6}, container={.7,.85,.45}
}

function Map.isOpen(game) return game.localMap ~= nil end
-- The small map in a window (Map.drawSmall) puts its own rect and view here
-- while it draws, and everything below works in those.
local small
local function state(game) return small and small.state or game.localMap end
local function viewport()
 local w,h=lg.getDimensions()
 if small then return small.view,w,h end
 return {x=24,y=88,w=w-328,h=h-154},w,h
end
local function playerPos(game)
 if game.player and not game.player.dead and game.player.body and not game.player.body:isDestroyed() then return game.player.body:getPosition() end
 return 0,0
end
-- In a system space (src/system_space.lua) the map shows the whole system:
-- the planet, every moon's map and the buoy chains between them. It still
-- works in the frame of the map you're in (so the overlay, picking and
-- teleport don't change); this gives the system's planet and where its
-- centre sits in that frame.
local function systemFrame(game)
 if game.lane then return end
 local planet=game.space and game.space.system or Fields.systemOf(game.fieldId or '')
 if not planet then return end
 local ox,oy=0,0
 if not game.space then ox,oy=Fields.bodyCenter(game.fieldId,game.universe.clock) end
 return planet,-ox,-oy
end
Map.systemFrame=systemFrame
-- The area whose places the map marks and lists: the moon you're at when
-- it's built into its planet's map (Game:playerArea), else this map's own.
local function areaOf(game)
 return not game.lane and game:playerArea() or game.fieldId
end
function Map.places(game)
 local result={}
 if game.lane and game.trip then
  for _,exit in ipairs({{-game.lane.half,game.trip.from},{game.lane.half,game.trip.to}}) do
   local x,y=game:fromLane(exit[1],0)
   result[#result+1]={id=exit[2],name=Fields[exit[2]].name,kind='moon_gate',x=x,y=y}
  end
 else
  for _,place in ipairs(Locations.list(areaOf(game))) do
   -- (a system space's departures are just points on the open edge)
   if not place.space then
   local x,y=Locations.position(place.id,game.universe.clock)
   result[#result+1]={id=place.id,name=place.name,kind=place.kind,x=x,y=y}
   end
  end
 end
 return result
end
-- The stations of the system's other bodies: marked and clickable like the
-- places here, but left out of the numbered list beside the map.
function Map.farStations(game)
 local result={}
 local planet,sx,sy=systemFrame(game)
 if not planet then return result end
 local here,clock=areaOf(game),game.universe.clock
 for _,id in ipairs(Fields.systemBodies(planet)) do
  if id~=here then
   local fx,fy=Fields.frameOffset(id,clock)
   for _,place in ipairs(Locations.list(id)) do
    if place.kind=='station' and not place.space then
     local x,y=Locations.position(place.id,clock)
     result[#result+1]={id=place.id,name=place.name,kind='station',x=x+fx+sx,y=y+fy+sy}
    end
   end
  end
 end
 return result
end
function Map.fit(game)
 local m=game.localMap
 local f=Fields[game.fieldId]
 local r=not game.lane and (f.radius or 5000) or 1000
 local x1,y1,x2,y2=-r,-r,r,r
 local function include(x,y)
  x1,y1,x2,y2=math.min(x1,x),math.min(y1,y),math.max(x2,x),math.max(y2,y)
 end
 local planet,sx,sy=systemFrame(game)
 if planet then
  -- the whole system, wherever you are in it
  local R=require('src.tuning').systemSpace[planet].radius
  x1,y1,x2,y2=sx-R,sy-R,sx+R,sy+R
 end
 include(playerPos(game))
 for _,p in ipairs(Map.places(game)) do include(p.x,p.y) end
 if game.lane then
  for i=0,64 do include(game:fromLane(-game.lane.half+game.lane.half*2*i/64,0)) end
 end
 if require('src.ui.alife_overlay').state.overlay and not game.lane then
  local view=Graph.build(game.fieldId)
  for _,id in ipairs(view.order) do include(Graph.position(view,id,game.universe.clock)) end
 end
 local v=viewport()
 m.x,m.y=(x1+x2)/2,(y1+y2)/2
 m.base=math.min(v.w/(x2-x1+1000),v.h/(y2-y1+1000))*.86
 m.zoom=1; m.drag=nil
 m.width,m.height=lg.getDimensions()
end
function Map.open(game)
 game.localMap={area=game.fieldId,lane=game.lane}
 Map.fit(game)
end
function Map.update(game)
 local m=game.localMap
 if not m then return end
 if not require('src.fields').holds(game,m.area) or m.lane~=game.lane then Map.open(game); m=game.localMap end
 local w,h=lg.getDimensions()
 if m.width~=w or m.height~=h then Map.fit(game) end
 if m.drag then
  local x,y=love.mouse.getPosition()
  m.x=m.drag.cx-(x-m.drag.x)/(m.base*m.zoom)
  m.y=m.drag.cy-(y-m.drag.y)/(m.base*m.zoom)
 end
end
function Map.toScreen(game,x,y)
 local v=viewport(); local m=state(game); local s=m.base*m.zoom
 return v.x+v.w/2+(x-m.x)*s,v.y+v.h/2+(y-m.y)*s
end
function Map.toWorld(game,x,y)
 local v=viewport(); local m=state(game); local s=m.base*m.zoom
 return m.x+(x-v.x-v.w/2)/s,m.y+(y-v.y-v.h/2)/s
end
local function dev() return require('src.tuning').devTools end
local function destinations() return require('src.debugtravel').areas() end
local function destinationRows()
 return math.max(1,math.min(10,math.floor((lg.getHeight()-100)/24)))
end
local function drawDestinationDropdown(game)
 local m=game.localMap
 HUD.panel(24,52,280,26)
 lg.setFont(HUD.font(12));lg.setColor(HUD.AQUA)
 lg.print('Teleport to map...',32,59)
 lg.print(m.destinationOpen and '^' or 'v',284,59)
 if not m.destinationOpen then return end
 local list=destinations();local rows=math.min(destinationRows(),#list)
 local offset=m.destinationOffset or 0
 HUD.panel(24,80,280,rows*24+22)
 local mx,my=love.mouse.getPosition()
 for row=1,rows do
  local id=list[offset+row];local y=80+(row-1)*24
  if mx>=24 and mx<=304 and my>=y and my<y+24 then
   lg.setColor(.15,.28,.33);lg.rectangle('fill',26,y+1,276,23)
  end
  lg.setColor(id==game.fieldId and HUD.AQUA or HUD.INK)
  lg.print(Fields[id].name,32,y+5)
 end
 lg.setColor(HUD.DIM);lg.print('Scroll for more destinations',32,80+rows*24+3)
end
function Map.keypressed(game,key)
 if key=='m' then
  if Map.isOpen(game) then game.localMap=nil else Map.open(game) end
  return true
 end
 if not Map.isOpen(game) then return false end
 if key=='escape' then
  if game.localMap.destinationOpen then game.localMap.destinationOpen=false else game.localMap=nil end

 elseif key=='home' then Map.fit(game)
 elseif key=='p' then game.localMap.x,game.localMap.y=playerPos(game)
 elseif key=='n' then require('src.ui.alife_overlay').toggleOverlay()
 elseif key=='l' then require('src.ui.alife_overlay').cycleLabels()
 -- Function keys are global (debug panels, editor, quicksave and load in
 -- main.lua), so the open map lets every one of them through.
 elseif key:match('^f%d+$') then return false end
 return true
end
local inside=require("src.ui.kit").inside
function Map.wheelmoved(game,y)
 if not Map.isOpen(game) then return false end
 if game.localMap.destinationOpen then
  local m=game.localMap
  m.destinationOffset=math.max(0,math.min(math.max(0,#destinations()-destinationRows()),math.floor((m.destinationOffset or 0)-y)))
  return true
 end
 local mx,my=love.mouse.getPosition()
 if inside(viewport(),mx,my) then
  local x,y0=Map.toWorld(game,mx,my)
  local m=game.localMap
  m.zoom=math.max(.5,math.min(systemFrame(game) and 512 or 64,m.zoom*1.2^y))
  local xx,yy=Map.toWorld(game,mx,my)
  m.x,m.y=m.x+x-xx,m.y+y0-yy
 end
 return true
end
function Map.mousepressed(game,x,y,button)
 if not Map.isOpen(game) then return false end
 local v,w=viewport(); local m=game.localMap
 if dev() and button==1 and x>=24 and x<=304 and y>=52 and y<=78 then
  m.destinationOpen=not m.destinationOpen;m.drag=nil;return true
 end
 if m.destinationOpen then
  if button==1 and x>=24 and x<=304 and y>=80 and y<80+destinationRows()*24 then
   local row=math.floor((y-80)/24)+1
   local id=destinations()[(m.destinationOffset or 0)+row]
   if id then require('src.debugtravel').go(game,id);Map.open(game);return true end
  end
  m.destinationOpen=false
  return true
 end
 if button==1 then
  if x>w-100 and y<65 then game.localMap=nil; return true end
  if dev() and inside(v,x,y) then
   local id=require('src.ui.alife_overlay').pick(game,Map.toScreen,x,y)
   if id then
    require('src.ui.alife_overlay').select(id,game)
    require('src.debugui').alifeVisible=true
    return true
   end
  end
  -- (the nearest mark: zoomed out on a whole system they crowd together)
  local hit,best=nil,14^2
  local function try(p)
   local sx,sy=Map.toScreen(game,p.x,p.y)
   local d=(x-sx)^2+(y-sy)^2
   if d<best then hit,best=p,d end
  end
  for i,p in ipairs(Map.places(game)) do
   if inside(v,x,y) then try(p)
   elseif x>=w-282 and y>=98+(i-1)*38 and y<98+i*38 then hit=p end
  end
  if inside(v,x,y) then for _,p in ipairs(Map.farStations(game)) do try(p) end end
  if hit then m.selected=hit.id;require('src.ui.alife_overlay').select(nil); return true end
 end
 if dev() and button==2 and inside(v,x,y) then
  require('src.debugtravel').point(game,Map.toWorld(game,x,y))
  m.drag=nil
  return true
 end
 if inside(v,x,y) and button==1 then m.drag={x=x,y=y,cx=m.x,cy=m.y} end
 return true
end
function Map.mousereleased(game)
 if not Map.isOpen(game) then return false end
 game.localMap.drag=nil; return true
end

-- The chart itself, clipped to the view v.
local function drawChart(game,v)
 local m=state(game)
 local f=Fields[game.fieldId]; local clock=game.universe.clock
 local area=areaOf(game)
 local scale=m.base*m.zoom
 local planet,sx,sy=systemFrame(game)
 Kit.clip(v.x,v.y,v.w,v.h)
 local cx,cy=Map.toScreen(game,0,0)
 if planet then
  local T=require('src.tuning')
  local R=T.systemSpace[planet].radius
  local px0,py0=Map.toScreen(game,sx,sy)
  lg.setColor(.3,.55,.65,.12); lg.circle('line',px0,py0,R*scale,256)
  -- a ring (Saturn's): its bands, faint
  -- (in slices, so the E ring shows thickest on Enceladus's orbit)
  for _,b in ipairs(Fields.ringBands(planet)) do
   if b.across then
    -- a stretch of belt: strips along its centre line, clipped to the space
    local n=16
    local w=(b[2]-b[1])/n
    local dc=b.dust or {.75,.72,.6}
    for k=0,n-1 do
     local d=b[1]+(k+.5)*w
     lg.setColor(dc[1],dc[2],dc[3],math.min(.2,b.ice*.9+.04)*Fields.ringShape(b,d))
     for _,side in ipairs(d>0 and {-1,1} or {1}) do
      local y=d*side
      if math.abs(y)<R then
       local half=math.sqrt(R*R-y*y)
       local x1,y1=Map.toScreen(game,sx-half,sy+y-w/2)
       local x2,y2=Map.toScreen(game,sx+half,sy+y+w/2)
       lg.rectangle('fill',x1,y1,x2-x1,y2-y1)
      end
     end
    end
    goto continue
   end
   local n=b.peak and 12 or 1
   local w=(b[2]-b[1])/n
   for k=0,n-1 do
    local r=b[1]+(k+.5)*w
    lg.setColor(.75,.72,.6,math.min(.2,b.ice*.9)*Fields.ringShape(b,r))
    lg.setLineWidth(math.max(1,w*scale))
    lg.circle('line',px0,py0,r*scale,256)
   end
   lg.setLineWidth(1)
   ::continue::
  end
  -- the buoy chains: a dotted run from edge to edge
  for _,l in ipairs(Fields.spaceLinks(planet)) do if not l.bare then
   local ax,ay,bx,by,len=Fields.spaceEnds(l[1],l[2],clock)
   local n=math.max(1,math.floor(len/T.spaceBuoySpacing))
   lg.setColor(.35,1,.5,.18)
   local x1,y1=Map.toScreen(game,ax+sx,ay+sy);local x2,y2=Map.toScreen(game,bx+sx,by+sy)
   lg.line(x1,y1,x2,y2)
   lg.setColor(.35,1,.5,.55)
   for k=0,n do
    local t=k/n
    local dx,dy=Map.toScreen(game,ax+(bx-ax)*t+sx,ay+(by-ay)*t+sy)
    lg.circle('fill',dx,dy,1.5)
   end
  end end
  -- in a belt, the buoyed corridors up and down to the cyclers' arcs
  local foot=require('src.cyclers').laneFoot(planet)
  if foot then
   local base=Fields[planet].radius+3000
   for _,side in ipairs({1,-1}) do
    local ay,by=side*base,side*(foot-3000)
    local n=math.max(1,math.floor(math.abs(by-ay)/T.spaceBuoySpacing))
    lg.setColor(.35,1,.5,.18)
    local x1,y1=Map.toScreen(game,sx,ay+sy);local x2,y2=Map.toScreen(game,sx,by+sy)
    lg.line(x1,y1,x2,y2)
    lg.setColor(.35,1,.5,.55)
    for k=0,n do
     local dx,dy=Map.toScreen(game,sx,ay+(by-ay)*k/n+sy)
     lg.circle('fill',dx,dy,1.5)
    end
   end
  end
  -- each body: its map's edge, the world itself and its name
  for _,id in ipairs(Fields.systemBodies(planet)) do
   local F=Fields[id]
   local bx,by=Fields.bodyCenter(id,clock)
   bx,by=bx+sx,by+sy
   local x,y=Map.toScreen(game,bx,by)
   local here=id==area
   -- (no edge for a body built into its planet's map: it's open space
   -- all round, T.mergedPlanetSpace, T.mergedMoons)
   if not (Fields.merged(id) or Fields.mergedMoon(id)) then
    lg.setColor(.3,.55,.65,here and .35 or .2); lg.circle('line',x,y,F.radius*scale,128)
   end
   if F.planetR then
    lg.setColor(.09,.16,.2); lg.circle('fill',x,y,math.max(2,F.planetR*scale),96)
    lg.setColor(.35,.55,.65,.6); lg.circle('line',x,y,math.max(2,F.planetR*scale),96)
   end
   lg.setColor(here and HUD.AQUA or HUD.DIM)
   lg.printf(F.name,x-100,y-math.max(F.planetR and F.planetR*scale or 0,6)-18,200,'center')
  end
  -- the wildcat hideouts you know of (found, or under a bounty), and the
  -- one you're in: a diamond and its name; the rest are on no chart
  local Sites=require('src.sites')
  for _,inst in pairs(Sites.list(game.universe)) do
   local id=Sites.fieldId(inst.id,1)
   if Sites.flown(inst) and Fields[id] and Fields.systemOf(id)==planet and not inst.done and (inst.discovered or id==game.fieldId) then
    local bx,by=Fields.bodyCenter(id,clock)
    local x,y=Map.toScreen(game,bx+sx,by+sy)
    lg.setColor(.95,.55,.3,.8)
    lg.polygon('line',x,y-6,x+6,y,x,y+6,x-6,y)
    lg.printf(Sites.name(inst) or Fields[id].name,x-100,y-22,200,'center')
   end
  end
  -- its acceleration gate to deadspace (src/deadspace.lua): always there
  local gx,gy=require('src.deadspace').gateSpot(planet)
  if gx then
   local gate=require('data.gates')[planet]
   local x,y=Map.toScreen(game,gx+sx,gy+sy)
   local a=math.rad(gate.angle);local c,s=math.cos(a),math.sin(a)
   local col=require('src.deadspace').COLOR
   lg.setColor(col[1],col[2],col[3],.95)
   lg.circle('line',x,y,6)
   lg.polygon('fill',x+c*14,y+s*14,x+c*8-s*3.5,y+s*8+c*3.5,x+c*8+s*3.5,y+s*8-c*3.5)
   lg.printf(gate.name,x-100,y-24,200,'center')
  end
  -- cyclers passing through (src/cyclers.lua): the whole of the pass
  -- dotted, the hull on it, and how long until it leaves
  local Cyclers=require('src.cyclers')
  for _,id in ipairs(Cyclers.passing(planet,clock)) do
   local cl,h=Cyclers.hullOf(id)
   local st=Cyclers.state(cl,h,clock)
   lg.setColor(1,.8,.45,.25)
   for k=0,48 do
    local px,py=Cyclers.passPoint(cl,h,st.arrive+(st.depart-st.arrive)*k/48,st)
    local qx,qy=Map.toScreen(game,px+sx,py+sy)
    lg.circle('fill',qx,qy,1.2)
   end
   local bx,by=Fields.bodyCenter(id,clock)
   local x,y=Map.toScreen(game,bx+sx,by+sy)
   local here=id==game.fieldId
   lg.setColor(1,.8,.45,here and .9 or .7)
   lg.circle('line',x,y,math.max(5,Fields[id].radius*scale))
   local left=math.max(0,st.depart-clock)
   lg.printf(('%s  %d:%02d'):format(Fields[id].name,math.floor(left/60),math.floor(left%60)),x-120,y-24,240,'center')
  end
 elseif not game.lane then
  if f.radius then
   lg.setColor(.3,.55,.65,.25); lg.circle('line',cx,cy,f.radius*scale,128)
  end
  if f.planetR then
   lg.setColor(.09,.16,.2); lg.circle('fill',cx,cy,f.planetR*scale,128)
   lg.setColor(.35,.55,.65,.6); lg.circle('line',cx,cy,f.planetR*scale,128)
   lg.setColor(HUD.DIM); lg.printf(f.name,cx-100,cy-7,200,'center')
  end
 else
  if game.lane then
   local points={}
   for i=0,96 do
    local x,y=game:fromLane(-game.lane.half+game.lane.half*2*i/96,0)
    x,y=Map.toScreen(game,x,y); points[#points+1]=x; points[#points+1]=y
   end
   lg.setColor(.3,.6,.7,.5); lg.line(points)
  end
 end
 -- Show currently loaded contacts, in the maps beside you too; no
 -- invented offline NPC positions (A-Life ships: the overlay below).
 Live.each(game,function(e,ex,ey)
  if colors[e.kind] and (e.kind=='husk' or e.kind=='satellite' or e.kind=='container' or e.kind=='ship' and not e.alifeId) and e~=game.player then
   local x,y=Map.toScreen(game,ex,ey)
   lg.setColor(colors[e.kind])
   -- (a satellite as a small cross: as a ring it read as one of the nav
   -- overlay's places, which are blue rings too)
   if e.kind=='satellite' then lg.line(x-2.5,y,x+2.5,y);lg.line(x,y-2.5,x,y+2.5)
   else lg.circle('line',x,y,2) end
   -- your own wreck: marked so you can find your way back to it
   if e.kind=='husk' and e.origin and e.origin.player then
    lg.setColor(HUD.GOLD or {1,.8,.3}); lg.circle('line',x,y,6); lg.print('YOUR WRECK',x+8,y-6)
   end
  end
 end)
 -- the billboards (Game:billboards): a small bar, one tick per panel; the
 -- ad names beside it when zoomed in close enough to read them
 if game.billboards then
  lg.setColor(colors.billboard)
  for _,b in ipairs(game:billboards()) do
   if b.x and b.a then
    local x,y=Map.toScreen(game,b.x,b.y)
    local half=b.kind=='long' and 6 or 3
    local c,s=math.cos(b.a),math.sin(b.a)
    lg.line(x-c*half,y-s*half,x+c*half,y+s*half)
    if scale>0.02 then lg.print(table.concat(b.ads,' / ')..(b.animated and ' (cycles)' or ''),x+6,y+2) end
   end
  end
 end
 require('src.ui.alife_overlay').draw(game,Map.toScreen,HUD.font(12))
 local places,far=Map.places(game),Map.farStations(game)
 local function name(p,x,y)
  if m.selected~=p.id then return end
  lg.setColor(1,.85,.4); lg.circle('line',x,y,12)
  lg.print(p.name,x+16,y+4)
 end
 for _,p in ipairs(far) do
  local x,y=Map.toScreen(game,p.x,p.y)
  lg.setColor(colors.station); lg.rectangle('line',x-4,y-4,8,8)
  name(p,x,y)
 end
 for i,p in ipairs(places) do
  local x,y=Map.toScreen(game,p.x,p.y)
  lg.setColor(colors[p.kind] or HUD.AQUA)
  if p.kind=='station' then lg.rectangle('line',x-4,y-4,8,8)
  elseif p.kind=='moon_gate' then lg.polygon('line',x,y-6,x+6,y,x,y+6,x-6,y)
  else lg.circle('line',x,y,4) end
  -- (zoomed out on a whole system, the numbers would pile up on the map)
  if not planet or (Fields[area].radius or 0)*scale>90 then lg.print(tostring(i),x+7,y-14) end
  name(p,x,y)
 end
 local px,py=playerPos(game); local x,y=Map.toScreen(game,px,py)
 local alive=game.player and not game.player.dead and game.player.body and not game.player.body:isDestroyed()
 local a=alive and game.player.body:getAngle() or 0
 if alive then
 lg.push(); lg.translate(x,y); lg.rotate(a); lg.setColor(1,.9,.45)
 lg.polygon('fill',9,0,-6,-5,-3,0,-6,5); lg.pop()
 lg.setColor(1,.9,.45); lg.print('YOU',x+11,y+8)
 end
 -- A meaningful scale in world units, not an invented distance conversion.
 local units=10^math.floor(math.log(120/scale)/math.log(10))
 if units*scale<45 then units=units*5 end
 lg.setColor(HUD.DIM); lg.line(v.x+16,v.y+v.h-22,v.x+16+units*scale,v.y+v.h-22)
 lg.print(('%g world units'):format(units),v.x+16,v.y+v.h-42)
 Kit.unclip()
end

-- The small map (a window, src/ui/desk.lua): the same chart round your ship,
-- usable while you fly. Wheel zooms.
Map.small={zoom=1}
function Map.drawSmall(game,r)
 local sm=Map.small
 local px,py=playerPos(game)
 -- (zoom 1 shows this much of the world across the window)
 local across=require('src.tuning').smallMapAcross
 small={view=r,state={x=px,y=py,base=math.min(r.w,r.h)/across,zoom=sm.zoom}}
 lg.push('all')
 lg.setColor(.015,.035,.055,.9);lg.rectangle('fill',r.x,r.y,r.w,r.h)
 lg.setFont(HUD.font(11))
 local ok,err=pcall(drawChart,game,r)
 small=nil
 lg.pop()
 if not ok then error(err,0) end
end
function Map.wheelSmall(dy)
 Map.small.zoom=math.max(.05,math.min(8,Map.small.zoom*1.2^dy))
 return true
end

function Map.draw(game)
 if not Map.isOpen(game) then return end
 local v,w,h=viewport(); local m=game.localMap
 local f,area=Fields[game.fieldId],areaOf(game)
 lg.push('all'); lg.origin()
 lg.setColor(.015,.035,.055,.98); lg.rectangle('fill',0,0,w,h)
 lg.setFont(HUD.font(20)); lg.setColor(HUD.AQUA)
 local name=game.lane and (Fields[game.trip.from].name..' / '..Fields[game.trip.to].name) or f.name
 local planet=systemFrame(game)
 if planet then
  local here=game.space and not game.space.core and 'open space' or Fields[area].name
  lg.print('SYSTEM MAP  /  '..Fields[planet].name..' system  /  '..here,24,22)
 else
 lg.print('LOCAL MAP  /  '..name,24,22)
 end
 lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
 lg.print('M / Esc  close',w-110,30)
 lg.print('Drag to pan   /   Wheel to zoom   /   Home fit region   /   P center on ship',24,h-33)
 lg.print('Live map',w-90,h-33)
 if dev() then lg.print('Debug: right-click map to teleport   /   click an NPC to inspect (F6)   /   N connections   L labels',320,60) end
 lg.setColor(.3,.55,.65,.3); lg.rectangle('line',v.x,v.y,v.w,v.h)
 drawChart(game,v)
 lg.setFont(HUD.font(12))
 local places,far=Map.places(game),Map.farStations(game)
 local px,py=playerPos(game)
 lg.setColor(HUD.AQUA); lg.print('LOCATIONS',w-280,74)
 local function detail(p)
  if m.selected~=p.id then return end
  local distance=math.sqrt((p.x-px)^2+(p.y-py)^2)
  lg.setColor(HUD.DIM)
  lg.printf(p.name..('\nDistance: %.0f world units'):format(distance),w-280,h-130,250)
 end
 for i,p in ipairs(places) do
  local yy=98+(i-1)*38
  if m.selected==p.id then lg.setColor(.1,.2,.25); lg.rectangle('fill',w-288,yy-3,270,36) end
  lg.setColor(colors[p.kind] or HUD.AQUA)
  lg.printf(i..'  '..p.name,w-280,yy,260)
  detail(p)
 end
 for _,p in ipairs(far) do detail(p) end
 lg.setColor(HUD.DIM); lg.print('Nearby: ships / wrecks / cargo',w-280,h-65)
 if dev() then drawDestinationDropdown(game) end
 lg.pop()
end
return Map
