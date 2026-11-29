--[[
	Blockade runners. A power hostile to the cartel embargoes trade with
	its stations (Rep.embargoed), but the embargo makes that trade
	illegal, not impossible: the supply planner may post a run across it
	when the buyer's price still beats the cost with the risk priced in.

	One number per lane drives everything: B.risk, the chance a run on
	that lane is stopped and its cargo seized.
	  - the planner counts it as a markup on the run's cost (B.markup), so
	    a risky lane simply stops paying until it cools;
	  - the order pays the courier a risk bonus on the cargo's worth
	    (Transport.quote, t.runRisk);
	  - patrols stop runners that often: NPC runs are settled when they
	    reach the buyer (B.check), the player is hailed by a patrol
	    (src/contraband.lua) and their contract papers give the run away.
	Each seizure heats the lane (B.seized); heat cools over
	T.runHeatHalfLife, so trade on a lane comes in waves.

	Only smugglers take runs (src/npc_access.lua A.smuggles). Fences stay
	the legal way in (Rep.embargoed exempts them).

	Saved: u.blockade = { heat = { [lane] = { v = heat, at = clock } } }.
]]
local T=require('src.tuning')
local L=require('src.locations')
local Fields=require('src.fields')
local B={}

local function root(id)
 local p=L.byId[L.canonical(id)];local a=p and p.area
 local m=a and Fields.moons[a];return m and m.parent or a
end
-- A lane is the pair of systems a run joins, either way round.
function B.lane(s,c)
 local a,b=root(s) or '?',root(c) or '?'
 if b<a then a,b=b,a end
 return a..'|'..b
end
local function state(u)
 u.blockade=u.blockade or {}
 u.blockade.heat=u.blockade.heat or {}
 return u.blockade
end
function B.heat(u,lane)
 local h=u and u.blockade and u.blockade.heat and u.blockade.heat[lane]
 if not h then return 0 end
 return h.v*0.5^(math.max(0,(u.clock or 0)-h.at)/T.runHeatHalfLife)
end
-- Chance a run on this lane is stopped.
function B.risk(u,s,c)
 return math.min(T.runRiskMax,T.runRisk+T.runHeatRisk*B.heat(u,B.lane(s,c)))
end
-- What the planner adds to a run's cost for its risk, as a factor.
function B.markup(risk) return 1+risk*T.runRiskPay end
function B.seized(u,s,c)
 local lane=B.lane(s,c);local st=state(u)
 local v=B.heat(u,lane)+1
 st.heat[lane]={v=v,at=u.clock or 0}
 if v<0.05 then st.heat[lane]=nil end
end
-- Forget lanes that have cooled off (keeps the save small).
function B.prune(u)
 local st=u.blockade;if not st or not st.heat then return end
 for lane in pairs(st.heat) do if B.heat(u,lane)<0.05 then st.heat[lane]=nil end end
end
function B.isRun(t)
 for _,line in ipairs(t.manifest or {t}) do if line.run then return true end end
 return false
end
-- Is this line a run that this power's patrols would seize?
function B.illegalFor(u,faction,line)
 if not line.run or not faction then return false end
 local Rep=require('src.reputation')
 return Rep.stance(faction,Rep.CARTEL,u)=='hostile'
end

-- An NPC run reaching its buyer: was it stopped on the way? Rolled once
-- per line. Seized cargo leaves the hold; delivery then pays for what's
-- left, as for any lost cargo. Returns the units seized.
function B.check(u,r,t,clock)
 local seized=0
 for _,line in ipairs(t.manifest or {t}) do
  if line.run and not line.runChecked then
   line.runChecked=true
   if math.random()<B.risk(u,line.source,line.target) then
    local have=(r.ship.cargo or {})[line.item] or 0
    local n=math.min(have,line.amount or 0)
    if n>0 then
     require('src.transport').cargo(r,line.item,-n)
     seized=seized+n
     require('src.economy').stat(u,'seized',line.item,n)
    end
    B.seized(u,line.source,line.target)
    require('src.simulation_history').note(u,'run_seized',clock,L.byId[line.target].area,{r.id},
     {source=line.source,target=line.target,item=line.item,amount=n},line.target)
   end
  end
 end
 return seized
end

return B
