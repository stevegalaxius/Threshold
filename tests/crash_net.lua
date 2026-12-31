-- The crash net (B-132, src/crash_net.lua): with it on, as in play, a ship
-- whose update throws is logged and dropped and the step carries on; with
-- it off, as in tests, the same error still stops the run.
local T=require('src.tuning')
local Net=require('src.crash_net')
local AI=require('src.ai')
return function(g)
 for _=1,10 do g:step(1/120) end
 local victim
 for _,e in ipairs(g.entities) do
  if e.kind=='ship' and e~=g.player and e.def and not e.piloted and not e.dockState and not e.cruise and not e.dead then victim=e;break end
 end
 assert(victim,'no NPC ship in the starting map to break')
 local think=AI.think
 AI.think=function(game,e,dt) if e==victim then error('crash net test: broken ship') end return think(game,e,dt) end
 local was=T.crashNet
 local ok,res=pcall(function()
  T.crashNet=false
  local hard=not pcall(g.step,g,1/120)
  T.crashNet=true
  local before=#Net.log
  for _=1,5 do g:step(1/120) end
  return {hard=hard,logged=#Net.log-before}
 end)
 AI.think=think;T.crashNet=was
 assert(ok,tostring(res))
 assert(res.hard,'with the net off the error did not stop the step')
 assert(victim.dead and victim.crashed,'the broken ship was not dropped')
 assert(res.logged==1,'expected one logged error, got '..res.logged)
 print('ok  crash net: a ship that throws is logged once and dropped in play; tests still fail hard')
end
