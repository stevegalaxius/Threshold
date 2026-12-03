-- The Cyclers tab (docked): the departures board (src/cyclers.lua,
-- docs/world/cyclers.md). At a station in a planet's system, the next
-- departures from that planet on every loop that calls there, where each
-- goes next and when it gets in. Aboard a cycler, the stops ahead.
local Cyclers=require('src.cyclers')
local Fields=require('src.fields')
local L=require('src.locations')
local HUD,Station=require('src.hud'),require('src.ui.station')
local lg=love.graphics
local View={}

local function station(game)
 local p=game.player;local st=game.state=='docked' and p and p.dockState and p.dockState.station
 local place=st and st.locationId and L.byId[st.locationId]
 return place
end
-- The planet whose departures this station shows, or the hull it's aboard.
function View.where(game)
 local place=station(game)
 if not place then return nil end
 local cl,h=Cyclers.hullOf(place.area)
 if cl then return nil,cl,h end
 local planet=Fields.systemOf(place.area)
 if planet and #Cyclers.stopsAt(planet)>0 then return planet end
end
function View.offered(game)
 local planet,cl=View.where(game)
 return planet~=nil or cl~=nil
end

local function clock(t)
 t=math.max(0,t)
 if t>=3600 then return ('%dh %02dm'):format(math.floor(t/3600),math.floor(t%3600/60)) end
 return ('%d:%02d'):format(math.floor(t/60),math.floor(t%60))
end
local function name(planet) return Fields[planet] and Fields[planet].name or planet end

function View.draw(game)
 local x,y,w,h=Station.body()
 Station.panel(x,y,w,h)
 local now=game.universe.clock
 local planet,cl,hull=View.where(game)
 lg.setFont(HUD.font(14))
 if cl then
  -- aboard: where this hull is going, stop by stop, round the loop once
  local st=Cyclers.state(cl,hull,now)
  lg.setColor(HUD.AQUA)
  lg.print(('%s, round the %s'):format(Fields[cl.fieldIds[hull]].name,cl.def.name),x+16,y+12)
  lg.setFont(HUD.font(12))
  local i,s
  if st.phase=='pass' then
   lg.setColor(HUD.INK)
   lg.print(('Passing %s: leaves in %s'):format(name(st.planet),clock(st.depart-now)),x+16,y+40)
   i,s=st.stop,st.slot
  else
   lg.setColor(HUD.INK)
   lg.print(('Riding to %s: in at %s'):format(name(cl.stops[st.to]),clock(st.arrive-now)),x+16,y+40)
   i,s=st.from,st.slot
  end
  local row=y+70
  for k=1,cl.n do
   local to=(i+k-1)%cl.n+1
   if to==i then break end
   local arrive=Cyclers.arrival(cl,hull,s,to)
   if arrive>now then
    lg.setColor(HUD.DIM);lg.print(name(cl.stops[to]),x+16,row)
    lg.setColor(HUD.INK);lg.print('in '..clock(arrive-now),x+220,row)
    row=row+20
   end
  end
  return
 end
 if not planet then return end
 lg.setColor(HUD.AQUA)
 lg.print(('Cycler departures from %s'):format(name(planet)),x+16,y+12)
 lg.setFont(HUD.font(12))
 local cols={x+16,x+300,x+400,x+540,x+650}
 local row=y+42
 lg.setColor(HUD.DIM)
 for c,label in ipairs({'Loop','Leaves in','Next stop','Gets in','Then'}) do lg.print(label,cols[c],row) end
 row=row+22
 -- the next three departures on each loop, soonest first
 local list={}
 for _,at in ipairs(Cyclers.stopsAt(planet)) do
  local t=now
  for _=1,3 do
   local depart,h,s=Cyclers.nextDeparture(at.loop,at.index,t)
   if not depart then break end
   list[#list+1]={loop=at.loop,index=at.index,hull=h,slot=s,depart=depart}
   t=depart+1
  end
 end
 table.sort(list,function(a,b) return a.depart<b.depart end)
 for _,d in ipairs(list) do
  if row>y+h-24 then break end
  local c=d.loop
  local nextI=d.index%c.n+1
  local arrive=Cyclers.arrival(c,d.hull,d.slot,nextI)
  local after={}
  for k=2,c.n-1 do after[#after+1]=name(c.stops[(d.index+k-1)%c.n+1]) end
  -- (a hull already in the space can be caught now)
  local st=Cyclers.state(c,d.hull,now)
  local inSpace=st.phase=='pass' and st.stop==d.index
  lg.setColor(inSpace and {1,.8,.45} or HUD.INK)
  lg.print(Fields[c.fieldIds[d.hull]].name..(inSpace and '  (in the space now)' or ''),cols[1],row)
  lg.setColor(HUD.INK)
  lg.print(clock(d.depart-now),cols[2],row)
  lg.print(name(c.stops[nextI]),cols[3],row)
  lg.print(clock(arrive-now),cols[4],row)
  lg.setColor(HUD.DIM)
  lg.print(table.concat(after,', '),cols[5],row)
  row=row+20
 end
end

return View
