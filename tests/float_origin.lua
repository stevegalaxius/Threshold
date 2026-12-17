-- The floating origin (src/float_origin.lua): out at 1M px a body moved
-- under its origin keeps its true place through every wrapped call, and a
-- slow drift there moves as smoothly as at the origin.
return function()
 local FO=require('src.float_origin')
 FO.install()
 local w=love.physics.newWorld(0,0,false)
 local X,Y=1000000,-250000
 local b=love.physics.newBody(w,X,Y,'dynamic')
 love.physics.newFixture(b,love.physics.newCircleShape(20))
 local T=require('src.tuning');local R=T.floatOriginRebase
 T.floatOriginRebase=40000
 FO.rebase(w,X,Y)
 T.floatOriginRebase=R
 local ox,oy=FO.origin(w)
 assert(ox~=0 or oy~=0,'no rebase out at 1M px')
 local x,y=b:getPosition()
 assert(math.abs(x-X)<1e-3 and math.abs(y-Y)<1e-3,'a body moved off its place by a rebase')
 local rx=FO.rawGetPosition(b)
 assert(math.abs(rx)<20000,'the body is not stored near the origin')
 local wx,wy=b:getWorldPoint(10,0)
 assert(math.abs(wx-(X+10))<1e-3 and math.abs(wy-Y)<1e-3,'getWorldPoint not in true coordinates')
 local lx=b:getLocalPoint(X+10,Y)
 assert(math.abs(lx-10)<1e-3,'getLocalPoint not in true coordinates')
 assert(b:getFixtures()[1]:testPoint(X+5,Y),'testPoint misses at 1M px')
 local hit=false
 w:queryBoundingBox(X-1,Y-1,X+1,Y+1,function() hit=true return false end)
 assert(hit,'queryBoundingBox misses at 1M px')
 local rayX
 w:rayCast(X-100,Y,X+100,Y,function(_,hx) rayX=hx return 0 end)
 assert(rayX and math.abs(rayX-(X-20))<0.5,'rayCast hit not in true coordinates')
 local nb=love.physics.newBody(w,X+500,Y,'static')
 assert(math.abs(nb:getX()-(X+500))<1e-3,'newBody not placed in true coordinates')
 b:setLinearVelocity(3,0)
 for _=1,120 do w:update(1/120) end
 assert(math.abs(b:getX()-X-2.94)<0.1,'a slow drift at 1M px does not move smoothly: '..(b:getX()-X))
 FO.setOrigin(w,0,0)
 assert(math.abs(b:getX()-X-2.94)<0.1,'back to origin 0 moved the body')
 w:destroy()
 print('ok  floating origin: true coordinates through a rebase at 1M px, slow drift smooth')
end
