return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local Stock=require('src.stockpile');local L=require('src.locations');local Fields=require('src.fields')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true);require('src.supplies').universe=u
 local start=u.clock
 local hours=require('tools.probes.hours')(3)
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock;require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);require('src.quests').update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock) end
 end
 local clock=u.clock
 local inbound={}
 for _,o in pairs(Tasks.state(u).offers) do if o.order then local k=o.target..'|'..o.item;inbound[k]=(inbound[k] or 0)+o.amount end end
 local tot,old,covered,unmetItem,stale=0,0,0,0,0;local byItem={}
 for _,area in ipairs(Fields.list) do for _,st in ipairs(L.stations(area,'trade')) do
  for item,since in pairs(Stock.record(u,st).shortages or {}) do
   tot=tot+1;local age=clock-since
   if age>=900 then old=old+1
    local have,want=Stock.count(u,st,item),Econ.target(u,st,item)
    local inb=inbound[st..'|'..item] or 0
    local tag
    if have>=want then tag='stale(have>=want)';stale=stale+1
    elseif inb>0 then tag='order in flight';covered=covered+1
    elseif (u.economyUnmet or {})[item] then tag='no supplier anywhere';unmetItem=unmetItem+1
    else tag='other' end
    byItem[item..' '..tag]=(byItem[item..' '..tag] or 0)+1
   end
  end
 end end
 local qn,per=0,{};for _,q in pairs(require('src.quests').state(u).offers) do qn=qn+1;per[q.item]=(per[q.item] or 0)+1 end;print('deliveries open',qn);for k,v in pairs(per) do print('  ',k,v) end
 print(('shortages %d, older than 15m %d: in flight %d, no supplier %d, stale %d'):format(tot,old,covered,unmetItem,stale))
 local l={} for k,v in pairs(byItem) do l[#l+1]={k,v} end table.sort(l,function(a,b)return a[2]>b[2] end)
 for i=1,math.min(20,#l) do print(l[i][2],l[i][1]) end
end
