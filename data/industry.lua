-- Recipes and facility types. Capacities are batches per game hour.
local D={recipes={
 -- Raw nitrates: Titan's nitrogen atmosphere leads; Jupiter and Uranus skim
 -- ammonia; UAE-9 (Titania) still processes ice.
 {id='process_nitrates',item='nitrates',opening=0,cap=960,input={item='water_ice',n=1}},
 {id='produce_nitrates',item='nitrates',opening=0,cap=960},
 -- Ammonia skimmed from Jupiter's and Uranus's air: the industrial nitrogen
 -- source outside Saturn, which has Titan's atmosphere instead.
 {id='skim_ammonia',item='nitrates',opening=0,cap=960},
 -- Hydrocarbons: Titan's methane seas and Triton's methane ice, and methane
 -- skimmed from Uranus. Feedstock for plastics and siloxanes.
 {id='extract_hydrocarbons',item='hydrocarbons',opening=0,cap=480},
 {id='skim_methane',item='hydrocarbons',opening=0,cap=480},
 -- Industrial gases (helium, neon, argon, xenon) skimmed at Uranus and
 -- Jupiter, for electronics fabs and lasers.
 {id='skim_gases',item='industrial_gases',opening=0,cap=240},
 -- Each unit uses one unit of a plant's shared chemical processing time.
 -- Fertilizer takes a little potash (alkalines) with its nitrates.
 {id='make_fertilizer',item='fertilizer',group='chemicals',cap=480,inputs={{item='nitrates',n=1},{item='alkalines',n=.25}}},
 {id='make_explosives',item='explosives',group='chemicals',cap=720,input={item='nitrates',n=2}},
 -- rolled steel shares the same item as plates recovered from wrecks
 {id='roll_steel',item='steel_plate',cap=1200,input={item='iron_ore',n=2}},
 -- One ore presses two empty canisters; fractional credits keep stock whole.
 {id='press_canisters',market=false,item='empty_canister',cap=6000,input={item='iron_ore',n=.5}},
 -- filling them with hydrogen skimmed from a gas giant
 {id='skim_hydrogen',market=false,item='hydrogen_canister',cap=600,input={item='empty_canister',n=1}},
 -- cracking ice into deuterium, one canister of it per ice
 {id='crack_ice',market=false,item='deuterium_canister',cap=4000,
  inputs={{item='water_ice',n=1},{item='empty_canister',n=1}}},
 -- skimming deuterium straight from a gas giant's air: just canisters
 {id='skim_deuterium',market=false,item='deuterium_canister',cap=4000,input={item='empty_canister',n=1}},
 -- Hull frames for a manufacturer's dealer lot (src/dealers.lua), in three
 -- materials (D.frames): each hull takes one, so a shortage of one metal
 -- or of composites stalls only the yards that build on it. Steel frames
 -- are plain rolled steel; titanium frames take a little steel for their
 -- fittings; composite frames are laid up in composites and sealed with
 -- siloxanes.
 {id='assemble_hull_frames',item='hull_frame',group='shipworks',market=false,storefront=false,opening=0,cap=36,inputs={{item='steel_plate',n=5}}},
 {id='assemble_titanium_frames',item='titanium_frame',group='titanium_shipworks',market=false,storefront=false,opening=0,cap=24,inputs={{item='titanium_plate',n=3}}},
 {id='assemble_composite_frames',item='composite_frame',group='composite_shipworks',market=false,storefront=false,opening=0,cap=24,inputs={{item='composites',n=3},{item='siloxanes',n=1}}},
 -- Titanium comes only from station extraction at Mercury, Luna and Mars
 -- (nobody mines it from rock); refining it is slower and dearer than
 -- rolling steel.
 {id='extract_titanium_ore',group='resources',item='titanium_ore',opening=0,cap=240},
 {id='refine_titanium',group='titanium_refinery',item='titanium_plate',opening=0,time=2,cap=240,input={item='titanium_ore',n=3}},
 -- Refined local resources: abstract station extraction, no extra ore chain.
 -- Water: every station drinks it (world_layout defaults.waterUse); Ceres
 -- melts ice for it, and the ice moons pump it straight from their oceans.
 {id='use_water',market=false,service='water',item='water',cap=200},   -- (a station service: src/station_services.lua runs it)
 {id='melt_water',item='water',opening=0,cap=1200,input={item='water_ice',n=1}},
 {id='pump_water',group='resources',item='water',opening=0,cap=1200},
 {id='extract_iron_ore',group='resources',item='iron_ore',cap=480},
 {id='refine_silicon',group='resources',item='silicon',opening=0,cap=192},
 {id='produce_acids',group='resources',item='industrial_acids',opening=0,cap=128},
 -- Medical supplies: made at Earth from electronics and water, used up
 -- by the far stations; delicate, so only climate holds carry them.
 -- Saline (alkalines), silicone tubing and seals (siloxanes) and plastic
 -- packaging go into every crate.
 {id='make_medical',item='medical_supplies',opening=0,batch=4,cap=128,inputs={{item='electronics',n=1},{item='water',n=1},{item='siloxanes',n=.5},{item='industrial_plastics',n=.5},{item='alkalines',n=.5}}},
 {id='use_medical',market=false,item='medical_supplies',cap=96},
 -- Cell stock for clone bays, grown in the Estates' labs (src/clones.lua).
 -- Grown in a medium of medical supplies, water and food (rough amounts;
 -- the Estates as main supplier is B-126). Each revival uses one, and
 -- every bay uses a little more on its own residents (use_cell_stock,
 -- world_layout's defaults.cloneBayUse).
 {id='make_cell_stock',item='cell_stock',opening=0,cap=64,inputs={{item='medical_supplies',n=1},{item='water',n=1},{item='food_crate',n=1}}},
 {id='use_cell_stock',market=false,item='cell_stock',cap=32},
 -- Chip fabs run in noble-gas atmospheres (industrial gases, Uranus and Jupiter).
 {id='make_electronics',group='electronics',item='electronics',opening=0,batch=8,cap=256,
  inputs={{item='silicon',n=2},{item='industrial_acids',n=1},{item='industrial_gases',n=.5}}},
 -- Ice moons cut ice from their crusts. Terraforming takes tanked water.
 {id='cut_ice',group='resources',item='water_ice',opening=0,cap=1600},
 {id='terraform_water',market=false,item='water',cap=400},
 -- Alkalines from ocean brine (Europa, Enceladus).
 {id='pump_alkalines',group='resources',item='alkalines',opening=0,cap=192},
 -- The cartel chain (Milliways). Cinder Works' lab makes amphetamines and
 -- fentanyl analogues from bought medical supplies; Antichthon grows moss
 -- when it pays. The use_* drug recipes run at their station's authored
 -- capacity only at the height of a crisis (src/crisis.lua). Jove and Zhuhai buy the product openly; the Estates and
 -- the Diwan only through fences (src/reputation.lua Rep.embargoed).
 {id='make_amphetamines',group='drug_lab',item='amphetamines',batch=8,cap=40,inputs={{item='nitrates',n=1},{item='alkalines',n=1},{item='medical_supplies',n=1}}},
 {id='make_fentanyl',group='drug_lab',item='fentanyl',batch=8,cap=40,inputs={{item='industrial_acids',n=1},{item='heavy_metals',n=1},{item='medical_supplies',n=1}}},
 -- Exotic plants for the luxury trade (Ishtar Watch, Venus space). A profit
 -- plant: it grows only for a station's bid, so it idles until luxury demand
 -- exists (B-090).
 {id='grow_exotic_plants',group='greenhouse',item='exotic_plants',batch=4,cap=24,inputs={{item='fertilizer',n=1},{item='water',n=1}}},
 {id='grow_moss',group='moss_beds',item='cannabinoid_moss',batch=6,cap=40,inputs={{item='fertilizer',n=1},{item='water',n=1}}},
 {id='use_amphetamines',market=false,item='amphetamines',cap=96,crisis='production_pressure'},
 {id='use_fentanyl',market=false,item='fentanyl',cap=96,crisis='food_shortage'},
 {id='use_moss',market=false,item='cannabinoid_moss',cap=96,crisis='wildcat_threat'},
 -- using hydrogen up (the inner planets' industry)
 {id='burn_hydrogen',market=false,item='hydrogen_canister',cap=60},
}}
-- Plain rounds come from the munitions factory; guided rounds (anything
-- with electronics) from their own works; drones from a drone works.
-- No station keeps a fixed reserve of them (B-086): makers and full
-- markets stock them, and anywhere else stocks what its own captains order
-- (src/supplies.lua, src/economy.lua E.demand), so stock grows where the
-- fighting is.
-- Munition recipes: whole units in, whole units out. Every size of a kind
-- takes the same inputs and makes fewer of the bigger ones, by the size
-- of the object (its volume in data/items.lua). So '3 steel and 2 explosives
-- make 40 Shell S, 20 M or 10 L' (scatter shot is the same with one
-- explosive less). Times are set so each line
-- makes as many an hour as it did.
local function recipe(item,batch,time,group,inputs)
 local list={}
 for _,id in ipairs({'steel_plate','explosives','electronics','actuators'}) do
  if inputs[id] then list[#list+1]={item=id,n=inputs[id]} end
 end
 D.recipes[#D.recipes+1]={id='make_'..item,item=item,batch=batch,cap=batch*8,group=group,time=time,inputs=list}
end
recipe('rounds_s',100,0.5,'ammunition',{steel_plate=2,explosives=1})
recipe('rounds_m',50,0.5,'ammunition',{steel_plate=2,explosives=1})
recipe('airburst_s',100,0.5,'ammunition',{steel_plate=2,explosives=2,electronics=1})
recipe('airburst_m',50,0.5,'ammunition',{steel_plate=2,explosives=2,electronics=1})
recipe('shell_s',40,1.6666,'ammunition',{steel_plate=3,explosives=2})
recipe('shell_m',20,1.6666,'ammunition',{steel_plate=3,explosives=2})
recipe('shell_l',10,0.8334,'ammunition',{steel_plate=3,explosives=2})
recipe('shot_s',40,0.625,'ammunition',{steel_plate=3,explosives=1})
recipe('shot_m',20,0.625,'ammunition',{steel_plate=3,explosives=1})
recipe('shot_l',10,0.4167,'ammunition',{steel_plate=3,explosives=1})
recipe('missile_s',40,1,'guided_munitions',{steel_plate=2,explosives=2,electronics=5})
recipe('missile_m',20,1,'guided_munitions',{steel_plate=2,explosives=2,electronics=5})
recipe('missile_l',8,1.3333,'guided_munitions',{steel_plate=2,explosives=2,electronics=5})
recipe('torp_s',16,8,'guided_munitions',{steel_plate=2,explosives=2,electronics=1})
recipe('torp_m',8,12,'guided_munitions',{steel_plate=2,explosives=2,electronics=1})
recipe('torp_l',4,16,'guided_munitions',{steel_plate=2,explosives=2,electronics=1})
recipe('drone_s',8,4,'drones',{steel_plate=3,electronics=2,actuators=1})
recipe('drone_m',4,6,'drones',{steel_plate=3,electronics=2,actuators=1})
recipe('drone_l',2,8,'drones',{steel_plate=3,electronics=2,actuators=1})
-- Flare charges: a steel casing and a pyrotechnic charge, made at the
-- Diwan chemical works on Titan (Abaddon).
D.recipes[#D.recipes+1]={id='make_flare',item='flare',batch=60,cap=480,group='pyrotechnics',
 inputs={{item='steel_plate',n=1},{item='explosives',n=1}}}
-- Hull patch kits: steel and a siloxane sealant, made at the munitions
-- works alongside ammunition and stocked at every station the same way.
D.recipes[#D.recipes+1]={reserve={service='supplies',stacks=.5,excludeProducers=true},id='make_patch_kit',item='patch_kit',batch=8,cap=64,group='ammunition',
 inputs={{item='steel_plate',n=1},{item='siloxanes',n=1}}}
-- Nanite paste for the Armor Repairer: electronics and sealant, made at the
-- same works and sold where the repairer is.
D.recipes[#D.recipes+1]={id='make_nanite_paste',item='nanite_paste',batch=8,cap=48,group='ammunition',
 inputs={{item='electronics',n=1},{item='siloxanes',n=1}}}
-- Finished ships are typed outputs delivered to dealer inventory, not cargo.
-- Ship assembly. Who builds which hull, and where, is data/manufacturers.lua;
-- the lineups, recipes and assembly halls below are worked out from it and
-- from each hull's own file.
-- Frame materials: the frame item a hull's assembly takes, and the plate
-- its parts are cut from. Each hull says its material in its own file
-- (frame = "titanium").
D.frames={
 steel={frame='hull_frame',plate='steel_plate'},
 titanium={frame='titanium_frame',plate='titanium_plate'},
 composite={frame='composite_frame',plate='composites'},
}
D.frameItems={hull_frame=true,titanium_frame=true,composite_frame=true}
-- (src/data.lua also runs every data file in its sandbox, which has no
-- require; that pass only defines content, so it skips the yards.)
D.manufacturers=require and require('data.manufacturers') or {}
-- A hull file is a plain `hull { ... }` call; read the few fields assembly
-- needs without loading the whole catalogue (this file loads before it).
local function readHull(id)
 local path='data/ships/'..id..'.lua'
 local text
 if love and love.filesystem then text=love.filesystem.read(path)
 else local f=io.open(path,'r');if f then text=f:read('*a');f:close() end end
 assert(text,'data/manufacturers.lua: no hull file '..path)
 local def;local chunk=assert(loadstring(text,'@'..path))
 setfenv(chunk,{hull=function(d) def=d end});chunk()
 return def
end
D.lineups,D.serviceLineups,D.hullFrames,D.serviceFits={},{},{},{}
D.assemblyFrames,D.assemblyParts,D.makerOf={},{},{}
for _,m in ipairs(D.manufacturers) do
 local list={};(m.service and D.serviceLineups or D.lineups)[m.id]=list
 for i,hull in ipairs(m.hulls) do
  list[i]=hull;D.makerOf[hull]=m
  local def=readHull(hull);local o=(m.assembly or {})[hull] or {}
  D.hullFrames[hull]=def.frame or 'steel'
  -- Hull frames per ship (also its assembly time): about one per 25k of
  -- price. Parts: two electronics per 5k of price, one plate per 50 mass.
  D.assemblyFrames[hull]=o.frames or math.max(1,math.floor(def.price/25000+.5))
  D.assemblyParts[hull]={electronics=o.electronics or math.ceil(def.price/2500-1e-9),steel=o.plates or math.ceil(def.mass/50-1e-9)}
  -- A military yard fits its hulls from modules it buys in: each service
  -- hull's stock loadout is an input of its assembly, so freight brings
  -- the yard its guns, engines, reactors and computers.
  if m.service then D.serviceFits[hull]=def.loadout end
 end
end
-- Police pilots are issued a Deep Scanner on top (src/npc_ship_supply.lua
-- swaps it in for a utility module); the yard keeps this many on its
-- shelf for that (src/reserves.lua).
D.serviceYardStock={scanner=4}
for _,set in ipairs({D.lineups,D.serviceLineups}) do for _,hulls in pairs(set) do for _,hull in ipairs(hulls) do
 local n=D.assemblyFrames[hull];local parts=D.assemblyParts[hull]
 local material=D.frames[D.hullFrames[hull] or 'steel']
 -- (parts.steel counts plates of the frame's own material)
 local inputs={{item=material.frame,n=n},{item='electronics',n=parts.electronics},{item=material.plate,n=parts.steel}}
 local fit,order={},{}
 for _,id in ipairs(D.serviceFits[hull] or {}) do if not fit[id] then order[#order+1]=id end;fit[id]=(fit[id] or 0)+1 end
 for _,id in ipairs(order) do inputs[#inputs+1]={item=id,n=fit[id]} end
 D.recipes[#D.recipes+1]={id='assemble_'..hull,group='ship_assembly',market=false,storefront=false,stockless=true,time=n,
  inputs=inputs,outputs={{kind='ship',hull=hull,n=1}}}
end end end
D.recipes[#D.recipes+1]={id='grow_food',consumption='food',market=false,item='food_crate',cap=4000,inputs={{item='fertilizer',n=1/20}},foodIndependent=true}
D.recipes[#D.recipes+1]={id='receive_surface_food',consumption='food',market=false,item='food_crate',cap=8000,foodIndependent=true}
D.facilities={
 water={policy='fixed',recipes={'use_water'}},
 terraform_water={policy='fixed',recipes={'terraform_water'}},
 water_melter={policy='adaptive',recipes={'melt_water'}},
 water_wells={policy='adaptive',recipes={'pump_water'}},
 -- adaptive, so ice follows demand instead of piling up at the wells
 ice_wells={policy='adaptive',recipes={'cut_ice'}},
 iron_works={policy='adaptive',recipes={'extract_iron_ore'}},
 silicon_refinery={policy='adaptive',recipes={'refine_silicon'}},
 acid_works={policy='adaptive',recipes={'produce_acids'}},
 electronics={policy='profit',recipes={'make_electronics'}},
 chemicals={policy='profit',openingInputs={nitrates=.5},recipes={'make_fertilizer','make_explosives'}},
 ammunition={policy='profit',recipes={}},
 pyrotechnics={policy='profit',recipes={}},
 -- Electronics come a long way to Saturn, so keep a longer input buffer.
 guided_munitions={policy='profit',inputHours=3,recipes={}},
 drones={policy='profit',recipes={}},
 farm={policy='adaptive',recipes={'grow_food'}},
 drug_lab={policy='profit',inputHours=2,recipes={'make_amphetamines','make_fentanyl'}},
 -- the moss beds grow only what sells: a profit plant
 moss_beds={policy='profit',recipes={'grow_moss'}},
 greenhouse={policy='profit',recipes={'grow_exotic_plants'}},
 alkali_works={policy='adaptive',recipes={'pump_alkalines'}},
 surface_food={policy='adaptive',recipes={'receive_surface_food'}},
 shipworks={policy='adaptive',openingOutputs={hull_frame=2},openingInputs={steel_plate=.5},recipes={'assemble_hull_frames'}},
 titanium_shipworks={policy='adaptive',openingOutputs={titanium_frame=2},openingInputs={titanium_plate=1},recipes={'assemble_titanium_frames'}},
 composite_shipworks={policy='adaptive',openingOutputs={composite_frame=2},openingInputs={composites=.5,siloxanes=.5},recipes={'assemble_composite_frames'}},
 titanium_mine={policy='adaptive',recipes={'extract_titanium_ore'}},
 titanium_refinery={policy='profit',recipes={'refine_titanium'}},
}
-- Ship modules ----------------------------------------------------------
-- Each kind of module comes from one faction's works (D.moduleLines);
-- engines and reactors from two works each. A module is market cargo like
-- ammunition: the works stocks it, freight carries it to every station whose
-- market lists it, and those listings are the shelves' targets
-- (reserve service 'listed', src/reserves.lua).
-- Belt depots extract heavy metals like Mercury refines silicon; coils and
-- ceramics are the intermediates engines and reactors are built from.
D.recipes[#D.recipes+1]={id='extract_heavy_metals',group='resources',item='heavy_metals',opening=0,cap=192}
D.recipes[#D.recipes+1]={id='make_superconducting_coils',group='coils',item='superconducting_coils',opening=0,cap=64,
 inputs={{item='heavy_metals',n=2},{item='electronics',n=1}}}
D.recipes[#D.recipes+1]={id='make_thermal_ceramics',group='ceramics',item='thermal_ceramics',opening=0,cap=64,
 inputs={{item='silicon',n=2},{item='industrial_acids',n=1},{item='alkalines',n=.5}}}
-- Plastics and siloxanes. Abaddon
-- cracks Titan's hydrocarbons into plastics; UAE-7 makes a smaller line
-- from skimmed hydrogen. Siloxanes take silicon, hydrocarbons and a little
-- alkali catalyst.
D.recipes[#D.recipes+1]={id='make_plastics',group='plastics',item='industrial_plastics',opening=0,cap=256,
 inputs={{item='hydrocarbons',n=1}}}
D.recipes[#D.recipes+1]={id='make_plastics_hydrogen',group='hydrogen_plastics',item='industrial_plastics',opening=0,cap=256,
 inputs={{item='hydrogen_canister',n=1}}}
D.recipes[#D.recipes+1]={id='make_siloxanes',group='siloxanes',item='siloxanes',opening=0,batch=2,cap=256,
 inputs={{item='silicon',n=1},{item='hydrocarbons',n=1},{item='alkalines',n=.25}}}
-- Composites (Earth leads) and actuators (Mars leads): the shared parts of
-- frames and modules.
D.recipes[#D.recipes+1]={id='make_composites',group='composites',item='composites',opening=0,cap=128,
 inputs={{item='industrial_plastics',n=1},{item='silicon',n=1}}}
D.recipes[#D.recipes+1]={id='make_actuators',group='actuators',item='actuators',opening=0,batch=2,cap=128,
 inputs={{item='steel_plate',n=1},{item='superconducting_coils',n=.5},{item='industrial_plastics',n=1}}}
-- Industrial tools: jigs and cutting heads from the same works, for a
-- station retooling a plant (src/retool.lua).
D.recipes[#D.recipes+1]={id='make_industrial_tools',group='actuators',item='industrial_tools',opening=0,batch=1,cap=64,
 inputs={{item='steel_plate',n=2},{item='actuators',n=.5},{item='electronics',n=.5}}}
-- Inputs per module, from its mass and list price the way ship parts are:
-- one steel plate per 4 t, one electronics per 2,500 CR, and an hour of
-- works time per 10,000 CR (half an hour at least). Which lines exist and
-- what each builds is data/manufacturers.lua (modules); mass and price come
-- from the module's own definition.
local moduleDefs
local function readModule(id)
 if not moduleDefs then
  moduleDefs={}
  local env=setmetatable({module=function(d) moduleDefs[d.id]=d end},{__index=function() return function() end end})
  local files={'data/modules.lua'}
  if love and love.filesystem then
   for _,f in ipairs(love.filesystem.getDirectoryItems('data/modules')) do if f:match('%.lua$') then files[#files+1]='data/modules/'..f end end
  else local p=io.popen('ls data/modules');for f in p:lines() do if f:match('%.lua$') then files[#files+1]='data/modules/'..f end end;p:close() end
  for _,path in ipairs(files) do
   local text
   if love and love.filesystem then text=love.filesystem.read(path)
   else local f=io.open(path,'r');if f then text=f:read('*a');f:close() end end
   local chunk=assert(loadstring(assert(text,path),'@'..path));setfenv(chunk,env);chunk()
  end
 end
 return assert(moduleDefs[id],'data/manufacturers.lua: no module '..id)
end
D.moduleLines,D.moduleLineOrder={},{}
for _,l in ipairs(D.manufacturers.modules or {}) do
 local list={}
 for i,id in ipairs(l.modules) do
  local def=readModule(id);local o=(l.inputs or {})[id] or {}
  --   { module, mass, price [, coils, ceramics, deuterium, electronics] }
  list[i]={id,def.mass,def.price,o.coils,o.ceramics,o.deuterium,o.electronics}
 end
 D.moduleLines[l.line]={maker=l.name,faction=l.faction,cap=l.cap,modules=list}
 D.moduleLineOrder[#D.moduleLineOrder+1]=l.line
end
-- Each line's signature inputs, which no other line shares as a pair, so a
-- shortage of one chain slows some modules and not all of them. One unit
-- of each per 8 t of module, one at least, on top of steel and electronics.
D.moduleSignature={
 guns={'actuators','heavy_metals'},lasers={'industrial_gases','superconducting_coils'},
 launchers={'composites','explosives'},bays={'actuators','composites'},
 drills={'actuators','thermal_ceramics'},engines={'heavy_metals','thermal_ceramics'},
 reactors={'superconducting_coils','composites'},utility={'siloxanes'},avionics={'siloxanes'},
 pods={'industrial_plastics','composites'},
}
for _,line in ipairs(D.moduleLineOrder) do
 local def,ids=D.moduleLines[line],{}
 for i,m in ipairs(def.modules) do
  local id,mass,price,coils,ceramics,fuel=m[1],m[2],m[3],m[4],m[5],m[6]
  local inputs={{item='steel_plate',n=math.max(1,math.floor(mass/4+.5))}}
  local electronics=m[7] or math.max(coils and 0 or 1,math.floor(price/2500+.5)-(coils or 0)*2)
  if electronics>0 then inputs[#inputs+1]={item='electronics',n=electronics} end
  if coils then inputs[#inputs+1]={item='superconducting_coils',n=coils} end
  if ceramics then inputs[#inputs+1]={item='thermal_ceramics',n=ceramics} end
  if fuel then inputs[#inputs+1]={item='deuterium_canister',n=fuel} end
  for _,item in ipairs(D.moduleSignature[line] or {}) do
   local n,found=math.max(1,math.floor(mass/8+.5))
   for _,input in ipairs(inputs) do if input.item==item then input.n=input.n+n;found=true end end
   if not found then inputs[#inputs+1]={item=item,n=n} end
  end
  D.recipes[#D.recipes+1]={id='make_'..id,group=line,item=id,cap=def.cap or 4,time=math.max(.5,price/10000),
   reserve={service='listed',excludeProducers=true},inputs=inputs}
  ids[i]='make_'..id
 end
 D.facilities[line..'_works']={policy='profit',recipes=ids}
end
D.facilities.metal_extraction={policy='adaptive',recipes={'extract_heavy_metals'}}
D.facilities.coil_works={policy='profit',recipes={'make_superconducting_coils'}}
D.facilities.ceramic_works={policy='profit',recipes={'make_thermal_ceramics'}}
D.facilities.plastic_works={policy='profit',recipes={'make_plastics'}}
D.facilities.hydrogen_plastic_works={policy='profit',recipes={'make_plastics_hydrogen'}}
-- Silicon comes a long way to Saturn, so keep a longer input buffer.
D.facilities.siloxane_works={policy='profit',inputHours=3,recipes={'make_siloxanes'}}
D.facilities.composite_works={policy='profit',inputHours=3,recipes={'make_composites'}}
D.facilities.actuator_works={policy='profit',inputHours=2,recipes={'make_actuators','make_industrial_tools'}}
for _,set in ipairs({D.lineups,D.serviceLineups}) do for maker,hulls in pairs(set) do
 local r={};for i,h in ipairs(hulls) do r[i]='assemble_'..h end
 D.facilities[maker..'_assembly']={policy='orders',recipes=r}
end end
for _,c in ipairs(D.recipes) do
 if c.group=='ammunition' or c.group=='guided_munitions' or c.group=='drones' or c.group=='pyrotechnics' then local f=D.facilities[c.group].recipes;f[#f+1]=c.id end
 if not c.group and c.consumption~='food' then D.facilities[c.id]={policy='adaptive',recipes={c.id}} end
 if c.market==nil then c.market=true end
end
D.inputHours=.5 -- reorder at thirty minutes, refill toward one hour
D.shops={chemicals={id='chemicals',name='Chemicals',description='Nitrates, agricultural fertilizer and industrial explosives.',sells={{'nitrates',1},{'fertilizer',1},{'explosives',1}}}}
D.usedShips={lots=2,intervalHours=16,markup=.85,minCondition=.7,maxCondition=.95,presets={'ferrous_pony','ferrous_mule','ferrous_bison','mack_longhorn','miner','police','raider'},
 -- Decommissioned police hulls: rarely, a used lot is one of these.
 rarePresets={'estates_whisper','diwan_cherubim'},rareChance=.04}
D.npcShips={usedChance=.2,productionHalfLifeHours=12,baselineWeight=1}
D.dealerParking={guestHangarFraction=.25,guestBerths=2}
-- Fuel-chain throughput supports the original 2,500-energy canister. The
-- half-hour input buffer starts logistics; ongoing stock still needs freight.
D.facilities.press_canisters.openingInputs={iron_ore=.5}
D.facilities.skim_deuterium.openingInputs={empty_canister=.5}
D.facilities.crack_ice.openingInputs={water_ice=.5,empty_canister=.5}
D.reserves={deuterium_canister={service='supplies',minimum=120,openingMultiplier=2},steel_plate={service='repair',minimum=8,openingMultiplier=2}}
D.consumption={food={recipe='grow_food',facility='farm',item='food_crate',reserveHours=4,transition=3600,minOutput=.25}}
-- Industry slots (B-084): what each station is able to run. Every facility
-- type that makes something fills one slot of a kind; a station's slots
-- come from its role and size, a layout can set its own count for a kind
-- (its design is built for it), and a facility that digs or skims needs
-- the body under the station to have the resource. Residents' use (water,
-- the use_* facilities) takes no slot. See docs/economy/station-industry.md.
D.slots={
 -- the slot kind of each facility type (assembly lines are all 'yard')
 kind={
  iron_works='extract',titanium_mine='extract',metal_extraction='extract',silicon_refinery='extract',
  ice_wells='extract',water_wells='extract',extract_hydrocarbons='extract',produce_nitrates='extract',
  alkali_works='extract',acid_works='extract',surface_food='extract',
  skim_ammonia='skim',skim_methane='skim',skim_hydrogen='skim',skim_deuterium='skim',skim_gases='skim',
  roll_steel='refine',titanium_refinery='refine',press_canisters='refine',crack_ice='refine',
  water_melter='refine',process_nitrates='refine',burn_hydrogen='refine',terraform_water='refine',
  chemicals='chem',plastic_works='chem',hydrogen_plastic_works='chem',siloxane_works='chem',
  composite_works='chem',ceramic_works='chem',coil_works='chem',electronics='chem',make_medical='chem',make_cell_stock='chem',drug_lab='chem',
  farm='farm',moss_beds='farm',greenhouse='farm',
  ammunition='fab',guided_munitions='fab',drones='fab',pyrotechnics='fab',guns_works='fab',
  lasers_works='fab',launchers_works='fab',avionics_works='fab',bays_works='fab',drills_works='fab',
  pods_works='fab',utility_works='fab',reactors_works='fab',engines_works='fab',actuator_works='fab',
  shipworks='yard',titanium_shipworks='yard',composite_shipworks='yard',
 },
 -- the resource a facility needs from the body it works
 needs={
  iron_works='iron',titanium_mine='titanium',metal_extraction='heavy_metals',silicon_refinery='silicon',
  ice_wells='ice',water_wells='water',extract_hydrocarbons='hydrocarbons',produce_nitrates='nitrates',
  alkali_works='alkalines',acid_works='acids',surface_food='farmland',
  skim_ammonia='gas',skim_methane='gas',skim_hydrogen='gas',skim_deuterium='gas',skim_gases='gas',
 },
 -- what each body (an area) has to dig or skim
 bodies={
  mercury={'iron','silicon','titanium'},venus={'acids'},earth={'farmland','silicon'},luna={'ice','titanium'},
  phobos={'titanium'},deimos={'iron'},belt={'ice'},ceres_quarry={'heavy_metals'},quarry={'heavy_metals'},
  jupiter={'gas'},io={'acids','iron'},europa={'alkalines','ice','water'},ganymede={'ice','silicon'},
  saturn={'gas'},titan={'hydrocarbons','nitrates'},enceladus={'alkalines','ice','water'},
  uranus={'gas'},titania={'ice'},neptune={'gas'},triton={'hydrocarbons'},
 },
 -- slots by role and size ('minor' covers every minor station)
 roles={
  industrial={extract=1,skim=2,refine=2,chem=2,farm=1,fab=2},
  customs={extract=3,refine=1,chem=2,farm=1},
  trade={extract=2,refine=1,chem=2,farm=1},
  mining={extract=2,refine=1,yard=1},
  research={refine=2,chem=1,fab=1},
  residential={skim=2,refine=1,farm=1,fab=1},
  shipyard={chem=1,fab=1,yard=1},
  minor={farm=1},
 },
 -- a layout built for a kind of work sets its own count for that kind
 layouts={
  cloud_city={skim=5},                                  -- (adapter 'cloud') cities skim their giant
  customs_1={extract=3,refine=3,chem=3},
  diwan_works={chem=3,fab=4,yard=2},
  caliphate_chemworks={chem=2,fab=5},
  jovian_works={refine=3,fab=2,yard=1},
  estates_palace={refine=2,yard=2},estates_manor={farm=2,fab=3},
  estates_gear_farm={farm=2},
 },
 -- one-off stations with no layout entry of their own
 stations={
  ['station:mars_3']={refine=3,fab=6,yard=2},           -- the Heaven-Ladder's foot
 },
}
return D
