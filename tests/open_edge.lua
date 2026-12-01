-- System space (src/system_space.lua): Jupiter and its moons as bubbles in
-- one open space. Fly out of a map's edge and you're in the space; fly
-- into a moon and you're in its map, with no cut and nothing pushing back.
return function()
 local Game=require('src.game')
 local Fields=require('src.fields')
 local T=require('src.tuning')
 assert(Fields.openEdge('jupiter') and Fields.openEdge('io'),'Jupiter system has no system space')
 assert(not Fields.openEdge('mars') and not Fields.openEdge('deimos'),'system space leaked to Mars')
 local g=Game.new({field='jupiter',preview=true})
 g.autosaveOff=true
 for _,list in ipairs({g.entities,g.sleepers or {}}) do
  for _,e in ipairs(list) do assert(not e.outer,'Jupiter laid a rock wall') end
 end
 assert(#g.moonGates==0,'Jupiter still has moon gates')
 local b=g.player.body
 local function fly(steps)
  for _=1,steps do
   g:step(1/120)
   g:updateSpaceStaging()
   if g.pendingSpace then local to=g.pendingSpace;g.pendingSpace=nil;g:crossSpace(to) end
   b=g.player.body
  end
 end
 -- Out of Jupiter's map toward Io, coasting: into the space, same speed.
 local ix,iy=Fields.bodyCenter('io',0)
 local d=math.sqrt(ix*ix+iy*iy)
 local ux,uy=ix/d,iy/d
 local R=g.arenaRadius
 -- (ships have drag: compare with the same coast well inside the map)
 g.player.intent.thrust=0
 b:setPosition(-ux*(R-25000),-uy*(R-25000))
 b:setLinearVelocity(ux*1500,uy*1500)
 fly(240)
 local cvx,cvy=b:getLinearVelocity()
 local control=cvx*ux+cvy*uy
 b:setPosition(ux*(R-200),uy*(R-200))
 b:setLinearVelocity(ux*1500,uy*1500)
 fly(240)
 assert(g.fieldId=='space_jupiter','did not cross out into Jupiter space: '..g.fieldId)
 local x,y=b:getPosition()
 local vx,vy=b:getLinearVelocity()
 assert(math.abs(x*ux+y*uy-(R+1800))<1500,'crossing moved the ship')
 assert(math.abs(vx*ux+vy*uy-control)<30,'crossing or open space braked the ship')
 assert(g.space.sides.jupiter and g.space.sides.jupiter.scene,'Jupiter not kept beside the space')
 assert(#g.spaceBuoys>0,'no nav buoys')
 -- Jump ahead to just outside Io's bubble and coast in.
 local IR=Fields.io.radius
 b:setPosition(ix-ux*(IR+300),iy-uy*(IR+300))
 fly(120)
 assert(g.fieldId=='io','did not cross into Io: '..g.fieldId)
 assert(g.spaceTrail and g.spaceTrail.scene,'space not kept behind on arrival')
 x,y=b:getPosition()
 assert(x*x+y*y<IR*IR,'arrived outside Io\'s map')
 -- A save out in space comes back as Io's frame, outside its edge.
 g:step(1/120)
 b:setPosition(-ux*(IR+5000),-uy*(IR+5000))
 b:setLinearVelocity(-ux*1500,-uy*1500)
 fly(30)
 assert(g.fieldId=='space_jupiter','did not leave Io')
 local state=g:saveState()
 assert(state.field=='io' and state.player.at.x*state.player.at.x+state.player.at.y*state.player.at.y>IR*IR,'space save not written in Io\'s frame')
 print('ok  system space: out of Jupiter, '..#g.spaceBuoys..' buoys, into Io and out, saved in Io\'s frame')
end
