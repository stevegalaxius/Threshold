--[[
	Squad orders (V in flight): a panel above the hotbar with the player's
	hires, where each is and what it's doing, and numbered orders for the
	whole wing (src/hires.lua). Keys 1 to 5 give an order while it's open,
	V or Esc closes it. Orders for one hire go through its hail instead
	(C, then Orders).
]]
local HUD=require('src.hud')
local Station=require('src.ui.station')
local Kit=require('src.ui.kit')
local inside=Kit.inside
local UI={open=false}

UI.W,UI.MIN_W,UI.PAD,UI.LINE,UI.HEAD=640,460,16,22,54
UI.SIDE=360         -- room kept for the status panel at the bottom left

UI.ORDERS={
 {order='follow',label='Form up'},
 {order='hold',label='Hold here'},
 {order='attack',label='Attack'},
 {order='dock',label='Dock, wait'},
 {order='home',label='Go home'},
}
local SAID={follow='Squad forming up',hold='Squad holding',attack='Squad engaging your target',
 dock='Squad docking to wait for you',home='Squad heading home'}
local WHY={['no target']='lock a target first',['not here']='no hires out here with you',
 ['no station here']='no station to dock at',['no home']='no home to go to',
 ['own side']='they won\'t fire on their own side'}

function UI.isOpen(game) return UI.open and game.state~='docked' end

-- Kept low and short (two short lines a hire, the orders in one row) so it
-- doesn't cover the player's ship in the middle of the screen.
local function layout(game)
 local lg=love.graphics
 local W=lg.getWidth()
 local hires=require('src.squads').hires(game.universe)
 local w=math.max(math.min(UI.MIN_W,W-32),math.min(UI.W,W-UI.SIDE*2))
 local rows=math.max(1,#hires)
 local h=UI.HEAD+rows*UI.LINE*1.7+10+UI.LINE+8+UI.PAD
 local x=math.floor((W-w)/2)
 local y=require('src.hotbar').top()-10-h
 local L={x=x,y=y,w=w,h=h,hires=hires,orders={}}
 local by=y+UI.HEAD+rows*UI.LINE*1.7+10
 local gap=6
 local cw=(w-UI.PAD*2-gap*(#UI.ORDERS-1))/#UI.ORDERS
 for i,o in ipairs(UI.ORDERS) do
  L.orders[i]={x=x+UI.PAD+(i-1)*(cw+gap),y=by,w=cw,h=UI.LINE+8,index=i,order=o.order,label=o.label}
 end
 return L
end

function UI.give(game,order)
 local n,why=require('src.hires').commandAll(game,order)
 if n>0 then game:toast((SAID[order] or order):upper(),2)
 else game:toast(('No one took it: '..(WHY[why or ''] or why or 'no hires')):upper(),2) end
 return n
end

local NUMBER={}
for i=1,9 do NUMBER[tostring(i)]=i;NUMBER['kp'..i]=i end

function UI.keypressed(game,key)
 if game.state=='docked' then UI.open=false;return false end
 if key=='v' then
  if not UI.open and #require('src.squads').hires(game.universe)==0 then
   game:toast('NO HIRES: HAIL A CAPTAIN TO SIGN ONE ON',2);return true
  end
  UI.open=not UI.open;return true
 end
 if not UI.open then return false end
 if key=='escape' then UI.open=false;return true end
 local i=NUMBER[key]
 if i then
  local o=UI.ORDERS[i]
  if o then UI.give(game,o.order);UI.open=false end
  return true
 end
 return false
end

function UI.blocksMouse(game)
 if not UI.isOpen(game) then return false end
 local mx,my=love.mouse.getPosition()
 return inside(layout(game),mx,my)
end

function UI.mousepressed(game,mx,my,button)
 if not UI.isOpen(game) or button~=1 then return false end
 local L=layout(game)
 for _,r in ipairs(L.orders) do
  if inside(r,mx,my) then UI.give(game,r.order);UI.open=false;return true end
 end
 return inside(L,mx,my)
end

function UI.draw(game)
 if not UI.isOpen(game) then return end
 local lg=love.graphics
 local Hires=require('src.hires')
 local Origins=require('src.origins')
 local Chat=require('src.npc_chat')
 local L=layout(game)
 Station.panel(L.x,L.y,L.w,L.h)
 Station.ledgerText(L.x+2,L.y,'Squad orders',#L.hires..' of '..require('src.tuning').hireMax..' hired')
 lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
 lg.printf('1-5 order   V close',L.x,L.y+30,L.w-UI.PAD,'right')
 local y=L.y+UI.HEAD
 if #L.hires==0 then
  lg.setColor(HUD.DIM);lg.setFont(HUD.font(13))
  lg.print('No one has signed on.',L.x+UI.PAD,y)
 end
 for _,r in ipairs(L.hires) do
  lg.setFont(HUD.font(14));lg.setColor(HUD.INK)
  lg.print(Origins.display(r) or r.id,L.x+UI.PAD,y)
  lg.setFont(HUD.font(12));lg.setColor(HUD.DIM)
  lg.print(Chat.shipName(r)..' \194\183 '..Hires.where(game,r)..' \194\183 loyal '..math.floor((r.loyalty or 0)*100+.5)..'%',L.x+UI.PAD,y+UI.LINE-4)
  lg.setFont(HUD.font(13));lg.setColor(HUD.AQUA)
  lg.printf(Hires.status(game,r),L.x,y+1,L.w-UI.PAD,'right')
  y=y+UI.LINE*1.7
 end
 local mx,my=love.mouse.getPosition()
 lg.setFont(HUD.font(13))
 for _,r in ipairs(L.orders) do
  local hot=inside(r,mx,my)
  lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],hot and .3 or .1)
  lg.rectangle('fill',r.x,r.y,r.w,r.h,5,5)
  lg.setColor(HUD.AQUA);lg.print(tostring(r.index),r.x+8,r.y+6)
  lg.setColor(HUD.INK);lg.print(r.label,r.x+24,r.y+6)
 end
end

return UI
