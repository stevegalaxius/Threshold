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
 Hold.add(h,'rounds_s',5,{tag={kind='stolen',faction='estates'}})
 local stacks=0;for _,s in ipairs(h.grids[1].stacks) do if s.id=='rounds_s' then stacks=stacks+1 end end
 assert(stacks==1,'tagged rounds stayed apart from clean rounds')
 assert(Hold.count(h,'rounds_s')==10 and Hold.count(h,'rounds_s',true)==5,'tagged counts wrong')
 local st=h.grids[1].stacks[1]
 assert(Tags.count(st,{kind='stolen',faction='estates'})==5 and Tags.clean(st)==5,'the stack does not count its origins')
 local lines=Tags.describe(u,st,'station:earth_1')
 assert(#lines==2 and lines[2].refused,'the mouseover does not show the stolen part, or that its owner refuses it')
 -- an Estates market buys the clean half, not the half stolen from the Estates
 local n,refused=Tags.sellable(u,'station:earth_1',st)
 assert(n==5 and next(refused),'a mixed stack sold whole to the faction it was stolen from')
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
 assert(Tags.count(back.grids[1].stacks[1],{kind='stolen',faction='estates'})==5,'origin lost in save')
 assert(Hold.sort(back) and Tags.count(back.grids[1].stacks[1],{kind='stolen',faction='estates'})==5,'sort dropped the origin')
 -- who buys what
 local bought=Tags.boughtAt('station:shoals_1','water')
 assert(not (bought and bought.kind),'goods bought at Slag Harbor (the Shoals) carry a restriction')
 assert(not Tags.refusal(u,'station:earth_2',{kind='stolen',faction='estates'}),'Elysium (a fence) refused stolen goods')
 local stolen={kind='stolen',faction='estates'}
 assert(Tags.refusal(u,'station:earth_1',stolen) and not Tags.refusal(u,'station:jupiter_1',stolen),'stolen goods refused in the wrong place')
 -- contracted cargo counts only while that contract is live
 assert(not Tags.refusal(u,'station:earth_1',{kind='contracted',contract='gone'}),'a finished contract still blocks a sale')
 -- A sale through the trade grid (Game:completeTrade): clean steel goes
 -- into stock and pays; a stack partly stolen from the Estates is turned
 -- down at an Estates station, and sold elsewhere it keeps the stolen part
 -- on the shelf so buying it back doesn't launder it.
 do
  local g=Game.new();g.autosaveOff=true;local u=g.universe
  local st;for _,e in ipairs(g.entities) do if e.kind=='station' and e.key=='station:earth_1' then st=e end end
  assert(st,'no Earth station to trade with')
  local Stock=require('src.stockpile')
  local function trade(n,tag)
   local t=Hold.new({{key='sell',name='sell',w=10,h=10},{key='buy',name='buy',w=10,h=10}})
   t.grids[1].tradeOwner,t.grids[2].tradeOwner='player','station'
   Hold.add(t,'steel_plate',n)
   if tag then Hold.add(t,'steel_plate',3,{tag=tag}) end
   for _,s in ipairs(t.grids[1].stacks) do s.owner='player' end
   return t
  end
  local credits,stock=u.credits,Stock.count(u,'station:earth_1','steel_plate')
  local ok,why=g:completeTrade(st,trade(4))
  assert(ok,'selling clean steel failed: '..tostring(why))
  assert(u.credits>credits and Stock.count(u,'station:earth_1','steel_plate')==stock+4,'a clean sale neither paid nor stocked the station')
  local mixed=trade(4,{kind='stolen',faction='estates'})
  assert(g:tradeProblem(st,mixed),'an Estates station took goods stolen from the Estates')
  local other=trade(4,{kind='stolen',faction='zhuhai'})
  stock=Stock.count(u,'station:earth_1','steel_plate')
  ok,why=g:completeTrade(st,other)
  assert(ok,'selling a stack stolen from someone else failed: '..tostring(why))
  local shelf=0;for _,gr in ipairs(g:stationMarket(st).hold.grids) do for _,s in ipairs(gr.stacks) do shelf=shelf+Tags.tagged(s) end end
  assert(shelf==3,'the stolen part of a sold stack was laundered into stock')
 end
 print(('ok  cargo tags: mixed stacks counted, clean spent first, part sales, makers, trade grid sales, stolen/contracted refusals'))
end
