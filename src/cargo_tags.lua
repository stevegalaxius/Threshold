--[[
	Cargo origin tags: a visible mark on a hold stack (stack.tag) saying
	where the goods came from, when that limits who will buy them. A tagged
	stack never merges with an untagged one or one tagged differently, and
	the market tells you plainly why a buyer turns it down. Patrols don't
	read tags: the check is at the point of sale (src/market.lua).

	  cartel      bought at a cartel station. A power hostile to the cartel
	              won't buy it (the embargo: src/reputation.lua).
	  stolen      taken from a ship you robbed or a wreck you made (tag.faction:
	              whose it was). That faction's markets won't buy it.
	  contracted  freight carried under a contract (tag.contract): not yours
	              to sell, so no ordinary market buys it.
	Fences (uses.fence) buy anything, no questions asked.
]]
local Tags={}
local NAMES={cartel='Cartel goods',stolen='Stolen',contracted='Contracted'}

function Tags.key(t)
 if not t then return '' end
 return t.kind..':'..(t.faction or '')..':'..tostring(t.contract or '')
end
function Tags.same(a,b) return Tags.key(a)==Tags.key(b) end
function Tags.copy(t)
 if not t then return nil end
 return {kind=t.kind,faction=t.faction,contract=t.contract}
end

function Tags.label(t)
 if not t then return nil end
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
-- What the tag means, for the tooltip.
function Tags.explain(t)
 if t.kind=='cartel' then
  return 'Bought at a cartel station. Powers hostile to the cartel won\'t buy it; fences and everyone else will.'
 elseif t.kind=='stolen' then
  local f=t.faction and require('src.reputation').FACTIONS[t.faction]
  return ('Taken from a ship you robbed or wrecked. %s markets won\'t buy it; fences and everyone else will.'):format(f and f.name or 'Its owner\'s')
 elseif t.kind=='contracted' then
  return 'Freight you carry under contract. It isn\'t yours to sell; only a fence will buy it.'
 end
 return ''
end
-- The stack-corner symbol: a shape and colour per kind, so it reads
-- without colour too. Cartel: amber diamond; stolen: red triangle;
-- contracted: blue circle.
local SYMBOLS={
 cartel={shape='diamond',color={1,.68,.18}},
 stolen={shape='triangle',color={.95,.28,.24}},
 contracted={shape='circle',color={.35,.68,1}},
}
function Tags.symbol(t) return t and SYMBOLS[t.kind] or nil end

-- The tag goods bought at this station carry, if any.
function Tags.boughtAt(stationKey,item)
 local Rep=require('src.reputation');local L=require('src.locations')
 if item and Rep.CONTRABAND[item] then return nil end -- drugs are illegal by kind already
 if require('src.dark').isFence(stationKey) then return nil end
 if Rep.ofNode(L.canonical(stationKey))==Rep.CARTEL then return {kind='cartel'} end
 return nil
end

-- The tag for goods taken from NPC record r, or nil if it has no faction.
function Tags.stolenFrom(r)
 local f=r and require('src.reputation').crewFaction(r)
 if not f and r and r.homeStation then f=require('src.reputation').ofNode(require('src.locations').canonical(r.homeStation)) end
 return f and {kind='stolen',faction=f} or nil
end
-- Tag every untagged stack in a hold as stolen from r's faction.
-- Returns the tag.
function Tags.tagAll(h,tag)
 for _,g in ipairs(h.grids) do for _,s in ipairs(g.stacks) do
  if not s.tag then s.tag=Tags.copy(tag) end
 end end
end
function Tags.stealAll(h,r)
 local tag=Tags.stolenFrom(r);if not tag then return end
 Tags.tagAll(h,tag)
 return tag
end

-- Why this station won't buy a stack with this tag, or nil if it will.
function Tags.refusal(u,stationKey,t)
 if not t or not Tags.live(u,t) then return nil end
 if require('src.dark').isFence(stationKey) then return nil end
 local Rep=require('src.reputation');local L=require('src.locations')
 local owner=Rep.ofNode(L.canonical(stationKey))
 if t.kind=='cartel' then
  if owner and owner~=Rep.CARTEL and Rep.stance(owner,Rep.CARTEL,u)=='hostile' then return 'CARTEL GOODS: SELL AT A FENCE' end
 elseif t.kind=='stolen' then
  if owner and owner==t.faction then return 'STOLEN FROM THIS FACTION: SELL AT A FENCE' end
 elseif t.kind=='contracted' then
  return 'CONTRACTED CARGO IS NOT YOURS TO SELL'
 end
 return nil
end

return Tags
