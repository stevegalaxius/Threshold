--[[
	The call window: the player's open conversation (src/comms.lua), in a
	window of its own (src/ui/windows.lua, registered in src/ui/desk.lua),
	in flight and docked alike.

	  header    what they think of you, and the countdown when the other
	            side is waiting (who it is, is the window's title)
	  log       the whole exchange, newest at the bottom; the wheel scrolls
	            it back while the cursor is over the window
	  options   numbered answers. While it's the front window, keys 1 to 9
	            pick them (the hotbar gets its keys back when it closes); a
	            click works too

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
local events=require('src.events')
local inside=Kit.inside
local UI={openId=nil,scroll=0}

UI.PAD,UI.LINE,UI.HEAD=6,18,34

local function current() return Comms.playerChannel() end
-- A call made while docked (ch.v.docked) shows only while docked; every
-- other call only in flight.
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
function UI.hide(game,ch)
 ch=ch or current()
 if ch and ch.scriptId=='chat' then require('src.npc_chat').hangUp(game,ch) end
 UI.openId=nil
end
function UI.toggle(game)
 local ch=current()
 if not ch then return false end
 if UI.openId==ch.id then UI.hide(game,ch) else UI.openId=ch.id end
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

-- What goes where in the window's inside r: log lines (all of them; draw
-- shows its part of them) and option rows, the answers along the bottom.
local function layout(ch,r)
 local inner=r.w-UI.PAD*2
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
 -- (at least three lines of the log: past that the window itself scrolls)
 local logH=math.max(3*UI.LINE,r.h-UI.HEAD-optH-8)
 local L={x=r.x,y=r.y,w=r.w,h=UI.HEAD+logH+8+optH,lines=lines,inner=inner,options={},
  log={x=r.x+UI.PAD,y=r.y+UI.HEAD,w=inner,h=logH}}
 L.maxScroll=math.max(0,#lines-math.floor(logH/UI.LINE))
 UI.scroll=math.max(0,math.min(UI.scroll,L.maxScroll))
 local by=r.y+UI.HEAD+logH+8
 for i,row in ipairs(rows) do
  row.x,row.y,row.w=r.x+UI.PAD,by,inner
  L.options[i]=row
  by=by+row.h+4
 end
 return L
end
-- The window's inside just now (src/ui/windows.lua).
local function frame()
 local x,y,w,h=Station.body()
 return {x=x,y=y,w=w,h=h}
end

-- The chip shown while a hail waits and the window is closed.
local function chipRect(game)
 local W=love.graphics.getWidth()
 local w=360
 return {x=math.floor((W-w)/2),y=110,w=w,h=34}
end

-- The chip's rect while a hail waits with the window closed, else nil.
function UI.chip(game)
 local ch=current()
 if ch and visible(game,ch) and not UI.isOpen(game) then return chipRect(game) end
end

local function pick(ch,i)
 Comms.choose(ch,i)
 UI.scroll=0
end

local NUMBER={}
for i=1,9 do NUMBER[tostring(i)]=i;NUMBER['kp'..i]=i end

-- C, anywhere in flight: answer, close, or call someone yourself.
function UI.keypressed(game,key)
 if key~='c' or game.state=='docked' then return false end
 if current() then return UI.toggle(game) end
 return UI.hail(game)
end
-- Keys while it's the front window.
function UI.key(game,key)
 local ch=current()
 if key=='escape' then UI.hide(game,ch);return true end
 local i=NUMBER[key]
 if i then
  local o=ch and Comms.options(ch)[i]
  if o and o.enabled then pick(ch,i) end
  return true             -- the number is the window's while it's in front
 end
 return false
end

function UI.wheel(game,dy)
 local ch=current()
 if not ch then return false end
 local L=layout(ch,frame())
 if L.maxScroll<=0 then return false end
 UI.scroll=math.max(0,math.min(L.maxScroll,UI.scroll+(dy>0 and 2 or -2)))
 return true
end

function UI.press(game,mx,my,button)
 local ch=current()
 if not ch or button~=1 then return end
 for _,r in ipairs(layout(ch,frame()).options) do
  if inside(r,mx,my) and r.enabled then pick(ch,r.index);return end
 end
end
function UI.pressChip(game)
 local ch=current()
 if ch then UI.openId,UI.scroll=ch.id,0 end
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

-- Who you're talking to: the window's title.
function UI.title(game)
 local ch=current()
 if not ch then return 'Comms' end
 local other=ch.speaker.isPlayer and ch.listener or ch.speaker
 local rec=ch.v.record
 local name=rec and (require('src.origins').display(rec) or require('src.npc_chat').shipName(rec)) or Comms.nameOf(other,game)
 return name..' \194\183 '..Comms.factionName(game,other)
end

function UI.drawChip(game)
 local ch=current()
 if ch and UI.chip(game) then drawChip(game,ch) end
end
-- Tells whoever listens (src/sound.lua) what the other side says, as it
-- shows in the window. Each line once: one you've heard stays silent when
-- you close the window and open it again.
local function speak(game,ch)
 if not (ch and UI.isOpen(game)) then
  if UI.speaking then UI.speaking=nil;events.emit('said') end
  return
 end
 local line
 for i=#ch.log,1,-1 do if ch.log[i].who=='speaker' then line=ch.log[i];break end end
 if not line or line==UI.heard then return end
 local first=UI.speaking~=ch.id and #ch.log==1 and ch.v.quiet
 UI.heard,UI.speaking=line,ch.id
 local other=ch.speaker.isPlayer and ch.listener or ch.speaker
 events.emit('said',line.text,ch.v.record and ch.v.record.id or other.alifeId or Comms.nameOf(other,game),first or false)
end
-- A station call ends when you leave the station.
function UI.update(game)
 local ch=current()
 if ch and ch.v.docked and game.state~='docked' then Comms.close(ch,'ended') end
 speak(game,current())
end

function UI.draw(game)
 local ch=current()
 if not ch then return end
 local lg=love.graphics
 local L=layout(ch,frame())
 local other=ch.speaker.isPlayer and ch.listener or ch.speaker
 lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
 lg.print(moodLine(game,other),L.x+UI.PAD,L.y+4)
 lg.setFont(HUD.font(16));lg.setColor(HUD.WARN)
 lg.printf(timer(ch),L.x,L.y+2,L.w-UI.PAD,'right')
 -- a countdown bar under the header
 local left=Comms.remaining(ch)
 if left and ch.enteredAt and ch.deadline then
  local span=math.max(.001,ch.deadline-ch.enteredAt)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],.5)
  lg.rectangle('fill',L.x+UI.PAD,L.y+UI.HEAD-6,(L.w-UI.PAD*2)*left/span,2)
 end
 -- the log, scrolled from the bottom
 lg.setFont(HUD.font(14))
 local fit=math.floor(L.log.h/UI.LINE)
 local last=#L.lines-UI.scroll
 local first=math.max(1,last-fit+1)
 Kit.clip(L.log.x,L.log.y,L.log.w,L.log.h)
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
 Kit.unclip()
 if UI.scroll>0 then
  lg.setFont(HUD.font(11));lg.setColor(HUD.DIM)
  lg.printf('more below',L.log.x,L.log.y+L.log.h-12,L.log.w,'right')
 end
 -- a rule, then the numbered answers
 lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],.25)
 lg.rectangle('fill',L.x+UI.PAD,L.log.y+L.log.h+3,L.inner,1)
 local mx,my=Kit.mouse()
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
 return L.h
end

return UI
