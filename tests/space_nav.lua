-- The system-space nav mesh (src/space_nav.lua): its terrain matches the
-- rock the space really lays, and every place in every space can reach
-- every other without going through a map.
local T=require('src.tuning')
local Fields=require('src.fields')
local SN=require('src.space_nav')
return function()
 local Game=require('src.game')
 -- the terrain against the rock really laid, at points across the belt
 -- (Providence's space): the thick middle, the thinner edge, the halo round
 -- the quarry, and a cleared corridor
 local s=Game.new({field='space_ring',preview=true})
 local qx,qy=Fields.bodyCenter('quarry',s.universe.clock)
 local band=Fields.ringBands('ring')[1]
 local spots={{-60000,4000},{50000,-40000},{-30000,band[2]*0.85},{qx+(Fields.quarry.radius+4000)*0.7,qy-(Fields.quarry.radius+4000)*0.7}}
 local ax,ay,bx,by=Fields.spaceEnds('ring','quarry',s.universe.clock)
 spots[#spots+1]={(ax+bx)/2,(ay+by)/2,lane=true}
 local R=6000
 local checked=0
 for _,p in ipairs(spots) do
  local x,y=p[1],p[2]
  s:updateRing(x,y)
  local area=0
  for _,list in ipairs({s.entities,s.sleepers or {}}) do
   for _,e in ipairs(list) do
    if e.ringIndex and not e.removed and e.radius<=T.rockPaceBigRock then
     local ex,ey=e.body:getPosition()
     if (ex-x)^2+(ey-y)^2<R*R then area=area+math.pi*e.radius^2 end
    end
   end
  end
  local real=area/(math.pi*R*R)
  local want,n=0,0
  for i=-4,4 do for j=-4,4 do
   if i*i+j*j<=16 then local c=SN.terrain('ring',x+i*R/4,y+j*R/4);want,n=want+c,n+1 end
  end end
  want=want/n
  if p.lane then assert(SN.terrain('ring',x,y)==0,'the nav terrain has rock on the quarry chain') end
  assert(real>want*0.7 and real<want*1.4,('nav terrain at %.0f,%.0f says cover %.4f, the space laid %.4f'):format(x,y,want,real))
  if os.getenv('NAVDEBUG') then print(('   spot %.0f,%.0f nav %.4f laid %.4f'):format(x,y,want,real)) end
  checked=checked+1
 end
 -- every space: each place reaches every other, and no edge cuts through a map
 local spaces=0
 for planet in pairs(T.systemSpace) do
  local m=SN.mesh(planet)
  local p=SN.profile({hull='mule'},600)
  local bodies={}
  for _,id in ipairs(Fields.systemBodies(planet,true)) do
   local bx,by=Fields.bodyCenter(id,0)
   -- (a map built into the planet's is open to the mesh, T.navMeshLocal:
   -- only its body and pull band are kept out)
   local r=Fields[id].radius
   if T.navMeshLocal and (Fields.merged(id) or Fields.mergedMoon(id)) then
    local R=Fields[id].planetR or 0
    r=R>0 and R+math.min(T.surfacePullRange,R*.5)+T.navPullClear or 0
   end
   bodies[#bodies+1]={x=bx,y=by,r=r}
  end
  for _,n in ipairs(m.nodes) do
   for _,e in ipairs(n.edges) do
    local dx,dy=e.to.x-n.x,e.to.y-n.y
    for _,b in ipairs(bodies) do
     local t=math.max(0,math.min(1,((b.x-n.x)*dx+(b.y-n.y)*dy)/math.max(1,dx*dx+dy*dy)))
     assert((n.x+dx*t-b.x)^2+(n.y+dy*t-b.y)^2>=b.r*b.r,'a nav edge in '..planet..' runs through a map (or a body)')
    end
   end
  end
  for a in pairs(m.places) do for b in pairs(m.places) do
   if a~=b then assert(SN.route(m,a,b,p),'no nav route in '..planet..' from '..a..' to '..b) end
  end end
  spaces=spaces+1
 end
 -- a leg between two maps starts and ends at the gates the maps' own legs
 -- use (where the buoy chain meets each edge), so a ship leaving one map
 -- isn't drawn jumping round it, or round the next
 local SF=require('src.space_flight')
 local legs=0
 for planet in pairs(T.systemSpace) do
  for _,l in ipairs(Fields.spaceLinks(planet)) do
   for _,pair in ipairs({{l[1],l[2]},{l[2],l[1]}}) do
    local leg=assert(SF.leg(planet,pair[1],pair[2],SN.profile({hull='mule'},600)),'no nav leg '..pair[1]..' to '..pair[2])
    for _,c in ipairs({1000,50000}) do
     local ax,ay,bx,by=Fields.spaceEnds(pair[1],pair[2],c)
     local x0,y0=SF.point(planet,leg,0,c);local x1,y1=SF.point(planet,leg,1,c)
     -- (and the map's own departure point is that gate, at any clock)
     local gate=require('src.locations').byId[pair[1]..'/to_'..pair[2]]
     if gate then
      local gx,gy=require('src.locations').position(gate.id,c);local cx,cy=Fields.frameOffset(pair[1],c)
      assert((gx+cx-ax)^2+(gy+cy-ay)^2<100^2,('%s\'s departure to %s is %.0f px from where its leg leaves, at clock %d'):format(pair[1],pair[2],math.sqrt((gx+cx-ax)^2+(gy+cy-ay)^2),c))
     end
     assert((x0-ax)^2+(y0-ay)^2<100^2 and (x1-bx)^2+(y1-by)^2<100^2,'nav leg '..pair[1]..' to '..pair[2]..' doesn\'t start and end at the gates')
    end
    legs=legs+1
   end
  end
 end
 -- inside a map built into its planet's (open to the mesh), the terrain
 -- reads the map's own rock: Saturn's rings, against the ice its map lays
 local rings=0
 if T.navMeshLocal and Fields.merged('saturn') then
  local g=Game.new({field='saturn',preview=true})
  -- (over the whole of each wide ring, away from its edges: one spot in
  -- a thin ring holds too few pieces to say)
  local pad=2000
  for _,band in ipairs(Fields.saturn.rockBands) do
   local d=(band[1]+band[2])/2
   local r1,r2=band[1]+pad,band[2]-pad
   if r2-r1>8000 and band[3]>0 then
    local area=0
    for _,list in ipairs({g.entities,g.sleepers or {}}) do
     for _,e in ipairs(list) do
      if e.kind=='asteroid' and not e.removed and e.radius<=T.rockPaceBigRock then
       local ex,ey
       if list==g.entities then ex,ey=e.body:getPosition() else ex,ey=g:sleeperPos(e) end
       local q=ex*ex+ey*ey
       if q>=r1*r1 and q<r2*r2 and g:areaAt(ex,ey)=='saturn' then area=area+math.pi*e.radius^2 end
      end
     end
    end
    local real=area/(math.pi*(r2*r2-r1*r1))
    local want=SN.terrain('saturn',0,-d)
    if os.getenv('NAVDEBUG') then print(('   saturn ring at %.0f: nav %.4f laid %.4f'):format(d,want,real)) end
    assert(want>0,'the nav terrain reads no rock in Saturn\'s rings')
    assert(real>want*0.6 and real<want*1.6,('nav terrain in Saturn\'s ring at %.0f says cover %.4f, the map laid %.4f'):format(d,want,real))
    rings=rings+1
   end
  end
 end
 -- a record's leg across a space is kept on it: the mesh rebuilt under it
 -- (a hideout come or gone) doesn't move it
 local link=Fields.spaceLinks('jupiter')[1] or Fields.spaceLinks('ring')[1]
 if link then
  local planet=Fields.spaceLinks('jupiter')[1] and 'jupiter' or 'ring'
  local r={id='npc/navkeep',state='transit',speed=600,ship={hull='mule'},transit={space=planet,from=link[1],to=link[2]}}
  local kept=assert(SF.of(r),'no nav leg for a record on '..link[1]..' to '..link[2])
  SN.drop(planet)
  assert(SF.of(r)==kept,'a record\'s nav leg changed when its mesh was rebuilt')
  assert(r.transit.navLeg==kept and kept.pts~=SF.leg(planet,link[1],link[2],SF.profile(r)).pts,'a record\'s nav leg is shared with the cache')
 end
 -- a rebuild after the hideouts change is spread over steps (B-095): the
 -- old mesh serves meanwhile, each step does a slice, and the new mesh
 -- is the one a build all at once gives
 local slices,worst=0,0
 if T.navRebuildSlice>0 then
  local planet='ring'
  local m0=assert(SN.mesh(planet),'no mesh for Providence')
  local was=Fields.hideoutsOf
  Fields.hideoutsOf=function(p) if p==planet then return {'navtest_hideout'} end return was(p) end
  local ok,err=pcall(function()
   assert(SN.mesh(planet)==m0 and SN.rebuilding(planet),'a hideout change rebuilt the mesh in one go')
   while SN.rebuilding(planet) do
    local t=os.clock();SN.step();worst=math.max(worst,os.clock()-t)
    slices=slices+1
    assert(slices<20000,'a mesh rebuild never finished')
   end
   local m1=SN.mesh(planet)
   assert(m1~=m0 and m1.version=='navtest_hideout','the rebuilt mesh never took the old one\'s place')
   -- the same hideouts built all at once give the same mesh
   SN.drop(planet)
   local slice=T.navRebuildSlice
   T.navRebuildSlice=0
   local m2=SN.mesh(planet)
   T.navRebuildSlice=slice
   assert(#m1.nodes==#m2.nodes,('the spread rebuild has %d nodes, the one at once %d'):format(#m1.nodes,#m2.nodes))
  end)
  Fields.hideoutsOf=was
  SN.drop(planet)
  assert(ok,err)
  assert(slices>1,'the rebuild ran in one step')
 end
 -- ships going opposite ways along one way keep to opposite sides of it
 do
  local way={pts={{0,0},{10000,0}},at={0,1},time=10}
  local r={id='npc/side'}
  local _,y1=SF.sampleWay('jupiter',way,r,.5,0)
  local back={pts={{10000,0},{0,0}},at={0,1},time=10}
  local _,y2=SF.sampleWay('jupiter',back,r,.5,0)
  assert(y1*y2<0,'two ways along one line on the same side')
  local _,y0=SF.sampleWay('jupiter',way,r,0,0)
  assert(math.abs(y0)<1,'a way\'s side doesn\'t come in to its stop')
 end
 print(('ok  space nav: %d legs between maps start and end at their gates'):format(legs))
 print(('ok  space nav: terrain reads %d of Saturn\'s rings as its map lays them; legs kept on the record; each way on its own side; a rebuild spread over %d steps (%.1f ms at most)'):format(rings,slices,worst*1000))
 print(('ok  space nav: terrain matches the laid rock at %d spots in Providence\'s space; every place reaches every other in %d spaces'):format(checked,spaces))
end
