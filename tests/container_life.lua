-- Containers left adrift are cleared after T.containerLife, unless the
-- player is towing one (B-133).
local T=require('src.tuning')
return function(g)
 local px,py=g.player.body:getPosition()
 local a=g:spawnContainer(px+400,py,'cargo_container',true)
 local b=g:spawnContainer(px-400,py,'cargo_container',true)
 g:step(1/120)
 assert(not a.removed and not b.removed,'a fresh container was cleared')
 a.born=a.born-T.containerLife-1;b.born=b.born-T.containerLife-1
 g.player.towTarget=b
 assert(not g:containerExpired(b),'the container being towed counts as expired')
 g.player.towTarget=nil
 assert(g:containerExpired(b),'an old container does not count as expired')
 g:step(1/120)
 assert(a.removed and b.removed,'an old container was not cleared')
 print('ok  containers: cleared after '..(T.containerLife/60)..' min adrift, unless towed')
end
