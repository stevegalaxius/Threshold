-- Station controls use the existing player inventory presentation.
local HUD=require('src.hud')
local S={}
-- Fixed inventory cell size; oversized workspaces pan instead of shrinking.
S.CELL=50
-- One frame for the full screens (the market and the ships screen), so the
-- header and tab row never move when the tab changes.
function S.frameW()
 return math.min(love.graphics.getWidth()-48,1400)
end
-- While a window is drawn or clicked, S.view is its inside
-- (src/ui/windows.lua), and every view lays itself out in there instead.
S.view=nil
function S.frame()
 if S.view then return S.view.x,S.view.w end
 local w=S.frameW()
 return math.floor((love.graphics.getWidth()-w)/2),w
end
-- Two ledgers stack at the top: the header (where you are, credits, tabs)
-- and the status ledger under it. Both use ledgerText for their two lines.
S.HEADER_Y,S.HEADER_H=12,88
S.STATUS_Y,S.STATUS_H=108,52
-- the row of buttons that picks a full screen's pane, and the body under it
S.PANES_Y,S.PANES_H=168,30
S.BODY_Y=206
-- A ledger's two lines: a title, and a dimmer line under it.
function S.ledgerText(x,y,title,sub,warn)
 local lg=love.graphics
 lg.setFont(HUD.font(16));lg.setColor(warn and HUD.WARN or HUD.INK);lg.print(title or '',x+14,y+9)
 -- a long hint line steps down a font size or two to stay inside a small window
 local _,fw=S.frame();local size=12
 while size>10 and HUD.font(size):getWidth(sub or '')>fw-28 do size=size-1 end
 lg.setFont(HUD.font(size));lg.setColor(HUD.DIM);lg.print(sub or '',x+14,y+30)
end
-- The body a full screen draws in: under the two ledgers and the panes, down
-- to the screen edge.
function S.body()
 if S.view then return S.view.x,S.view.y,S.view.w,S.view.h end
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
