-- Shared by live stations and remote A-Life. Missing lists retain the original
-- services; an explicitly empty list offers no optional services.
local S={}
-- A station's own services (its world_layout entry) win over its design's.
function S.get(def,place)
 local set={}
 for _,id in ipairs(place and place.services or def and def.services or {'market','shipyard','hangar'}) do set[id]=true end
 return set
end

-- A full market: you can sell it anything, it has every storefront its
-- market data writes, and you can rent a stall there. Stations with homes,
-- logistics hubs and freeports (place.fullMarket) have one. Everywhere else
-- the Market tab is just the Quartermaster (and an Armory where it deals
-- in munitions): it buys only fuel, provisions, repair supplies, its own
-- catalogue and the goods its industry makes or uses, never arbitrary loot.
function S.fullMarket(key)
 local L=require('src.locations');local place=L.byId[L.canonical(key)]
 if not place or place.kind~='station' then return false end
 if place.fullMarket~=nil then return place.fullMarket end
 return place.residential~=nil or place.hub==true
end
-- Will this station buy this item from you? Commodities it has no use for
-- still go at its need price (src/markets.lua); this only turns away goods
-- a quartermaster has no shelf for.
local basics
local function listed(shop,id) for _,e in ipairs(shop and shop.sells or {}) do if e[1]==id then return true end end end
function S.buys(key,id)
 if S.fullMarket(key) then return true end
 key=require('src.locations').canonical(key)
 if not basics then
  basics={[require('src.reactor_fuel').item()]=true}
  for _,shop in ipairs({require('src.food').shop(),require('src.repair_materials').shop(),require('data.industry').shops.chemicals}) do
   for _,e in ipairs(shop.sells or {}) do basics[e[1]]=true end
  end
 end
 if basics[id] then return true end
 -- munitions only where it keeps an Armory
 if require('src.ammunition').byItem[id] or id=='flare' then
  for _,shop in ipairs(require('src.stockpile').shops(key)) do if shop.id=='armory' and listed(shop,id) then return true end end
  return false
 end
 -- its own catalogue (data/markets.lua)
 local mk=require('src.stockpile').definition(key)
 if mk then
  if listed(mk,id) then return true end
  for _,shop in ipairs(mk.shops or {}) do if listed(shop,id) then return true end end
 end
 -- what its industry makes or uses
 local C=require('src.commodities')
 if C.makes(key,id) then return true end
 for _,c in ipairs(C.list) do
  if c.item==id and (c.use[key] or 0)>0 then return true end
  if (c.make[key] or 0)>0 then for _,input in ipairs(C.inputs(c)) do if input.item==id then return true end end end
 end
 return false
end
return S
