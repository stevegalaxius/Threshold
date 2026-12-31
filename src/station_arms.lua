-- Station guns: each station's own, not its design's. A design
-- (data/stations/<layout>.lua) gives hardpoints, the places a gun can sit
-- (its `turrets`: x, y, heading, turn; the module named there is only the
-- designer's sample). A design with too few hardpoints gets more round its
-- edge. Which of them are armed, and with what, is worked out here from the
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

local LIGHT={'gun_m_base'}
local HEAVY={'gun_m_base','artillery_m_base','missile_m_base'}
local cache={}
function Arms.of(id)
 id=L.canonical(id)
 if cache[id] then return cache[id] end
 local ok,def=pcall(L.stationDefinition,id)
 local n,heavy=Arms.plan(id)
 local points={}
 for _,t in ipairs(ok and def and def.turrets or {}) do points[#points+1]={x=t.x,y=t.y,heading=t.heading,turn=t.turn} end
 -- more hardpoints round the edge where the design has too few
 local R=(ok and def and def.radius or 400)*0.85
 local h=hash(id)
 local have=#points
 for i=have+1,n do
  local a=(i-have)/(n-have+1)*math.pi*2+(h%628)/100
  points[#points+1]={x=math.floor(math.cos(a)*R),y=math.floor(math.sin(a)*R),turn=120}
 end
 local list={}
 local pool=heavy and HEAVY or LIGHT
 for i=1,math.min(n,#points) do
  local pt=points[(h+i-1)%#points+1]
  local m=pool[(h+i*7)%#pool+1]
  list[#list+1]={x=pt.x,y=pt.y,heading=pt.heading,turn=pt.turn,module=m}
 end
 cache[id]=list
 return list
end
function Arms.reset() cache={} end
return Arms
