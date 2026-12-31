--[[
	The Captains window (docked): who else is docked here, and a call with
	any of them. The first step toward a station bar (B-027).

	  left    a card for each captain docked at this station
	          (src/npc_chat.lua, Chat.station): ship, faction, line of
	          work, what it's doing, what it thinks of you, and a tag on
	          your own hires. Your hires first, then the friendliest.
	  right   the captain you picked: who it is, what it flies and
	          carries, what it's doing and what it thinks of you, what
	          passed between you (src/npc_history.lua), and a Talk button.
	          The conversation is the same call window as in flight
	          (src/ui/comms.lua).

	With no one picked, the right pane has the notables staying here and
	your squad's roster: every hire, wherever it is, and the ones you've
	lost.

	Picking a captain only looks at it: a conversation starts when you
	press Talk, so flicking through the list doesn't start (and restart)
	calls. Docked captains always have time to talk. The call ends when
	you close its window or undock.
]]
local HUD,Station=require('src.hud'),require('src.ui.station')
local Kit=require('src.ui.kit')
local Chat=require('src.npc_chat')
local Comms=require('src.comms')
local CommsUI=require('src.ui.comms')
local Rep=require('src.reputation')
local lg=love.graphics
local View={scroll=0,selected=nil}   -- selected: the picked captain's record id

View.CARD_H,View.GAP,View.LIST_W=78,6,470

local TIER_COLOR={hostile={1,.35,.3},wary={1,.7,.3},neutral={.75,.78,.8},friendly={.45,1,.55},trusted={.4,.85,1}}
local WORK={
 freight_regular='Freight hauler',ship_hauler='Ship mover',generalist='Odd jobs',industrial='Industry runs',
 scavenger='Salvager',bounty_hunter='Bounty hunter',local_police='Police',sat_tender='Satellite tender',
 raider='Raider',wildcat='Wildcat',
}
local function workName(r)
 if r.populationGroup=='miner' then return 'Miner' end
 return WORK[r.workProfile or ''] or 'Independent'
end

function View.offered(game)
 local p=game.player;local st=p and p.dockState and p.dockState.station
 return st~=nil and not st.sat
end

local function panes()
 local x,y,w,h=Station.body()
 local lw=math.min(View.LIST_W,math.floor(w*.42))
 return {x=x,y=y,w=lw,h=h},{x=x+lw+12,y=y,w=w-lw-12,h=h}
end

-- The card rects for this frame (list scrolled by View.scroll).
local function cards(game)
 local list=panes()
 local out={}
 local y=list.y+44-View.scroll
 for i,c in ipairs(Chat.station(game)) do
  out[i]={x=list.x+10,y=y,w=list.w-20,h=View.CARD_H,c=c}
  y=y+View.CARD_H+View.GAP
 end
 return out,list
end

local Origins=require('src.origins')
local function shipName(r) return Chat.shipName(r) or 'Ship' end
local function captainName(r) return Origins.display(r) or shipName(r) end

