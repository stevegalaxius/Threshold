-- Facility state saved for a facility that has since moved or changed its
-- recipes is dropped on load (src/industry.lua I.prune, B-043).
return function()
 local I=require('src.industry')
 local key,id='station:mars_3','roll_steel'
 assert(I.installations(key)[id],'test facility '..id..' is gone from '..key)
 local u={}
 local live=I.state(u,key,id)
 live.profit.marker=1
 u.facilities['station:mars_3|moved_away']={mix={x=1},profit={}}
 u.facilities['station:nowhere|'..id]={mix={x=1},profit={}}
 local other='press_canisters'
 if I.installations(key)[other] then u.facilities[key..'|'..other]={mix={retired_recipe=1},profit={}} end
 I.prune(u)
 assert(u.facilities[key..'|'..id]==live and live.profit.marker==1,'a facility that still exists lost its state')
 assert(not u.facilities['station:mars_3|moved_away'],'state of a removed facility kept')
 assert(not u.facilities['station:nowhere|'..id],'state at a removed station kept')
 assert(not u.facilities[key..'|'..other],'state naming recipes the facility no longer runs kept')
 print('ok  facility state: moved, removed and changed facilities are dropped on load')
end
