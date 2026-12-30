--[[
	Bounty jobs: every bounty a system's authority has posted is a job on the
	Jobs board's Bounties pane, posted by the station that pays it.

	  bounty        a wanted ship: a pirate with a warrant
	                (src/pirate_bounty.lua) or a wildcat of a site under
	                bounty (src/wildcats.lua)
	  wreck_bounty  a ship's wreck the authority wants cleared
	                (src/wreck_bounty.lua)

	Taking one doesn't change who gets paid: the bounty still goes to
	whoever lands the last hit or clears the wreck, on your usual bounty
	payout, and standing with the paying station's faction comes with the
	payout whether you took the job or not (B.payPlayer). What the job gives
	you is the target marked on your map: a pirate's last sighting with a
	search circle that widens as it ages, a wildcat's hideout, a wreck where
	it lies. Your kill or clear (or a hire's kill) completes it; losing it
	to someone else, or a warrant lapsing, ends it with nothing lost.

	Bounties skip the arbiter's per-station slots (Q.update calls
	Q.postBounties after it): every posted bounty gets one offer.
]]
local T=require('src.tuning')
local P=require('src.pirate_bounty')
local B=require('src.wreck_bounty')
local L=require('src.locations')
return function(Q)
 local F=function() return require('src.fields') end
 local function areaName(a) local f=F()[a];return f and f.name or a end
 local function alive(r) return r and r.state~='dead' and r.state~='escaped' end
 local function siteOf(u,r) return r and r.wildcat and require('src.sites').list(u)[r.wildcat.site] end
 -- What is on a ship's head now: { station, amount, untilClock?, seen?,
 -- robberies?, site? }, nil when nothing.
 local function wanted(u,r)
  if not alive(r) then return end
  local w=P.active(u,r)
  if w then return w end
  local inst=siteOf(u,r)
  -- (not a complex's crew: nobody knows them until they're inside)
  if inst and inst.bounty and not inst.done and not inst.deep then
   local hid=require('src.sites').fieldId(inst.id,1)
   local x,y=F().center(hid)
   return {station=inst.bounty.station,amount=require('src.wildcats').perHead(r),site=inst,
    seen={area=hid,x=x,y=y,hideout=true,radius=F()[hid] and F()[hid].radius}}
  end
 end
 Q.bountyOn=function(u,id) return wanted(u,(u.npcs or {})[id]) end
 local function who(r) return require('src.origins').display(r) or r.label or 'a pirate' end
 local function hullOf(r) local h=require('src.data').hulls[r.ship and r.ship.hull];return h and h.name or 'unknown hull' end
 local function describe(u,r,w)
  if w.site then
   return ('%s · wildcat of %s · at its hideout off %s'):format(hullOf(r),require('src.sites').name(w.site),areaName(w.site.home))
  end
  local s=w.seen
  local where=areaName(s and s.area or w.area)
  local ago=s and math.max(0,math.floor(((u.clock or 0)-s.at)/60+.5))
  return ('%s · %d robber%s · last seen off %s%s'):format(hullOf(r),w.robberies or 1,(w.robberies or 1)==1 and 'y' or 'ies',where,
   ago and (' %d min ago'):format(ago) or '')
 end
 local function sightingOf(u,q) local w=Q.bountyOn(u,q.subject);return w and w.seen end
 Q.warrantSighting=sightingOf
 Q.generators.bounty={
  label='Bounty',
  keep=function(u,q)
   local w=Q.bountyOn(u,q.subject)
   if not w or w.station~=q.giver then return false end
   q.unit,q.expires=w.amount,w.untilClock or math.huge
   q.detail=describe(u,u.npcs[q.subject],w)
   return true
  end,
  deadline=function(u,q) local w=Q.bountyOn(u,q.subject);return w and w.untilClock or (u.clock or 0)+T.bountyJobDeadline end,
  resolve=function(game,q)
   local u=game.universe
   if q.outcome=='done' then return 'done','Bounty: '..(q.name or 'the target')..' is dead' end
   if q.outcome=='failed' then return 'failed','Another hunter got '..(q.name or 'the target')..' first' end
   local w=Q.bountyOn(u,q.subject)
   if not w then return 'failed','The bounty on '..(q.name or 'the target')..' is off' end
   q.unit=w.amount;if w.untilClock then q.deadline=w.untilClock end
   q.detail=describe(u,u.npcs[q.subject],w)
  end,
 }
 -- Wrecks: what the posted bounty says, and where the wreck is now.
 local function wreckDetail(b,at)
  return ('%s wreck · off %s · drill it or shoot it apart, or haul it whole'):format(b.hull or 'ship',areaName(at and at.area or b.area))
 end
 Q.generators.wreck_bounty={
  label='Wreck bounty',
  keep=function(u,q) local b=B.postedOn(u,q.subject);return b~=nil and b.station==q.giver end,
  deadline=function(u,q) local b=B.postedOn(u,q.subject);return (b and b.at or u.clock or 0)+T.alifeWreckLifetime end,
  resolve=function(game,q)
   if q.outcome=='done' then return 'done','Wreck cleared: '..(q.name or 'wreck') end
   if q.outcome=='failed' then return 'failed','Someone else cleared the '..(q.name or 'wreck') end
   if not B.postedOn(game.universe,q.subject) then return 'failed','The '..(q.name or 'wreck')..' is gone' end
  end,
 }

 -- One offer per posted bounty, at its paying station.
 function Q.postBounties(u,clock,ctx,game)
  local s=Q.state(u)
  local function post(o)
   if ctx.taken[o.key] or not L.byId[o.giver] then return end
   s.nextId=s.nextId+1
   o.id='quest/'..s.nextId;o.amount=1;o.quiet=true;o.posted=clock
   s.offers[o.id]=o;ctx.taken[o.key]=true
  end
  local ids={}
  for id,r in pairs(u.npcs or {}) do if wanted(u,r) then ids[#ids+1]=id end end
  table.sort(ids,function(a,b) return tostring(a)<tostring(b) end)
  for _,id in ipairs(ids) do
   local r=u.npcs[id];local w=wanted(u,r)
   post({kind='bounty',giver=w.station,subject=id,area=w.area or w.seen.area,key='bounty|'..tostring(id),unit=w.amount,
    title='Wanted: '..who(r),name=who(r),detail=describe(u,r,w),expires=w.untilClock or math.huge})
  end
  B.prune(u)
  if not game then return end
  local out=B.wrecksOut(game)
  local wids={};for id in pairs(out) do wids[#wids+1]=id end
  table.sort(wids,function(a,b) return tostring(a)<tostring(b) end)
  for _,id in ipairs(wids) do
   local b=B.postedOn(u,id)
   post({kind='wreck_bounty',giver=b.station,subject=id,area=out[id].area,key='wreck|'..tostring(id),unit=b.amount,
    title=('Clear the %s wreck'):format(b.hull or 'ship'),name=(b.hull or 'ship')..' wreck',detail=wreckDetail(b,out[id]),
    expires=b.at+T.alifeWreckLifetime})
  end
 end
 -- Did the player (or a hire flying in your squad) do it?
 local function mine(u,by)
  if by=='player' then return true end
  local k=by and u.npcs and u.npcs[by]
  local sq=k and require('src.squads').of(u,k)
  return sq~=nil and sq.leader=='player'
 end
 -- A wanted ship died. killer: 'player', an NPC id or nil.
 function Q.warrantDeath(u,r,killer)
  for _,q in pairs(Q.state(u).active) do
   if q.kind=='bounty' and q.subject==r.id then q.outcome=mine(u,killer) and 'done' or 'failed' end
  end
 end
 -- A posted wreck was cleared. who: the live entity or record that did it.
 function Q.wreckCleared(u,id,who)
  local by=who and (who.isPlayer and 'player' or who.alifeId or who.id)
  for _,q in pairs(Q.state(u).active) do
   if q.kind=='wreck_bounty' and q.subject==id then q.outcome=mine(u,by) and 'done' or 'failed' end
  end
 end
 -- Where a held bounty job's target is on this map.
 function Q.bountyMarker(game,q)
  local u=game.universe
  if q.kind=='wreck_bounty' then
   local at=B.wrecksOut(game)[q.subject]
   if at and at.x and F().holds(game,at.area) then return at.x,at.y,T.wreckBountyMarkRange,q.name end
   return
  end
  local s=sightingOf(u,q)
  if not s or not s.x or not F().holds(game,s.area) then return end
  if s.hideout then return s.x,s.y,(s.radius or T.warrantSearchBase),'Hideout: '..(q.name or 'wildcat') end
  local age=math.max(0,(u.clock or 0)-s.at)
  local range=math.min(T.warrantSearchMax,T.warrantSearchBase+T.warrantSearchGrowth*age/60)
  return s.x,s.y,range,'Last seen: '..(q.name or 'pirate')
 end
end
