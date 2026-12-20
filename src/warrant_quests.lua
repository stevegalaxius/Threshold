--[[
	Bounty jobs: every pirate warrant (src/pirate_bounty.lua) is a job on the
	Jobs board's Bounties pane, posted by the station that pays it. Taking
	it doesn't change who gets paid: the bounty still goes to whoever lands
	the last hit, on your usual wreck-bounty tab. What the job gives you is
	the hunt: the warrant's last sighting marked on your map, a search
	circle that widens as the sighting ages, and standing with the paying
	station's faction when you (or a hire of yours) bring the pirate down.

	Warrants skip the arbiter's per-station slots (Q.update calls
	Q.postWarrants after it): every live warrant gets one offer, for as long
	as the warrant stands. A job ends with no penalty when someone else
	kills the pirate or the warrant lapses: that is the risk of the hunt,
	not the player's failure.
]]
local T=require('src.tuning')
local P=require('src.pirate_bounty')
local L=require('src.locations')
return function(Q)
 local function pirate(u,q) return (u.npcs or {})[q.subject] end
 local function alive(r) return r and r.state~='dead' and r.state~='escaped' end
 local function warrant(u,q) local r=pirate(u,q);return alive(r) and P.active(u,r) or nil end
 -- What the job says about where the pirate was last seen.
 function Q.warrantSighting(u,q)
  local r=pirate(u,q);local w=r and r.wanted
  return w and w.seen or nil
 end
 -- The captain's name and callsign (src/origins.lua), else its role.
 local function who(r) return require('src.origins').display(r) or r.label or 'a pirate' end
 local function title(r) return 'Wanted: '..who(r) end
 local function detail(u,r,w)
  local F=require('src.fields');local s=w.seen
  local where=s and (F[s.area] and F[s.area].name or s.area) or (F[w.area] and F[w.area].name or w.area)
  local ago=s and math.max(0,math.floor(((u.clock or 0)-s.at)/60+.5))
  local hull=require('src.data').hulls[r.ship and r.ship.hull]
  return ('%s · %d robber%s · last seen off %s%s'):format(hull and hull.name or 'unknown hull',w.robberies or 1,(w.robberies or 1)==1 and 'y' or 'ies',where,
   ago and (' %d min ago'):format(ago) or '')
 end
 Q.generators.warrant={
  label='Bounty',
  keep=function(u,q,clock)
   local w=warrant(u,q)
   if not w or w.station~=q.giver then return false end
   q.unit,q.expires=w.amount,w.untilClock
   q.detail=detail(u,pirate(u,q),w)
   return true
  end,
  deadline=function(u,q) local w=warrant(u,q);return w and w.untilClock end,
  resolve=function(game,q,clock)
   local u=game.universe
   if q.outcome=='done' then return 'done','Bounty collected: '..(q.name or 'pirate')..' is dead' end
   if q.outcome=='failed' then return 'failed','Another hunter got '..(q.name or 'the pirate')..' first' end
   local w=warrant(u,q)
   if not w then return 'failed','The warrant on '..(q.name or 'the pirate')..' has lapsed' end
   q.unit,q.deadline=w.amount,w.untilClock
   q.detail=detail(u,pirate(u,q),w)
  end,
 }
 -- One offer per live warrant, at its paying station.
 function Q.postWarrants(u,clock,ctx)
  local s=Q.state(u)
  local ids={}
  for id,r in pairs(u.npcs or {}) do if alive(r) and P.active(u,r) then ids[#ids+1]=id end end
  table.sort(ids,function(a,b) return tostring(a)<tostring(b) end)
  for _,id in ipairs(ids) do
   local r=u.npcs[id];local w=r.wanted
   local key='warrant|'..tostring(id)
   if not ctx.taken[key] and L.byId[w.station] then
    s.nextId=s.nextId+1
    local qid='quest/'..s.nextId
    s.offers[qid]={id=qid,kind='warrant',giver=w.station,subject=id,area=w.area,key=key,amount=1,unit=w.amount,
     title=title(r),name=who(r),detail=detail(u,r,w),quiet=true,posted=clock,expires=w.untilClock}
    ctx.taken[key]=true
   end
  end
 end
 -- The pirate died: settle a job on it by who killed it. killer: 'player',
 -- an NPC id or nil. A hire flying in your squad counts as you.
 function Q.warrantDeath(u,r,killer)
  local mine=killer=='player'
  if not mine and killer then
   local S=require('src.squads');local k=u.npcs and u.npcs[killer];local sq=k and S.of(u,k)
   mine=sq~=nil and sq.leader=='player'
  end
  for _,q in pairs(Q.state(u).active) do
   if q.kind=='warrant' and q.subject==r.id then q.outcome=mine and 'done' or 'failed' end
  end
 end
 -- Where the job's search circle is on this map: the last sighting, wider
 -- the older it is.
 function Q.warrantMarker(game,q)
  local s=Q.warrantSighting(game.universe,q)
  if not s or not s.x or not require('src.fields').holds(game,s.area) then return end
  local age=math.max(0,(game.universe.clock or 0)-s.at)
  local range=math.min(T.warrantSearchMax,T.warrantSearchBase+T.warrantSearchGrowth*age/60)
  return s.x,s.y,range,'Last seen: '..(q.name or 'pirate')
 end
end
