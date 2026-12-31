-- The movable windows (src/ui/windows.lua) and who gets each click and key
-- (src/ui/desk.lua), driven with a pretend mouse: dragging, snapping,
-- resizing, pins and Esc; clicks on a window never reach the guns and clicks
-- beside one do; goods dragged between windows and out into space; undocking
-- and docking again; the trade offer staying put; places kept after a restart.
return function(g)
 local Desk,WM,Cargo=require('src.ui.desk'),require('src.ui.windows'),require('src.ui.cargo')
 local Input,Hold,Kit=require('src.input'),require('src.inventory.hold'),require('src.ui.kit')
 local Settings,Contact=require('src.settings'),require('src.ui.contact')
 local mx,my,down=5,5,{}
 local position,isDown=love.mouse.getPosition,love.mouse.isDown
 local w0,h0,flags=love.window.getMode()
 local loaded,store=Settings.loaded,Settings.store
 local function to(x,y) mx,my=x,y;WM.mousemoved(x,y);Desk.mousemoved(g,x,y) end
 -- (a second press on the same spot isn't meant as a double-click)
 local function press(b) b=b or 1;Cargo.lastClick=nil;down[b]=true;return Desk.mousepressed(g,mx,my,b,{}) end
 local function release(b) b=b or 1;down[b]=nil;Desk.mousereleased(g,mx,my,b) end
 local function firing() return Input.read(g,Desk.blocksMouse(g)).firePrimary end
 local function drag(x1,y1,x2,y2) to(x1,y1);press();to(x2,y2);release() end
 local function size(w,h) love.window.setMode(w,h,flags) end

 local function run()
  local p=g.player
  WM.reset();WM.closeAll(g);WM.scroll={}
  g.state='playing'

  -- Flying with the hold open
  Desk.keypressed(g,'tab')
  assert(WM.isOpen('hold'),'Tab does not open the hold')
  local r=WM.rect('hold')
  to(r.x+r.w+60,r.y+60)
  assert(not press() and firing(),'the guns do not fire beside an open window')
  -- ...and sweeping the pointer over it stops them
  to(r.x+60,r.y+r.h-40);assert(not firing(),'the guns fire through a window');release()
  assert(press() and not firing(),'a click on a window reaches the guns')
  to(r.x+r.w+60,r.y+60);assert(not firing(),'a press begun on a window fires once dragged off it')
  release();assert(not firing() and not WM.busy(),'the windows keep the mouse after letting go')
  local bar=Desk.bar(g)
  to(bar.x+3,bar.y+3);assert(press() and not firing(),'a click on the bar reaches the guns');release()

  -- Dragging, snapping and resizing
  drag(r.x+100,r.y+10,r.x+100+57,r.y+10+41)
  local m=WM.rect('hold');assert(m.x==r.x+57 and m.y==r.y+41,'a window does not follow its title bar')
  drag(m.x+100,m.y+10,m.x+100-(m.x-6),m.y+10)
  assert(WM.rect('hold').x==0,'a window does not snap to the edge of the screen')
  drag(m.x,m.y+10,m.x+5000,m.y+5000)
  m=WM.rect('hold');local sw,sh=love.graphics.getDimensions()
  assert(m.x+m.w<=sw and m.y+m.h<=sh and m.x>=0 and m.y>=0,'a window can be dragged off the screen')
  WM.setRect('hold',20,20,700,440)
  drag(20+700-4,20+440-4,30,30)
  m=WM.rect('hold');assert(m.w==WM.defs.hold.minW and m.h==WM.defs.hold.minH,'a window can be made too small to use')
  assert(Cargo.layout(g).cs==50,'a small window shrinks its cells')
  WM.show(g,'jobs');WM.setRect('hold',0,20,400,300);WM.setRect('jobs',500,20,600,300)
  drag(700,30,700-94,30)
  assert(WM.rect('jobs').x==400,'a window does not snap to the one beside it: '..WM.rect('jobs').x)

  -- Esc, pins and order
  WM.pinned.jobs=true;WM.raise('jobs')
  assert(Desk.keypressed(g,'escape') and not WM.isOpen('hold') and WM.isOpen('jobs'),'Esc does not close the front unpinned window')
  assert(not Desk.keypressed(g,'escape') and WM.isOpen('jobs'),'Esc closes a pinned window, or does not get to the pause menu')
  WM.pinned.jobs=nil;WM.closeAll(g)
  assert(not Desk.keypressed(g,'w') and not Desk.keypressed(g,'1'),'the windows take the flight keys')

  -- A stack dragged out into space is ejected; onto a window it isn't
  p.hold=Hold.new({{key='main',w=6,h=4}});Hold.add(p.hold,'steel_plate',3);p.cargo=Hold.totals(p.hold)
  WM.reset();WM.show(g,'hold')
  local function count(id) return Hold.totals(p.hold)[id] or 0 end
  local function cellOf(win,id)
   for _,grid in ipairs(Cargo.layout(g).grids) do if grid.win==win then
    for _,s in ipairs(grid.g.stacks) do if not id or s.id==id then return grid.x+s.x*50+25,grid.y+s.y*50+25,s end end
    if not id then return grid.x+25,grid.y+25 end
   end end
  end
  local n=count('steel_plate');assert(n==3,'the test hold is empty')
  local x,y=cellOf('hold','steel_plate')
  r=WM.rect('hold')
  drag(x,y,r.x+30,r.y+r.h-20)
  assert(count('steel_plate')==3 and not Cargo.hand,'goods let go over a window leave the hold')
  to(x,y);press();to(r.x+r.w+80,r.y+r.h/2)
  assert(Cargo.hand and Cargo.ejects(g,mx,my),'no EJECT with goods over open space')
  assert(not firing(),'dragging goods out fires the guns')
  release();assert(count('steel_plate')==0,'goods dropped in space stay in the hold')

  -- Docked: a free camera, several windows, dragging between them
  local st
  for _,e in ipairs(g.entities) do if e.kind=='station' and not e.sat and require('src.game').stationServices(e).market then st=e;break end end
  g:dockInstantly(p,st,{berth=1});g.state='docked'
  Desk.update(g,0)
  assert(g.freeCam and Desk.blocksMouse(g),'docked: no free camera, or the guns are live')
  WM.closeAll(g)
  drag(sw/2+40,300,sw/2+140,300)
  assert(g.freeCam.x<0 and not WM.busy(),'dragging does not move the docked camera')
  Desk.keypressed(g,'home');assert(g.freeCam.x==0,'Home does not look back at your ship')
  Desk.lookBy(g,1e7,0);assert(g.freeCam.x<=require('src.tuning').dockPan+1,'the docked camera has no limit');Desk.home(g)
  Hold.add(p.hold,'steel_plate',3);p.cargo=Hold.totals(p.hold)
  WM.reset();assert(Desk.setTab(g,'storage') and WM.show(g,'hold') and #WM.open==2,'storage and hold do not open together')
  -- (side by side, whatever the screen)
  WM.setRect('hold',0,0,470,350);WM.setRect('storage',480,0,470,350)
  x,y=cellOf('hold','steel_plate');local tx,ty=cellOf('storage')
  drag(x,y,tx,ty)
  assert((Hold.totals(g:stationStorage(st)).steel_plate or 0)==3 and count('steel_plate')==0,'goods do not drag from the hold window to storage')
  x,y=cellOf('storage','steel_plate');tx,ty=cellOf('hold')
  drag(x,y,tx,ty)
  assert(count('steel_plate')==3,'goods do not drag back from storage')

  -- The market: a big window opened from the bar, which stays where it is
  local function button(id) for _,b in ipairs(Desk.bar(g).items) do if b.id==id then return b end end end
  local function tap(q) to(q.x+q.w/2,q.y+q.h/2);press();release() end
  local was=button('market');tap(was)
  assert(Desk.isFull(g) and Cargo.market and #WM.open==1,'the market does not open from the bar, or leaves the other windows in its way')
  for _,id in ipairs({'market','ships','undock','hold'}) do local b=button(id);assert(b and b.y>WM.rect('market').y+WM.rect('market').h,'the bar is under the market') end
  assert(button('market').x==was.x and button('market').y==was.y,'the bar moves when the market opens')
  tap(button('storage'));assert(Cargo.marketLeft=='storage' and not WM.isOpen('storage'),'Storage on the bar does not show it in the market')
  tap(button('hold'));assert(Cargo.marketLeft=='hold' and Desk.isFull(g),'Hold on the bar does not show it in the market')
  tap(button('news'));assert(Desk.isFull(g) and WM.front()=='news','News does not open over the market')
  -- (a press on it isn't a press on the market under it)
  local nr=WM.rect('news');to(nr.x+nr.w/2,nr.y+nr.h/2);assert(WM.at(mx,my)=='news')
  tap(button('news'));assert(not WM.isOpen('news') and Desk.isFull(g),'closing News closes the market')
  tap(button('ships'));assert(Desk.full=='ships' and not WM.isOpen('market') and not Cargo.market,'Ships does not take the market\'s place')
  tap(button('ships'));assert(not Desk.isFull(g) and WM.isOpen('hold') and WM.isOpen('storage'),'closing Ships does not bring your windows back')
  assert(Desk.setTab(g,'market','shops') and Desk.isFull(g) and Cargo.market,'the market does not open')
  local grid,s
  for _,q in ipairs(Cargo.layout(g).grids) do if q.side.ship then for _,k in ipairs(q.g.stacks) do if k.id=='steel_plate' then grid,s=q,k end end end end
  local cs=Cargo.layout(g).cs;to(grid.x+s.x*cs+10,grid.y+s.y*cs+10);down[1]=true;Desk.mousepressed(g,mx,my,1,{ctrl=true});release()
  local function offered() local k=0;for _,q in ipairs(Cargo.trade.grids) do for _,z in ipairs(q.stacks) do if z.owner=='player' then k=k+z.n end end end return k end
  assert(offered()==3 and count('steel_plate')==0,'Ctrl-click does not offer the goods')
  assert(Desk.keypressed(g,'escape') and not Desk.isFull(g) and #WM.open==2,'leaving the market does not go back to the windows')
  Desk.update(g,0);assert(offered()==3,'the offer goes home when you leave the market tab')

  -- Undocking: the offer comes home, station windows go, yours stay
  g:undock();if g.state=='docked' then g.state='playing';p.dockState=nil end
  Desk.update(g,0)
  assert(offered()==0,'the offer stays on the counter after undocking')
  assert(WM.isOpen('hold') and not WM.isOpen('storage') and not g.freeCam,'undocking leaves the station windows open, or takes yours')
  g:dockInstantly(p,st,{berth=1});g.state='docked';Desk.update(g,0)
  assert(WM.isOpen('storage'),'the station windows do not come back at the next dock')

  -- Places and pins outlive a restart, and a smaller screen gets them back in view
  local kept
  Settings.loaded=true;Settings.store=function(_,v) kept=v end
  WM.pinned.hold=true;WM.setRect('hold',sw-400,sh-300,390,290);WM.save()
  local want=WM.rect('hold')
  local Save=require('src.save')
  local back=Save.decode('return '..Save.encode(kept))
  WM.reset();WM.restore(back)
  Settings.loaded,Settings.store=loaded,store
  local got=WM.rect('hold')
  assert(got.x==want.x and got.y==want.y and got.w==want.w and WM.pinned.hold and WM.isOpen('hold'),'a window is not where it was after a restart')
  assert(not WM.isOpen('storage'),'an unpinned window came back after a restart')
  size(960,540);got=WM.rect('hold')
  assert(got.x>=0 and got.y>=0 and got.x+got.w<=960 and got.y+got.h<=540,'a window is out of view on a smaller screen')
  size(w0,h0);got=WM.rect('hold')
  assert(got.x==want.x and got.y==want.y,'a window does not go back when the screen grows again')

  -- Where they open by themselves, the bar stays clear, on small and big screens
  WM.reset();WM.closeAll(g)
  for _,wh in ipairs({{960,540},{1920,1080}}) do
   size(wh[1],wh[2])
   for _,id in ipairs(WM.ids) do
    local q=WM.rect(id)
    assert(q.x>=0 and q.y>=0 and q.x+q.w<=wh[1] and q.y+q.h<=wh[2],id..' opens off the screen at '..wh[1]..'x'..wh[2])
    assert(q.y+q.h<=Desk.bar(g).y+1,id..' opens over the service bar at '..wh[1]..'x'..wh[2])
   end
   for _,b in ipairs(Desk.bar(g).items) do assert(b.x>=0 and b.x+b.w<=wh[1],'the bar runs off the screen: '..b.id) end
  end
  size(w0,h0)

  -- Clicking the station out there says who it is
  WM.closeAll(g);Contact.entity=nil
  assert(Contact.pick(g,st.body:getPosition()),'the station cannot be picked')
  Contact.entity=st;WM.sync(g);assert(WM.isOpen('contact'),'no window for what you clicked')
  WM.close(g,'contact');assert(not Contact.entity,'closing the contact window does not let go of it')
 end
 love.mouse.getPosition=function() return mx,my end
 love.mouse.isDown=function(...) for _,b in ipairs({...}) do if down[b] then return true end end return false end
 local ok,err=xpcall(run,debug.traceback)
 love.mouse.getPosition,love.mouse.isDown=position,isDown
 Settings.loaded,Settings.store=loaded,store
 if love.graphics.getWidth()~=w0 or love.graphics.getHeight()~=h0 then size(w0,h0) end
 WM.reset();WM.open,WM.focus={},nil;Contact.entity=nil
 Cargo.clearTrade(g);Cargo.close(g);Desk.full,Cargo.market=nil,false
 assert(ok,err)
 print('ok  windows: drag, snap, resize, pins; guns only beside a window; goods between windows and out into space; the offer stays; undock and dock; kept over a restart')
end
