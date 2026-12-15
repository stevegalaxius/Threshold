--[[
	The comms window: the player's open conversation (src/comms.lua), in a
	wide panel docked above the hotbar (src/hotbar.lua) at the bottom of the
	screen, so long lines, rumors and quest text have room.

	  header    who you're talking to, their faction and what they think of
	            you, and the countdown when the other side is waiting
	  log       the whole exchange, newest at the bottom; the wheel scrolls
	            it back while the cursor is over the window
	  options   numbered answers. While the window is open, keys 1 to 9 pick
	            them (the hotbar gets its keys back when it closes); a click
	            works too

	An NPC never opens it on you. A hail shows as a notice and a chip at the
	top of the screen with its countdown; C (or a click on the chip) opens
	the window, and C, Esc or the x closes it again while the timer runs.
	With no hail waiting, C hails a ship yourself (src/npc_chat.lua) and
	opens the window on its answer. The game keeps running and the flight
	keys keep working while it's up: only clicks on the window are its own.
]]
local HUD=require('src.hud')
local Station=require('src.ui.station')
local Comms=require('src.comms')
local Kit=require('src.ui.kit')
local inside=Kit.inside
local UI={openId=nil,scroll=0}

UI.W,UI.MIN_W,UI.PAD,UI.LINE,UI.HEAD=760,460,16,18,54
UI.SIDE=360         -- room kept for the status panel at the bottom left

local function current() return Comms.playerChannel() end
-- A call made from the station's Captains tab (ch.v.docked) shows only
-- while docked, inside that tab (UI.dockRect, set as the tab draws);
-- every other call only in flight.
local function visible(game,ch)
 if ch.v.docked then return game.state=='docked' end
 return game.state~='docked'
end
function UI.isOpen(game)
 local ch=current()
 return ch~=nil and UI.openId==ch.id and visible(game,ch)
end
-- Close the window. A call you made yourself (src/npc_chat.lua) hangs up
-- there; one someone else opened (a patrol, a pirate) stays waiting on
-- its chip until its timer runs out.
local function hide(game,ch)
 if ch and ch.scriptId=='chat' then require('src.npc_chat').hangUp(game,ch) end
 UI.openId=nil
end
function UI.toggle(game)
 local ch=current()
 if not ch then return false end
 if UI.openId==ch.id then hide(game,ch) else UI.openId=ch.id end
 UI.scroll=0
 return true
end

-- The player calls a ship: the nearest to the cursor, else to the ship.
function UI.hail(game)
 local ch,why=require('src.npc_chat').hail(game)
 if not ch then game:toast((why or 'no answer'):upper(),1.5);return true end
 UI.openId,UI.scroll=ch.id,0
 return true
end

local function wrap(font,text,w)
 local _,lines=font:getWrap(text,w)
 return lines
end

