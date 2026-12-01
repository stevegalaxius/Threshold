-- Open-edge systems (T.openEdgeSystems): no rock wall past the map's
-- edge, the soft brake well out past it, and an open gap to the moons.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local T=require('src.tuning')
 assert(Fields.openEdge('jupiter') and Fields.openEdge('io'),'Jupiter system is not open-edge')
 assert(not Fields.openEdge('mars') and not Fields.openEdge('deimos'),'open edge leaked to Mars')
 local g=Game.new({field='jupiter',preview=true})
 g.autosaveOff=true
 for _,list in ipairs({g.entities,g.sleepers or {}}) do
  for _,e in ipairs(list) do assert(not e.outer,'open-edge map laid a rock wall') end
 end
 assert(g:edgeRadius()==g.arenaRadius+T.openEdgeMargin,'soft brake not moved out')
 -- Just past the map's edge, off any moon exit: nothing pushes you back.
 local gate
 for _,m in ipairs(g.moonGates) do if m.to=='io' then gate=m end end
 assert(gate,'no exit toward Io')
 local a=gate.a+math.pi
 local b=g.player.body
 local d=g.arenaRadius+T.openEdgeMargin/2
 b:setPosition(math.cos(a)*d,math.sin(a)*d)
 b:setLinearVelocity(math.cos(a)*400,math.sin(a)*400)
 g:applyBoundary()
 for _=1,60 do g.world:update(1/120) end
 local vx,vy=b:getLinearVelocity()
 assert(math.abs(vx*math.cos(a)+vy*math.sin(a)-400)<40,'open space past the edge braked the player')
 -- The gap to Io: open space, no belt past the sides.
 local c,s=math.cos(gate.a),math.sin(gate.a)
 b:setPosition(gate.x-c*200,gate.y-s*200)
 b:setLinearVelocity(0,0)
 g.camera.x,g.camera.y=b:getPosition()
 g:updateMoonGates(0)
 assert(g.laneStage and g:finishLaneStage(),'no gap staged toward Io')
 local lane=g.laneStage.scene
 assert(lane:openGap(),'Jupiter-Io gap is not open')
 assert(lane:laneBoundary()>T.laneWidth*3,'open gap kept a narrow lane edge')
 local rocks=0
 for _,list in ipairs({lane.entities,lane.sleepers or {}}) do
  for _,e in ipairs(list) do
   assert(e.lane~='hazard','open gap laid a hazard belt')
   if e.lane then rocks=rocks+1 end
  end
 end
 print("ok  open edge: no wall at Jupiter, brake "..T.openEdgeMargin.." px out, "..rocks.." rocks in the Io gap")
 assert(rocks<200,'open gap is crowded: '..rocks..' rocks')
end
