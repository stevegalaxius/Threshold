return function()
 local Access=require('src.npc_access')
 local Rep=require('src.reputation')
 local NPC=require('src.npc')
 local Tasks=require('src.tasks')
 local Game=require('src.game')
 local Ship=require('src.ship')
 local Security=require('src.security')
 local Queue=require('src.queue')
 local Upkeep=require('src.upkeep')
 local game=Game.new({preview=true})
 local u=game.universe
 local earth,mars,cordelia='station:earth_2','station:mars_5','station:cordelia_1'
 local station=assert(game:locationEntity(earth))
 local crew={id='npc/faction-test',affiliation=Rep.CARTEL,homeStation=cordelia,state='travel',
  route={earth,earth},index=2,arrive=1,speed=600,area='earth'}
 local ship=Ship.new(game,{hull='intaki_wisp'})
 ship.alifeRecord=crew
 crew.ship=Ship.record(ship)
 local inspector={alifeRecord={task={kind='patrol',jurisdiction='earth'}}}

 assert(Access.eligible({job='hauler'},{kind='transport',source='station:shoals_2',target=mars},nil,u),
  'civilian freight to open cartel ports was blocked')
 -- Hostile ports still serve: they overcharge (A.serviceMarkup), and the
 -- risk is their patrols, not a closed door.
 assert(Access.canStop(crew,earth,u) and Access.canDock(crew,'station:saturn_4',u),
  'a hostile port turned a cartel crew away')
 local T=require('src.tuning')
 assert(Access.serviceMarkup(u,crew,earth)==T.hostileServiceMarkup,'hostile port did not overcharge')
 assert(Access.serviceMarkup(u,crew,cordelia)==1,'own port overcharged')
 assert(Access.serviceMarkup(u,{piracy={}},earth)==1,'unaffiliated pirates were classed as cartel')
 assert(Security.hostile(game,inspector,ship),'patrol did not treat the cartel crew as hostile')
 Rep.setStance(u,'estates',Rep.CARTEL,'neutral')
 assert(Access.serviceMarkup(u,crew,earth)==1,'markup outlived the hostility')
 assert(Rep.stance(Rep.CARTEL,'estates',{})=='hostile','relationship leaked into a different save')
 Rep.setStance(u,Rep.CARTEL,'estates',nil)

 local source='station:jupiter_1'
 -- (a moon is reached through its planet's space: Titania through Uranus)
 local moon='station:titania_1'
 local courier={id='npc/route-test',affiliation='jove',ship=crew.ship,workWeights={travel_test=1}}
 local function choose(clock)
  local board={clock=clock,reputation=u.reputation}
  local safe=Tasks.post(board,{kind='travel_test',source=source,target=mars})
  local risky=Tasks.post(board,{kind='travel_test',source=source,target=moon})
  courier.task=nil
  local chosen=assert(Tasks.choose(board,courier,source,clock))
  return chosen.id,safe.id,risky.id
 end
 Tasks.register('travel_test',{eligible=function() return true end,score=function(_,_,o) return o.target==moon and 100 or 1 end})
 local chosen,_,risky=choose(1)
 assert(chosen==risky,'route risk changed choices while the corridor was neutral')
 Rep.setStance(u,'bowman','jove','hostile')
 assert(Access.canDock(courier,moon,u) and Access.travelRisk(courier,source,moon,u)==2,
  'route through a hostile moon gateway lost its transit risk')
 local preferred,safe=choose(2)
 assert(preferred==safe,'safer itinerary did not outrank a higher scoring job')
 Tasks.definitions.travel_test=nil
 game.world:destroy()
 print('ok  faction travel: open ports, hostile markup, patrol hostility and route risk')
end
