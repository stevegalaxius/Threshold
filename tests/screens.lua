-- Every station screen, opened and drawn: each tab, each pane of the
-- Market, Ships, Jobs and Station windows, and every window of your own,
-- at every station that can be docked at. A screen that trips over something
-- the simulation made stops the game for the player, and nothing else in the
-- tests draws them. love . --test screens looks once at a fresh world;
-- love . --screenstest lets the world run for 2 game hours (SCREENS_HOURS=N),
-- looking again every half hour, by turns in a small window (960x540) and a
-- big one (1920x1080).
local S={}

-- Draw every screen at every station of the map that's loaded.
local function lookHere(g,seen,bad)
 local Desk=require('src.ui.desk');local WM=require('src.ui.windows')
 local Panes={jobs=require('src.ui.jobs'),station=require('src.ui.station_info')}
 local function try(what,f)
  local ok,err=xpcall(f,debug.traceback)
  if ok then return end
  love.graphics.reset()
  local line=err:match('^[^\n]*')
  if not bad[line] then bad[line]=true;bad[#bad+1]=what..'\n'..err end
 end
 local state,dock=g.state,g.player.dockState
 for _,e in ipairs(g.entities) do
  if e.kind=='station' and e.locationId and e.dock and not seen.stations[e.locationId] then
   seen.stations[e.locationId]=true;seen.n=seen.n+1
   g.state='docked';g.player.dockState={station=e,done=true}
   local id=e.locationId
   WM.closeAll(g)
   try(id..' free view',function() Desk.update(g,0);Desk.draw(g) end)
   for _,t in ipairs(Desk.TABS) do
    local offered
    try(id..' '..t.id,function() offered=Desk.setTab(g,t.id) end)
    if offered then
     seen.tabs[t.id]=(seen.tabs[t.id] or 0)+1
     if t.id=='market' or t.id=='ships' then
      for _,p in ipairs(Desk.panes(g,t.id)) do
       try(id..' '..t.id..' '..p.id,function() assert(Desk.setTab(g,t.id,p.id));Desk.draw(g) end)
      end
      WM.close(g,t.id)
     else
      local view=Panes[t.id]
      local list={false}
      if view then try(id..' '..t.id,function() WM.view(t.id,function() list=view==Panes.jobs and view.layout(g).panes or view.panes(g) end) end) end
      for _,p in ipairs(list) do
       if p then view.pane=p.id end
       try(id..' '..t.id..' '..(p and p.id or ''),function() Desk.draw(g) end)
      end
      if view then view.pane=view~=Panes.jobs and 'overview' or nil end
     end
    end
   end
   -- your own windows, over the station's (all of them at once)
   for _,own in ipairs({'hold','business','squad','standing','messages','map'}) do
    try(id..' '..own,function() assert(WM.show(g,own),own..' did not open');Desk.draw(g) end)
    seen.tabs[own]=(seen.tabs[own] or 0)+1
   end
   WM.closeAll(g)
   -- finish a frame, as the game does: LÖVE keeps everything drawn since the
   -- last one, and the whole run without any took 5 GB and then crashed
   love.graphics.present()
  end
 end
 g.state,g.player.dockState=state,dock
end

-- Every map with stations in it, one after another.
function S.look(g,bad)
 local Fields=require('src.fields');local Ship=require('src.ship');local L=require('src.locations')
 local seen={stations={},tabs={},n=0}
 local start=g.fieldId
 for _,area in ipairs(Fields.list) do
  local left=false
  for _,id in ipairs(L.stations(area,'trade')) do if not seen.stations[id] then left=true end end
  if left then g:loadField(area,{player=Ship.record(g.player)});lookHere(g,seen,bad) end
 end
 g:loadField(start,{player=Ship.record(g.player)})
 return seen
end

local function report(seen,bad)
 local t={};for id,n in pairs(seen.tabs) do t[#t+1]=id..' '..n end;table.sort(t)
 assert(#bad==0,#bad..' screens failed to draw:\n'..table.concat(bad,'\n\n'))
 return ('%d stations: %s'):format(seen.n,table.concat(t,', '))
end

-- Contraband on the board, which only a smuggler among the NPCs may take: a
-- freight order picking up in each system, turned into a run across the
-- cartel's blockade. (It once stopped the game when the Jobs tab opened.)
local function plantRuns(g)
 local L=require('src.locations');local n=0
 for _,o in pairs(require('src.tasks').state(g.universe).offers) do
  if o.kind=='transport' and o.order and o.stocked and o.state=='available' and L.byId[o.source] and L.byId[o.target] then
   for _,line in ipairs(o.manifest or {o}) do line.run=true end
   o.readyAt=0;n=n+1
  end
 end
 return n
end

function S.quick(g)
 g.autosaveOff=true
 require('src.economy').update(g.universe,g.universe.clock)
 local runs=plantRuns(g)
 assert(runs>0,'no freight on the board to turn into a run')
 local bad={}
 local seen=S.look(g,bad)
 assert(seen.n>=70,'only '..seen.n..' stations looked at')
 print('ok  screens: every tab drawn at '..report(seen,bad)..'; '..runs..' smuggling runs on the board')
end

function S.long(g)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks');local Mining=require('src.mining')
 local u=g.universe;g.autosaveOff=true
 local hours=tonumber(os.getenv('SCREENS_HOURS') or '') or 2
 require('src.supplies').universe=u
 local bad={}
 local start=u.clock
 for k=1,hours*2 do
  g:captureALife(true)
  for clock=start+(k-1)*1800,start+k*1800-1,5 do
   u.clock=clock;Mining.produce(g,clock)
   for _,r in pairs(u.npcs) do A.advance(r,clock,u,g) end
   if (clock-start)%60<5 then
    Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(g,clock)
    require('src.quests').update(u,clock,g)
   end
  end
  local w,h,flags=love.window.getMode()
  local size=k%2==1 and {960,540} or {1920,1080}
  love.window.setMode(size[1],size[2],flags)
  local seen=S.look(g,bad)
  love.window.setMode(w,h,flags)
  print(('  %d min in, every tab drawn at %s'):format(k*30,report(seen,bad)))
 end
 print('ok  screens: '..hours..' game hours, every station')
end
return setmetatable(S,{__call=function(_,g) S.long(g) end})
