-- Clones (src/clones.lua, B-118): over N game hours of a fresh world
-- offline, the pilots lost by line of work and how many could pay the fee,
-- clones woken (and how they got a ship), lapsed and still waiting, and
-- each line's ships alive and credits every hour. Pirates are the number
-- to watch: cloning shouldn't swell the raiders. Runs on a branch without
-- clone bays too (it then counts only losses and ships), for comparison.
return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Squads=require('src.squads');local T=require('src.tuning')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local okC,C=pcall(require,'src.clones');if not okC then C=nil end
 local hours=require('tools.probes.hours')(4);local start=u.clock
 local lost,canPay,seen={},{},{}
 local woke,how,lapsed={},{},{}
 local waitingIds={}
 local errors={}
 local function bump(t,k,n) t[k]=(t[k] or 0)+(n or 1) end
 local function census()
  local n,cr={},{}
  for _,r in pairs(u.npcs) do
   local k=r.populationGroup
   if k and r.state~='dead' and r.state~='escaped' then bump(n,k);bump(cr,k,r.credits or 0) end
  end
  return n,cr
 end
 local roles={'pirate','patrol','hunter','miner','hauler','courier','technician'}
 local function report(h)
  local n,cr=census()
  local line=('h%-2d'):format(h)
  for _,k in ipairs(roles) do line=line..('  %s %d'):format(k,n[k] or 0) end
  local total=0;for _,k in ipairs(roles) do total=total+(cr[k] or 0) end
  line=line..('  | npc credits %d'):format(math.floor(total))
  if C then
   local w=0;for _ in pairs(u.cloneBay or {}) do w=w+1 end
   line=line..('  | waiting %d'):format(w)
  end
  print(line)
 end
 report(0)
 -- (the fast soak's minute, tests/soak.lua: visits, fights, the chores)
 local Encounters,History=require('src.encounters'),require('src.simulation_history')
 game.alifeOnline={}
 for minute=1,hours*60 do
  local base=u.clock
  for c=base+5,base+60,5 do
   u.clock=c
   -- (a record routed to a forward base that has come down crashes the
   -- visit, on main too: counted and skipped so the probe can run)
   for id,r in pairs(u.npcs) do
    local ok,err=pcall(game.alifeVisit,game,id,r,c,nil,nil,true,true)
    if not ok then bump(errors,tostring(err):match('unknown location') and 'gone base' or tostring(err)) end
   end
   Encounters.update(game,c);Squads.update(game,c);require('src.wildcats').tick(game,c)
   History.update(game)
  end
  u.clock=base+60
  -- losses, counted once each, before the prune takes them
  for id,r in pairs(u.npcs) do
   if r.state=='dead' and r.populationGroup and not seen[id..'/'..(r.cloned or 0)] then
    seen[id..'/'..(r.cloned or 0)]=true;bump(lost,r.populationGroup)
    if (r.credits or 0)>=T.cloneFee then bump(canPay,r.populationGroup) end
   end
  end
  game.alifeStage=1
  while game.alifeStage and game.alifeStage<=4 do game:alifeChore(u.clock,true) end
  game.alifeStage=nil
  require('src.director').update(u);require('src.satellites').tick(u);require('src.stalls').tick(u,game);require('src.berth_rent').tick(u,game)
  A.pruneGone(u,u.clock,{})
  if C then
   C.update(game,u.clock)
   -- out of the bay since last time: woken (back in u.npcs) or lapsed
   for id,role in pairs(waitingIds) do
    if not (u.cloneBay and u.cloneBay[id]) then
     local r=u.npcs[id]
     if r and r.state~='dead' then bump(woke,role);bump(how,(r.shipAcquisition and r.shipAcquisition.source or '?'))
     else bump(lapsed,role) end
     waitingIds[id]=nil
    end
   end
   for id,c in pairs(u.cloneBay or {}) do waitingIds[id]=c.role end
  end
  if minute%60==0 then report(math.floor(minute/60)) end
 end
 local function list(t)
  local out={};for _,k in ipairs(roles) do if t[k] then out[#out+1]=k..' '..t[k] end end
  for k,v in pairs(t) do local known=false;for _,r in ipairs(roles) do if r==k then known=true end end;if not known then out[#out+1]=k..' '..v end end
  return #out>0 and table.concat(out,', ') or 'none'
 end
 print('visit errors skipped: '..list(errors))
 print('lost:     '..list(lost))
 print('could pay:'..' '..list(canPay))
 if C then
  print('woke:     '..list(woke))
  print('ship from:'..' '..list(how))
  print('lapsed:   '..list(lapsed))
  local w={};for _,c in pairs(u.cloneBay or {}) do bump(w,c.role) end
  print('waiting:  '..list(w))
 end
end
