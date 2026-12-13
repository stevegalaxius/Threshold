--[[
	The Captains tab (docked): who else is docked here, and a call with
	any of them. The first step toward a station bar (B-027).

	  left    a card for each captain docked at this station
	          (src/npc_chat.lua, Chat.station): ship, faction, line of
	          work, what it's doing, what it thinks of you, and a tag on
	          your own hires. Your hires first, then the friendliest.
	  right   the conversation, in the same comms window as in flight
	          (src/ui/comms.lua, drawn into this pane), or a short note
	          until you pick someone.

	Docked captains always have time to talk: nobody is fighting or on
	approach. The call ends when you pick someone else or undock.
]]
local HUD,Station=require('src.hud'),require('src.ui.station')
local Kit=require('src.ui.kit')
local Chat=require('src.npc_chat')
local Comms=require('src.comms')
local CommsUI=require('src.ui.comms')
local Rep=require('src.reputation')
local lg=love.graphics
local View={scroll=0,selected=nil}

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

local function activeCall(game)
 local ch=Comms.playerChannel()
 return ch and ch.v.docked and not ch.closed and ch or nil
end

local function shipName(r) return Chat.shipName(r) or 'Ship' end

function View.draw(game)
 local list,right=panes()
 Station.panel(list.x,list.y,list.w,list.h)
 local cs,_=cards(game)
 lg.setFont(HUD.font(14));lg.setColor(HUD.AQUA)
 lg.print(('Captains docked here  (%d)'):format(#cs),list.x+14,list.y+12)
 local call=activeCall(game)
 local mx,my=love.mouse.getPosition()
 lg.setScissor(list.x,list.y+40,list.w,list.h-44)
 for _,card in ipairs(cs) do
  local c=card.c;local r=c.record
  local on=call and call.v.record==r
  local hot=Kit.inside(card,mx,my)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],on and .3 or hot and .18 or .08)
  lg.rectangle('fill',card.x,card.y,card.w,card.h,5,5)
  if on then lg.setColor(HUD.AQUA);lg.rectangle('line',card.x+.5,card.y+.5,card.w-1,card.h-1,5,5) end
  local e=Chat.entityFor(game,c)
  lg.setFont(HUD.font(15));lg.setColor(HUD.INK)
  lg.print(shipName(r),card.x+12,card.y+8)
  lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
  lg.print(Comms.factionName(game,e)..' \194\183 '..workName(r),card.x+12,card.y+30)
  local status=r.taskStatus or (r.task and 'on a job') or 'between jobs'
  lg.setColor(HUD.INK[1],HUD.INK[2],HUD.INK[3],.8)
  lg.printf(status:sub(1,1):upper()..status:sub(2),card.x+12,card.y+50,card.w-24,'left')
  -- what it thinks of you, top right
  local tier=Rep.tier(c.attitude)
  lg.setFont(HUD.font(12));lg.setColor(TIER_COLOR[tier.id] or HUD.INK)
  lg.printf(c.hired and 'In your squad' or tier.name,card.x,card.y+10,card.w-12,'right')
 end
 lg.setScissor()
 if #cs==0 then
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.printf('Nobody else is docked here right now.',list.x+14,list.y+48,list.w-28,'left')
 end
 -- the conversation, or a note until there is one
 if call and CommsUI.openId==call.id then
  CommsUI.dockRect=right
  CommsUI.draw(game)
 else
  Station.panel(right.x,right.y,right.w,right.h)
  lg.setFont(HUD.font(16));lg.setColor(HUD.INK)
  lg.print('Talk to a captain',right.x+16,right.y+14)
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.printf('Pick a captain on the left to open a channel. Docked captains have time to talk: ask what they have seen out there, or what it would take for them to fly with you.\n\nYour own hires are listed first.',
   right.x+16,right.y+44,math.min(right.w-32,560),'left')
 end
end

function View.mousepressed(game,mx,my,button)
 if button~=1 then return false end
 for _,card in ipairs((cards(game))) do
  if Kit.inside(card,mx,my) then
   local ch=Chat.hail(game,Chat.entityFor(game,card.c),true)
   if ch then CommsUI.openId,CommsUI.scroll=ch.id,0 end
   return true
  end
 end
 return false
end

function View.wheelmoved(game,dy)
 local cs,list=cards(game)
 local mx,my=love.mouse.getPosition()
 if not Kit.inside(list,mx,my) then return false end
 local total=#cs*(View.CARD_H+View.GAP)
 View.scroll=Kit.scroll(View.scroll,dy,View.CARD_H,math.max(0,total-(list.h-50)))
 return true
end

return View
