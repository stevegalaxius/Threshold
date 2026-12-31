--[[
	The Squad window (V, anywhere): your hires, wherever they are, what each
	is doing, the ones you've lost, and numbered orders for the whole wing
	(src/hires.lua). Keys 1 to 5 give an order while it's the front window.
	Orders for one hire go through its hail instead (C, then Orders).
]]
local HUD=require('src.hud')
local Station=require('src.ui.station')
local Kit=require('src.ui.kit')
local inside=Kit.inside
local UI={}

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

local function hires(game) return require('src.squads').hires(game.universe) end

-- The orders, in one row along the top.
local function orders()
 local x,y,w=Station.body()
 local gap,out=6,{}
 local cw=(w-gap*(#UI.ORDERS-1))/#UI.ORDERS
 for i,o in ipairs(UI.ORDERS) do out[i]={x=x+(i-1)*(cw+gap),y=y,w=cw,h=28,index=i,order=o.order,label=o.label} end
 return out
end

function UI.give(game,order)
 local n,why=require('src.hires').commandAll(game,order)
 if n>0 then game:toast((SAID[order] or order):upper(),2)
 else game:toast(('No one took it: '..(WHY[why or ''] or why or 'no hires')):upper(),2) end
 return n
end

local NUMBER={}
for i=1,9 do NUMBER[tostring(i)]=i;NUMBER['kp'..i]=i end
function UI.key(game,key)
 local o=UI.ORDERS[NUMBER[key] or 0]
 if not o or #hires(game)==0 then return false end
 UI.give(game,o.order)
 return true
end

function UI.press(game,mx,my,button)
 if button~=1 or #hires(game)==0 then return end
 for _,r in ipairs(orders()) do
  if inside(r,mx,my) then UI.give(game,r.order);return end
 end
end

function UI.draw(game)
 local lg=love.graphics
 local x,y,w=Station.body()
 local top=y
 if #hires(game)>0 then
  local mx,my=Kit.mouse()
  lg.setFont(HUD.font(13))
  for _,r in ipairs(orders()) do
   local hot=inside(r,mx,my)
   lg.setColor(HUD.AQUA[1],HUD.AQUA[2],HUD.AQUA[3],hot and .3 or .1)
   lg.rectangle('fill',r.x,r.y,r.w,r.h,5,5)
   lg.setColor(HUD.AQUA);lg.print(tostring(r.index),r.x+8,r.y+6)
   lg.setColor(HUD.INK);lg.print(Kit.fit(HUD.font(13),r.label,r.w-28),r.x+24,r.y+6)
  end
  y=y+40
 else
  lg.setFont(HUD.font(13));lg.setColor(HUD.DIM)
  lg.printf('Captains sign on when you ask them: hail one with C, or talk to one at a station.',x,y,w,'left')
  y=y+40
 end
 -- (all of it: the window scrolls)
 return require('src.ui.captains').squad(game,x,y,w,math.huge)-top
end

return UI
