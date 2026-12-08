--[[
	Ship manufacturers: the one place that says who builds which hull, and where.

	Everything else is worked out from this list and the hull files
	(data/industry.lua builds the recipes and facilities, src/data.lua fills
	the yard's dealer, src/world_layout.lua installs the assembly hall,
	src/faction_gear.lua and src/npc_templates.lua read the factions):

	  id        short key; the yard's facility is <id>_assembly
	  name      shown as the hull's maker (each hull file's `maker` must match)
	  faction   the power whose pilots prefer these hulls
	  yard      the station with the assembly hall and the dealer lot
	  service   true for a military yard: its hulls go to the faction's own
	            police and couriers, never to a public dealer
	  capacity  assembly processing units per hour
	  hulls     what it builds, in lineup order

	A hull's frame material comes from its own file (`frame = "titanium"`).
	Its assembly takes frames and parts by the rule in data/industry.lua
	(about one frame per 25k of price, two electronics per 5k, one plate per
	50 mass); `assembly = { <hull> = { frames, electronics, plates } }`
	overrides that for one hull. A service hull's assembly also takes its stock loadout.

	A hull in data/ships/ that no maker lists is a draft: it flies in the
	editor, but no yard builds it and no dealer sells it. To put one in the
	game, add it to its maker's hulls. `luajit tools/manufacturers_doc.lua`
	writes docs/manufacturers.md, the overview.

	Module lines come after the ship makers, under `modules`: one entry per
	kind of module, in a fixed order (recipe lists come out the same every
	run). A line's works are installed per station in src/world_layout.lua
	(<line>_works); engines and reactors have more than one works and no
	single maker, so each module names its own.

	  line      the kind; its works facility is <line>_works
	  name      the maker (each module file's `maker` must match), if one
	  faction   the power whose pilots prefer these modules, if one
	  cap       output shelf per recipe (default 4)
	  modules   what it builds
	  inputs    extra inputs per module beyond the mass and price rule
	            (data/industry.lua): coils, ceramics, deuterium, and
	            electronics to replace the rule's count
]]
local M={
 {id='ferrous',name='Ferrous Collective',faction='estates',yard='station:earth_3',capacity=2,
  hulls={'ferrous_pony','ferrous_mule','ferrous_bison','ferrous_bison_carrier'}},
 {id='amw',name='Angelmaschinenwerft',faction='estates',yard='station:venus_3',capacity=2,
  hulls={'amw_sprint','amw_sprint_fat','amw_wayfarer','amw_wayfarer_fat'}},
 {id='brute',name='Brute Industries',faction='estates',yard='station:mercury_3',capacity=2,
  hulls={'brute_anvil','brute_nautilus'}},
 {id='redfu',name='Red Furnace',faction='zhuhai',yard='station:mars_1',capacity=2,
  hulls={'redfu_crane','redfu_pelican','redfu_gila'}},
 {id='intaki',name='Intaki',faction='zhuhai',yard='station:mars_2',capacity=2,
  hulls={'intaki_wisp','intaki_praetor','intaki_archangel'}},
 {id='mack',name='MACK',faction='ceres',yard='station:belt_2',capacity=2,
  hulls={'mack_mustang','mack_burro','mack_longhorn'}},
 {id='estates',name='Estates Military',faction='estates',yard='station:earth_5',capacity=2,service=true,
  hulls={'estates_whisper','estates_rapier','estates_bastion'}},
 {id='diwan',name='Diwan Military Yards',faction='diwan',yard='station:saturn_4',capacity=2,service=true,
  hulls={'diwan_cherubim','diwan_seraph'}},
}
M.modules={
 {line='launchers',name='Gilgal Arsenal',faction='diwan',modules={'missile_s_base','missile_m_base','missile_l_base'}},
 {line='guns',name='Zhongke Ordnance',faction='zhuhai',modules={'gun_s_base','gun_m_base','gun_l_base','artillery_s_base','artillery_m_base','artillery_l_base'}},
 {line='bays',name='Ashgrove Foundry',faction='estates',modules={'drone_s_base','drone_m_base','drone_l_base'}},
 {line='lasers',name='Loki Optics',faction='jove',modules={'beam_s_base','beam_m_base','beam_l_base','pulse_s_base','pulse_m_base','pulse_l_base'}},
 {line='drills',name='Ceres Concern',faction='ceres',modules={'drill_s_base','drill_m_base','drill_l_base'}},
 {line='engines',modules={'flit_engine','mule_engine','cinder_drive'},
  inputs={flit_engine={coils=1,ceramics=1},mule_engine={coils=2,ceramics=2},cinder_drive={coils=4,ceramics=4}}},
 {line='reactors',modules={'ember_reactor','kiln_reactor','forge_reactor'},
  inputs={ember_reactor={coils=1,ceramics=1,deuterium=1},kiln_reactor={coils=2,ceramics=2,deuterium=1},forge_reactor={coils=4,ceramics=4,deuterium=1}}},
 -- computers and utility gear, built by the Estates at Ashgrove Drone
 -- Foundry (Mercury) from Luna's electronics and coils: police yards and
 -- outfitters buy these. Two electronics each, and coils in the scanner and
 -- the tug beam.
 {line='utility',name='Estates Military',modules={'nav_computer','fire_computer','scanner','tug_beam','flare_pod','armor_repairer'},
  inputs={nav_computer={electronics=2},fire_computer={electronics=2},scanner={coils=1,electronics=2},tug_beam={coils=1,electronics=2},
   flare_pod={electronics=2},armor_repairer={electronics=2}}},
 -- (avionics and pods leave room to accumulate an ordinary freight pickup)
 {line='avionics',cap=12,modules={'guidance_computer','drone_uplink'}},
 {line='pods',cap=12,modules={'hold_pod_s','climate_pod_s'},
  inputs={hold_pod_s={electronics=0},climate_pod_s={ceramics=1,electronics=2}}},
}
return M
