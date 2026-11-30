-- Cargo origin tags (src/cargo_tags.lua): tagged stacks stay apart, sales
-- spend untagged goods first, and buyers refuse what they should.
return function()
 local Hold=require('src.inventory.hold');local Tags=require('src.cargo_tags')
 local Game=require('src.game')
 local game=Game.new({preview=true});game.autosaveOff=true
 local u=game.universe
 local h=Hold.new({{key='main',name='t',w=10,h=10}})
 Hold.add(h,'water',5)
 Hold.add(h,'water',5,{tag={kind='cartel'}})
 local plain,tagged=0,0;for _,s in ipairs(h.grids[1].stacks) do if s.id=='water' then if s.tag then tagged=tagged+s.n else plain=plain+s.n end end end
 assert(plain==5 and tagged==5,'tagged water merged with untagged')
 assert(Hold.count(h,'water')==10 and Hold.count(h,'water',true)==5,'tagged counts wrong')
 Hold.take(h,'water',5)
 assert(Hold.count(h,'water',true)==0 and Hold.count(h,'water')==5,'take spent tagged goods before untagged')
 local back=Hold.deserialize(Hold.serialize(h))
 assert(back.grids[1].stacks[1].tag and back.grids[1].stacks[1].tag.kind=='cartel','tag lost in save')
 assert(Hold.sort(back) and back.grids[1].stacks[1].tag,'sort dropped the tag')
 -- who buys what
 local cartel=Tags.boughtAt('station:shoals_1','water')
 assert(cartel and cartel.kind=='cartel','goods bought at Slag Harbor are not cartel goods')
 assert(not Tags.boughtAt('station:shoals_1','amphetamines'),'drugs got a cartel tag')
 assert(Tags.refusal(u,'station:earth_1',cartel),'Estates market bought cartel goods')
 assert(not Tags.refusal(u,'station:earth_2',cartel),'Elysium (a fence) refused cartel goods')
 assert(not Tags.refusal(u,'station:jupiter_1',cartel),'an ambivalent power refused cartel goods')
 local stolen={kind='stolen',faction='estates'}
 assert(Tags.refusal(u,'station:earth_1',stolen) and not Tags.refusal(u,'station:jupiter_1',stolen),'stolen goods refused in the wrong place')
 -- contracted cargo counts only while that contract is live
 assert(not Tags.refusal(u,'station:earth_1',{kind='contracted',contract='gone'}),'a finished contract still blocks a sale')
 print(('ok  cargo tags: stacks apart, untagged spent first, cartel/stolen/contracted refusals'))
end
