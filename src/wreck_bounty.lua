--[[
	Wreck bounties. Each system's authority (its trade station, the one that
	posts its satellite work: src/sat_jobs.lua J.places) posts a bounty on
	each A-Life ship that dies in its system, priced by the hull, the moment
	the wreck is made, online (Game:spawnWreck) or offline (encounters).
	The posted wrecks are listed one by one on the Jobs board's Bounties
	pane (src/bounty_quests.lua). Whoever clears a posted wreck is paid its
	posted price straight into their credits: an NPC clean-up crew at once,
	on top of whatever it sells the loot for (src/salvager.lua), the player
	in one payout every T.bountyNoticeSeconds (B.payPlayer, B.notice).
	Nothing else pays: not your own wreck, not authored derelicts or
	satellites, not a wreck already paid for.

	"Cleared" means the wreck is gone: drilled apart or shot apart, online
	(Game reap) or offline (src/offline_loot.lua strips it), or clamped onto
	a salvage hauler's berth (src/wreck_haul.lua). A wreck that broke into
	pieces is paid once, when its last piece goes.

	Saved state: u.wreckBounty = {
	  posted = { [npc id] = { station, area, amount, hull, at } },
	  recent = { by, wrecks, heads, since } }, the payout being gathered
	  for the next notice (heads: warrants and wildcats)
]]
local T=require('src.tuning')
local L=require('src.locations')
local B={}

function B.state(u)
 u.wreckBounty=u.wreckBounty or {}
 return u.wreckBounty
end
-- The station paying for wrecks cleared in this area (nil: nobody does).
function B.payer(area)
 if not area then return end
 return (require('src.sat_jobs').places(area))
