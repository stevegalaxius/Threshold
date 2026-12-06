-- Hotbar and activated modules (src/hotbar.lua, src/item_use.lua):
-- a fitted Armor Repairer is used from its key, burns its feed and heals
-- over time; cooldown, a missing feed and an unfitted module stop it;
-- binding moves and clears keys; the bar rides on the ship's record.
return function()
 local Game,Ship=require('src.game'),require('src.ship')
 local Hotbar,ItemUse=require('src.hotbar'),require('src.item_use')
 local Hold=require('src.inventory.hold')
 local g=Game.new();g.autosaveOff=true
 local p=g.player
 assert(p and p.hull.id,'no player ship')
 local slot
 for i,id in ipairs(p.loadout) do if id==false then slot=i;break end end
 assert(slot,'the test hull has no free utility slot')
 p.loadout[slot]='armor_repairer';Ship.refit(p)
 assert(ItemUse.isModule('armor_repairer') and ItemUse.usable('armor_repairer'),'the repairer is not an activatable module')
 if p.hold then Hold.add(p.hold,'patch_kit',1);p.cargo=Hold.totals(p.hold) else p.cargo.patch_kit=1 end
 p.hotbar=nil
 local bar=Hotbar.of(p)
 local key
 for i=1,Hotbar.SLOTS do if bar[i]=='armor_repairer' then key=i end end
 assert(key and bar[1]=='patch_kit','default bar should hold patch kits on 1 and the fitted repairer')
 -- no paste: refused with a reason
 local ok,why=ItemUse.can(g,p,'armor_repairer')
 assert(not ok and why:match('Nanite'),'used without its feed: '..tostring(why))
 if p.hold then Hold.add(p.hold,'nanite_paste',2);p.cargo=Hold.totals(p.hold) else p.cargo.nanite_paste=2 end
 local full=p.stats.armor;p.armor=full*0.3
 assert(Hotbar.activate(g,key),'hotbar key did not use the repairer')
 assert(ItemUse.charges(p,'armor_repairer')==1,'one paste should be spent')
 assert(not Hotbar.activate(g,key),'used again inside its cooldown')
 for _=1,60*11 do g:step(1/60) end
 assert(p.armor>=full-1,'armor did not come back over time: '..p.armor)
 -- unfitted: refused
 p.loadout[slot]=false;Ship.refit(p)
 ok,why=ItemUse.can(g,p,'armor_repairer')
 assert(not ok and why=='Not fitted','an unfitted module was usable: '..tostring(why))
 -- binding: moves off its old key, the same key again clears it
 Hotbar.bind(p,5,'patch_kit')
 assert(p.hotbar[5]=='patch_kit' and p.hotbar[1]==nil,'binding did not move the kit')
 Hotbar.bind(p,5,'patch_kit')
 assert(p.hotbar[5]==nil,'binding the same key again did not clear it')
 Hotbar.bind(p,3,'patch_kit')
 local rec=Ship.record(p)
 assert(rec.hotbar and rec.hotbar[3]=='patch_kit','the bar is not on the ship record')
 print('ok  hotbar: repairer on a key, feed, cooldown, heal over time, unfitted, binding, saved on the ship')
end
