--[[
	Bounties on pirates who rob ships (B-026). A raider that robs a ship
	where some station pays for law and order (the system's paying station,
	src/wreck_bounty.lua payer) is wanted there: whoever lands the last hit
	on it while the warrant stands is paid, the player in the usual rolling
	payout (B.payPlayer), an NPC straight into its credits.

	One rule online and offline: robbery.lua calls P.robbed when a demand
	is met, encounters.lua when a broken civilian surrenders; both death
	paths (game_wrecks.lua online, encounters.lua offline) call P.death.
	Wildcats are factionless pirates: a wildcat that robs is wanted the
	same way, on top of the bounty on its site (src/wildcats.lua).

	Saved on the pirate's record: r.wanted = { station, area, amount,
	robberies, untilClock }. Each robbery adds to the amount and renews the
	warrant; it lapses T.pirateWantedHours after the last one.
]]
local T=require('src.tuning')
local L=require('src.locations')
local P={}

function P.active(u,r)
 local w=r and r.wanted
 return w and (u.clock or 0)<(w.untilClock or 0) and w or nil
end
-- A pirate's record robbed a ship in area, at x, y in that map if known
-- (else where its record is). The place is the warrant's last sighting.
function P.robbed(u,r,area,x,y)
 if not r or not area then return end
 local station=require('src.wreck_bounty').payer(area)
 if not station then return end -- nobody keeps the law here
 local clock=u.clock or 0
 local w=P.active(u,r)
 local fresh=not w or w.station~=station
 if fresh then w={station=station,area=area,amount=require('src.wildcats').perHead(r),robberies=0} end
 w.robberies=w.robberies+1
 if not fresh then w.amount=w.amount+T.pirateBountyPerRobbery end
 w.untilClock=clock+T.pirateWantedHours*3600
 if not x then x,y=require('src.alife').point(r,clock) end
 w.seen={area=area,x=x,y=y,at=clock}
 r.wanted=w
 if fresh then
  local where=L.byId[station] and L.byId[station].name or station
  local Fields=require('src.fields')
  require('src.notify').post(u,{kind='news',title='Pirate wanted',
   text=('%s pays %d cr for %s, who robbed a ship off %s.'):format(where,w.amount,r.label or 'a pirate',Fields[area] and Fields[area].name or area),
   key='wanted:'..tostring(r.id)})
  require('src.simulation_history').note(u,'pirate_wanted',clock,area,{r.id},{station=station,amount=w.amount},station)
 end
end
-- A ship died. killer: 'player', an NPC id or nil. Returns what the player
-- is owed for it, if anything.
function P.death(u,r,killer)
 local w=P.active(u,r)
 if not w then return end
 local Q=package.loaded['src.quests'];if Q and Q.warrantDeath then Q.warrantDeath(u,r,killer) end
 r.wanted=nil
 if killer=='player' then return require('src.wreck_bounty').payPlayer(u,w.station,w.amount,'head') end
 local k=killer and u.npcs and u.npcs[killer]
 if not k or k==r then return end
 local pay=require('src.accounts').pay(u,w.station,w.amount,'bounty')
 k.credits=(k.credits or 0)+pay;k.bountyEarnings=(k.bountyEarnings or 0)+pay
 u.pirateBountiesPaid=(u.pirateBountiesPaid or 0)+1
end
return P
