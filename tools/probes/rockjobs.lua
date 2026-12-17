-- Rock jobs: love . --probe rockjobs [--hours N] (default .2 h, live)
-- The belt soak of the nav rework's stage 5 (docs/world/space-nav.md): in
-- the belt maps (Providence and Ceres) it keeps beside one NPC at a time
-- that is working or travelling out in the rock, so its ship is awake and
-- flies through the real rock, and counts the ships that die to rock or
-- take rock damage, by the job they were on. Each watch lasts a minute of
-- game time; then it moves on to another ship. You are invulnerable. The
-- world runs an hour offline first, so ships are out at work.
return function(game)
 local Ship=require('src.ship')
 local events=require('src.events')
 local hours=require('tools.probes.hours')(.2)
 local maps={'ring','belt'}
 local perMap=hours*3600/#maps
 local watch=60
 local byJob,deaths,hurt,watched={},{},{},{}
 local function jobOf(r)
  local t=r and r.task
  if t then return t.kind..(r.action and r.action.kind=='work' and ':working' or '') end
  return r and r.state or '?'
 end
 local function rock(e) return e and (e.kind=='asteroid' or e.kind=='rock' or e.ore) end
 local onKill=function(victim,killer)
  if not (victim and victim.alifeId) then return end
  local r=game.universe.npcs[victim.alifeId]
  local k=jobOf(r)
  if rock(killer) then deaths[k]=(deaths[k] or 0)+1 end
 end
 events.on('kill',onKill)
 -- (an hour offline first, so the ships are out at work, not all docked)
 do
  local A,u=require('src.alife'),game.universe
  game.autosaveOff=true;game:captureALife(true)
  require('src.supplies').universe=u
  local start=u.clock
  for clock=start,start+3600,5 do
   u.clock=clock
   require('src.mining').produce(game,clock)
   for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
   if clock%60==0 then
    require('src.tasks').clean(u,clock);require('src.economy').update(u,clock)
    require('src.arbiter').update(u,clock);require('src.population').update(game,clock)
   end
  end
 end
 for _,map in ipairs(maps) do
  game:loadField(map,{player=Ship.record(game.player)})
  game.player.invulnerable=true
  local u=game.universe
  local stop=u.clock+perMap
  local seen={}
  while u.clock<stop do
   -- someone out in the rock: on a job away from the stations, or travelling
   local pick
   for id,r in pairs(u.npcs) do
    if not seen[id] and r.area and require('src.fields').mapOf(r.area)==map and (r.state=='travel' or r.state=='idle' and r.task) and r.state~='dead' then
     local x,y=require('src.alife').point(r,u.clock)
     if x then pick=pick or {id=id,r=r,x=x,y=y} end
    end
   end
   if not pick then break end
   seen[pick.id]=true
   local k=jobOf(pick.r)
   byJob[k]=(byJob[k] or 0)+1;watched[map]=(watched[map] or 0)+1
   local b=game.player.body
   b:setPosition(pick.x+1500,pick.y);b:setLinearVelocity(0,0)
   local armor
   for _=1,watch*120 do
    game:step(1/120)
    local e=game.alifeOnline and game.alifeOnline[pick.id]
    if e and e.body and not e.body:isDestroyed() and not e.dead then
     armor=armor or e.armor
     local x,y=e.body:getPosition();local vx,vy=e.body:getLinearVelocity()
     b:setPosition(x+1500,y);b:setLinearVelocity(vx,vy)
     if e.armor<armor and rock(e.lastHitBy) then hurt[k]=(hurt[k] or 0)+(armor-e.armor) end
     armor=e.armor
    end
    if u.clock>=stop then break end
   end
  end
 end
 events.off('kill',onKill)
 print(('rock jobs: %d ships watched for %d s each (%s)'):format((watched.ring or 0)+(watched.belt or 0),watch,
  ('Providence %d, Ceres %d'):format(watched.ring or 0,watched.belt or 0)))
 local keys={};for k in pairs(byJob) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do
  print(('  %-22s watched %3d  died to rock %2d  rock damage %5.0f'):format(k,byJob[k],deaths[k] or 0,hurt[k] or 0))
 end
end
