# Manufacturing outputs

Generated from the current item, recipe and station definitions with `love . --industrycatalogue`. Capture stdout to regenerate this file.

Capacities below are rated processing units per game hour. Recipes in one installation share that capacity. Output/hour = allocated capacity × batch output ÷ processing time; food shortages and missing inputs/storage can reduce it. Adaptive facilities retain their existing 0.25–4 rate multiplier.

## Recipe outputs

| Recipe | Inputs per batch | Outputs per batch | Processing time | Storage limit |
|---|---|---|---:|---|
| `assemble_amw_sprint` | 1 Titanium hull frame, 11 Electronics, 2 Titanium plate | 1 Sprint Sport → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_amw_sprint_fat` | 1 Titanium hull frame, 11 Electronics, 2 Titanium plate | 1 Sprint Sperrig → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_amw_wayfarer` | 2 Titanium hull frame, 17 Electronics, 4 Titanium plate | 1 Wayfarer Sport → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_amw_wayfarer_fat` | 2 Titanium hull frame, 17 Electronics, 5 Titanium plate | 1 Wayfarer Sperrig → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_brute_anvil` | 2 Steel hull frame, 16 Electronics, 5 Steel plates | 1 Anvil → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_brute_nautilus` | 3 Steel hull frame, 29 Electronics, 16 Steel plates | 1 Nautilus → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_composite_frames` | 3 Composites, 1 Siloxanes | 1 Composite hull frame | 1 | 24 Composite hull frame |
| `assemble_diwan_cherubim` | 2 Composite hull frame, 25 Electronics, 6 Composites, 2 Gun M, 1 Missile Rack L, 1 Mule Engine, 1 Kiln Reactor, 1 Tug Beam, 1 Nav Computer | 1 Cherubim → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_diwan_seraph` | 4 Composite hull frame, 36 Electronics, 9 Composites, 1 Gun L, 2 Missile Rack L, 2 Flit Engine, 1 Kiln Reactor, 1 Tug Beam, 1 Nav Computer | 1 Seraph → dealer inventory | 4 | Available dealer parking and lot limit |
| `assemble_estates_bastion` | 4 Titanium hull frame, 38 Electronics, 15 Titanium plate, 2 Artillery L, 4 Gun M, 1 Cinder Drive, 1 Forge Reactor, 1 Nav Computer, 1 Ordnance Computer | 1 Bastion → dealer inventory | 4 | Available dealer parking and lot limit |
| `assemble_estates_rapier` | 2 Titanium hull frame, 16 Electronics, 6 Titanium plate, 1 Artillery L, 2 Gun S, 1 Mule Engine, 1 Kiln Reactor, 1 Tug Beam, 1 Nav Computer | 1 Rapier → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_estates_whisper` | 1 Titanium hull frame, 12 Electronics, 1 Titanium plate, 1 Missile Rack S, 1 Flit Engine, 1 Ember Reactor, 1 Flare Pod, 1 Nav Computer | 1 Whisper → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_ferrous_bison` | 3 Steel hull frame, 28 Electronics, 18 Steel plates | 1 Bison → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_ferrous_bison_carrier` | 3 Steel hull frame, 30 Electronics, 16 Steel plates | 1 Bison Carrier → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_ferrous_mule` | 2 Steel hull frame, 20 Electronics, 9 Steel plates | 1 Mule → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_ferrous_pony` | 1 Steel hull frame, 9 Electronics, 3 Steel plates | 1 Pony → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_hull_frames` | 5 Steel plates | 1 Steel hull frame | 1 | 36 Steel hull frame |
| `assemble_intaki_archangel` | 4 Titanium hull frame, 38 Electronics, 16 Titanium plate | 1 Archangel → dealer inventory | 4 | Available dealer parking and lot limit |
| `assemble_intaki_praetor` | 3 Titanium hull frame, 22 Electronics, 7 Titanium plate | 1 Praetor → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_intaki_wisp` | 1 Titanium hull frame, 12 Electronics, 2 Titanium plate | 1 Wisp → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_mack_burro` | 2 Steel hull frame, 20 Electronics, 12 Steel plates | 1 Burro → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_mack_longhorn` | 3 Steel hull frame, 29 Electronics, 16 Steel plates | 1 Longhorn → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_mack_mustang` | 2 Steel hull frame, 13 Electronics, 7 Steel plates | 1 Mustang → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_redfu_crane` | 1 Steel hull frame, 8 Electronics, 4 Steel plates | 1 Crane → dealer inventory | 1 | Available dealer parking and lot limit |
| `assemble_redfu_gila` | 3 Steel hull frame, 25 Electronics, 17 Steel plates | 1 Gila → dealer inventory | 3 | Available dealer parking and lot limit |
| `assemble_redfu_pelican` | 2 Steel hull frame, 16 Electronics, 9 Steel plates | 1 Pelican → dealer inventory | 2 | Available dealer parking and lot limit |
| `assemble_titanium_frames` | 3 Titanium plate, 1 Steel plates | 1 Titanium hull frame | 1 | 24 Titanium hull frame |
| `crack_ice` | 1 Water ice, 1 Empty canister | 1 Deuterium canister | 1 | 4000 Deuterium canister |
| `cut_ice` | Local extraction | 1 Water ice | 1 | 1600 Water ice |
| `extract_heavy_metals` | Local extraction | 1 Heavy metals | 1 | 192 Heavy metals |
| `extract_hydrocarbons` | Local extraction | 1 Hydrocarbons | 1 | 480 Hydrocarbons |
| `extract_iron_ore` | Local extraction | 1 Iron ore | 1 | 480 Iron ore |
| `extract_titanium_ore` | Local extraction | 1 Titanium ore | 1 | 240 Titanium ore |
| `grow_food` | 0.05 Fertilizer | 1 Food crate | 1 | 4000 Food crate |
| `grow_moss` | 1 Fertilizer, 1 Water tank | 4 Cannabinoid moss | 1 | 40 Cannabinoid moss |
| `make_actuators` | 1 Steel plates, 0.5 Superconducting coils, 1 Industrial plastics | 2 Actuators | 1 | 128 Actuators |
| `make_airburst_m` | 1 Steel plates, 3 Explosives | 100 Airburst Rounds M | 1 | 800 Airburst Rounds M |
| `make_airburst_s` | 1 Steel plates, 3 Explosives | 200 Airburst Rounds S | 1 | 1600 Airburst Rounds S |
| `make_amphetamines` | 1 Nitrates, 1 Alkalines, 1 Medical supplies | 8 Amphetamines | 1 | 40 Amphetamines |
| `make_armor_repairer` | 1 Steel plates, 2 Electronics, 1 Siloxanes | 1 Armor Repairer | 0.8 | 4 Armor Repairer |
| `make_artillery_l_base` | 9 Steel plates, 10 Electronics, 4 Actuators, 4 Heavy metals | 1 Artillery L | 2.4 | 4 Artillery L |
| `make_artillery_m_base` | 4 Steel plates, 4 Electronics, 2 Actuators, 2 Heavy metals | 1 Artillery M | 0.9 | 4 Artillery M |
| `make_artillery_s_base` | 2 Steel plates, 1 Electronics, 1 Actuators, 1 Heavy metals | 1 Artillery S | 0.5 | 4 Artillery S |
| `make_beam_l_base` | 8 Steel plates, 17 Electronics, 4 Industrial gases, 4 Superconducting coils | 1 Beam Laser L | 4.2 | 4 Beam Laser L |
| `make_beam_m_base` | 4 Steel plates, 6 Electronics, 2 Industrial gases, 2 Superconducting coils | 1 Beam Laser M | 1.6 | 4 Beam Laser M |
| `make_beam_s_base` | 2 Steel plates, 2 Electronics, 1 Industrial gases, 1 Superconducting coils | 1 Beam Laser S | 0.6 | 4 Beam Laser S |
| `make_cinder_drive` | 10 Steel plates, 2 Electronics, 4 Superconducting coils, 9 Thermal ceramics, 5 Heavy metals | 1 Cinder Drive | 2.6 | 4 Cinder Drive |
| `make_climate_pod_s` | 1 Steel plates, 2 Electronics, 1 Thermal ceramics, 1 Industrial plastics, 1 Composites | 1 Climate Pod | 0.5 | 12 Climate Pod |
| `make_composites` | 1 Industrial plastics, 1 Silicon | 1 Composites | 1 | 128 Composites |
| `make_drill_l_base` | 9 Steel plates, 10 Electronics, 4 Actuators, 4 Thermal ceramics | 1 Drill L | 2.4 | 4 Drill L |
| `make_drill_m_base` | 4 Steel plates, 4 Electronics, 2 Actuators, 2 Thermal ceramics | 1 Drill M | 0.9 | 4 Drill M |
| `make_drill_s_base` | 2 Steel plates, 1 Electronics, 1 Actuators, 1 Thermal ceramics | 1 Drill S | 0.5 | 4 Drill S |
| `make_drone_l` | 4 Steel plates, 4 Electronics | 1 Drone L | 4 | 8 Drone L |
| `make_drone_l_base` | 8 Steel plates, 16 Electronics, 4 Actuators, 4 Composites | 1 Drone Bay L | 4 | 4 Drone Bay L |
| `make_drone_m` | 3 Steel plates, 3 Electronics | 2 Drone M | 3 | 16 Drone M |
| `make_drone_m_base` | 4 Steel plates, 7 Electronics, 2 Actuators, 2 Composites | 1 Drone Bay M | 1.8 | 4 Drone Bay M |
| `make_drone_s` | 2 Steel plates, 2 Electronics | 4 Drone S | 2 | 32 Drone S |
| `make_drone_s_base` | 2 Steel plates, 3 Electronics, 1 Actuators, 1 Composites | 1 Drone Bay S | 0.7 | 4 Drone Bay S |
| `make_drone_uplink` | 1 Steel plates, 4 Electronics, 1 Siloxanes | 1 Drone Uplink | 0.9 | 12 Drone Uplink |
| `make_electronics` | 2 Silicon, 1 Industrial acids, 0.5 Industrial gases | 8 Electronics | 1 | 256 Electronics |
| `make_ember_reactor` | 1 Steel plates, 2 Superconducting coils, 1 Thermal ceramics, 1 Deuterium canister, 1 Composites | 1 Ember Reactor | 0.5 | 4 Ember Reactor |
| `make_explosives` | 2 Nitrates | 1 Explosives | 1 | 720 Explosives |
| `make_fentanyl` | 1 Industrial acids, 1 Heavy metals, 1 Medical supplies | 8 Fentanyl analogues | 1 | 40 Fentanyl analogues |
| `make_fertilizer` | 1 Nitrates, 0.25 Alkalines | 1 Fertilizer | 1 | 480 Fertilizer |
| `make_fire_computer` | 1 Steel plates, 2 Electronics, 1 Siloxanes | 1 Ordnance Computer | 0.6 | 4 Ordnance Computer |
| `make_flare` | 1 Steel plates, 1 Explosives | 60 Flare charge | 1 | 480 Flare charge |
| `make_flare_pod` | 1 Steel plates, 2 Electronics, 1 Siloxanes | 1 Flare Pod | 0.5 | 4 Flare Pod |
| `make_flit_engine` | 2 Steel plates, 1 Superconducting coils, 2 Thermal ceramics, 1 Heavy metals | 1 Flit Engine | 0.5 | 4 Flit Engine |
| `make_forge_reactor` | 8 Steel plates, 8 Superconducting coils, 4 Thermal ceramics, 1 Deuterium canister, 4 Composites | 1 Forge Reactor | 2.1 | 4 Forge Reactor |
| `make_guidance_computer` | 1 Steel plates, 3 Electronics, 1 Siloxanes | 1 Missile Guidance | 0.7 | 12 Missile Guidance |
| `make_gun_l_base` | 6 Steel plates, 6 Electronics, 3 Actuators, 3 Heavy metals | 1 Gun L | 1.5 | 4 Gun L |
| `make_gun_m_base` | 3 Steel plates, 3 Electronics, 1 Actuators, 1 Heavy metals | 1 Gun M | 0.65 | 4 Gun M |
| `make_gun_s_base` | 1 Steel plates, 1 Electronics, 1 Actuators, 1 Heavy metals | 1 Gun S | 0.5 | 4 Gun S |
| `make_hold_pod_s` | 1 Steel plates, 1 Industrial plastics, 1 Composites | 1 Cargo Pod | 0.5 | 12 Cargo Pod |
| `make_kiln_reactor` | 4 Steel plates, 4 Superconducting coils, 2 Thermal ceramics, 1 Deuterium canister, 2 Composites | 1 Kiln Reactor | 0.8 | 4 Kiln Reactor |
| `make_medical` | 1 Electronics, 1 Water tank, 0.5 Siloxanes, 0.5 Industrial plastics, 0.5 Alkalines | 4 Medical supplies | 1 | 128 Medical supplies |
| `make_missile_l` | 4 Steel plates, 4 Explosives, 2 Electronics | 12 Missile L | 2 | 96 Missile L |
| `make_missile_l_base` | 5 Steel plates, 10 Electronics, 2 Composites, 2 Explosives | 1 Missile Rack L | 2.6 | 4 Missile Rack L |
| `make_missile_m` | 2 Steel plates, 2 Explosives, 1 Electronics | 20 Missile M | 1 | 160 Missile M |
| `make_missile_m_base` | 2 Steel plates, 4 Electronics, 1 Composites, 1 Explosives | 1 Missile Rack M | 1.1 | 4 Missile Rack M |
| `make_missile_s` | 1 Steel plates, 1 Explosives, 1 Electronics | 40 Missile S | 1 | 320 Missile S |
| `make_missile_s_base` | 1 Steel plates, 2 Electronics, 1 Composites, 1 Explosives | 1 Missile Rack S | 0.5 | 4 Missile Rack S |
| `make_mule_engine` | 4 Steel plates, 2 Superconducting coils, 4 Thermal ceramics, 2 Heavy metals | 1 Mule Engine | 0.9 | 4 Mule Engine |
| `make_nanite_paste` | 1 Electronics, 1 Siloxanes | 8 Nanite paste | 1 | 48 Nanite paste |
| `make_nav_computer` | 1 Steel plates, 2 Electronics, 1 Siloxanes | 1 Nav Computer | 0.5 | 4 Nav Computer |
| `make_patch_kit` | 1 Steel plates, 1 Siloxanes | 8 Hull patch kit | 1 | 64 Hull patch kit |
| `make_plastics` | 1 Hydrocarbons | 1 Industrial plastics | 1 | 256 Industrial plastics |
| `make_plastics_hydrogen` | 1 Hydrogen canister | 1 Industrial plastics | 1 | 256 Industrial plastics |
| `make_pulse_l_base` | 8 Steel plates, 15 Electronics, 4 Industrial gases, 4 Superconducting coils | 1 Pulse Laser L | 3.8 | 4 Pulse Laser L |
| `make_pulse_m_base` | 3 Steel plates, 6 Electronics, 2 Industrial gases, 2 Superconducting coils | 1 Pulse Laser M | 1.4 | 4 Pulse Laser M |
| `make_pulse_s_base` | 1 Steel plates, 2 Electronics, 1 Industrial gases, 1 Superconducting coils | 1 Pulse Laser S | 0.52 | 4 Pulse Laser S |
| `make_rounds_m` | 1 Steel plates, 1 Explosives | 100 Solid Rounds M | 1 | 800 Solid Rounds M |
| `make_rounds_s` | 1 Steel plates, 1 Explosives | 200 Solid Rounds S | 1 | 1600 Solid Rounds S |
| `make_scanner` | 1 Steel plates, 2 Electronics, 1 Superconducting coils, 1 Siloxanes | 1 Deep Scanner | 0.5 | 4 Deep Scanner |
| `make_shell_l` | 4 Steel plates, 6 Explosives | 12 Explosive Shells L | 1 | 96 Explosive Shells L |
| `make_shell_m` | 2 Steel plates, 3 Explosives | 12 Explosive Shells M | 1 | 96 Explosive Shells M |
| `make_shell_s` | 1 Steel plates, 2 Explosives | 24 Explosive Shells S | 1 | 192 Explosive Shells S |
| `make_shot_l` | 4 Steel plates, 2 Explosives | 24 Scatter Shells L | 1 | 192 Scatter Shells L |
| `make_shot_m` | 2 Steel plates, 1 Explosives | 32 Scatter Shells M | 1 | 256 Scatter Shells M |
| `make_shot_s` | 1 Steel plates, 1 Explosives | 64 Scatter Shells S | 1 | 512 Scatter Shells S |
| `make_siloxanes` | 1 Silicon, 1 Hydrocarbons, 0.25 Alkalines | 2 Siloxanes | 1 | 256 Siloxanes |
| `make_superconducting_coils` | 2 Heavy metals, 1 Electronics | 1 Superconducting coils | 1 | 64 Superconducting coils |
| `make_thermal_ceramics` | 2 Silicon, 1 Industrial acids, 0.5 Alkalines | 1 Thermal ceramics | 1 | 64 Thermal ceramics |
| `make_torp_l` | 2 Steel plates, 3 Explosives, 2 Electronics | 1 Torpedo L | 4 | 8 Torpedo L |
| `make_torp_m` | 2 Steel plates, 3 Explosives, 1 Electronics | 2 Torpedo M | 3 | 16 Torpedo M |
| `make_torp_s` | 1 Steel plates, 2 Explosives, 1 Electronics | 4 Torpedo S | 2 | 32 Torpedo S |
| `make_tug_beam` | 1 Steel plates, 2 Electronics, 1 Superconducting coils, 1 Siloxanes | 1 Tug Beam | 0.5 | 4 Tug Beam |
| `melt_water` | 1 Water ice | 1 Water tank | 1 | 1200 Water tank |
| `press_canisters` | 0.5 Iron ore | 1 Empty canister | 1 | 6000 Empty canister |
| `process_nitrates` | 1 Water ice | 1 Nitrates | 1 | 960 Nitrates |
| `produce_acids` | Local extraction | 1 Industrial acids | 1 | 128 Industrial acids |
| `produce_nitrates` | Local extraction | 1 Nitrates | 1 | 960 Nitrates |
| `pump_alkalines` | Local extraction | 1 Alkalines | 1 | 192 Alkalines |
| `pump_water` | Local extraction | 1 Water tank | 1 | 1200 Water tank |
| `receive_surface_food` | Local extraction | 1 Food crate | 1 | 8000 Food crate |
| `refine_silicon` | Local extraction | 1 Silicon | 1 | 192 Silicon |
| `refine_titanium` | 3 Titanium ore | 1 Titanium plate | 2 | 240 Titanium plate |
| `roll_steel` | 2 Iron ore | 1 Steel plates | 1 | 1200 Steel plates |
| `skim_ammonia` | Local extraction | 1 Nitrates | 1 | 960 Nitrates |
| `skim_deuterium` | 1 Empty canister | 1 Deuterium canister | 1 | 4000 Deuterium canister |
| `skim_gases` | Local extraction | 1 Industrial gases | 1 | 240 Industrial gases |
| `skim_hydrogen` | 1 Empty canister | 1 Hydrogen canister | 1 | 600 Hydrogen canister |
| `skim_methane` | Local extraction | 1 Hydrocarbons | 1 | 480 Hydrocarbons |

