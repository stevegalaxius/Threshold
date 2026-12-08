--[[
	Cargo origin tags: a mark saying where goods came from, when that limits
	who will buy them. Patrols don't read tags: the check is at the point of
	sale (src/market.lua).

	Stacks of one item always merge, whatever their origin. A stack keeps
	its origin as counts (stack.origin): how many of its units carry each
	tag, the rest being clean, and the set of makers or works that made
	them (flavour only). Taking spends clean units first, a market buys only
	the units it will take, and the mouseover lists every part.

	  cartel      bought at a cartel station. A power hostile to the cartel
	              won't buy it (the embargo: src/reputation.lua).
	  stolen      taken from a ship you robbed or a wreck you made (tag.faction:
	              whose it was). That faction's markets won't buy it.
	  contracted  freight carried under a contract (tag.contract): not yours
	              to sell, so no ordinary market buys it.
	Fences (uses.fence) buy anything, no questions asked.
]]
local Tags={}
local NAMES={cartel='Brand goods',stolen='Stolen',contracted='Contracted'}

function Tags.key(t)
 if not (t and t.kind) then return '' end
 return t.kind..':'..(t.faction or '')..':'..tostring(t.contract or '')
end
function Tags.same(a,b) return Tags.key(a)==Tags.key(b) end
function Tags.copy(t)
 if not t then return nil end
 return {kind=t.kind,faction=t.faction,contract=t.contract,makers=t.makers}
end

function Tags.label(t)
 if not (t and t.kind) then return nil end
 local name=NAMES[t.kind] or t.kind
 if t.kind=='stolen' and t.faction then
  local f=require('src.reputation').FACTIONS[t.faction]
  if f then name=name..' from '..f.name end
 end
 return name
end
-- A contract tag only counts while that contract is the player's.
function Tags.live(u,t)
 if not t then return false end
 if t.kind~='contracted' then return true end
 local active=u and require('src.player_contracts').activeTask(u)
 return active~=nil and active.id==t.contract
end
-- The stack-corner symbol: a shape and colour per kind, so it reads
-- without colour too. Cartel: amber diamond; stolen: red triangle;
-- contracted: blue circle.
local SYMBOLS={
 cartel={shape='diamond',color={1,.68,.18}},
 stolen={shape='triangle',color={.95,.28,.24}},
 contracted={shape='circle',color={.35,.68,1}},
}
function Tags.symbol(t) return t and t.kind and SYMBOLS[t.kind] or nil end
-- The symbol for a stack's corner: its most restricted part.
local ORDER={stolen=1,cartel=2,contracted=3}
function Tags.stackSymbol(s)
 local best
 for _,p in pairs(s and s.origin and s.origin.parts or {}) do
  if p.n>0 and (not best or (ORDER[p.kind] or 9)<(ORDER[best.kind] or 9)) then best=p end
 end
 return best and SYMBOLS[best.kind] or nil
end

-- Who made goods sold at this station: the line's maker when the station
-- builds the item on a line with one (data/manufacturers.lua), the station
-- itself when it makes the item any other way, else the item's own maker.
function Tags.makerAt(stationKey,item)
 local L=require('src.locations');local key=L.canonical(stationKey)
 if require('src.commodities').makes(key,item) then
  for _,l in ipairs(require('data.manufacturers').modules or {}) do
   if l.name then for _,id in ipairs(l.modules) do if id==item then return l.name end end end
  end
  local place=L.byId[key];return place and place.name or nil
 end
 local def=require('src.data').items[item]
 return def and def.maker or nil
end

