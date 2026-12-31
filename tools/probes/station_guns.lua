-- love . --probe station_guns: every station's guns (src/station_arms.lua):
-- its design, hardpoints, guns mounted and their damage per second, sorted
-- by firepower, to check that no station is far out of line.
return function(game)
 local L,Arms=require('src.locations'),require('src.station_arms')
 local rows={}
 for id,p in pairs(L.byId) do
  if p.kind=='station' and not p.accessOf then
   local ok,def=pcall(L.stationDefinition,id)
   local guns=Arms.of(id);local kinds={}
   for _,g in ipairs(guns) do kinds[g.module]=(kinds[g.module] or 0)+1 end
   local k={};for m,n in pairs(kinds) do k[#k+1]=n..' '..m end;table.sort(k)
   rows[#rows+1]={id=id,name=p.name or id,role=p.role or '?',size=p.size or '?',layout=ok and def and def.id or p.layout or '?',
    points=ok and def and def.turrets and #def.turrets or 0,n=#guns,dps=Arms.dps(id),kinds=table.concat(k,', ')}
  end
 end
 table.sort(rows,function(a,b) return a.dps>b.dps end)
 for _,r in ipairs(rows) do
  print(string.format('%6.0f dps  %2d/%2d  %-28s %-24s %-12s %-6s %s',r.dps,r.n,r.points,r.name:sub(1,28),r.layout:sub(1,24),r.role,r.size,r.kinds))
 end
end