## Installed capacities

| Location | Installation | Policy | Capacity/hour | Recipes |
|---|---|---|---:|---|
| Antichthon Gardens (`station:antichthon_1`) | `farm` | adaptive | 300 | grow_food |
| Antichthon Gardens (`station:antichthon_1`) | `moss_beds` | profit | 24 | grow_moss |
| Antichthon Gardens (`station:antichthon_1`) | `water` | fixed | -16 | use_water |
| Ceres Dock (`station:belt_1`) | `drills_works` | profit | 2 | make_drill_s_base, make_drill_m_base, make_drill_l_base |
| Ceres Dock (`station:belt_1`) | `ice_wells` | adaptive | 900 | cut_ice |
| Ceres Dock (`station:belt_1`) | `reactors_works` | profit | 1 | make_ember_reactor, make_kiln_reactor, make_forge_reactor |
| Ceres Dock (`station:belt_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ceres Dock (`station:belt_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ceres Dock (`station:belt_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ceres Dock (`station:belt_1`) | `water` | fixed | -16 | use_water |
| Ceres Dock (`station:belt_1`) | `water_melter` | adaptive | 400 | melt_water |
| MACK Industrial Works (`station:belt_2`) | `mack_assembly` | orders | 2 | assemble_mack_mustang, assemble_mack_burro, assemble_mack_longhorn |
| MACK Industrial Works (`station:belt_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| MACK Industrial Works (`station:belt_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| MACK Industrial Works (`station:belt_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| MACK Industrial Works (`station:belt_2`) | `water` | fixed | -16 | use_water |
| Ceres Logistics (`station:belt_3`) | `actuator_works` | profit | 5 | make_actuators |
| Ceres Logistics (`station:belt_3`) | `chemicals_explosives` | profit | 192 | make_explosives |
| Ceres Logistics (`station:belt_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ceres Logistics (`station:belt_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ceres Logistics (`station:belt_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ceres Logistics (`station:belt_3`) | `water` | fixed | -16 | use_water |
| Valhalla Port (`station:callisto_1`) | `farm` | adaptive | 800 | grow_food |
| Valhalla Port (`station:callisto_1`) | `use_amphetamines` | adaptive | -4 | use_amphetamines |
| Valhalla Port (`station:callisto_1`) | `use_fentanyl` | adaptive | -18 | use_fentanyl |
| Valhalla Port (`station:callisto_1`) | `use_moss` | adaptive | -8 | use_moss |
| Valhalla Port (`station:callisto_1`) | `water` | fixed | -16 | use_water |
| Asgard Station (`station:callisto_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Asgard Station (`station:callisto_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Asgard Station (`station:callisto_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Asgard Station (`station:callisto_2`) | `water` | fixed | -16 | use_water |
| Callisto Customs (`station:callisto_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Callisto Customs (`station:callisto_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Callisto Customs (`station:callisto_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Callisto Customs (`station:callisto_3`) | `water` | fixed | -16 | use_water |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `metal_extraction` | fixed | 24 | extract_heavy_metals |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `roll_steel` | adaptive | 120 | roll_steel |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `shipworks` | fixed | 3 | assemble_hull_frames |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ceres Quarry Depot (`station:ceres_quarry_1`) | `water` | fixed | -16 | use_water |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `crack_ice` | adaptive | 1200 | crack_ice |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `press_canisters` | adaptive | 1200 | press_canisters |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ceres Cracking Works (`station:ceres_quarry_2`) | `water` | fixed | -16 | use_water |
| Cordelia Freeport (`station:cordelia_1`) | `water` | fixed | -16 | use_water |
| The Moon-Swallowing Yard (`station:deimos_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| The Moon-Swallowing Yard (`station:deimos_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| The Moon-Swallowing Yard (`station:deimos_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| The Moon-Swallowing Yard (`station:deimos_1`) | `water` | fixed | -16 | use_water |
| Jita Orbital Logistics (`station:earth_1`) | `composite_works` | profit | 24 | make_composites |
| Jita Orbital Logistics (`station:earth_1`) | `electronics` | profit | 30 | make_electronics |
| Jita Orbital Logistics (`station:earth_1`) | `make_medical` | adaptive | 10 | make_medical |
| Jita Orbital Logistics (`station:earth_1`) | `silicon_refinery` | fixed | 35 | refine_silicon |
| Jita Orbital Logistics (`station:earth_1`) | `siloxane_works` | profit | 5 | make_siloxanes |
| Jita Orbital Logistics (`station:earth_1`) | `surface_food` | adaptive | 960 | receive_surface_food |
| Jita Orbital Logistics (`station:earth_1`) | `use_amphetamines` | adaptive | -1.92 | use_amphetamines |
| Jita Orbital Logistics (`station:earth_1`) | `use_fentanyl` | adaptive | -1.92 | use_fentanyl |
| Jita Orbital Logistics (`station:earth_1`) | `use_moss` | adaptive | -0.96 | use_moss |
| Jita Orbital Logistics (`station:earth_1`) | `water` | fixed | -16 | use_water |
| Elysium (`station:earth_2`) | `use_amphetamines` | adaptive | -1.28 | use_amphetamines |
| Elysium (`station:earth_2`) | `use_fentanyl` | adaptive | -6 | use_fentanyl |
| Elysium (`station:earth_2`) | `use_moss` | adaptive | -6 | use_moss |
| Elysium (`station:earth_2`) | `water` | fixed | -16 | use_water |
| Ferrous Collective Shipyard (`station:earth_3`) | `ferrous_assembly` | orders | 2 | assemble_ferrous_pony, assemble_ferrous_mule, assemble_ferrous_bison, assemble_ferrous_bison_carrier |
| Ferrous Collective Shipyard (`station:earth_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ferrous Collective Shipyard (`station:earth_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ferrous Collective Shipyard (`station:earth_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ferrous Collective Shipyard (`station:earth_3`) | `water` | fixed | -16 | use_water |
| Estates Naval Yards (`station:earth_5`) | `estates_assembly` | orders | 2 | assemble_estates_whisper, assemble_estates_rapier, assemble_estates_bastion |
| Estates Naval Yards (`station:earth_5`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Estates Naval Yards (`station:earth_5`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Estates Naval Yards (`station:earth_5`) | `use_moss` | adaptive | -0.32 | use_moss |
| Estates Naval Yards (`station:earth_5`) | `water` | fixed | -16 | use_water |
| Sinai Deep (`station:enceladus_1`) | `alkali_works` | adaptive | 24 | pump_alkalines |
| Sinai Deep (`station:enceladus_1`) | `ice_wells` | adaptive | 600 | cut_ice |
| Sinai Deep (`station:enceladus_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Sinai Deep (`station:enceladus_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Sinai Deep (`station:enceladus_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Sinai Deep (`station:enceladus_1`) | `water` | fixed | -16 | use_water |
| Sinai Deep (`station:enceladus_1`) | `water_melter` | adaptive | 260 | melt_water |
| Sinai Deep (`station:enceladus_1`) | `water_wells` | adaptive | 320 | pump_water |
| Rephidim (`station:enceladus_2`) | `composite_works` | profit | 10 | make_composites |
| Rephidim (`station:enceladus_2`) | `siloxane_works` | profit | 12 | make_siloxanes |
| Rephidim (`station:enceladus_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Rephidim (`station:enceladus_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Rephidim (`station:enceladus_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Rephidim (`station:enceladus_2`) | `water` | fixed | -16 | use_water |
| Conamara Station (`station:europa_1`) | `alkali_works` | adaptive | 36 | pump_alkalines |
| Conamara Station (`station:europa_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Conamara Station (`station:europa_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Conamara Station (`station:europa_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Conamara Station (`station:europa_1`) | `water` | fixed | -16 | use_water |
| Conamara Station (`station:europa_1`) | `water_wells` | adaptive | 450 | pump_water |
| Pwyll Station (`station:europa_2`) | `ice_wells` | adaptive | 600 | cut_ice |
| Pwyll Station (`station:europa_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Pwyll Station (`station:europa_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Pwyll Station (`station:europa_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Pwyll Station (`station:europa_2`) | `water` | fixed | -16 | use_water |
| Pwyll Station (`station:europa_2`) | `water_melter` | adaptive | 380 | melt_water |
| Europa Customs (`station:europa_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Europa Customs (`station:europa_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Europa Customs (`station:europa_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Europa Customs (`station:europa_3`) | `water` | fixed | -16 | use_water |
| Galileo Regio (`station:ganymede_1`) | `chemicals_fertilizer` | profit | 192 | make_fertilizer |
| Galileo Regio (`station:ganymede_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Galileo Regio (`station:ganymede_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Galileo Regio (`station:ganymede_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Galileo Regio (`station:ganymede_1`) | `water` | fixed | -16 | use_water |
| Uruk Station (`station:ganymede_2`) | `make_medical` | adaptive | 10 | make_medical |
| Uruk Station (`station:ganymede_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Uruk Station (`station:ganymede_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Uruk Station (`station:ganymede_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Uruk Station (`station:ganymede_2`) | `water` | fixed | -16 | use_water |
| Ganymede Customs (`station:ganymede_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ganymede Customs (`station:ganymede_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ganymede Customs (`station:ganymede_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ganymede Customs (`station:ganymede_3`) | `water` | fixed | -16 | use_water |
| Ganymede Canister Works (`station:ganymede_4`) | `press_canisters` | adaptive | 2000 | press_canisters |
| Ganymede Canister Works (`station:ganymede_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ganymede Canister Works (`station:ganymede_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ganymede Canister Works (`station:ganymede_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ganymede Canister Works (`station:ganymede_4`) | `water` | fixed | -16 | use_water |
| Ganymede Outfitting Works (`station:ganymede_5`) | `cargo_pod_works` | profit | 1 | make_hold_pod_s |
| Ganymede Outfitting Works (`station:ganymede_5`) | `climate_pod_works` | profit | 1 | make_climate_pod_s |
| Ganymede Outfitting Works (`station:ganymede_5`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ganymede Outfitting Works (`station:ganymede_5`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ganymede Outfitting Works (`station:ganymede_5`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ganymede Outfitting Works (`station:ganymede_5`) | `water` | fixed | -16 | use_water |
| Pele Works (`station:io_1`) | `acid_works` | fixed | 44 | produce_acids |
| Pele Works (`station:io_1`) | `ceramic_works` | profit | 10 | make_thermal_ceramics |
| Pele Works (`station:io_1`) | `coil_works` | profit | 5 | make_superconducting_coils |
| Pele Works (`station:io_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Pele Works (`station:io_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Pele Works (`station:io_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Pele Works (`station:io_1`) | `water` | fixed | -16 | use_water |
| Loki Laboratory (`station:io_2`) | `lasers_works` | profit | 2 | make_beam_s_base, make_beam_m_base, make_beam_l_base, make_pulse_s_base, make_pulse_m_base, make_pulse_l_base |
| Loki Laboratory (`station:io_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Loki Laboratory (`station:io_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Loki Laboratory (`station:io_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Loki Laboratory (`station:io_2`) | `water` | fixed | -16 | use_water |
| Io Customs (`station:io_3`) | `iron_works` | fixed | 240 | extract_iron_ore |
| Io Customs (`station:io_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Io Customs (`station:io_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Io Customs (`station:io_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Io Customs (`station:io_3`) | `water` | fixed | -16 | use_water |
| Olympus (`station:jupiter_1`) | `skim_ammonia` | adaptive | 90 | skim_ammonia |
| Olympus (`station:jupiter_1`) | `skim_deuterium` | adaptive | 4800 | skim_deuterium |
| Olympus (`station:jupiter_1`) | `skim_gases` | adaptive | 5 | skim_gases |
| Olympus (`station:jupiter_1`) | `skim_hydrogen` | adaptive | 20 | skim_hydrogen |
| Olympus (`station:jupiter_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Olympus (`station:jupiter_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Olympus (`station:jupiter_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Olympus (`station:jupiter_1`) | `water` | fixed | -16 | use_water |
| Kyrakos (`station:jupiter_2`) | `water` | fixed | -16 | use_water |
| Jovian Logistics (`station:jupiter_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Jovian Logistics (`station:jupiter_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Jovian Logistics (`station:jupiter_3`) | `use_medical` | adaptive | -4 | use_medical |
| Jovian Logistics (`station:jupiter_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Jovian Logistics (`station:jupiter_3`) | `water` | fixed | -16 | use_water |
| Thule Prime (`station:luna_1`) | `coil_works` | profit | 12 | make_superconducting_coils |
| Thule Prime (`station:luna_1`) | `electronics` | profit | 18 | make_electronics |
| Thule Prime (`station:luna_1`) | `silicon_refinery` | fixed | 88 | refine_silicon |
| Thule Prime (`station:luna_1`) | `titanium_mine` | fixed | 30 | extract_titanium_ore |
| Thule Prime (`station:luna_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Thule Prime (`station:luna_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Thule Prime (`station:luna_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Thule Prime (`station:luna_1`) | `water` | fixed | -16 | use_water |
| The Apollo Heritage Foundation (`station:luna_2`) | `composite_works` | profit | 14 | make_composites |
| The Apollo Heritage Foundation (`station:luna_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| The Apollo Heritage Foundation (`station:luna_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| The Apollo Heritage Foundation (`station:luna_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| The Apollo Heritage Foundation (`station:luna_2`) | `water` | fixed | -16 | use_water |
| Tranquility Commons (`station:luna_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Tranquility Commons (`station:luna_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Tranquility Commons (`station:luna_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Tranquility Commons (`station:luna_3`) | `water` | fixed | -16 | use_water |
| Kepler Avionics Works (`station:luna_4`) | `guidance_works` | profit | 1 | make_guidance_computer |
| Kepler Avionics Works (`station:luna_4`) | `uplink_works` | profit | 1 | make_drone_uplink |
| Kepler Avionics Works (`station:luna_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Kepler Avionics Works (`station:luna_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Kepler Avionics Works (`station:luna_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Kepler Avionics Works (`station:luna_4`) | `water` | fixed | -16 | use_water |
| Red Furnace Shipyard (`station:mars_1`) | `redfu_assembly` | orders | 2 | assemble_redfu_crane, assemble_redfu_pelican, assemble_redfu_gila |
| Red Furnace Shipyard (`station:mars_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Red Furnace Shipyard (`station:mars_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Red Furnace Shipyard (`station:mars_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Red Furnace Shipyard (`station:mars_1`) | `water` | fixed | -16 | use_water |
| Zhongke Intelligent Manufacturing (`station:mars_2`) | `intaki_assembly` | orders | 2 | assemble_intaki_wisp, assemble_intaki_praetor, assemble_intaki_archangel |
| Zhongke Intelligent Manufacturing (`station:mars_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Zhongke Intelligent Manufacturing (`station:mars_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Zhongke Intelligent Manufacturing (`station:mars_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Zhongke Intelligent Manufacturing (`station:mars_2`) | `water` | fixed | -16 | use_water |
| Heaven-Ladder (`station:mars_3`) | `ammo_airburst` | profit | 24 | make_airburst_s, make_airburst_m |
| Heaven-Ladder (`station:mars_3`) | `ammo_patch` | profit | 24 | make_patch_kit, make_nanite_paste |
| Heaven-Ladder (`station:mars_3`) | `ammo_shells` | profit | 24 | make_shell_s, make_shell_m, make_shell_l |
| Heaven-Ladder (`station:mars_3`) | `ammo_shot` | profit | 24 | make_shot_s, make_shot_m, make_shot_l |
| Heaven-Ladder (`station:mars_3`) | `ammo_solid` | profit | 24 | make_rounds_s, make_rounds_m |
| Heaven-Ladder (`station:mars_3`) | `guns_works` | profit | 3 | make_gun_s_base, make_gun_m_base, make_gun_l_base, make_artillery_s_base, make_artillery_m_base, make_artillery_l_base |
| Heaven-Ladder (`station:mars_3`) | `press_canisters` | adaptive | 10000 | press_canisters |
| Heaven-Ladder (`station:mars_3`) | `roll_steel` | adaptive | 480 | roll_steel |
| Heaven-Ladder (`station:mars_3`) | `shipworks` | fixed | 7 | assemble_hull_frames |
| Heaven-Ladder (`station:mars_3`) | `titanium_refinery` | profit | 34 | refine_titanium |
| Heaven-Ladder (`station:mars_3`) | `titanium_shipworks` | fixed | 3 | assemble_titanium_frames |
| Heaven-Ladder (`station:mars_3`) | `water` | fixed | -16 | use_water |
| Zhuhai Logistics (`station:mars_4`) | `actuator_works` | profit | 12 | make_actuators |
| Zhuhai Logistics (`station:mars_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Zhuhai Logistics (`station:mars_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Zhuhai Logistics (`station:mars_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Zhuhai Logistics (`station:mars_4`) | `water` | fixed | -16 | use_water |
| Hakka Tulou Habitat (`station:mars_5`) | `use_amphetamines` | adaptive | -24 | use_amphetamines |
| Hakka Tulou Habitat (`station:mars_5`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Hakka Tulou Habitat (`station:mars_5`) | `use_moss` | adaptive | -6 | use_moss |
| Hakka Tulou Habitat (`station:mars_5`) | `water` | fixed | -16 | use_water |
| Terminator Station (`station:mercury_1`) | `actuator_works` | profit | 7 | make_actuators |
| Terminator Station (`station:mercury_1`) | `roll_steel` | adaptive | 288 | roll_steel |
| Terminator Station (`station:mercury_1`) | `shipworks` | fixed | 2 | assemble_hull_frames |
| Terminator Station (`station:mercury_1`) | `titanium_mine` | fixed | 45 | extract_titanium_ore |
| Terminator Station (`station:mercury_1`) | `titanium_refinery` | profit | 40 | refine_titanium |
| Terminator Station (`station:mercury_1`) | `titanium_shipworks` | fixed | 4 | assemble_titanium_frames |
| Terminator Station (`station:mercury_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Terminator Station (`station:mercury_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Terminator Station (`station:mercury_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Terminator Station (`station:mercury_1`) | `water` | fixed | -16 | use_water |
| Haephestus Logistics (`station:mercury_2`) | `ceramic_works` | profit | 6 | make_thermal_ceramics |
| Haephestus Logistics (`station:mercury_2`) | `silicon_refinery` | fixed | 53 | refine_silicon |
| Haephestus Logistics (`station:mercury_2`) | `siloxane_works` | profit | 7 | make_siloxanes |
| Haephestus Logistics (`station:mercury_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Haephestus Logistics (`station:mercury_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Haephestus Logistics (`station:mercury_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Haephestus Logistics (`station:mercury_2`) | `water` | fixed | -16 | use_water |
| Brute Industries Shipyard (`station:mercury_3`) | `brute_assembly` | orders | 2 | assemble_brute_anvil, assemble_brute_nautilus |
| Brute Industries Shipyard (`station:mercury_3`) | `engines_works` | profit | 2 | make_flit_engine, make_mule_engine, make_cinder_drive |
| Brute Industries Shipyard (`station:mercury_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Brute Industries Shipyard (`station:mercury_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Brute Industries Shipyard (`station:mercury_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Brute Industries Shipyard (`station:mercury_3`) | `water` | fixed | -16 | use_water |
| Ashgrove Drone Foundry (`station:mercury_4`) | `bays_works` | profit | 2 | make_drone_s_base, make_drone_m_base, make_drone_l_base |
| Ashgrove Drone Foundry (`station:mercury_4`) | `drones` | profit | 8 | make_drone_s, make_drone_m, make_drone_l |
| Ashgrove Drone Foundry (`station:mercury_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ashgrove Drone Foundry (`station:mercury_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ashgrove Drone Foundry (`station:mercury_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ashgrove Drone Foundry (`station:mercury_4`) | `utility_works` | profit | 2 | make_nav_computer, make_fire_computer, make_scanner, make_tug_beam, make_flare_pod, make_armor_repairer |
| Ashgrove Drone Foundry (`station:mercury_4`) | `water` | fixed | -16 | use_water |
| Daybreak Commons (`station:mercury_5`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Daybreak Commons (`station:mercury_5`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Daybreak Commons (`station:mercury_5`) | `use_moss` | adaptive | -0.32 | use_moss |
| Daybreak Commons (`station:mercury_5`) | `water` | fixed | -16 | use_water |
| The Star-Breaking Mine (`station:phobos_1`) | `titanium_mine` | fixed | 30 | extract_titanium_ore |
| The Star-Breaking Mine (`station:phobos_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| The Star-Breaking Mine (`station:phobos_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| The Star-Breaking Mine (`station:phobos_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| The Star-Breaking Mine (`station:phobos_1`) | `water` | fixed | -16 | use_water |
| Milliways Freeport (`station:pluto_1`) | `water` | fixed | -16 | use_water |
| Quarry Ore Depot (`station:quarry_1`) | `metal_extraction` | fixed | 24 | extract_heavy_metals |
| Quarry Ore Depot (`station:quarry_1`) | `roll_steel` | adaptive | 120 | roll_steel |
| Quarry Ore Depot (`station:quarry_1`) | `shipworks` | fixed | 3 | assemble_hull_frames |
| Quarry Ore Depot (`station:quarry_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Quarry Ore Depot (`station:quarry_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Quarry Ore Depot (`station:quarry_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Quarry Ore Depot (`station:quarry_1`) | `water` | fixed | -16 | use_water |
| Providence (`station:ring_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Providence (`station:ring_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Providence (`station:ring_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Providence (`station:ring_1`) | `water` | fixed | -16 | use_water |
| Lumen Fabrication (`station:ring_2`) | `coil_works` | profit | 7 | make_superconducting_coils |
| Lumen Fabrication (`station:ring_2`) | `electronics` | profit | 12 | make_electronics |
| Lumen Fabrication (`station:ring_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Lumen Fabrication (`station:ring_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Lumen Fabrication (`station:ring_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Lumen Fabrication (`station:ring_2`) | `water` | fixed | -16 | use_water |
| Zebulun's Bounty (`station:saturn_1`) | `farm` | adaptive | 240 | grow_food |
| Zebulun's Bounty (`station:saturn_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Zebulun's Bounty (`station:saturn_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Zebulun's Bounty (`station:saturn_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Zebulun's Bounty (`station:saturn_1`) | `water` | fixed | -16 | use_water |
| Shiloh (`station:saturn_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Shiloh (`station:saturn_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Shiloh (`station:saturn_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Shiloh (`station:saturn_2`) | `water` | fixed | -16 | use_water |
| Saturn Logistics (`station:saturn_3`) | `skim_hydrogen` | adaptive | 20 | skim_hydrogen |
| Saturn Logistics (`station:saturn_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Saturn Logistics (`station:saturn_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Saturn Logistics (`station:saturn_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Saturn Logistics (`station:saturn_3`) | `water` | fixed | -16 | use_water |
| Diwan Military Yards (`station:saturn_4`) | `diwan_assembly` | orders | 2 | assemble_diwan_cherubim, assemble_diwan_seraph |
| Diwan Military Yards (`station:saturn_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Diwan Military Yards (`station:saturn_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Diwan Military Yards (`station:saturn_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Diwan Military Yards (`station:saturn_4`) | `water` | fixed | -16 | use_water |
| Ezion-Geber (`station:saturn_5`) | `composite_shipworks` | fixed | 4 | assemble_composite_frames |
| Ezion-Geber (`station:saturn_5`) | `titanium_shipworks` | fixed | 1 | assemble_titanium_frames |
| Ezion-Geber (`station:saturn_5`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Ezion-Geber (`station:saturn_5`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Ezion-Geber (`station:saturn_5`) | `use_moss` | adaptive | -0.32 | use_moss |
| Ezion-Geber (`station:saturn_5`) | `water` | fixed | -16 | use_water |
| Slag Harbor (`station:shoals_1`) | `plastic_works` | profit | 16 | make_plastics |
| Slag Harbor (`station:shoals_1`) | `press_canisters` | adaptive | 800 | press_canisters |
| Slag Harbor (`station:shoals_1`) | `roll_steel` | adaptive | 120 | roll_steel |
| Slag Harbor (`station:shoals_1`) | `water` | fixed | -16 | use_water |
| Slag Harbor (`station:shoals_1`) | `water_melter` | adaptive | 300 | melt_water |
| Cinder Works (`station:shoals_2`) | `ammo_airburst` | profit | 12 | make_airburst_s, make_airburst_m |
| Cinder Works (`station:shoals_2`) | `ammo_patch` | profit | 12 | make_patch_kit, make_nanite_paste |
| Cinder Works (`station:shoals_2`) | `ammo_shells` | profit | 12 | make_shell_s, make_shell_m, make_shell_l |
| Cinder Works (`station:shoals_2`) | `ammo_shot` | profit | 12 | make_shot_s, make_shot_m, make_shot_l |
| Cinder Works (`station:shoals_2`) | `ammo_solid` | profit | 12 | make_rounds_s, make_rounds_m |
| Cinder Works (`station:shoals_2`) | `chemicals_explosives` | profit | 64 | make_explosives |
| Cinder Works (`station:shoals_2`) | `drug_lab` | profit | 36 | make_amphetamines, make_fentanyl |
| Cinder Works (`station:shoals_2`) | `water` | fixed | -16 | use_water |
| Shoals Freeport (`station:shoals_3`) | `water` | fixed | -16 | use_water |
| Ephraim's Bounty (`station:titan_1`) | `extract_hydrocarbons` | adaptive | 25 | extract_hydrocarbons |
| Ephraim's Bounty (`station:titan_1`) | `farm` | adaptive | 960 | grow_food |
| Ephraim's Bounty (`station:titan_1`) | `produce_nitrates` | adaptive | 120 | produce_nitrates |
| Ephraim's Bounty (`station:titan_1`) | `use_amphetamines` | adaptive | -1.28 | use_amphetamines |
| Ephraim's Bounty (`station:titan_1`) | `use_fentanyl` | adaptive | -1.28 | use_fentanyl |
| Ephraim's Bounty (`station:titan_1`) | `use_medical` | adaptive | -4 | use_medical |
| Ephraim's Bounty (`station:titan_1`) | `use_moss` | adaptive | -0.64 | use_moss |
| Ephraim's Bounty (`station:titan_1`) | `water` | fixed | -16 | use_water |
| Abaddon (`station:titan_2`) | `chemicals_explosives` | profit | 320 | make_explosives |
| Abaddon (`station:titan_2`) | `chemicals_fertilizer` | profit | 320 | make_fertilizer |
| Abaddon (`station:titan_2`) | `plastic_works` | profit | 40 | make_plastics |
| Abaddon (`station:titan_2`) | `pyrotechnics` | profit | 24 | make_flare |
| Abaddon (`station:titan_2`) | `reactors_works` | profit | 1 | make_ember_reactor, make_kiln_reactor, make_forge_reactor |
| Abaddon (`station:titan_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Abaddon (`station:titan_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Abaddon (`station:titan_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| Abaddon (`station:titan_2`) | `water` | fixed | -16 | use_water |
| Gilgal Arsenal (`station:titan_3`) | `guided_missiles` | profit | 48 | make_missile_s, make_missile_m, make_missile_l |
| Gilgal Arsenal (`station:titan_3`) | `guided_torpedoes` | profit | 48 | make_torp_s, make_torp_m, make_torp_l |
| Gilgal Arsenal (`station:titan_3`) | `launchers_works` | profit | 2 | make_missile_s_base, make_missile_m_base, make_missile_l_base |
| Gilgal Arsenal (`station:titan_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Gilgal Arsenal (`station:titan_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Gilgal Arsenal (`station:titan_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Gilgal Arsenal (`station:titan_3`) | `water` | fixed | -16 | use_water |
| UAE-9 (`station:titania_1`) | `chemicals_explosives` | profit | 64 | make_explosives |
| UAE-9 (`station:titania_1`) | `chemicals_fertilizer` | profit | 128 | make_fertilizer |
| UAE-9 (`station:titania_1`) | `ice_wells` | adaptive | 600 | cut_ice |
| UAE-9 (`station:titania_1`) | `process_nitrates` | adaptive | 28 | process_nitrates |
| UAE-9 (`station:titania_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| UAE-9 (`station:titania_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| UAE-9 (`station:titania_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| UAE-9 (`station:titania_1`) | `water` | fixed | -16 | use_water |
| Neptune's Bounty (`station:triton_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Neptune's Bounty (`station:triton_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Neptune's Bounty (`station:triton_1`) | `use_moss` | adaptive | -4 | use_moss |
| Neptune's Bounty (`station:triton_1`) | `water` | fixed | -16 | use_water |
| Triton Logistics (`station:triton_3`) | `composite_shipworks` | fixed | 2 | assemble_composite_frames |
| Triton Logistics (`station:triton_3`) | `composite_works` | profit | 6 | make_composites |
| Triton Logistics (`station:triton_3`) | `extract_hydrocarbons` | adaptive | 10 | extract_hydrocarbons |
| Triton Logistics (`station:triton_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Triton Logistics (`station:triton_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Triton Logistics (`station:triton_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Triton Logistics (`station:triton_3`) | `water` | fixed | -16 | use_water |
| UAE-4 (`station:uranus_1`) | `skim_ammonia` | adaptive | 21 | skim_ammonia |
| UAE-4 (`station:uranus_1`) | `skim_deuterium` | adaptive | 4800 | skim_deuterium |
| UAE-4 (`station:uranus_1`) | `skim_gases` | adaptive | 8 | skim_gases |
| UAE-4 (`station:uranus_1`) | `skim_hydrogen` | adaptive | 200 | skim_hydrogen |
| UAE-4 (`station:uranus_1`) | `skim_methane` | adaptive | 15 | skim_methane |
| UAE-4 (`station:uranus_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| UAE-4 (`station:uranus_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| UAE-4 (`station:uranus_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| UAE-4 (`station:uranus_1`) | `water` | fixed | -16 | use_water |
| UAE-7 (`station:uranus_2`) | `engines_works` | profit | 1 | make_flit_engine, make_mule_engine, make_cinder_drive |
| UAE-7 (`station:uranus_2`) | `hydrogen_plastic_works` | profit | 24 | make_plastics_hydrogen |
| UAE-7 (`station:uranus_2`) | `skim_ammonia` | adaptive | 21 | skim_ammonia |
| UAE-7 (`station:uranus_2`) | `skim_gases` | adaptive | 3 | skim_gases |
| UAE-7 (`station:uranus_2`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| UAE-7 (`station:uranus_2`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| UAE-7 (`station:uranus_2`) | `use_moss` | adaptive | -0.32 | use_moss |
| UAE-7 (`station:uranus_2`) | `water` | fixed | -16 | use_water |
| Uranian Logistics (`station:uranus_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Uranian Logistics (`station:uranus_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Uranian Logistics (`station:uranus_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Uranian Logistics (`station:uranus_3`) | `water` | fixed | -16 | use_water |
| Hub Station (`station:venus_1`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Hub Station (`station:venus_1`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Hub Station (`station:venus_1`) | `use_moss` | adaptive | -0.32 | use_moss |
| Hub Station (`station:venus_1`) | `water` | fixed | -16 | use_water |
| Cloudline Station (`station:venus_2`) | `burn_hydrogen` | adaptive | -120 | burn_hydrogen |
| Cloudline Station (`station:venus_2`) | `farm` | adaptive | 640 | grow_food |
| Cloudline Station (`station:venus_2`) | `terraform_water` | adaptive | -480 | terraform_water |
| Cloudline Station (`station:venus_2`) | `use_amphetamines` | adaptive | -1.28 | use_amphetamines |
| Cloudline Station (`station:venus_2`) | `use_fentanyl` | adaptive | -1.28 | use_fentanyl |
| Cloudline Station (`station:venus_2`) | `use_moss` | adaptive | -0.64 | use_moss |
| Cloudline Station (`station:venus_2`) | `water` | fixed | -16 | use_water |
| Angelmaschinenwerft Atelier (`station:venus_3`) | `amw_assembly` | orders | 2 | assemble_amw_sprint, assemble_amw_sprint_fat, assemble_amw_wayfarer, assemble_amw_wayfarer_fat |
| Angelmaschinenwerft Atelier (`station:venus_3`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Angelmaschinenwerft Atelier (`station:venus_3`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Angelmaschinenwerft Atelier (`station:venus_3`) | `use_moss` | adaptive | -0.32 | use_moss |
| Angelmaschinenwerft Atelier (`station:venus_3`) | `water` | fixed | -16 | use_water |
| Venus Logistics (`station:venus_4`) | `acid_works` | fixed | 44 | produce_acids |
| Venus Logistics (`station:venus_4`) | `use_amphetamines` | adaptive | -0.64 | use_amphetamines |
| Venus Logistics (`station:venus_4`) | `use_fentanyl` | adaptive | -0.64 | use_fentanyl |
| Venus Logistics (`station:venus_4`) | `use_moss` | adaptive | -0.32 | use_moss |
| Venus Logistics (`station:venus_4`) | `water` | fixed | -16 | use_water |

Negative capacity entries are consumption, not manufacturing output. Food is also consumed separately at every inhabited station; repairs, rearming and fuel sales are event-driven consumers.

Finished ships include the dealership-selected trim, paint and fitted modules. Modules are not yet separately consumed by ship assembly. Opening dealer inventory is seeded world stock; subsequent manufactured ships require recipe inputs and processing time. Output requires a real free bay or berth within the sales-lot limit. Dealers cannot occupy the bottom quarter of the hangar or the two largest exterior berths, which remain available to guests. Blocked output consumes no frames and banks no replacement work.

