return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Stock=require('src.stockpile');local L=require('src.locations');local Fields=require('src.fields')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u
 local start=u.clock
 local hours=require('tools.probes.hours')(3)
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock;require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock) end
 end
 local st=u.economyStats or {}
 for _,item in ipairs({'rounds_m','missile_m','missile_l','rounds_s'}) do
  local tot,short,shops=0,0,{}
  for _,area in ipairs(Fields.list) do for _,s in ipairs(L.stations(area,'trade')) do
   local c=Stock.count(u,s,item);tot=tot+c
   local w=Econ.target(u,s,item)
   if c<w then short=short+1 end
   -- any other shop at this station holding it?
   for _,shop in ipairs(Stock.shops(s) or {}) do local t=Stock.stock(u,s,shop.id or shop);if t and t[item] and t[item]>0 then shops[#shops+1]=s..':'..tostring(shop.id or shop)..'='..t[item] end end
   if w>0 and area=='mars' then print(item,s,'have',c,'want',w,'rate',Econ.rate(u,s,item)) end
  end end
  print(item,'total stock',tot,'stations short',short,'made',(st.made or {})[item],'used',(st.used or {})[item],'shops:',table.concat(shops,' '):sub(1,200))
 end
 local I=require('src.industry');print('industry keys',type(u.facilities))
end