-- The tag goods bought at this station carry, if any: a restriction (the
-- cartel's), and who made them.
function Tags.boughtAt(stationKey,item)
 local maker=Tags.makerAt(stationKey,item)
 local t=maker and {makers={[maker]=true}} or nil
 local Rep=require('src.reputation');local L=require('src.locations')
 if item and Rep.CONTRABAND[item] then return t end -- drugs are illegal by kind already
 if require('src.dark').isFence(stationKey) then return t end
 if Rep.ofNode(L.canonical(stationKey))==Rep.CARTEL then t=t or {};t.kind='cartel' end
 return t
end

-- The tag for goods taken from NPC record r, or nil if it has no faction.
function Tags.stolenFrom(r)
 local f=r and require('src.reputation').crewFaction(r)
 if not f and r and r.homeStation then f=require('src.reputation').ofNode(require('src.locations').canonical(r.homeStation)) end
 return f and {kind='stolen',faction=f} or nil
end
-- Tag every clean unit in a hold as stolen from r's faction.
-- Returns the tag.
function Tags.tagAll(h,tag)
 for _,g in ipairs(h.grids) do for _,s in ipairs(g.stacks) do
  local n=Tags.clean(s)
  if n>0 and not s.inner then s.origin=Tags.combine(s.origin,Tags.originOf(tag,n)) end
 end end
end
function Tags.stealAll(h,r)
 local tag=Tags.stolenFrom(r);if not tag then return end
 Tags.tagAll(h,tag)
 return tag
end

-- Stack origins -----------------------------------------------------------
--   origin = { parts = { [key] = { kind, faction, contract, n } },
--              makers = { [name] = true } }
-- A tag may carry makers too ({ makers = {...} } with no kind: clean goods
-- with a maker).
local function copyMakers(m)
 if not m then return nil end
 local out={};for k in pairs(m) do out[k]=true end
 return next(out) and out or nil
end
local function tidy(o)
 if not o then return nil end
 if o.parts then for k,p in pairs(o.parts) do if p.n<=0 then o.parts[k]=nil end end;if not next(o.parts) then o.parts=nil end end
 if not (o.parts or o.makers) then return nil end
 return o
end
function Tags.copyOrigin(o)
 if not o then return nil end
 local c={makers=copyMakers(o.makers)}
 if o.parts then c.parts={};for k,p in pairs(o.parts) do c.parts[k]={kind=p.kind,faction=p.faction,contract=p.contract,n=p.n} end end
 return tidy(c)
end
-- The origin of n units carrying tag t (nil: clean, no maker).
function Tags.originOf(t,n)
 if not t then return nil end
 local o={makers=copyMakers(t.makers)}
 if t.kind and n>0 then o.parts={[Tags.key(t)]={kind=t.kind,faction=t.faction,contract=t.contract,n=n}} end
 return tidy(o)
end
-- Both origins together, as when two stacks merge.
function Tags.combine(a,b)
 local o=Tags.copyOrigin(a) or {}
 if b and b.makers then o.makers=o.makers or {};for k in pairs(b.makers) do o.makers[k]=true end end
 for k,p in pairs(b and b.parts or {}) do
  o.parts=o.parts or {}
  local q=o.parts[k]
  if q then q.n=q.n+p.n else o.parts[k]={kind=p.kind,faction=p.faction,contract=p.contract,n=p.n} end
 end
 return tidy(o)
end
-- Units of a stack carrying any tag (never more than the stack holds).
function Tags.tagged(s)
 local n=0;for _,p in pairs(s.origin and s.origin.parts or {}) do n=n+p.n end
 return math.min(n,s.n)
end
function Tags.clean(s) return s.n-Tags.tagged(s) end
-- Units of a stack matching tag t: false (or nil) for clean ones.
function Tags.count(s,t)
 if not t then return Tags.clean(s) end
 local p=s.origin and s.origin.parts and s.origin.parts[Tags.key(t)]
 return p and math.min(p.n,s.n) or 0
end
-- Keep the parts within the stack after its count dropped some other way
-- (a hand split, a sale): tagged units go last, so drop them only when
-- the clean ones are gone.
function Tags.fit(s)
 local over=Tags.tagged(s)-s.n
 if s.origin and s.origin.parts then
  local over2=0;for _,p in pairs(s.origin.parts) do over2=over2+p.n end
  over2=over2-s.n
  if over2>0 then
   local keys={};for k in pairs(s.origin.parts) do keys[#keys+1]=k end;table.sort(keys)
   for _,k in ipairs(keys) do
    local p=s.origin.parts[k];local d=math.min(p.n,over2);p.n,over2=p.n-d,over2-d
   end
  end
 end
 s.origin=tidy(s.origin)
 return over
end
-- Take n units' origin out of stack s (s.n is not changed): units
-- matching `t` (false: clean only; nil: clean first, then tagged). Returns
-- the origin of what was taken and how many were taken.
function Tags.takeFrom(s,n,t)
 local out={makers=copyMakers(s.origin and s.origin.makers)}
 local left=n
 if t==nil or t==false then
  local k=math.min(left,Tags.clean(s));left=left-k
 end
 if left>0 and t~=false and s.origin and s.origin.parts then
  local keys={}
  if t then keys[1]=Tags.key(t) else for k in pairs(s.origin.parts) do keys[#keys+1]=k end;table.sort(keys) end
  for _,k in ipairs(keys) do
   local p=s.origin.parts[k]
   if p and left>0 then
    local k2=math.min(p.n,left);p.n,left=p.n-k2,left-k2
    out.parts=out.parts or {}
    out.parts[k]={kind=p.kind,faction=p.faction,contract=p.contract,n=k2}
   end
  end
 end
 s.origin=tidy(s.origin)
 return tidy(out),n-left
end
-- The tag of the largest tagged part, for goods that leave as one lump (an
-- ejected stack): a stack with any stolen units in it floats out stolen.
function Tags.dominant(o)
 local best
 for _,p in pairs(o and o.parts or {}) do if not best or p.n>best.n then best=p end end
 local t=best and {kind=best.kind,faction=best.faction,contract=best.contract} or nil
 if o and o.makers then t=t or {};t.makers=copyMakers(o.makers) end
 return t
end
-- "Zhongke Ordnance", or "Various (A, B)".
function Tags.makerLabel(o)
 if not (o and o.makers) then return nil end
 local names={};for k in pairs(o.makers) do names[#names+1]=k end
 table.sort(names)
 if #names==1 then return names[1] end
 return 'Various ('..table.concat(names,', ')..')'
end
-- The mouseover lines for a stack: one per tagged part with its count,
-- and a clean line when the stack is mixed (who made it: Tags.makerLabel). Each line is
-- { label, symbol, refused } (refused: why the station here won't buy).
function Tags.describe(u,s,stationKey)
 local lines={}
 local keys={};for k in pairs(s.origin and s.origin.parts or {}) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do
  local p=s.origin.parts[k]
  if p.n>0 then
   lines[#lines+1]={label=('%d %s'):format(math.min(p.n,s.n),Tags.label(p)),symbol=Tags.symbol(p),
    refused=stationKey and Tags.refusal(u,stationKey,p) or nil}
  end
 end
 if #lines>0 and Tags.clean(s)>0 then table.insert(lines,1,{label=('%d clean'):format(Tags.clean(s))}) end
 return lines
end
-- Units of stack s this station will buy, and the parts it won't.
function Tags.sellable(u,stationKey,s)
 local n=Tags.clean(s);local refused={}
 for k,p in pairs(s.origin and s.origin.parts or {}) do
  if Tags.refusal(u,stationKey,p) then refused[k]=p else n=n+p.n end
 end
 return math.min(n,s.n),refused
end

-- Why this station won't buy a stack with this tag, or nil if it will.
function Tags.refusal(u,stationKey,t)
 if not (t and t.kind) or not Tags.live(u,t) then return nil end
 if require('src.dark').isFence(stationKey) then return nil end
 local Rep=require('src.reputation');local L=require('src.locations')
 local owner=Rep.ofNode(L.canonical(stationKey))
 if t.kind=='cartel' then
  if owner and owner~=Rep.CARTEL and Rep.stance(owner,Rep.CARTEL,u)=='hostile' then return 'BRAND GOODS: SELL AT A FENCE' end
 elseif t.kind=='stolen' then
  if owner and owner==t.faction then return 'STOLEN FROM THIS FACTION: SELL AT A FENCE' end
 elseif t.kind=='contracted' then
  return 'CONTRACTED CARGO IS NOT YOURS TO SELL'
 end
 return nil
end

return Tags
