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
   local bx,by=Fields.bodyCenter(id,0);bodies[#bodies+1]={x=bx,y=by,r=Fields[id].radius}
  end
  for _,n in ipairs(m.nodes) do
   for _,e in ipairs(n.edges) do
    local dx,dy=e.to.x-n.x,e.to.y-n.y
    for _,b in ipairs(bodies) do
     local t=math.max(0,math.min(1,((b.x-n.x)*dx+(b.y-n.y)*dy)/math.max(1,dx*dx+dy*dy)))
     assert((n.x+dx*t-b.x)^2+(n.y+dy*t-b.y)^2>=b.r*b.r,'a nav edge in '..planet..' runs through a map')
    end
   end
  end
  for a in pairs(m.places) do for b in pairs(m.places) do
   if a~=b then assert(SN.route(m,a,b,p),'no nav route in '..planet..' from '..a..' to '..b) end
  end end
  spaces=spaces+1
 end
 print(('ok  space nav: terrain matches the laid rock at %d spots in Providence\'s space; every place reaches every other in %d spaces'):format(checked,spaces))
end
