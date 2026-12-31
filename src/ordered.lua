-- pairs in a fixed order, for runs that must repeat.
--
-- LuaJIT hashes string keys with a seed of its own, new on every launch, so
-- pairs() walks the same table in a different order each run. Who is visited
-- first gets first pick of the board, and float sums round differently, so
-- two runs of one seed were different worlds within a minute.
--
-- A seeded run (main.lua: tests, the soak, econhealth, anything given a
-- --seed) installs this in place of pairs before any other file loads. Play keeps
-- LuaJIT's own pairs, which is quicker and has nothing to repeat.
--
-- Numbers come first, low to high, then strings, then booleans. Tables and
-- other objects have nothing to sort by that is the same next run: loops
-- over those must not depend on order.
local Ordered={}
local raw,sort,type,rawget=pairs,table.sort,type,rawget
Ordered.raw=raw

local function byKind(a,b)
 local ta,tb=type(a),type(b)
 if ta~=tb then
  if ta=='number' then return true elseif tb=='number' then return false end
  if ta=='string' then return true elseif tb=='string' then return false end
  return ta<tb
 end
 if ta=='number' or ta=='string' then return a<b end
 if ta=='boolean' then return a and not b end
 return false
end

-- Sorting is the slow part, and most big tables (the NPCs, the offers)
-- hold the same keys from one loop to the next: their sorted list is kept
-- and used again while the keys are the same ones.
local KEEP=12
local kept=setmetatable({},{__mode='k'})

local function sorted(t)
 local keys,n,kind,odd={},0,nil,false
 for k in raw(t) do
  n=n+1;keys[n]=k
  local tk=type(k)
  if kind==nil then kind=tk end
  if tk~=kind or tk~='number' and tk~='string' then odd=true end
 end
 if n>1 then if odd then sort(keys,byKind) else sort(keys) end end
 return keys,n
end

local function same(t,entry)
 local n,set=0,entry.set
 for k in raw(t) do
  if not set[k] then return false end
  n=n+1
 end
 return n==entry.n
end

local function step(state)
 local i,keys,t=state.i,state.keys,state.t
 while true do
  i=i+1
  local k=keys[i]
  if k==nil then return nil end
  local v=rawget(t,k)
  -- (a key cleared while the loop runs is skipped, as pairs skips it)
  if v~=nil then state.i=i;return k,v end
 end
end

function Ordered.pairs(t)
 local entry=kept[t]
 if entry and same(t,entry) then return step,{i=0,keys=entry.keys,t=t} end
 local keys,n=sorted(t)
 if n>=KEEP then
  local set={}
  for i=1,n do set[keys[i]]=true end
  kept[t]={keys=keys,n=n,set=set}
 elseif entry then kept[t]=nil end
 return step,{i=0,keys=keys,t=t}
end

function Ordered.install() _G.pairs=Ordered.pairs end
return Ordered
