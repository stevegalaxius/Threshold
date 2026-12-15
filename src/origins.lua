--[[
	Captain origins and names (data/origins.lua). Origin is where a captain
	comes from, not who it works for: fixed for life, saved on the record,
	and it leans choices a little without deciding them.

	  r.origin = { id, sub }            ('jove', 'europan')
	  r.captain = { given, family, callsign }

	Both are made the first time anything asks (O.ensure), from the
	record's id alone, so they never touch the world's random stream and
	come out the same online or offline. A captain whose home system
	belongs to one of the origins' powers is from there T.originHomePull
	of the time; the rest are drawn by share across everyone, so the mix
	stays close to the data's 20/20/20/20/10/10.

	Readers: O.label(r) "Jove, Europan"; O.fullName(r) "Kofi Mensah";
	O.display(r) 'Kofi "Clock" Mensah'.
]]
local T=require('src.tuning')
local D=require('data.origins')
local O={}

local byId={}
for _,o in ipairs(D.origins) do byId[o.id]=o end
O.byId=byId

-- A stream of numbers from the record's id and a salt.
local function stream(id,salt)
 local n=salt
 for i=1,#id do n=(n*31+id:byte(i))%2147483647 end
 return function(k)
  n=(n*48271)%2147483647;n=(n*48271)%2147483647
  return n%k+1
 end
end

local function homeFaction(r)
 local L=require('src.locations')
 local p=r.homeStation and L.byId[r.homeStation]
 local area=p and p.area or r.home or r.area
 return area and require('src.reputation').AREAS[area]
end

local function pick(list,roll) return list[roll(#list)] end

function O.ensure(r)
 if not r or not r.id then return nil end
 if r.origin and byId[r.origin.id] and r.captain then return r end
 local roll=stream(r.id,9157)
 local origin
 local f=homeFaction(r)
 for _,o in ipairs(D.origins) do
  if f and o.areas[f] and roll(1000)<=T.originHomePull*1000 then origin=o end
 end
 if not origin then
  local total=0;for _,o in ipairs(D.origins) do total=total+o.share end
  local x=roll(total)
  for _,o in ipairs(D.origins) do x=x-o.share;if x<=0 then origin=o;break end end
 end
 local sub=pick(origin.subs,roll)
 r.origin={id=origin.id,sub=sub.id}
 local work=r.populationGroup=='miner' and 'miner' or r.workProfile
 local signs=D.callsigns[work or ''] or D.callsigns.any
 if roll(3)==1 then signs=D.callsigns.any end
 r.captain={given=pick(sub.given,roll),family=pick(sub.family,roll),callsign=pick(signs,roll)}
 return r
end

function O.sub(r)
 O.ensure(r)
 local o=r and r.origin and byId[r.origin.id]
 if not o then return nil,nil end
 for _,s in ipairs(o.subs) do if s.id==r.origin.sub then return o,s end end
 return o,o.subs[1]
end
function O.label(r)
 local o,s=O.sub(r)
 if not o then return '' end
 if #o.subs==1 then return s.name end
 return o.name..', '..s.name
end
function O.fullName(r)
 if not O.ensure(r) then return nil end
 return r.captain.given..' '..r.captain.family
end
function O.display(r)
 if not O.ensure(r) then return nil end
 local c=r.captain
 return ('%s "%s" %s'):format(c.given,c.callsign,c.family)
end

return O
