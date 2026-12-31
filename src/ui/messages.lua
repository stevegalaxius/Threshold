-- The Messages window: your notifications (src/notify.lua), newest first.
-- Click one as it shows on the HUD to open this.
local HUD,Station=require('src.hud'),require('src.ui.station')
local Kit=require('src.ui.kit')
local Notify=require('src.notify')
local lg=love.graphics
local View={scroll=0}

local function ago(u,t)
 local m=math.floor(math.max(0,(u.clock or 0)-t)/60)
 if m<1 then return 'just now' end
 if m<60 then return m..'m ago' end
 return math.floor(m/60)..'h '..(m%60)..'m ago'
end

function View.draw(game)
 local x,y,w,h=Station.body()
 local u=game.universe;local list=Notify.history(u)
 lg.setFont(HUD.font(12));lg.setColor(HUD.DIM);lg.print('Everything sent straight to you: demands, notices, stories that name you.',x+4,y+2)
 local rowH=62;local top,bottom=y+24,y+h
 View.scroll=math.max(0,math.min(View.scroll,math.max(0,#list*rowH-(bottom-top))))
 Kit.clip(x,top,w,bottom-top)
 local ry=top-View.scroll
 for _,n in ipairs(list) do
  if ry+rowH>=top and ry<=bottom then
   lg.setColor(1,1,1,.04);lg.rectangle('fill',x,ry,w,rowH-6,4,4)
   Notify.drawIcon(n,x+6,ry+5,rowH-16,1)
   local tx=x+rowH-2
   lg.setFont(HUD.font(13));local stamp=Notify.stamp(n.clock)
   lg.setColor(HUD.INK);lg.print(stamp,tx,ry+7)
   lg.setColor(HUD.DIM);lg.print((n.title or '')..'   '..ago(u,n.clock),tx+HUD.font(13):getWidth(stamp)+8,ry+7)
   lg.setFont(HUD.font(15));lg.setColor(HUD.INK);lg.printf(n.text or '',tx,ry+27,w-(tx-x)-8,'left')
  end
  ry=ry+rowH
 end
 Kit.unclip()
 if #list==0 then lg.setFont(HUD.font(13));lg.setColor(HUD.DIM);lg.print('No messages yet.',x+4,top+8) end
end
function View.wheel(game,y) View.scroll=View.scroll-y*62;return true end

return View
