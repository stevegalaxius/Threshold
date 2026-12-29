local Live=require('src.live_ships')
-- A-Life debug overlay for the local map (M), shared with the F6 suite.
-- One selection: pick an NPC in F6 or click it on the map, and both follow.
local L=require('src.locations')
local Graph=require('src.travelgraph')
local Trace=require('src.alife_trace')
local Fields=require('src.fields')
local O={state={selected=nil,overlay=false,labels='all'}}
local lg=love.graphics

function O.select(id,game) O.state.selected=id;if id and game and game.localMap then game.localMap.selected=nil end end
function O.selected() return O.state.selected end
function O.toggleOverlay() O.state.overlay=not O.state.overlay end
local LABELS={'all','problems','selected'}
function O.cycleLabels()
 for i,m in ipairs(LABELS) do if m==O.state.labels then O.state.labels=LABELS[i%#LABELS+1];return end end
 O.state.labels='selected'
end

-- One colour per kind of trouble, so problems stand out at a glance.
function O.color(game,r,e)
 if r.fuelStatus=='stranded' then return {1,.3,.3} end
 if r.encounter or e and (e.combatTarget or e.aggressor) then return {1,.6,.2} end
 if e and (e.asked or e.request) or r.distress then return {1,.4,.9} end
 if r.service then return {1,.9,.3} end
 if r.fuelStatus=='low' or r.fuelStatus=='empty' then return {1,.75,.5} end
 if e then return {.4,1,.5} end
 return {.75,.82,.88}
end
local function problem(game,r,e)
 return r.fuelStatus=='stranded' or r.fuelStatus=='empty' or r.encounter or r.service or r.distress or e and (e.asked or e.request)
end

-- Where a live ship is steering right now: the stop its own route is on
-- (which can be a stop ahead of the saved record between captures), and
-- the point it is actually aiming at.
local function heading(r,e)
 local aim=e and not e.dockState and e.navAim
 if aim and e.route and e.route[e.routeIndex or 1] and e.route[e.routeIndex or 1].locationId~=aim.stop then aim=nil end
 local index=e and e.route and e.routeIndex or r.index
 local stop=e and e.route and e.route[index] and e.route[index].locationId or r.route and r.route[r.index]
 return stop,index,aim
end
O.heading=heading
local function stopName(id)
 local place=id and L.byId[id]
 return place and (place.name or id) or tostring(id)
end

-- On a system map (src/ui/localmap.lua), where an area's own coordinates
-- sit in the frame of the map you're in; nil for an area outside it.
local function areaOffset(game,area,clock)
 local planet,sx,sy=require('src.ui.localmap').systemFrame(game)
 if not planet or not area or not Fields[area] or Fields.systemOf(area)~=planet then return end
 local cx,cy=Fields.frameOffset(area,clock)
 return cx+sx,cy+sy
end
O.areaOffset=areaOffset

-- Every NPC that is in this map right now: {id,r,e,x,y} in world units. On
-- a system map, every NPC in the system: in each moon's map at its place,
-- and out on the buoy chains between them.
function O.npcs(game)
 local out,clock=game.universe and game.universe.npcs and {} ,game.universe.clock
 if not out then return {} end
 local A=require('src.alife')
 local planet,sx,sy=require('src.ui.localmap').systemFrame(game)
 -- (a ship can be live in a side scene beside us instead: a cycler's
 -- map from out in the space, or the space from aboard. Draw it where it
 -- is there, not a second dot where its record says)
 local function live(e) return e and not (e.dead or e.removed or not e.body or e.body:isDestroyed()) and e or nil end
 local find=Live.finder(game)
 for id,r in pairs(game.universe.npcs) do
  if r.state~='dead' and r.state~='escaped' then
   local e,_,ox,oy=find(id)
   e=live(e)
   local x,y
   if e then x,y=e.body:getPosition();x,y=x+ox,y+oy
   elseif game.lane then local p=A.laneSample(game,r,clock);if p then x,y=p.x,p.y end
   elseif require('src.fields').holds(game,r.area) and r.state~='transit' then x,y=A.point(r,clock)
   elseif planet and r.state=='transit' then
    local p
    -- (on a cycler leg here: flying, waiting, or aboard a passing hull)
    if r.transit and r.transit.kind=='cycler' then
     p=require('src.npc_cycler').point(r,clock)
     if p and p.planet~=planet then p=nil end
    end
    if p then x,y=p.x+sx,p.y+sy end
   elseif planet and r.area then
    local ox,oy=areaOffset(game,r.area,clock)
    if ox then x,y=A.point(r,clock);if x then x,y=x+ox,y+oy end end
   end
   if x then out[#out+1]={id=id,r=r,e=e,x=x,y=y} end
  end
 end
 return out
end

-- The NPC under a screen point, if any.
function O.pick(game,toScreen,sx,sy,radius)
 local best,bd=nil,(radius or 10)^2
 for _,n in ipairs(O.npcs(game)) do
  local x,y=toScreen(game,n.x,n.y);local d=(x-sx)^2+(y-sy)^2
  if d<bd then best,bd=n.id,d end
 end
 return best
end

-- Draw in screen space. toScreen(game,x,y) maps world to screen.
function O.draw(game,toScreen,font)
 local st,clock=O.state,game.universe.clock
 lg.push('all')
 -- screen space: the world pass leaves its zoom-scaled line width behind
 lg.setLineWidth(1)
 -- simulation connections
 -- (a map open to the system nav mesh: its ships plan on the mesh, drawn below, with its stations, buoys and gates as places on
 -- it; the old per-map travel graph isn't drawn over it)
 local onMesh=st.overlay and not game.lane and require('src.space_flight').meshPlanet(game.fieldId)
 local view=st.overlay and not game.lane and not onMesh and Graph.build(game.fieldId)
 if view then
  -- authored links only (gates, drivers, ladders): ordinary nodes fly by
  -- line of sight and would fill the map with lines
  lg.setColor(.2,.6,.8,.35)
  for _,edge in ipairs(view.edges) do
   local pts={}
   for i=0,24 do local x,y=toScreen(game,Graph.point(view,edge,i/24,clock));pts[#pts+1]=x;pts[#pts+1]=y end
   lg.line(pts)
  end
  lg.setColor(.5,.85,1,.8)
  for _,id in ipairs(view.order) do local x,y=toScreen(game,Graph.position(view,id,clock));lg.circle('line',x,y,3) end
 end
 -- the system space's nav mesh (src/space_nav.lua): edges shaded by the
 -- rock they cross, open blue to thick-belt red; places as rings
 local planet,fx,fy=require('src.ui.localmap').systemFrame(game)
 if st.overlay and planet and (game.space or game.localMap) then
  local SN=require('src.space_nav')
  local m=SN.mesh(planet)
  if m then
   local W,H=lg.getDimensions()
   local seen={}
   for _,n in ipairs(m.nodes) do
    local ax,ay=SN.toSpace(planet,n.x,n.y,clock)
    ax,ay=toScreen(game,ax+fx,ay+fy)
    n.sx,n.sy=ax,ay
   end
   for _,n in ipairs(m.nodes) do
    if n.sx>-50 and n.sx<W+50 and n.sy>-50 and n.sy<H+50 then
     for _,e in ipairs(n.edges) do
      if not seen[e.cost] then
       seen[e.cost]=true
       local c=0
       for _,v in ipairs(e.cover) do c=math.max(c,v) end
       local k=math.min(1,c/.025)
       lg.setColor(.3+.7*k,.6-.3*k,1-.8*k,.18+.3*k)
       lg.line(n.sx,n.sy,e.to.sx,e.to.sy)
      end
     end
     -- (a map open to the mesh is a place by its outer ring, not drawn:
     -- its stations and gates are, below)
     if n.place and not (m.open and m.open[n.place]) then lg.setColor(1,.9,.4,.9);lg.circle('line',n.sx,n.sy,4) end
    end
   end
   -- this map's places on the mesh: its stations, buoys and gates (and
   -- its moons'), as places like the mesh's own
   if onMesh then
    lg.setColor(1,.9,.4,.9)
    local function mark(area)
     for _,place in ipairs(L.list(area)) do
      local x,y=toScreen(game,L.position(place.id,clock))
      lg.circle('line',x,y,place.kind=='station' and 6 or 4)
     end
    end
    mark(game.fieldId)
    for id in pairs(game.regions or {}) do mark(id) end
   end
  end
 end
 local list=O.npcs(game);local sel
 local W,H=lg.getDimensions()
 for _,n in ipairs(list) do
  local x,y=toScreen(game,n.x,n.y)
  -- (off screen, only the line to where it's steering can show: working out
  -- and printing every label in the system was most of the overlay's time;
  -- a label runs on to the right of its ship)
  if n.id~=st.selected and (x<-700 or x>W+10 or y<-20 or y>H+20) then
   local aim=n.e and st.overlay and (st.labels=='all' or st.labels=='problems' and problem(game,n.r,n.e)) and select(3,heading(n.r,n.e))
   if aim then local ax,ay=toScreen(game,aim.x,aim.y);lg.setColor(.3,.9,1,.35);lg.line(x,y,ax,ay) end
   goto continue
  end
  local c=O.color(game,n.r,n.e)
  lg.setColor(c);lg.circle(n.e and 'fill' or 'line',x,y,n.e and 3 or 3.5)
  if n.id==st.selected then sel={n=n,x=x,y=y} end
  local label=st.overlay and (st.labels=='all' or st.labels=='problems' and problem(game,n.r,n.e))
  if label and n.id~=st.selected then
   if font then lg.setFont(font) end
   -- the old N overlay's readout: who, what's driving it, what it's doing
   lg.setColor(c[1],c[2],c[3],.85);lg.print(n.id..' '..(n.r.label or '')..'  '..Trace.controller(game,n.r,n.e),x+6,y-6)
   local status=require('src.reactor_fuel').activity(n.r)
   status=require('src.queue').label(n.r,clock,game) or status
   local stop=heading(n.r,n.e)
   if stop and n.r.state~='docked' then status=(status and status..'  ' or '')..'-> '..stopName(stop) end
   if status then lg.setColor(c[1],c[2],c[3],.6);lg.print(status,x+6,y+7) end
   local _,_,aim=heading(n.r,n.e)
   if aim then local ax,ay=toScreen(game,aim.x,aim.y);lg.setColor(.3,.9,1,.35);lg.line(x,y,ax,ay) end
  end
  ::continue::
 end
 if sel then
  local n,r,e=sel.n,sel.n.r,sel.n.e
  -- the rest of its route through this map, drawn as it will fly it (round
  -- the planet, leg by leg), from the leg under way to the last stop
  -- On a system map it carries on through the other maps and along the
  -- buoy chains between them.
  local system=require('src.ui.localmap').systemFrame(game)
  local area=r.area or (r.state=='transit' and r.transit and r.transit.to)
  if r.route and not game.lane and (r.state=='travel' or r.state=='idle' or r.state=='docked' or system and r.state=='transit') then
   local pts={sel.x,sel.y}
   local _,live,aim=heading(r,e)
   local first=(r.state=='travel' or r.state=='transit') and (live or r.index) or #r.route+1
   for i=first,#r.route do
    local from,to=r.route[i-1] or r.route[i],r.route[i]
    local a,b=L.byId[from],L.byId[to]
    if not (a and b) then break end
    local start=0
    if i==first and (r.state=='travel' or r.state=='transit') and not e then
     start=math.max(0,math.min(1,(clock-(r.depart or clock))/math.max(.01,(r.arrive or clock)-(r.depart or clock))))
    end
    if a.area~=b.area and not Fields.oneMap(a.area,b.area) then
     -- a crossing: along its chain, or nowhere to draw (a lane, a driver)
     local planet,sx,sy=require('src.ui.localmap').systemFrame(game)
     if not planet or not Fields.spaceLinked(a.area,b.area) then break end
     local ax,ay,bx,by=Fields.spaceEnds(a.area,b.area,clock)
     local x,y=toScreen(game,bx+sx,by+sy);pts[#pts+1]=x;pts[#pts+1]=y
    else
     local ox,oy=0,0
     if not require('src.fields').holds(game,a.area) then
      ox,oy=areaOffset(game,a.area,clock)
      if not ox then break end
     end
     local g=Graph.build(a.area)
     if not (g.nodes[from] and g.nodes[to]) then break end
     local edge={from=from,to=to}
     local origin=i==first and require('src.alife').arrivalLeg(r,edge)
     if i==first and r.state=='travel' and e then
      -- the nearest point of the drawn leg to the ship. Graph.project goes by
      -- radius on a gate's or driver's leg, and a ship swinging wide of that
      -- line came out at 0: the line jumped back to the gate it had left and
      -- redrew the whole leg behind it
      local bd
      for k=0,32 do
       local x,y=Graph.point(g,edge,k/32,clock,origin);local d=(x+ox-n.x)^2+(y+oy-n.y)^2
       if not bd or d<bd then bd,start=d,k/32 end
      end
     end
     for k=1,16 do
      local x,y=Graph.point(g,edge,start+(1-start)*k/16,clock,origin)
      x,y=toScreen(game,x+ox,y+oy);pts[#pts+1]=x;pts[#pts+1]=y
     end
    end
   end
   if #pts>=4 then lg.setColor(1,.85,.4,.6);lg.line(pts) end
   -- and where the ship is actually steering this moment (detours, the
   -- runway, the arc round the planet), in cyan
   if aim and e then
    local ax,ay=toScreen(game,aim.x,aim.y)
    lg.setColor(.3,.9,1,.9);lg.line(sel.x,sel.y,ax,ay);lg.circle('line',ax,ay,4)
   end
   local last=r.route[#r.route]
   local place=L.byId[last]
   local ox,oy
   if place and require('src.fields').holds(game,place.area) then ox,oy=0,0 elseif place then ox,oy=areaOffset(game,place.area,clock) end
   if ox then
    local x,y=L.position(last,clock);x,y=toScreen(game,x+ox,y+oy);lg.setColor(1,.85,.4,.8);lg.circle('line',x,y,6)
   end
  end
  -- its place in line at a driver or a dock
  if require('src.queue').waiting(r,clock,game) then
   local Q=require('src.queue')
   local index=e and e.route and (e.routeIndex or 1) or r.index
   local hx,hy=toScreen(game,Q.holdPoint(r,clock,index,Q.place(r,clock,game)))
   lg.setColor(1,.5,.2,.9);lg.rectangle('line',hx-5,hy-5,10,10)
  end
  -- who it is dealing with
  local req=e and (e.asked or e.request)
  local other=req and (req.asker==e and req.giver or req.asker)
  if other and other.body and not other.body:isDestroyed() then
   local ox,oy=toScreen(game,other.body:getPosition())
   lg.setColor(1,.4,.9,.8);lg.line(sel.x,sel.y,ox,oy)
  end
  lg.setColor(1,.85,.4);lg.circle('line',sel.x,sel.y,10)
  if font then lg.setFont(font) end
  lg.print(n.id..'  '..(r.label or '')..'  '..Trace.controller(game,r,e),sel.x+14,sel.y-8)
  local status=require('src.reactor_fuel').activity(r)
  status=require('src.queue').label(r,clock,game) or status
  local stop=heading(r,e)
  if stop and r.state~='docked' then status=(status and status..'  ' or '')..'-> '..stopName(stop) end
  if status then lg.setColor(1,.85,.4,.8);lg.print(status,sel.x+14,sel.y+6) end
 end
 lg.pop()
end
return O
