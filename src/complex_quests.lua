--[[
	"Clear the complex": the player's side of the deadspace contracts
	(src/deadspace.lua). One offer per open contract, at the station that
	posted it, for as long as there is room for another crew on it. Taking it
	signs the player on (its hires fly with it and count as the same crew) and
	puts the complex on its gate's list; dropping it takes it off again.

	A wildcat hideout under bounty has a contract too ('hideout'): a prize
	for clearing it on top of its heads, winner takes all (src/wildcats.lua
	W.contract). It sends nobody and caps nobody: hunters on the board's
	slots are on it already. Taking it signs you and your hires on and
	marks the hideout on your map; it is listed first on the Bounties pane.

	Like bounties it skips the arbiter's per-station slots. The race is
	settled by D.cleared, not here; this only catches what it missed.
]]
local T=require('src.tuning')
local L=require('src.locations')
local Tasks=require('src.tasks')
local D=require('src.deadspace')
return function(Q)
 local function instOf(u,q)
  local inst=require('src.sites').list(u)[q.subject]
  return inst and not inst.done and inst or nil
 end
 local function describe(u,inst)
  local n=Tasks.holderCount(D.offer(u,inst))
  return ('through the %s · winner takes all · %s'):format(require('data.gates')[inst.home].name,
   n==0 and 'nobody on it yet' or ('%d of %d crews on it'):format(n,T.deepCrews))
 end
 Q.generators.complex={
  label='Complex',
  keep=function(u,q)
   local inst=instOf(u,q)
   if not inst or Tasks.full(D.offer(u,inst)) then return false end
   q.expires,q.detail=inst.expires,describe(u,inst)
   return true
  end,
  refuse=function(u,q)
   local inst=instOf(u,q)
   if not inst then return 'The complex is gone' end
   if Tasks.full(D.offer(u,inst)) then return 'Enough crews are on it already' end
  end,
  accepted=function(u,q,clock) D.sign(u,instOf(u,q),'player',clock) end,
  abandoned=function(u,q) local inst=instOf(u,q);if inst then D.drop(u,inst,'player') end end,
  deadline=function(u,q) return instOf(u,q).expires end,
  resolve=function(game,q,clock)
   local inst=instOf(game.universe,q)
   if not inst then return 'failed','The complex is gone' end
   q.deadline=math.max(inst.expires,clock+2*T.questTick)
   q.detail=describe(game.universe,inst)
  end,
 }
 function Q.postComplexes(u,clock,ctx)
  local s=Q.state(u)
  for _,inst in ipairs(D.open(u)) do
   local key='complex|'..inst.id
   local offer=D.offer(u,inst)
   if inst.giver and offer and not ctx.taken[key] and L.byId[inst.giver] and not Tasks.full(offer) then
    s.nextId=s.nextId+1
    local id='quest/'..s.nextId
    s.offers[id]={id=id,kind='complex',giver=inst.giver,subject=inst.id,area=inst.home,key=key,unit=inst.pay,amount=1,quiet=true,
     title='Clear the complex',detail=describe(u,inst),posted=clock,expires=inst.expires}
    ctx.taken[key]=true
   end
  end
 end
 -- Hideouts: one offer each while it's under bounty.
 local function hideoutOf(u,q)
  local inst=require('src.sites').list(u)[q.subject]
  return inst and not inst.done and not inst.deep and inst.bounty and inst.pay and inst or nil
 end
 local function hideoutDetail(u,inst)
  local F=require('src.fields')
  return ('%d wildcats left · off %s · winner takes all · on top of every head'):format(require('src.wildcats').posted(u,inst.id),
   F[inst.home] and F[inst.home].name or inst.home)
 end
 Q.generators.hideout={
  label='Hideout',
  keep=function(u,q)
   local inst=hideoutOf(u,q)
   if not inst then return false end
   q.unit,q.detail=inst.pay,hideoutDetail(u,inst)
   return true
  end,
  refuse=function(u,q) if not hideoutOf(u,q) then return 'The hideout is gone' end end,
  accepted=function(u,q) hideoutOf(u,q).playerSigned=true end,
  abandoned=function(u,q) local inst=hideoutOf(u,q);if inst then inst.playerSigned=nil end end,
  deadline=function() return math.huge end,
  resolve=function(game,q)
   local inst=hideoutOf(game.universe,q)
   if not inst then return 'failed','The hideout is gone' end
   q.detail=hideoutDetail(game.universe,inst)
  end,
 }
 function Q.postHideouts(u,clock,ctx)
  local s=Q.state(u)
  local list={}
  for _,inst in pairs(require('src.sites').list(u)) do if hideoutOf(u,{subject=inst.id}) then list[#list+1]=inst end end
  table.sort(list,function(a,b) return a.id<b.id end)
  for _,inst in ipairs(list) do
   local key='hideout|'..inst.id
   local giver=inst.bounty.station
   if not ctx.taken[key] and L.byId[giver] then
    s.nextId=s.nextId+1
    local id='quest/'..s.nextId
    s.offers[id]={id=id,kind='hideout',giver=giver,subject=inst.id,area=inst.home,key=key,unit=inst.pay,amount=1,quiet=true,
     title='Clear the hideout: '..require('src.sites').name(inst),detail=hideoutDetail(u,inst),posted=clock,expires=math.huge}
    ctx.taken[key]=true
   end
  end
 end
 -- The gate a held contract goes through, or the hideout, on this map.
 function Q.complexMarker(game,q)
  if q.kind=='hideout' then
   local inst=hideoutOf(game.universe,q)
   if not inst then return end
   local F=require('src.fields')
   local hid=require('src.sites').fieldId(inst.id,1)
   if not F.holds(game,hid) then return end
   local x,y=F.center(hid)
   return x,y,'Hideout: '..require('src.sites').name(inst),F[hid] and F[hid].radius
  end
  local inst=instOf(game.universe,q)
  if not inst or game.fieldId~=require('src.fields').mapOf(inst.home) then return end
  local x,y=D.gateSpot(inst.home)
  return x,y,q.title
 end
 -- The race is over for the player (D.cleared, D.closing).
 function Q.complexOver(u,inst,status,text,game)
  for _,q in pairs(Q.state(u).active) do
   if (q.kind=='complex' or q.kind=='hideout') and q.subject==inst.id then Q.settle(u,q,status,u.clock or 0,game,text);return q end
  end
 end
end
