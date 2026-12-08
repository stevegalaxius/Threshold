-- Cargo origin tags (src/cargo_tags.lua): stacks merge whatever their
-- origin and count it, taking spends clean goods first, a market buys only
-- the part it will take, and buyers refuse what they should.
return function()
 local Hold=require('src.inventory.hold');local Tags=require('src.cargo_tags')
 local Game=require('src.game')
 local game=Game.new({preview=true});game.autosaveOff=true
 local u=game.universe
 local h=Hold.new({{key='main',name='t',w=10,h=10}})
 Hold.add(h,'rounds_s',5)
 Hold.add(h,'rounds_s',5,{tag={kind='cartel'}})
 local stacks=0;for _,s in ipairs(h.grids[1].stacks) do if s.id=='rounds_s' then stacks=stacks+1 end end
 assert(stacks==1,'tagged rounds stayed apart from clean rounds')
 assert(Hold.count(h,'rounds_s')==10 and Hold.count(h,'rounds_s',true)==5,'tagged counts wrong')
 local st=h.grids[1].stacks[1]
 assert(Tags.count(st,{kind='cartel'})==5 and Tags.clean(st)==5,'the stack does not count its origins')
 local lines=Tags.describe(u,st,'station:earth_1')
 assert(#lines==2 and lines[2].refused,'the mouseover does not show the cartel part, or that Earth refuses it')
 -- an Estates market buys the clean half, not the Brand half
 local n,refused=Tags.sellable(u,'station:earth_1',st)
 assert(n==5 and next(refused),'a mixed stack sold whole where Brand goods are embargoed')
 Hold.take(h,'rounds_s',5)
 assert(Hold.count(h,'rounds_s',true)==0 and Hold.count(h,'rounds_s')==5,'take spent tagged goods before clean')
 -- contract retagging moves counts, not stacks
 Hold.add(h,'rounds_s',3)
 assert(Hold.retag(h,'rounds_s',2,false,{kind='contracted',contract='c1'})==2,'retag moved nothing')
 assert(Hold.count(h,'rounds_s',true)==1,'retag counts wrong')
 Hold.retag(h,'rounds_s',2,{kind='contracted',contract='c1'},nil)
 assert(Hold.count(h,'rounds_s',true)==3,'clearing a contract tag left it on')
 -- makers ride along and never split a stack
 Hold.add(h,'rounds_s',2,{tag={makers={['Ice Wells']=true}}})
 assert(#h.grids[1].stacks==1 and Tags.makerLabel(h.grids[1].stacks[1].origin)=='Ice Wells','a maker split the stack or was lost')
 local back=Hold.deserialize(Hold.serialize(h))
 assert(Tags.count(back.grids[1].stacks[1],{kind='cartel'})==5,'origin lost in save')
 assert(Hold.sort(back) and Tags.count(back.grids[1].stacks[1],{kind='cartel'})==5,'sort dropped the origin')
 -- who buys what
 local cartel=Tags.boughtAt('station:shoals_1','water')
 assert(cartel and cartel.kind=='cartel','goods bought at Slag Harbor are not cartel goods')
 local drug=Tags.boughtAt('station:shoals_1','amphetamines')
 assert(not (drug and drug.kind),'drugs got a cartel tag')
 assert(Tags.refusal(u,'station:earth_1',cartel),'Estates market bought cartel goods')
 assert(not Tags.refusal(u,'station:earth_2',cartel),'Elysium (a fence) refused cartel goods')
 assert(not Tags.refusal(u,'station:jupiter_1',cartel),'an ambivalent power refused cartel goods')
 local stolen={kind='stolen',faction='estates'}
 assert(Tags.refusal(u,'station:earth_1',stolen) and not Tags.refusal(u,'station:jupiter_1',stolen),'stolen goods refused in the wrong place')
 -- contracted cargo counts only while that contract is live
 assert(not Tags.refusal(u,'station:earth_1',{kind='contracted',contract='gone'}),'a finished contract still blocks a sale')
 print(('ok  cargo tags: mixed stacks counted, clean spent first, part sales, makers, cartel/stolen/contracted refusals'))
end