function View.draw(game)
 local list,right=panes()
 Station.panel(list.x,list.y,list.w,list.h)
 local cs,_=cards(game)
 lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA)
 lg.print(('Captains docked here  (%d)'):format(#cs),list.x+14,list.y+12)
 local mx,my=Kit.mouse()
 Kit.clip(list.x,list.y+40,list.w,list.h-44)
 for _,card in ipairs(cs) do
  local c=card.c;local r=c.record
  local on=View.selected==r.id
  local hot=Kit.inside(card,mx,my)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],on and .3 or hot and .18 or .08)
  lg.rectangle('fill',card.x,card.y,card.w,card.h,5,5)
  if on then lg.setColor(HUD.AQUA);lg.rectangle('line',card.x+.5,card.y+.5,card.w-1,card.h-1,5,5) end
  local e=Chat.entityFor(game,c)
  lg.setFont(HUD.font(15));lg.setColor(HUD.INK)
  lg.print(captainName(r),card.x+12,card.y+8)
  lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
  lg.print(shipName(r)..' \194\183 '..Comms.factionName(game,e)..' \194\183 '..workName(r),card.x+12,card.y+30)
  local status=r.taskStatus or (r.task and 'on a job') or 'between jobs'
  lg.setColor(HUD.INK[1],HUD.INK[2],HUD.INK[3],.8)
  lg.printf(status:sub(1,1):upper()..status:sub(2),card.x+12,card.y+50,card.w-24,'left')
  -- what it thinks of you, top right
  local tier=Rep.tier(c.attitude)
  lg.setFont(HUD.font(12));lg.setColor(TIER_COLOR[tier.id] or HUD.INK)
  lg.printf(c.hired and 'In your squad' or tier.name,card.x,card.y+10,card.w-12,'right')
 end
 Kit.unclip()
 if #cs==0 then
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.printf('Nobody else is docked here right now.',list.x+14,list.y+48,list.w-28,'left')
 end
 -- the picked captain, else who's staying here and your squad
 local picked
 for _,card in ipairs(cs) do if card.c.record.id==View.selected then picked=card.c end end
 View.talkRect=nil
 if picked then
  View.profile(game,picked,right,true)
 else
  Station.panel(right.x,right.y,right.w,right.h)
  local x,y,w=right.x+16,right.y+14,right.w-32
  local intro='Pick a captain to see who they are. Press Talk to open a channel: ask what they have seen out there, or what it would take for them to fly with you.'
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.printf(intro,x,y,w,'left')
  local _,wrapped=HUD.font(13):getWrap(intro,w)
  y=y+#wrapped*17+14
  local here=View.notables(game)
  if #here>0 then
   lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA);lg.print('Notables staying here',x,y);y=y+24
   lg.setFont(HUD.font(13));lg.setColor(HUD.INK)
   for _,line in ipairs(here) do lg.print(Kit.fit(HUD.font(13),line,w),x,y);y=y+20 end
   y=y+10
  end
  View.squad(game,x,y,w,right.y+right.h-16)
 end
end

