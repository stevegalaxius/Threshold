-- Station guns: each station's own, not its design's. A design
-- (data/stations/<layout>.lua) gives hardpoints, the places a gun can sit
-- (its `turrets`: x, y, heading, turn, and a module that says only what
-- kind of mount it is, a turret or a bay; tools/stations/hardpoints.py put
-- first ones on designs that had none). A station never has more guns
-- than its design has hardpoints. Which of them are armed, and with what, is worked out here from the
-- station itself: its role, size, uses and a roll on its id, so two
-- stations of one design are armed differently. A station in
-- src/world_layout.lua can say `arms = n` (guns) to set it by hand.
--
-- Used by Game:armStation (online, src/game_scenery.lua), the offline
-- fights (src/encounters.lua E.stationDps) and shakedowns (src/shakedown.lua),
-- so all three see the same guns.
local L=require('src.locations')
local T=require('src.tuning')
local Arms={}

local function hash(s)
 local h=5381
 for i=1,#s do h=(h*33+s:byte(i))%2147483647 end
 return h
end

-- How many guns, and whether it gets the heavy ones.
local ROLE={patrol=4,trade=2,shipyard=2,mining=1,salvage=1,industrial=1,residential=1,research=0}
function Arms.plan(id)
 local p=L.byId[L.canonical(id)]
 if not p or p.kind~='station' then return 0,false end
 if p.arms then return p.arms,(p.uses or {}).military or p.size=='major' end
 local uses=p.uses or {}
 local n=ROLE[p.role] or 1
 if p.size=='major' then n=n*2+1 end
 if uses.military then n=n+3 end
 if uses.pirateBase then n=n+2 end
 if uses.fence then n=n+1 end
 -- (a roll on the id: one more, one fewer or as planned)
 n=math.max(0,n+(hash(p.id)%3)-1)
 return math.min(n,T.stationArmsMax),uses.military or p.size=='major'
end

-- What can go in a hardpoint: a turret takes a gun, a bay (a launcher in
-- the design) a launcher. Heavy stations get the bigger ones.
local GUNS={light={'gun_m_base'},heavy={'gun_m_base','artillery_m_base'}}
local BAYS={light={'missile_m_base'},heavy={'missile_m_base','drone_m_base'}}
local cache={}
function Arms.of(id)
 id=L.canonical(id)
 if cache[id] then return cache[id] end
 local data=require('src.data')
 local ok,def=pcall(L.stationDefinition,id)
 local points=ok and def and def.turrets or {}
 local n,heavy=Arms.plan(id)
 local h=hash(id)
 local list={}
 -- (which hardpoints are filled: a turn of the design's list by the roll,
 -- so two stations of one design don't use the same ones)
 for i=1,math.min(n,#points) do
  local pt=points[(h+i-1)%#points+1]
  local sample=data.modules[pt.module]
  local pool=(sample and sample.family=='bay' and BAYS or GUNS)[heavy and 'heavy' or 'light']
  list[#list+1]={x=pt.x,y=pt.y,heading=pt.heading,turn=pt.turn,module=pool[(h+i*7)%#pool+1]}
 end
 cache[id]=list
 return list
end
local dpsCache={}
function Arms.reset() cache={};dpsCache={} end

-- The magazine: the rounds a station's guns fire, real ammunition in its
-- own store (u.stationMagazines, saved with the world), not endless. Its
-- guns fire from it online (Game:armStation makes it the station's cargo)
-- and offline (Arms.spend). Each economy minute it tops up from the
-- station's own shelves (Arms.refill): what it takes is used there
-- (src/economy.lua E.consume), so the station's armory orders it and
-- freight brings more; a station whose shelves run dry runs out.
local function ammoOf(module)
 local data=require('src.data')
 local m=data.modules[module]
 return m and m.weapon and m.weapon.kind~='laser' and data.ammoFor(m) or nil
end
Arms.ammoOf=ammoOf
-- Rounds each gun keeps, by ammunition.
function Arms.wants(id)
 local w={}
 for _,g in ipairs(Arms.of(id)) do
  local a=ammoOf(g.module)
  if a then w[a]=(w[a] or 0)+T.stationMagazineRounds end
 end
 return w
end
function Arms.magazine(u,id)
 id=L.canonical(id)
 u.stationMagazines=u.stationMagazines or {}
 local m=u.stationMagazines[id]
 if not m then
  -- (a new world's stations start with full magazines, as a new ship
  -- starts provisioned: src/supplies.lua)
  m={};for a,n in pairs(Arms.wants(id)) do m[a]=n end
  u.stationMagazines[id]=m
 end
 return m
end
function Arms.refill(u,id)
 local S,E=require('src.stockpile'),require('src.economy')
 local m=Arms.magazine(u,id)
 for a,want in pairs(Arms.wants(id)) do
  local short=want-(m[a] or 0)
  if short>0 then
   local n=math.min(short,S.available(u,id,a))
   if n>0 and S.take(u,id,a,n) then m[a]=(m[a] or 0)+n;E.consume(u,id,a,n);short=short-n end
   -- (none on the shelf: still wanted, so the armory comes to stock it)
   if short>0 then E.demand(u,id,a,short) end
  end
 end
end
function Arms.refillAll(u)
 for id,p in pairs(L.byId) do
  if p.kind=='station' and not p.accessOf and #Arms.of(id)>0 then Arms.refill(u,id) end
 end
end

-- Damage per second of the guns that have rounds to fire (lasers need
-- none). u nil: as though every magazine were full.
local function gunDps(module)
 local data=require('src.data')
 local m=data.modules[module];local w=m and m.weapon
 if not w or w.kind=='drone' then return 0 end
 local hit=w.damage or 0
 local a=ammoOf(module)
 if a and data.items[a] and data.items[a].shot then hit=data.items[a].shot.damage end
 return (w.fireRate or 1)*hit
end
function Arms.dps(id,u)
 id=L.canonical(id)
 local m=u and Arms.magazine(u,id)
 local dps=0
 for _,g in ipairs(Arms.of(id)) do
  local a=ammoOf(g.module)
  if not a or not m or (m[a] or 0)>0 then
   local k=g.module;dpsCache[k]=dpsCache[k] or gunDps(k);dps=dps+dpsCache[k]
  end
 end
 return dps
end
-- Offline: the rounds `seconds` of fire take out of the magazine.
function Arms.spend(u,id,seconds)
 local data=require('src.data')
 local m=Arms.magazine(u,id)
 for _,g in ipairs(Arms.of(id)) do
  local a=ammoOf(g.module)
  local w=data.modules[g.module].weapon
  if a and (m[a] or 0)>0 then m[a]=math.max(0,m[a]-math.ceil((w.fireRate or 1)*seconds)) end
 end
end
return Arms
