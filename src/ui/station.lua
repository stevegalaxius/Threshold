-- Station controls use the existing player inventory presentation.
local HUD=require('src.hud')
local S={}
-- Inventory cell size; grids shrink toward MIN_CELL to fit the window, then pan.
S.CELL=50
S.MIN_CELL=30   -- hold grids shrink to this before a screen pans (src/ui/cargo.lua)
-- One frame for every station tab (and the in-flight inventory), so the
-- header and tab row never move when the tab changes.
function S.frameW()
 return math.min(love.graphics.getWidth()-48,1400)
end
function S.frame()
 local w=S.frameW()
 return math.floor((love.graphics.getWidth()-w)/2),w
end
-- Two ledgers stack at the top: the header (where you are, credits, tabs)
-- and the status ledger under it. Both use ledgerText for their two lines.
S.HEADER_Y,S.HEADER_H=12,88
S.STATUS_Y,S.STATUS_H=108,52
S.BODY_Y=172
-- A ledger's two lines: a title, and a dimmer line under it.
function S.ledgerText(x,y,title,sub,warn)
 local lg=love.graphics
 lg.setFont(HUD.font(16));lg.setColor(warn and HUD.WARN or HUD.INK);lg.print(title or '',x+14,y+9)
 -- a long hint line steps down a font size or two to stay inside a small window
 local _,fw=S.frame();local size=12
 while size>10 and HUD.font(size):getWidth(sub or '')>fw-28 do size=size-1 end
 lg.setFont(HUD.font(size));lg.setColor(HUD.DIM);lg.print(sub or '',x+14,y+30)
end
-- The body every tab draws in: under the two ledgers, down to the screen edge.
function S.body()
 local x,w=S.frame()
 local y=S.BODY_Y
 return x,y,w,math.max(320,love.graphics.getHeight()-y-16)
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
-- The status ledger, under the header, the same on every tab.
function S.footer(title,details,warn)
 local x,w=S.frame()
 S.panel(x,S.STATUS_Y,w,S.STATUS_H)
 S.ledgerText(x,S.STATUS_Y,title,details,warn)
end
-- Use the same frames and button treatment as the player inventory.
function S.panel(x,y,w,h)
 HUD.panel(x,y,w,h)
end
S.button=require('src.ui.kit').button
return S