-- The notables at this station (src/notables.lua), as "name, office".
function View.notables(game)
 local st=game.player.dockState and game.player.dockState.station
 local here=st and require('src.locations').canonical(st.key or st.locationId)
 local NB=require('src.notables');local out={}
 for _,n in ipairs(require('data.notables').cast) do
  local p=NB.person(game.universe,n.id)
  if p and p.status=='alive' and not p.trip and p.at==here then out[#out+1]=('%s, %s'):format(n.name,n.office) end
 end
 return out
end

-- Your squad, wherever they are (src/hires.lua). Also the Squad window's
-- list (V, src/ui/squad.lua). Returns where it ended.
function View.squad(game,x,y,w,bottom)
 local Hires=require('src.hires')
 local hires=require('src.squads').hires(game.universe)
 lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA)
 lg.print(('Your squad  (%d of %d)'):format(#hires,require('src.tuning').hireMax),x,y)
 y=y+26
 if #hires==0 then
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.print('No one has signed on yet.',x,y);y=y+24
 end
 for _,r in ipairs(hires) do
  if y>bottom-40 then break end
  lg.setFont(HUD.font(14));lg.setColor(HUD.INK)
  lg.print(captainName(r),x,y)
  lg.setFont(HUD.font(13));lg.setColor(TIER_COLOR.friendly)
  lg.printf(Hires.status(game,r),x,y,w,'right')
  lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
  lg.print(('%s \194\183 %s \194\183 loyal %d%% \194\183 %d cr an hour'):format(shipName(r),Hires.where(game,r),
   math.floor((r.loyalty or 0)*100+.5),math.floor(r.hireWage or 0)),x,y+19)
  y=y+44
 end
 local lost=game.universe.hireLosses or {}
 if #lost>0 and y<bottom-50 then
  y=y+6
  lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA)
  lg.print('Lost',x,y);y=y+24
  local now=game.universe.clock or 0
  lg.setFont(HUD.font(13))
  for _,l in ipairs(lost) do
   if y>bottom-20 then break end
   lg.setColor(TIER_COLOR.wary);lg.print(l.name..' '..l.how,x,y)
   lg.setColor(HUD.DIM);lg.printf(View.ago(now-l.clock),x,y,w,'right')
   y=y+22
  end
 end
 return y
end

-- What you can tell about a captain before you talk to it.
local function cargoLine(r)
 local items={}
 for id,n in pairs(r.ship and r.ship.cargo or {}) do
  local d=require('src.data').items[id]
  items[#items+1]={name=d and d.name or id,n=n}
 end
 table.sort(items,function(a,b) return a.n>b.n end)
 local out={}
 for i=1,math.min(3,#items) do out[i]=items[i].n..' '..items[i].name end
 return #out>0 and table.concat(out,', ') or 'Empty hold'
end
-- talk: they are docked here too, so you can.
function View.profile(game,c,right,talk)
 local r=c.record
 local e=Chat.entityFor(game,c)
 Station.panel(right.x,right.y,right.w,right.h)
 local x,y,w=right.x+16,right.y+14,right.w-32
 lg.setFont(HUD.font(18));lg.setColor(HUD.INK)
 lg.print(captainName(r),x,y)
 local tier=Rep.tier(c.attitude)
 lg.setFont(HUD.font(13));lg.setColor(TIER_COLOR[tier.id] or HUD.INK)
 lg.printf(c.hired and 'In your squad' or tier.name..' toward you',x,y+4,w,'right')
 lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
 lg.print(Comms.factionName(game,e)..' \194\183 '..workName(r),x,y+28)
 local rows={
  {'Origin',Origins.label(r)},
  {'Ship',shipName(r)},
  {'Doing',(r.taskStatus or (r.task and 'on a job') or 'between jobs')},
  {'Home',Chat.placeName(r.homeStation) or 'none'},
  {'Hold',cargoLine(r)},
 }
 if c.hired then
  local Hires=require('src.hires')
  rows[3]={'Doing',Hires.status(game,r)}
  rows[#rows+1]={'Wage',math.floor(r.hireWage or 0)..' cr an hour, loyal '..math.floor((r.loyalty or 0)*100+.5)..'%'}
 end
 local ry=y+64
 for _,row in ipairs(rows) do
  lg.setColor(HUD.DIM);lg.print(row[1],x,ry)
  lg.setColor(HUD.INK);lg.printf(row[2]:sub(1,1):upper()..row[2]:sub(2),x+80,ry,w-80,'left')
  ry=ry+24
 end
 if talk then
  View.talkRect={x=x,y=ry+8,w=160,h=32}
  Station.button(View.talkRect,'Talk',Kit.inside(View.talkRect,Kit.mouse()))
 end
 -- what passed between you (src/npc_history.lua), newest first
 local hy=ry+(talk and 58 or 14)
 lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA)
 lg.print('Between you',x,hy)
 lg.setFont(HUD.font(13))
 local lines=require('src.npc_history').lines(r)
 if #lines==0 then
  lg.setColor(HUD.DIM);lg.print('Nothing yet. You\'ve never dealt with this captain.',x,hy+26)
 end
 local now=game.universe.clock or 0
 for i,l in ipairs(lines) do
  local y2=hy+26+(i-1)*22
  if y2>right.y+right.h-24 then break end
  lg.setColor(l.tone>0 and TIER_COLOR.friendly or l.tone<0 and TIER_COLOR.wary or HUD.INK)
  lg.print(l.text..(l.n>1 and (' (x%d)'):format(l.n) or ''),x,y2)
  lg.setColor(HUD.DIM)
  lg.printf(View.ago(now-l.clock),x,y2,w,'right')
 end
end
function View.ago(dt)
 if dt<3600 then return math.max(1,math.floor(dt/60))..' min ago' end
 if dt<86400 then return math.floor(dt/3600)..' h ago' end
 return math.floor(dt/86400)..' days ago'
end

-- Open a channel to a captain docked here (the call window: src/ui/comms.lua).
function View.talk(game,c)
 local call=Comms.playerChannel()
 if call and call.v.docked and not call.closed then
  if call.v.record==c.record then CommsUI.openId=call.id;return end
  Comms.close(call,'ended')
 end
 local ch=Chat.hail(game,Chat.entityFor(game,c),true)
 if ch then CommsUI.openId,CommsUI.scroll=ch.id,0 end
end

function View.mousepressed(game,mx,my,button)
 if button~=1 then return false end
 if View.talkRect and Kit.inside(View.talkRect,mx,my) then
  for _,card in ipairs((cards(game))) do
   if card.c.record.id==View.selected then View.talk(game,card.c) end
  end
  return true
 end
 for _,card in ipairs((cards(game))) do
  if Kit.inside(card,mx,my) then
   -- (again: back to the notables and your squad)
   View.selected=View.selected~=card.c.record.id and card.c.record.id or nil
   return true
  end
 end
 return false
end

function View.wheelmoved(game,dy)
 local cs,list=cards(game)
 local mx,my=Kit.mouse()
 if not Kit.inside(list,mx,my) then return false end
 local total=#cs*(View.CARD_H+View.GAP)
 View.scroll=Kit.scroll(View.scroll,dy,View.CARD_H,math.max(0,total-(list.h-50)))
 return true
end

return View
