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
   -- (a map built into the planet's is open to the mesh: only its body
   -- and pull band are kept out)
   local r=Fields[id].radius
   if (Fields.merged(id) or Fields.mergedMoon(id)) then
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
 -- the travel graph asks the mesh: two of Earth's stations are one leg
 -- apart, and the plan's time is the mesh's
 local SF=require('src.space_flight')
 local G,L=require('src.travelgraph'),require('src.locations')
 local list=L.stations('earth')
 local a,b=list[1],list[#list]
 local path=assert(G.plan(a,b,0),'no plan between two of Earth\'s stations')
 assert(#path==2,'a plan inside Earth\'s map is not one leg: '..table.concat(path,' '))
 local route=assert(G.route(G.build('earth'),a,b,0,600),'no route between two of Earth\'s stations')
 local want=G.meshTime(a,b,0,600)
 assert(want and math.abs(route.duration-want)<1e-6,'the route\'s time is not the mesh\'s')
 -- inside a map built into its planet's (open to the mesh), the terrain
 -- reads the map's own rock: Saturn's rings, against the ice its map lays
 local rings=0
 if Fields.merged('saturn') then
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
 -- a rebuild after the hideouts change is spread over steps (B-095): the
 -- old mesh serves meanwhile, each step does a slice, and the new mesh
 -- is the one a build all at once gives
 local slices,worst=0,0
 if T.navRebuildSlice>0 then
  local planet='ring'
  local m0=assert(SN.mesh(planet),'no mesh for Providence')
  local was=Fields.hideoutsOf
  Fields.hideoutsOf=function(p) if p==planet then return {'navtest_hideout'} end return was(p) end
  -- (as Fields.setHideouts counts a change: the mesh's version is kept by it)
  Fields.hideoutsVersion=(Fields.hideoutsVersion or 0)+1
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
  Fields.hideoutsVersion=Fields.hideoutsVersion+1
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
 print(('ok  space nav: plans inside a map are one leg timed by the mesh (%.0f s across Earth)'):format(want))
 print(('ok  space nav: terrain reads %d of Saturn\'s rings as its map lays them; each way on its own side; a rebuild spread over %d steps (%.1f ms at most)'):format(rings,slices,worst*1000))
 print(('ok  space nav: terrain matches the laid rock at %d spots in Providence\'s space; every place reaches every other in %d spaces'):format(checked,spaces))
 -- a place inside a body's pull band (Ceres's drill) still has a way to it,
 -- through the band but never through the body; and a leg with no way is
 -- searched once, not every time the ship's place is asked for
 do
  local SF,L=require('src.space_flight'),require('src.locations')
  local from,to='station:belt_1','belt/drill/1'
  local ax,ay=L.position(from,0);local bx,by=L.position(to,0)
  local w=SF.way('belt',ax,ay,bx,by,nil,nil,0)
  assert(w,'no way over the nav mesh to the drill on Ceres')
  local R=Fields.belt.planetR
  for i=2,#w.pts do
   local a,b=w.pts[i-1],w.pts[i]
   for k=0,20 do
    local x,y=a[1]+(b[1]-a[1])*k/20,a[2]+(b[2]-a[2])*k/20
    assert(x*x+y*y>R*R,'the way to the drill on Ceres goes through it')
   end
  end
  local way,n=SF.way,0
  SF.way=function() n=n+1 end
  local r={id='nowhere',area='belt',state='travel',depart=0,arrive=60}
  for _=1,5 do SF.wayOf(r,from,to) end
  local once=n;r.depart=1;SF.wayOf(r,from,to)
  SF.way=way
  assert(once==1 and n==2,'a leg with no way was searched '..once..' times')
 end
end
