-- The system map (src/ui/localmap.lua): at a moon built into its planet's
-- map it lists that moon's places, and every other station of the system
-- is marked too, once each, where a click picks it.
local Fields=require('src.fields')
local L=require('src.locations')
return function()
 local Map=require('src.ui.localmap')
 local g=require('src.game').new({field='jupiter',preview=true})
 g.playerArea=function() return 'ganymede' end
 Map.open(g)
 local here={}
 for _,p in ipairs(Map.places(g)) do here[p.id]=true;assert(L.get(p.id).area=='ganymede','at Ganymede the map lists '..p.id) end
 local far,seen=Map.farStations(g),{}
 for _,p in ipairs(far) do assert(not here[p.id] and not seen[p.id],p.id..' is on the map twice');seen[p.id]=true end
 local n=0
 for _,id in ipairs(Fields.systemBodies('jupiter')) do for _,p in ipairs(L.list(id)) do
  if p.kind=='station' and not p.space then n=n+1;assert(here[p.id] or seen[p.id],p.id..' is missing from the map') end
 end end
 -- close in on one at another moon, and click it
 for _,p in ipairs(far) do if L.get(p.id).area=='io' then
  local m=g.localMap;m.x,m.y,m.zoom=p.x,p.y,64
  local O=require('src.ui.alife_overlay');local pick=O.pick;O.pick=function() end
  local x,y=Map.toScreen(g,p.x,p.y)
  Map.mousepressed(g,x+2,y,1);O.pick=pick
  assert(m.selected==p.id,'a click on '..p.id..' picked '..tostring(m.selected))
  break
 end end
 print(('ok  system map: all %d stations round Jupiter marked, Ganymede\'s listed while you are there'):format(n))
end
