-- Offline docking room: how many ships of a hull a station can actually
-- take (its berths that are big enough, plus its interior hangar if the
-- hull fits the doorway), and whether one more can dock now. Offline
-- records used to dock wherever their job sent them, however many: a
-- station that can take one freighter was "docked" by five, and on waking
-- they had nowhere to go but the dock entrance, inside each other.
local L,T,data=require('src.locations'),require('src.tuning'),require('src.data')
local R={}
local cache={}

local function dimensions(hull)
 local x1,y1,x2,y2=0,0,0,0
 for i=1,#hull.shape,2 do
  x1,y1=math.min(x1,hull.shape[i]),math.min(y1,hull.shape[i+1])
  x2,y2=math.max(x2,hull.shape[i]),math.max(y2,hull.shape[i+1])
 end
 return x2-x1,y2-y1
end

-- Ships of `hullId` station `id` can hold at once.
function R.capacity(id,hullId)
 local key=id..'|'..tostring(hullId)
 if cache[key] then return cache[key] end
 local hull=data.hulls[hullId]
 local ok,def=pcall(L.stationDefinition,id)
 if not hull or not ok or not def then cache[key]=math.huge;return math.huge end
 local length,width=dimensions(hull)
 local n=0
 for _,b in ipairs(def.berths or {}) do
  local bl=b.maxLength or b.size*T.berthShipScale*2
  local bw=b.maxWidth or b.size*T.berthShipScale*1.1
  if length<=bl and width<=bw then n=n+1 end
 end
 local doorway=false
 for _,d in ipairs(def.docks or {def.dock}) do if d and width/2+10<=(d.hw or 0) then doorway=true end end
 if doorway then
  local Game=require('src.game')
  local w,h=Game.hangarFootprint(hullId,false)
  local hw,hh=(def.hangar and def.hangar.w) or T.hangarW,(def.hangar and def.hangar.h) or T.hangarH
  local fit=math.max(math.floor(hw/w)*math.floor(hh/h),math.floor(hw/h)*math.floor(hh/w))
  n=n+math.max(0,fit)
 end
 cache[key]=n
 return n
end

-- Records docked at station `id` now (other than `except`), by hull.
local function docked(u,id,except)
 local key=id;local byHull={};local total=0
 for _,o in pairs(u.npcs or {}) do
  if o~=except and o.state=='docked' then
   local at=o.node or (o.route and o.route[o.index])
   if at and L.byId[at] and at==key then
    local h=o.ship and o.ship.hull or '?'
    byHull[h]=(byHull[h] or 0)+1;total=total+1
   end
  end
 end
 return total,byHull
end

-- Can record r dock at station `id` now? Each docked ship takes its share
-- of the station: one place out of as many as there are for its hull, so a
-- freighter at a station that holds seven of them takes a seventh. r docks
-- if its own share still fits. (Counting every ship as one place out of
-- the smallest hull's count let a mix of big hulls in up to that count:
-- at Ceres Dock (Ceres), seventeen places by the smallest hull, when a
-- dozen mid-size ships already filled every berth and the hangar, and the
-- rest woke with nowhere to go.)
function R.room(u,r,id)
 if not (u and r and r.ship and r.ship.hull) then return true end
 local _,byHull=docked(u,id,r)
 local mine=R.capacity(id,r.ship.hull)
 if mine==math.huge then return true end
 if mine<1 then return false end
 -- (the player's parked ships, spares and the dealer's lot take room too)
 local rec=u.stations and u.stations[id]
 local function count(list) for _,s in ipairs(list or {}) do if s.hull then byHull[s.hull]=(byHull[s.hull] or 0)+1 end end end
 count(rec and rec.hangar);count(rec and rec.tenants)
 count(u.dealers and u.dealers[id] and u.dealers[id].lots)
 local used=0
 for h,n in pairs(byHull) do
  local c=R.capacity(id,h)
  if c~=math.huge then used=used+n/math.max(1,c) end
 end
 return used+1/mine<=1+1e-9
end
-- How full station `id` is: ships there now (docked records, the
-- player's parked ships, NPC-owned spares, the dealer's lot) against the
-- places it has, counted for the smallest hull among them (as R.room
-- does). Returns used, places (places nil when the station is unbounded).
function R.occupancy(u,id)
 local total,byHull=docked(u,id)
 local rec=u.stations and u.stations[id]
 local function count(list) for _,s in ipairs(list or {}) do if s.hull then byHull[s.hull]=(byHull[s.hull] or 0)+1;total=total+1 end end end
 count(rec and rec.hangar);count(rec and rec.tenants)
 count(u.dealers and u.dealers[id] and u.dealers[id].lots)
 local places
 for h in pairs(byHull) do
  local c=R.capacity(id,h)
  if c==math.huge then return total,nil end
  places=math.max(places or 0,c)
 end
 return total,places
