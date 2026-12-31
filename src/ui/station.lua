-- Station controls use the existing player inventory presentation.
local HUD=require('src.hud')
local S={}
-- Fixed inventory cell size; oversized workspaces pan instead of shrinking.
S.CELL=50
-- Where a view lays itself out. While a window is drawn or clicked, S.view is
-- its inside (src/ui/windows.lua); asked at any other time, it's the inside
-- of the big window the market and the ships screen share (S.area, set by
-- src/ui/desk.lua).
S.view=nil
function S.body()
 local v=S.view or S.area()
 return v.x,v.y,v.w,v.h
end
function S.frame()
 local v=S.view or S.area()
 return v.x,v.w
end
-- What the docked station has to pay with (src/accounts.lua).
function S.funds(game)
 local p=game.player;local st=p and p.dockState and p.dockState.station
 if not st then return '' end
 local A=require('src.accounts');local key=require('src.stockpile').key(st)
 if not key then return '' end
 local id=A.of(key);local n=HUD.credits(math.floor(A.balance(game.universe,key)))
 if id:match('^faction:') then
  local f=id:sub(9);return ('Run by %s%s \194\183 faction funds %s'):format(f:sub(1,1):upper(),f:sub(2),n)
 end
 return 'Station funds '..n
end
-- The line beside a big window's panes: what's under the pointer, or what you
-- can do here. A view sets it as it draws; the frame prints it.
S.status=nil
function S.footer(title,details,warn) S.status={title=title,details=details,warn=warn} end
-- Use the same frames and button treatment as the player inventory.
function S.panel(x,y,w,h)
 HUD.panel(x,y,w,h)
end
S.button=require('src.ui.kit').button
return S