end
-- Credits per cleared wreck: a flat fee plus a share for the hull's size.
function B.rate(steel) return math.floor(T.wreckBountyBase+(steel or 0)*T.wreckBountyPerSteel+.5) end
-- The areas a station pays for (its system, and any quiet region it covers).
function B.areas(station)
 local out={}
 for _,area in ipairs(require('src.fields').list) do
  if B.payer(area)==station then out[#out+1]=area end
 end
 return out
end

function B.steelOf(record)
 if record.steel then return record.steel end
 local hull=record.ship and record.ship.hull or type(record.hull)=='table' and record.hull.id or record.hull
 local data=require('src.data')
 return require('src.game').wreckSteel(data.hulls[hull])
end
local steelOf=B.steelOf
-- A wreck that broke apart is cleared with its last piece.
local function lastPiece(game,record,list)
 local o=record.origin;if not o then return true end
 for _,e in ipairs(game and game.entities or {}) do
  if e~=record and e.kind=='husk' and e.origin==o and not e.dead and not e.removed then return false end
 end
 for _,s in ipairs(list or {}) do
  if s~=record and s.kind=='husk' and s.origin and o.npc and s.origin.npc==o.npc then return false end
 end
 return true
end

-- The ship a wreck was: its A-Life record id, the key its bounty is posted
-- under (nil for your own wreck, derelicts and other unnamed hulks).
function B.keyOf(record)
 if not record then return end
 local o=record.origin
 if o then return not o.player and o.npc or nil end
 if record.ship and record.id and not record.site then return record.id end
end
-- A ship died in area and left a wreck: its system's authority posts a
-- bounty on it.
function B.post(u,id,area,steel,hull)
 if not u or id==nil then return end
 local station=B.payer(area);if not station then return end
 local s=B.state(u);s.posted=s.posted or {}
 s.posted[id]={station=station,area=area,amount=B.rate(steel),hull=hull,at=u.clock or 0}
 return s.posted[id]
end
function B.postedOn(u,id) local p=B.state(u).posted;return id~=nil and p and p[id] or nil end
-- Posted bounties outlive any wreck they could still be on.
function B.prune(u)
 local p=B.state(u).posted;if not p then return end
 for id,b in pairs(p) do if (u.clock or 0)>b.at+T.alifeWreckLifetime*2 then p[id]=nil end end
end
-- The posted wrecks that are still out there, with where each is when it
-- can be told: { [id] = { area, x, y } }. A wreck on a berth or already
-- gone is left out.
function B.wrecksOut(game)
 local u=game.universe;local out={}
 local p=B.state(u).posted;if not p or not next(p) then return out end
 for id,w in pairs(u.alifeWrecks or {}) do
  if p[id] and (u.clock or 0)<(w.expires or math.huge) then
   local pos=w.worldPosition
   out[id]={area=w.area,x=pos and pos.x,y=pos and pos.y}
  end
 end
 for area,a in pairs(u.areas or {}) do
  if not require('src.fields').holds(game,area) then
   for _,o in ipairs(a.objects or {}) do
    local id=o.kind=='husk' and o.origin and o.origin.npc
    if id and p[id] and not o.origin.player then out[id]={area=require('src.fields').areaAt(area,o.x,o.y),x=o.x,y=o.y} end
   end
  end
 end
 for _,e in ipairs(game.entities or {}) do
  local id=e.kind=='husk' and not e.dead and not e.removed and e.origin and not e.origin.player and e.origin.npc
  if id and p[id] and e.body and not e.body:isDestroyed() then
   local x,y=e.body:getPosition()
   out[id]={area=game:areaAt(x,y),x=x,y=y}
  end
 end
 return out
end

-- A wreck is gone. who: the A-Life record or live entity that cleared it
-- (nil when nobody in particular did); record: the husk or saved wreck.
function B.cleared(game,who,record,area,list)
 local u=game and game.universe
 if not u or not record or record.sat then return end
 local id=B.keyOf(record);if id==nil then return end
 local posted=B.postedOn(u,id);if not posted then return end -- nobody put a price on it, or it was paid
 if not lastPiece(game,record,list) then return end
 B.state(u).posted[id]=nil
 local station,pay=posted.station,posted.amount
 local Q=package.loaded['src.quests'];if Q and Q.wreckCleared then Q.wreckCleared(u,id,who) end
 local by=who and (who.isPlayer and 'player' or who.alifeId and (u.npcs or {})[who.alifeId] or who.ship and who.id and who)
 return B.payTo(u,station,pay,'wreck',by)
end

-- Pay a bounty to whoever earned it. by: 'player', or the A-Life record
-- that landed the last hit or cleared the wreck. A kill by the player or
-- one of their hires is the squad's: the pay is split evenly between the
-- player and every hire still with them (each hire's share into its own
-- credits), and the player's share carries the standing (B.payPlayer).
-- Returns the player's share, if any.
function B.payTo(u,station,pay,what,by)
 if not station or not pay or pay<=0 or not by then return end
 local S=require('src.squads')
 local squad=by=='player' or S.hiredBy(u,by)
 if not squad then
  local got=require('src.accounts').pay(u,station,pay,'bounty')
  by.credits=(by.credits or 0)+got;by.bountyEarnings=(by.bountyEarnings or 0)+got
  return
 end
 local hires=S.hires(u)
 local share=pay/(#hires+1)
 for _,h in ipairs(hires) do
  local got=require('src.accounts').pay(u,station,share,'bounty')
  h.credits=(h.credits or 0)+got;h.bountyEarnings=(h.bountyEarnings or 0)+got
 end
 return B.payPlayer(u,station,share,what)
end
-- The player's bounties run on a rolling payout window, EVE-style: each
-- kill or wreck adds to a pending tally per paying station, and every
-- T.bountyNoticeSeconds the whole tally is paid into their credits at once
-- (by stations that will still deal with them) with one notice (B.notice).
-- Nothing to collect at a station.
function B.payPlayer(u,station,pay,what)
 if not station or not pay or pay<=0 then return 0 end
 local s=B.state(u);local t=s.recent or {by={},wrecks=0,heads=0,since=u.clock or 0};s.recent=t
 t.by[station]=(t.by[station] or 0)+pay
 if what=='wreck' then t.wrecks=t.wrecks+1 else t.heads=t.heads+1 end
 -- doing the authority's work earns standing with its faction, job or no job
 local Rep=require('src.reputation')
 Rep.addStanding(u,Rep.ofNode(station),what=='wreck' and T.wreckBountyStanding or T.headBountyStanding)
 return pay
end
function B.notice(u,clock)
 local s=B.state(u);local t=s.recent
 if not t or clock-t.since<T.bountyNoticeSeconds then return end
 s.recent=nil
 local paid=0
 for station,n in pairs(t.by) do
  if require('src.quests').willOffer(u,station) then
   n=require('src.accounts').pay(u,station,n,'bounty');u.credits=(u.credits or 0)+n;paid=paid+n
  end
 end
 if paid<=0 then return end
 local parts={}
 if t.heads>0 then parts[#parts+1]=('%d wildcat%s'):format(t.heads,t.heads==1 and '' or 's') end
 if t.wrecks>0 then parts[#parts+1]=('%d wreck%s cleared'):format(t.wrecks,t.wrecks==1 and '' or 's') end
 require('src.notify').post(u,{kind='news',paid=true,title='Bounty payout',
  text=('+%d CR for %s'):format(math.floor(paid),table.concat(parts,' and '))})
end
return B
