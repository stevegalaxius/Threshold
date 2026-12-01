return function(game)
 local A=require('src.alife');local Econ=require('src.economy');local Tasks=require('src.tasks')
 local L=require('src.locations')
 local u=game.universe;game.autosaveOff=true;game:captureALife(true)
 require('src.supplies').universe=u
 local hours=require('tools.probes.hours')(6)
 local seen={} ; local samples={} ; local start=u.clock
 local bySrc={} ; local items={}
 local function sample(clock)
  local avail,res,total=0,0,0;local perSrc={}
  local ids={}
  for id,o in pairs(Tasks.state(u).offers) do
   if o.order then total=total+1;ids[id]=true
    local s=seen[id];if not s then s={first=clock,item=o.item,src=o.source,tgt=o.target,amt=o.amount,availT=0};seen[id]=s;items[o.item]=(items[o.item] or 0)+1 end
    s.last=clock;s.state=o.state;s.owner=o.owner
    if o.state=='available' and (o.readyAt or 0)<=clock then avail=avail+1;s.availT=s.availT+60;perSrc[o.source]=(perSrc[o.source] or 0)+1
    else res=res+1;if o.owner and not s.claimed then s.claimed=clock;s.by=o.owner end end
   end
  end
  for id,s in pairs(seen) do if not ids[id] and not s.gone then s.gone=clock end end
  local n=0;for k,v in pairs(perSrc) do n=n+1;bySrc[k]=bySrc[k] or {};table.insert(bySrc[k],v) end
  samples[#samples+1]={t=clock-start,total=total,avail=avail,res=res,srcs=n}
 end
 for clock=start,start+hours*3600-1,5 do
  u.clock=clock
  require('src.mining').produce(game,clock)
  for _,r in pairs(u.npcs) do A.advance(r,clock,u,game) end
  if clock%60==0 then Tasks.clean(u,clock);Econ.update(u,clock);require('src.quests').update(u,clock);require('src.arbiter').update(u,clock);require('src.population').update(game,clock);sample(clock) end
 end
 local Qs=require('src.quests').state(u);local qn,per=0,{};for _,q in pairs(Qs.offers) do qn=qn+1;per[q.giver]=(per[q.giver] or 0)+1 end;local sn=0;for _ in pairs(per) do sn=sn+1 end;print('shortage deliveries open at end:',qn,'at stations:',sn,'ids issued:',Qs.nextId)
 -- report
 local zero,minA,maxA,sumA=0,1e9,0,0
 for i,s in ipairs(samples) do if s.avail==0 then zero=zero+1 end;minA=math.min(minA,s.avail);maxA=math.max(maxA,s.avail);sumA=sumA+s.avail
  if i%30==0 then print(('t=%5dm total=%3d available=%3d reserved=%3d sourceStations=%d'):format(math.floor(s.t/60),s.total,s.avail,s.res,s.srcs)) end end
 print(('minutes with 0 available: %d / %d; available min/avg/max %d/%.1f/%d'):format(zero,#samples,minA,sumA/#samples,maxA))
 local n,claimed,expired,trim,open=0,0,0,0,0;local life,availLife={},{}
 local fastClaim=0
 for id,s in pairs(seen) do n=n+1
  if s.claimed then claimed=claimed+1;if s.claimed-s.first<=60 then fastClaim=fastClaim+1 end
  elseif s.gone then local age=s.gone-s.first;if age>=1200 then expired=expired+1 else trim=trim+1 end
  else open=open+1 end
  availLife[#availLife+1]=s.availT
 end
 table.sort(availLife)
 print(('orders: %d  claimed by NPC: %d (%d within 60s)  expired(>=20m): %d  withdrawn early: %d  still open: %d'):format(n,claimed,fastClaim,expired,trim,open))
 print(('time visible as available: median %ds p90 %ds'):format(availLife[math.max(1,math.floor(#availLife/2))] or 0,availLife[math.max(1,math.floor(#availLife*.9))] or 0))
 local st=0;for k,v in pairs(bySrc) do st=st+1 end
 print('distinct source stations ever listing: '..st)
 local trade=0;for _,area in ipairs(require('src.fields').list) do trade=trade+#L.stations(area,'trade') end
 print('trade stations total: '..trade)
 local it={} for k,v in pairs(items) do it[#it+1]={k,v} end table.sort(it,function(a,b)return a[2]>b[2] end)
 for i=1,math.min(10,#it) do io.write(it[i][1],'=',it[i][2],' ') end print()
end
