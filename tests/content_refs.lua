-- Content references (B-135): every id one data file names in another
-- resolves, so a typo or a renamed item fails here instead of in play.
-- data.fitLoadout quietly drops unknown modules, and a recipe or market
-- naming a missing item only shows when something tries to make or stock it.
local data=require('src.data')
return function()
 local bad={}
 local function miss(what) bad[#bad+1]=what end
 local checked=0
 local function item(id,where) checked=checked+1;if id and not data.items[id] then miss(where..': no item '..tostring(id)) end end
 local function hull(id,where) if id and not data.hulls[id] then miss(where..': no hull '..tostring(id)) end end
 -- stock loadouts: each module exists and fits the slot it is listed in
 local function loadout(h,l,where)
  for i,id in pairs(l or {}) do
   if id then
    checked=checked+1;local m=data.modules[id]
    if not m then miss(where..' slot '..i..': no module '..tostring(id))
    elseif h and h.slots and not (h.slots[i] and data.fits(h.slots[i],m)) then miss(where..' slot '..i..': '..id..' does not fit') end
   end
  end
 end
 for id,h in pairs(data.hulls) do loadout(h,h.loadout,'hull '..id) end
 for id,e in pairs(data.enemies) do hull(e.hull,'enemy '..id);if data.hulls[e.hull or ''] then loadout(data.hulls[e.hull],e.loadout,'enemy '..id) end end
 for id,p in pairs(data.npcProfiles) do if p.hull then hull(p.hull,'npc profile '..id) end end
 -- icons draw an item that exists
 for id,ic in pairs(data.icons) do item(ic.item,'icon '..id) end
 -- recipes make and take items that exist
 local ind=require('data.industry')
 for _,r in ipairs(ind.recipes or {}) do
  item(r.item,'recipe '..tostring(r.id))
  for _,x in ipairs(r.inputs or {}) do item(x.item,'recipe '..tostring(r.id)) end
 end
 -- markets sell items that exist
 for id,m in pairs(data.markets) do
  local function sells(list) for _,e in ipairs(list or {}) do item(type(e)=='table' and e[1] or e,'market '..id) end end
  sells(m.sells)
  for _,shop in ipairs(m.shops or {}) do sells(shop.sells) end
 end
 -- makers list hulls and modules that exist
 local M=require('data.manufacturers')
 for _,mk in ipairs(M) do for _,h in ipairs(mk.hulls or {}) do hull(h,'maker '..mk.id) end end
 for _,line in ipairs(M.modules or {}) do
  for _,id in ipairs(line.modules or {}) do if not data.modules[id] then miss('module line '..tostring(line.line)..': no module '..id) end end
 end
 -- every quest kind on the board can be proposed and named
 local Q=require('src.quests')
 for _,kind in ipairs(Q.order) do
  local g=Q.generators[kind]
  if not g then miss('quest order: no generator '..kind)
  elseif type(g.propose)~='function' then miss('quest '..kind..': no propose') end
 end
 table.sort(bad)
 assert(#bad==0,#bad..' broken content references:\n  '..table.concat(bad,'\n  ',1,math.min(#bad,40)))
 assert(checked>500,'content reference check saw only '..checked..' references: a data shape changed')
 print('ok  content references: '..checked..' references (loadouts, icons, recipes, markets, makers, quest kinds) all resolve')
end