-- The window's layout: frame, close box, log lines (all of them; draw
-- shows the window onto them), option rows.
local function layout(game,ch)
 local lg=love.graphics
 local W,H=lg.getWidth(),lg.getHeight()
 local dock=ch.v.docked and UI.dockRect
 local w=dock and dock.w or math.max(math.min(UI.MIN_W,W-32),math.min(UI.W,W-UI.SIDE*2))
 local x=dock and dock.x or math.floor((W-w)/2)
 local inner=w-UI.PAD*2
 local body=HUD.font(14)
 local lines={}
 for i,entry in ipairs(ch.log) do
  local you=entry.who=='listener'
  local indent=you and 18 or 0
  for _,t in ipairs(wrap(body,entry.text,inner-indent)) do
   lines[#lines+1]={text=t,you=you,latest=i==#ch.log,indent=indent}
  end
  if i<#ch.log then lines[#lines+1]={text='',gap=true} end
 end
 local rows,optH={},0
 for i,o in ipairs(Comms.options(ch)) do
  local wrapped=wrap(body,o.label,inner-40)
  local h=#wrapped*UI.LINE+10
  rows[i]={label=o.label,lines=wrapped,enabled=o.enabled,index=i,h=h}
  optH=optH+h+4
 end
 local bottom=dock and dock.y+dock.h or require('src.hotbar').top()-10
 local maxH=dock and dock.h or math.min(math.floor(H*.62),bottom-100)
 local logRoom=math.max(3*UI.LINE,maxH-UI.HEAD-optH-UI.PAD*2-8)
 local logH=math.min(#lines*UI.LINE,logRoom)
 local h=UI.HEAD+logH+8+optH+UI.PAD
 local y=bottom-h
 -- (in the Captains tab the log fills the pane, answers at the bottom)
 if dock then logH=logH+(dock.h-h);h=dock.h;y=dock.y end
 local L={x=x,y=y,w=w,h=h,lines=lines,inner=inner,options={},
  log={x=x+UI.PAD,y=y+UI.HEAD,w=inner,h=logH},
  close={x=x+w-32,y=y+10,w=22,h=22}}
 local maxScroll=math.max(0,#lines-math.floor(logH/UI.LINE))
 UI.scroll=math.max(0,math.min(UI.scroll,maxScroll))
 L.maxScroll=maxScroll
 local by=y+UI.HEAD+logH+8
 for i,r in ipairs(rows) do
  r.x,r.y,r.w=x+UI.PAD,by,inner
  L.options[i]=r
  by=by+r.h+4
 end
 return L
end

-- The chip shown while a hail waits and the window is closed.
local function chipRect(game)
 local W=love.graphics.getWidth()
 local w=360
 return {x=math.floor((W-w)/2),y=110,w=w,h=34}
end

function UI.blocksMouse(game)
 local ch=current()
 if not ch or not visible(game,ch) then return false end
 local mx,my=love.mouse.getPosition()
 if UI.isOpen(game) then return inside(layout(game,ch),mx,my) end
 return inside(chipRect(game),mx,my)
end
-- The cursor shows while the window is up, so the answers can be clicked.
function UI.wantsCursor(game) return UI.isOpen(game) end

local function pick(ch,i)
 Comms.choose(ch,i)
 UI.scroll=0
end

local NUMBER={}
for i=1,9 do NUMBER[tostring(i)]=i;NUMBER['kp'..i]=i end

function UI.keypressed(game,key)
 local open=current()
 if game.state=='docked' and not (open and open.v.docked) then return false end
 if key=='c' and game.state~='docked' then
  if current() then return UI.toggle(game) end
  return UI.hail(game)
 end
 if not UI.isOpen(game) then return false end
 if key=='escape' then hide(game,open);return true end
 local i=NUMBER[key]
 if i then
  local ch=current()
  local o=Comms.options(ch)[i]
  if o and o.enabled then pick(ch,i) end
  return true             -- the number is the window's while it's open
 end
 return false
end

function UI.wheelmoved(game,dy)
 local ch=current()
 if not ch or not UI.isOpen(game) then return false end
 local L=layout(game,ch)
 local mx,my=love.mouse.getPosition()
 if not inside(L,mx,my) then return false end
 UI.scroll=math.max(0,math.min(L.maxScroll,UI.scroll+(dy>0 and 2 or -2)))
 return true
end

function UI.mousepressed(game,mx,my,button)
 local ch=current()
 if not ch or not visible(game,ch) or button~=1 then return false end
 if not UI.isOpen(game) then
  if inside(chipRect(game),mx,my) then UI.openId=ch.id;return true end
  return false
 end
 local L=layout(game,ch)
 if inside(L.close,mx,my) then hide(game,ch);return true end
 for _,r in ipairs(L.options) do
  if inside(r,mx,my) then
   if r.enabled then pick(ch,r.index) end
   return true
  end
 end
 return inside(L,mx,my)
end

local function timer(ch)
 local left=Comms.remaining(ch)
 return left and ('%ds'):format(math.ceil(left)) or ''
end

local function drawChip(game,ch)
 local lg=love.graphics
 local r=chipRect(game)
 HUD.panel(r.x,r.y,r.w,r.h)
 local pulse=.6+.4*math.abs(math.sin(game.time*3))
 lg.setFont(HUD.font(13))
 lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],pulse)
 local n=ch.script.notice
 lg.print(n and n.chip or 'HAIL',r.x+12,r.y+9)
 lg.setColor(HUD.INK)
 local who=Comms.factionName(game,ch.speaker)..' '..Comms.nameOf(ch.speaker,game)
 lg.printf(who..'   [C] '..(n and n.verb or 'answer'),r.x+56,r.y+9,r.w-110,'left')
 lg.setColor(HUD.WARN)
 lg.printf(timer(ch),r.x,r.y+9,r.w-12,'right')
end

-- What the other side thinks of you, for the header.
local function moodLine(game,other)
 local Chat=require('src.npc_chat')
 local r=Chat.record(game,other)
 if not r then return 'Comms channel open' end
 local Rep=require('src.reputation')
 local tier=Rep.tierName(Chat.attitude(game,r))
 local role=Chat.isHired(game,r) and 'In your squad' or 'Comms channel open'
 return role..' \194\183 '..tier
end

function UI.draw(game)
 local ch=current()
 if not ch then return end
 -- a station call ends when you leave the station
 if ch.v.docked and game.state~='docked' then Comms.close(ch,'ended');return end
 if not visible(game,ch) then return end
 if not UI.isOpen(game) then return drawChip(game,ch) end
 local lg=love.graphics
 local L=layout(game,ch)
 Station.panel(L.x,L.y,L.w,L.h)
 local other=ch.speaker.isPlayer and ch.listener or ch.speaker
 local rec=ch.v.record
 local name=rec and (require('src.origins').display(rec) or require('src.npc_chat').shipName(rec)) or Comms.nameOf(other,game)
 Station.ledgerText(L.x+2,L.y,Comms.factionName(game,other)..' \194\183 '..name,moodLine(game,other))
 lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
 lg.printf(ch.v.docked and '1-9 answer   Esc leave' or '1-9 answer   C close',L.x,L.y+32,L.w-UI.PAD,'right')
 lg.setFont(HUD.font(16));lg.setColor(HUD.WARN)
 lg.printf(timer(ch),L.x,L.y+10,L.w-44,'right')
 -- a countdown bar under the header
 local left=Comms.remaining(ch)
 if left and ch.enteredAt and ch.deadline then
  local span=math.max(.001,ch.deadline-ch.enteredAt)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],.5)
  lg.rectangle('fill',L.x+UI.PAD,L.y+UI.HEAD-6,(L.w-UI.PAD*2)*left/span,2)
 end
 Station.button(L.close,'x')
 -- the log, scrolled from the bottom
 lg.setFont(HUD.font(14))
 local fit=math.floor(L.log.h/UI.LINE)
 local last=#L.lines-UI.scroll
 local first=math.max(1,last-fit+1)
 lg.setScissor(L.log.x,L.log.y,L.log.w,L.log.h)
 local y=L.log.y
 for i=first,last do
  local line=L.lines[i]
  if not line.gap then
   if line.you then lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],.75)
   else lg.setColor(line.latest and HUD.INK or HUD.DIM) end
   lg.print(line.text,L.log.x+line.indent,y)
  end
  y=y+UI.LINE
 end
 lg.setScissor()
 if UI.scroll>0 then
  lg.setFont(HUD.font(11));lg.setColor(HUD.DIM)
  lg.printf('more below',L.log.x,L.log.y+L.log.h-12,L.log.w,'right')
 end
 -- a rule, then the numbered answers
 lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],.25)
 lg.rectangle('fill',L.x+UI.PAD,L.log.y+L.log.h+3,L.inner,1)
 local mx,my=love.mouse.getPosition()
 lg.setFont(HUD.font(14))
 for _,r in ipairs(L.options) do
  local hot=r.enabled and inside(r,mx,my)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],hot and .3 or .1)
  lg.rectangle('fill',r.x,r.y,r.w,r.h,5,5)
  lg.setColor(r.enabled and HUD.AQUA or HUD.DIM)
  lg.print(r.index<10 and tostring(r.index) or '',r.x+12,r.y+5)
  lg.setColor(r.enabled and HUD.INK or HUD.DIM)
  for j,t in ipairs(r.lines) do lg.print(t,r.x+36,r.y+5+(j-1)*UI.LINE) end
 end
end

return UI
