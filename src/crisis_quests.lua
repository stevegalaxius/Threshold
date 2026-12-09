--[[
	Crisis supply: a station in a drug crisis (src/crisis.lua) asks the
	player for the drug it's burning through, on top of the freight orders
	it posts for it. The same record shape as an ore contract: bring N
	units, handed over at the station (Q.deliver), paid per unit at a
	premium over the local price that grows with the crisis's intensity.

	A moss boom is the growers' business, not the station's: moss is
	contraband the cartel supplies. While a station's boom is at
	T.loungeMin or more, a moss grower (a station with moss beds, in the
	same system if there is one) posts a moss run: load its moss there
	and run it to the booming station. The load is T.loungeHours of the
	boom's use; the grower pays T.loungePremium of the price at the
	destination per unit, and the destination pays the grower for the
	moss. It's withdrawn when wildcats end the boom. Where the destination
	outlaws moss it's a smuggling run, off the books (q.quiet).

	Only while the crisis is at T.crisisQuestMin or worse.
	In a power that outlaws the drug (Elysium (Earth), say),
	the run in is a smuggling run: its police sweep harder while the
	crisis lasts (src/contraband.lua). Such a job is off the books: it
	makes and costs no standing with that power (q.quiet).

	The offer is withdrawn when the crisis ends.
]]
local Q=require('src.quests')
local T=require('src.tuning')
local L=require('src.locations')
local Stock=require('src.stockpile')
local Cr=require('src.crisis')
local data=require('src.data')

local function unit(u,st,item,intensity)
 local premium=T.crisisQuestPremium+T.crisisQuestUrgency*intensity
 return math.max(1,math.floor(require('src.markets').price(u,st,item)*premium+.5))
end
local function peak(st,item)
 for _,c in ipairs(Cr.consumers()[st] or {}) do if c.item==item then return c.use[st] or 0 end end
 return 0
end

local WHY={
 production_pressure='crews on double shifts need stims',
 food_shortage='hungry crews are getting through on fentanyl',
}

Q.order[#Q.order+1]='drug_crisis'
Q.deliveries.drug_crisis=true
Q.generators.drug_crisis={
 label='Crisis supply',layer='economy',
 keep=function(u,q)
  local e=Cr.get(u,q.giver,q.item)
  if not e or not e.active or not Cr.isCrisis(e) then return false end
  q.unit=unit(u,q.giver,q.item,e.intensity);return true
 end,
 propose=function(u,st,clock,ctx)
  local out={}
  local Rep=require('src.reputation')
  for _,c in ipairs(Cr.consumers()[st] or {}) do
   local e=Cr.get(u,st,c.item)
   if e and e.active and Cr.isCrisis(e) and e.intensity>=T.crisisQuestMin and not ctx.taken[st..'|'..c.item]
    and not Rep.embargoed(st,st,c.item) then
    local rate=peak(st,c.item)*Cr.useScale(u,st,c)
    local need=math.max(T.crisisQuestMinAmount,math.ceil(rate*T.crisisQuestHours)-Stock.count(u,st,c.item))
    local cap=math.max(1,math.floor(T.questMaxVolume/math.max(.001,data.items[c.item].volume)))
    local name=(L.byId[st] or {}).name or st
    out[#out+1]={kind='drug_crisis',giver=st,item=c.item,amount=math.floor(math.min(need,cap)),unit=unit(u,st,c.item,e.intensity),
     headline=('Crisis supply: %s for %s'):format(data.items[c.item].name,name),why=WHY[c.crisis],
     quiet=require('src.contraband').illegal(u,Rep.ofNode(st),c.item) or nil}
   end
  end
  table.sort(out,function(a,b) return a.item<b.item end)
  return out
 end,
}

Q.order[#Q.order+1]='moss_run'
Q.deliveries.moss_run=true
local MOSS='cannabinoid_moss'
local function boom(u,st)
 for _,c in ipairs(Cr.consumers()[st] or {}) do
  if Cr.AXES[c.crisis].damper then local e=Cr.get(u,st,c.item);return e and e.boom or 0,c end
 end
 return 0
end
-- Stations with moss beds (data/industry.lua grow_moss).
local function growers()
 local out={}
 for key,n in pairs((require('src.commodities').byId.grow_moss or {}).make or {}) do if n>0 then out[#out+1]=key end end
 table.sort(out)
 return out
end
-- The grower that serves a booming station: one in its system if any has
-- moss on hand, else the one with the most.
local function growerFor(u,dest)
 local sys=Q.system(dest);local best,bestN,local_
 for _,g in ipairs(growers()) do
  local n=Stock.count(u,g,MOSS)
  if n>=1 then
   if Q.system(g)==sys and not local_ then local_=g end
   if not bestN or n>bestN then best,bestN=g,n end
  end
 end
 return local_ or best
end
Q.generators.moss_run={
 label='Moss run',layer='economy',
 keep=function(u,q) return boom(u,q.dest)>0 end,
 prepare=function(u,clock,ctx)
  -- booming stations, by the grower that serves each
  ctx.mossRuns={}
  for dest,list in pairs(Cr.consumers()) do
   local b,c=boom(u,dest)
   if c and b>=T.loungeMin then
    local g=growerFor(u,dest)
    if g and g~=dest then ctx.mossRuns[g]=ctx.mossRuns[g] or {};table.insert(ctx.mossRuns[g],{dest=dest,c=c}) end
   end
  end
 end,
 propose=function(u,st,clock,ctx)
  local out={}
  local Rep=require('src.reputation')
  for _,run in ipairs((ctx.mossRuns or {})[st] or {}) do
   local dest,c=run.dest,run.c
   if not ctx.taken['moss_run|'..dest] and not Rep.embargoed(st,dest,MOSS) then
    local need=math.max(T.crisisQuestMinAmount,math.ceil(peak(dest,MOSS)*Cr.useScale(u,dest,c)*T.loungeHours))
    local cap=math.max(1,math.floor(T.questMaxVolume/math.max(.001,data.items[MOSS].volume)))
    local amount=math.floor(math.min(need,cap,Stock.count(u,st,MOSS)))
    if amount>=1 then
     out[#out+1]={kind='moss_run',giver=st,dest=dest,key='moss_run|'..dest,item=MOSS,amount=amount,load=true,
      unit=math.max(1,math.floor(require('src.markets').price(u,dest,MOSS)*T.loungePremium+.5)),
      why='safe skies, full lounges',quiet=require('src.contraband').illegal(u,Rep.ofNode(dest),MOSS) or nil}
    end
   end
  end
  table.sort(out,function(a,b) return a.dest<b.dest end)
  return out
 end,
}