end
-- How far out from a station's middle its berths and docks reach.
local reach={}
local function stationReach(id)
 if reach[id] then return reach[id] end
 local ok,def=pcall(L.stationDefinition,id)
 local d=def and def.radius or 0
 if ok and def then
  for _,b in ipairs(def.berths or {}) do d=math.max(d,math.sqrt(b.x*b.x+b.y*b.y)) end
  for _,k in ipairs(def.docks or {def.dock}) do if k then d=math.max(d,math.abs(k.x2 or 0)+math.abs(k.xc or 0)) end end
 end
 reach[id]=d
 return d
end
-- A ship with no place at station `id` waits outside it: its own spot on a
-- ring clear of the station, on the side away from the planet. It used to
-- wait at the station's middle, so on waking it came up inside the hull,
-- and a crowd of them (MACK Industrial Works, Ceres) smashed each other up.
function R.holdOutside(u,r,id,clock)
 local n=0
 for _,o in pairs(u and u.npcs or {}) do
  if o~=r and o.waitingBerth==id and o.state=='idle' then n=n+1 end
 end
 -- (bearings round its own body: a merged moon's sits off its map's middle)
 local x,y=L.localPosition(id,clock)
 local base=math.atan2(y,x)
 local ring=math.floor(n/10)
 local k=n%10
 local a=base+(k%2==0 and 1 or -1)*math.ceil(k/2)*.3
 local d=stationReach(id)+T.queueStart*.5+ring*T.queueGap
 r.offset={x=math.cos(a)*d,y=math.sin(a)*d,progress=1}
 r.waitingBerth=id
end
-- The berth (index into the station's berths) record r takes docking at
-- station `id` offline, or nil when it goes in the hangar, as a woken ship
-- does (Game:dockInstantly: the hangar if it fits the doorway, else the
-- first free berth it fits). Offline the docked ship used to be drawn at
-- the station's middle and only found its berth on waking, a jump across
-- the station, so it takes its berth now and is drawn there (R.berthPoint).
function R.offlineBerth(u,r,id)
 local hull=r.ship and data.hulls[r.ship.hull]
 local ok,def=pcall(L.stationDefinition,id)
 if not hull or not ok or not def or not def.berths or #def.berths==0 then return nil end
 local length,width=dimensions(hull)
 local doorway=false
 for _,d in ipairs(def.docks or {def.dock}) do if d and width/2+10<=(d.hw or 0) then doorway=true end end
 local outside=require('src.game').ridesOutside(id,r.ship.hull)
 local taken,inHangar={},0
 for _,o in pairs(u and u.npcs or {}) do
  if o~=r and o.state=='docked' and o.node==id then
   if o.dockBerth then taken[o.dockBerth]=true else inHangar=inHangar+1 end
  end
 end
 -- (the hangar while it has room, as on waking: its room is the station's
 -- places for this hull less its berths)
 local function berth()
  for i,b in ipairs(def.berths) do
   local bl=b.maxLength or b.size*T.berthShipScale*2
   local bw=b.maxWidth or b.size*T.berthShipScale*1.1
   if not taken[i] and length<=bl and width<=bw then return i end
  end
 end
 -- (a big ship aboard a cycler: a berth first, as on waking)
 if outside then return berth() end
 if doorway then
  local berths=0
  for _,b in ipairs(def.berths) do
   if length<=(b.maxLength or b.size*T.berthShipScale*2) and width<=(b.maxWidth or b.size*T.berthShipScale*1.1) then berths=berths+1 end
  end
  if inHangar<R.capacity(id,r.ship.hull)-berths then return nil end
 end
 return berth()
end
-- Where a record docked offline at station `id` is: at berth i, or with
-- no berth in the hangar, which a woken ship is put in at the middle of the
-- station's dock (Game:dockInstantly).
function R.berthPoint(id,i,clock)
 local ok,def=pcall(L.stationDefinition,id)
 local x,y=L.position(id,clock)
 if not ok or not def then return x,y end
 local lx,ly
 local b=i and def.berths and def.berths[i]
 if b then lx,ly=b.x,b.y
 else
  local d=(def.docks and def.docks[1]) or def.dock
  if not d then return x,y end
  local da=d.a or 0
  local rx,ry=(d.x1+d.x2)/2+(d.xc or 0),(d.yc or 0)
  lx,ly=rx*math.cos(da)-ry*math.sin(da),rx*math.sin(da)+ry*math.cos(da)
 end
 local a=L.heading(id,clock)
 local c,s=math.cos(a),math.sin(a)
 return x+lx*c-ly*s,y+lx*s+ly*c
end
-- Give a record docked at a station without a place (docked before places
-- were kept: seeded so, or from an older save) its berth or the hangar.
function R.place(u,r)
 if r.state~='docked' or r.dockPlaced or not r.node or not L.byId[r.node] or L.byId[r.node].kind~='station' then return end
 r.dockBerth=R.offlineBerth(u,r,r.node);r.dockPlaced=true
end
return R
