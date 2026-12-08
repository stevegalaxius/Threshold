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
	50 mass); `assembly` overrides that for one hull where the numbers were
	tuned by hand. A service hull's assembly also takes its stock loadout.

	A hull in data/ships/ that no maker lists is a draft: it flies in the
	editor, but no yard builds it and no dealer sells it. To put one in the
	game, add it to its maker's hulls. `luajit tools/manufacturers_doc.lua`
	writes docs/manufacturers.md, the overview.
]]
return {
 {id='ferrous',name='Ferrous Collective',faction='estates',yard='station:earth_3',capacity=2,
  hulls={'ferrous_pony','ferrous_mule','ferrous_bison','ferrous_bison_carrier'},
  assembly={ferrous_bison_carrier={electronics=30,plates=16}}},
 {id='amw',name='Angelmaschinenwerft',faction='estates',yard='station:venus_3',capacity=2,
  hulls={'amw_sprint','amw_sprint_fat','amw_wayfarer','amw_wayfarer_fat'}},
 {id='brute',name='Brute Industries',faction='estates',yard='station:mercury_3',capacity=2,
  hulls={'brute_anvil','brute_nautilus'}},
 {id='redfu',name='Red Furnace',faction='zhuhai',yard='station:mars_1',capacity=2,
  hulls={'redfu_crane','redfu_pelican','redfu_gila'}},
 {id='intaki',name='Intaki',faction='zhuhai',yard='station:mars_2',capacity=2,
  hulls={'intaki_wisp','intaki_praetor','intaki_archangel'},
  assembly={intaki_praetor={frames=3}}},
 {id='mack',name='MACK',faction='ceres',yard='station:belt_2',capacity=2,
  hulls={'mack_mustang','mack_burro','mack_longhorn'},
  assembly={mack_mustang={frames=2}}},
 {id='estates',name='Estates Military',faction='estates',yard='station:earth_5',capacity=2,service=true,
  hulls={'estates_whisper','estates_rapier','estates_bastion'},
  assembly={estates_whisper={plates=1}}},
 {id='diwan',name='Diwan Military Yards',faction='diwan',yard='station:saturn_4',capacity=2,service=true,
  hulls={'diwan_cherubim','diwan_seraph'},
  assembly={diwan_seraph={electronics=36}}},
}
