-- Hailing NPC captains (src/npc_chat.lua, src/dialogs/chat.lua): facts
-- told once, marking, recruiting, holding still for a call, busy answers,
-- and the docked Captains tab. Part of love . --test; love . --commstest
-- runs it with the comms checks.
return function()
 local Game=require('src.game')
 local function fresh() local g=Game.new();g.autosaveOff=true;return g end
 local function run(g,seconds) for _=1,math.floor(seconds*60) do g:step(1/60) end end
 -- hailing: the player calls an A-Life captain, asks around, and signs it on
 do
  local g=fresh();run(g,3)
  local Comms=require('src.comms');local Chat=require('src.npc_chat');local Squads=require('src.squads')
  local Rep=require('src.reputation')
  local e
  for _,o in ipairs(g.entities) do
   local r=Chat.record(g,o)
   if o.kind=='ship' and r and not o.comms and Squads.canHire(g.universe,r) and Chat.ignores(g,o,r)~='outlaw' then e=o;break end
  end
  assert(e,'no hireable A-Life ship awake to hail')
  -- (ships near the start are docked or on approach, which is busy: hail
  -- it as if it were out flying, and put it back after)
  local berth=e.dockState;e.dockState=nil
  local rr=Chat.record(g,e);local wasState=rr.state;if rr.state=='docked' then rr.state='travel' end
  local fight={e.aggressor,e.combatTarget,e.aiFightTarget};e.aggressor,e.combatTarget,e.aiFightTarget=nil,nil,nil
  assert(not Chat.busy(g,e),'still busy: '..tostring(Chat.busy(g,e)))
  local r=Chat.record(g,e)
  -- what a captain knows doesn't change by calling it again
  do
   local function keys() local t={};for _,f in ipairs(Chat.facts(g,r)) do t[#t+1]=f.key end;return table.concat(t,',') end
   local k=keys();for _=1,5 do assert(keys()==k,'a captain knows different things on another call') end
  end
  local ch,hwhy=Chat.hail(g,e);assert(ch,'hail failed: '..tostring(hwhy))
  assert(#ch.log==1 and not ch.log[1].text:find('{',1,true),'greeting missing or has an unfilled token: '..tostring(ch.log[1] and ch.log[1].text))
  local function choose(label)
   for i,o in ipairs(Comms.options(ch)) do if o.label==label then Comms.choose(ch,i);return true end end
   error('no option '..label..' at '..tostring(ch.node))
  end
  local Lines=require('data.chat')
  local L=Lines.labels
  -- facts: told once each, best first, then the question leaves the menu
  local n=#ch.v.facts
  for i=1,n do choose(L.seen);assert(ch.v.fact,'no fact told at '..i) end
  local has=false;for _,o in ipairs(Comms.options(ch)) do if o.label==L.seen then has=true end end
  assert(not has,'asked-out captain still offers news')
  -- a planted job fact, marked on the nav strip
  local t={id='test/1',kind='transport',item='water_ice',amount=10}
  for _,o in ipairs(g.entities) do if o.kind=='station' and o.locationId then t.target=t.target or o.locationId;if o.locationId~=t.target then t.source=o.locationId;break end end end
  if t.source and t.target then
   local saved=r.task;r.task=t
   ch.v.facts=Chat.facts(g,r)
   choose(L.seen);assert(ch.v.fact and ch.v.fact.kind:match('^haul'),'own job not told first')
   choose(L.mark);assert(ch.node=='marked' and require('src.hud').navTarget,'mark did not set nav')
   r.task=saved
  end
  for _,l in ipairs(ch.log) do assert(not l.text:find('{%a+}'),'unfilled token: '..l.text) end
  -- a captain who dislikes you won't sign; one who likes you will
  r.goodwill=nil;Rep.addGoodwill(g.universe,r,-100)
  choose(L.business);choose(L.recruit);assert(ch.node=='refuse','a captain who hates you signed on')
  r.goodwill=nil;Rep.addGoodwill(g.universe,r,60)
  g.universe.credits=1e6
  local before=g.universe.credits
  choose(L.business);choose(L.recruit);assert(ch.node=='recruit','no terms offered: '..tostring(ch.v.refuse))
  choose(Chat.fill(ch,Lines.labels.accept))
  assert(ch.node=='joined' and Chat.isHired(g,r),'recruit did not join the squad')
  assert(g.universe.credits==before-select(2,Chat.terms(r)),'signing fee not charged')
  -- saving keeps the call by record id, not a copy of the record
  Comms.capture(g);assert(g.universe.comms[1].v.recordId==r.id and not g.universe.comms[1].v.record,'chat saved the whole record')
  g.universe.comms=nil
  choose(L.orders);choose(L.dismiss);assert(not Chat.isHired(g,r),'dismiss did not release')
  choose(Chat.fill(ch,Lines.labels.bye));assert(ch.node=='bye')
  -- a captain on a call holds still for it; a busy one answers and goes on
  do
   local e2
   for _,o in ipairs(g.entities) do local r2=Chat.record(g,o);if o.kind=='ship' and r2 and o~=e and not o.dockState and not Chat.busy(g,o)
     and not Chat.ignores(g,o,r2) and Chat.mood(g,r2)~='hostile' then e2=o;break end end
   if e2 then
    local c2=assert(Chat.hail(g,e2))
    assert(Chat.holding(g,e2),'captain on a call is not holding')
    Comms.close(c2,'ended');assert(not Chat.holding(g,e2),'still holding after the call')
    e2.dockState={station={}}
    local c3=Chat.hail(g,e2);assert(c3.node=='busy','a docking captain stopped to talk');e2.dockState=nil
    Comms.close(c3,'ended')
   end
  end
  -- docked: the Captains tab lists who's docked here and calls them
  do
   local G2=fresh();run(G2,1)
   local st
   for _,o in ipairs(G2.entities) do if o.kind=='station' and o.dock and o.locationId then st=o;break end end
   local key=require('src.stockpile').key(st)
   local rec;for _,q in pairs(G2.universe.npcs) do if q.ship and q.state~='dead' and not q.flagship then rec=q;break end end
   rec.state,rec.node='docked',key
   G2.state='docked';G2.player.dockState={station=st}
   local list=Chat.station(G2);local found
   for _,c in ipairs(list) do if c.record==rec then found=c end end
   assert(found,'docked captain not listed in the Captains tab')
   local c4=assert(Chat.hail(G2,Chat.entityFor(G2,found),true))
   assert(c4.node=='greet' and c4.v.docked,'docked call did not open')
   Comms.close(c4,'ended')
  end
  -- hanging up: the call ends, and it ignores you for a while
  local again=assert(Chat.hail(g,e),'could not call back after bye')
  Chat.hangUp(g,again);assert(again.closed,'hang up left the call open')
  local none,why=Chat.hail(g,e);assert(not none and why:find('no answer'),'a captain you hung up on answered at once')
  r.chat.hungUpAt=nil
  -- a captain that hates you refuses in one line; a docked one ignores you
  r.goodwill=nil;Rep.addGoodwill(g.universe,r,-100)
  local cold=assert(Chat.hail(g,e));assert(cold.node=='refused','a hostile captain talked');Comms.close(cold,'ended')
  r.goodwill=nil
  rr.state='docked';assert(not Chat.hail(g,e),'a docked captain answered a hail from space')
  rr.state=wasState
  e.dockState=berth;e.aggressor,e.combatTarget=fight[1],fight[2]
  -- history: hiring and releasing were written; repeats fold; unknown kinds are skipped
  local Hist=require('src.npc_history')
  assert(Hist.count(r,'hired')>=1 and Hist.count(r,'released')>=1,'hire and release not in the captain\'s history')
  local before=#Hist.of(r).log
  Hist.note(g.universe,r,'shot');Hist.note(g.universe,r,'shot')
  assert(#Hist.of(r).log==before+1 and Hist.of(r).log[#Hist.of(r).log].n==2,'repeated shots did not fold')
  table.insert(Hist.of(r).log,{clock=0,kind='from_a_newer_build',n=1})
  assert(#Hist.lines(r)==before+1,'an unknown history kind was not skipped')
  print(('ok  hailing: %s chatted, signed on for %d cr/h, released'):format(Comms.nameOf(e,g),(Chat.terms(r))))
 end
 -- origins: fixed per captain, the population near the data's split
 do
  local g=fresh()
  local O=require('src.origins');local D=require('data.origins')
  local count,total,names,dup={},0,{},0
  for id,r in pairs(g.universe.npcs) do
   O.ensure(r);total=total+1
   count[r.origin.id]=(count[r.origin.id] or 0)+1
   local n=O.fullName(r);if names[n] then dup=dup+1 end;names[n]=true
   local copy={id=r.id,homeStation=r.homeStation,home=r.home,area=r.area,workProfile=r.workProfile,populationGroup=r.populationGroup}
   O.ensure(copy);assert(O.display(copy)==O.display(r) and copy.origin.sub==r.origin.sub,'origin not fixed by the record id')
  end
  local parts={}
  for _,o in ipairs(D.origins) do
   local pct=100*(count[o.id] or 0)/math.max(1,total)
   assert(pct>o.share*.4 and pct<o.share*2.2,('origin %s is %.0f%% of captains, wanted about %d%%'):format(o.id,pct,o.share))
   parts[#parts+1]=('%s %.0f%%'):format(o.id,pct)
  end
  print(('ok  origins: %d captains, %s, %d repeated names'):format(total,table.concat(parts,' '),dup))
 end
end
