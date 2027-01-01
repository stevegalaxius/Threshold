-- One area's tests: love . --test <area> (love . --test list names them).
-- Each entry runs the same test files the whole suite runs, on a fresh
-- game, so a small change can be checked in seconds. The whole suite
-- (love . --test) still runs once before a merge. The checks written inline
-- in tests/fast.lua (content, boot, save/load, economy, satellites, jobs and
-- the rest) share one world, so they only run with the whole suite.
local function fresh() local g=require('src.game').new();g.autosaveOff=true;return g end
local function call(name,key,arg) return function(game)
 local m=require(name)
 local f=key and m[key] or m
 if arg=='game' then f(game) elseif arg=='fresh' then f(fresh()) else f() end
end end
local A={
 docking={call('tests.docking'),call('tests.dock_routes','lanes'),call('tests.dock_traffic'),call('tests.delivery_parking'),call('tests.station_slots')},
 nav={call('tests.space_nav'),call('tests.nav_local'),call('tests.local_map'),call('tests.float_origin'),call('tests.open_edge'),call('tests.lost_base',nil,'fresh')},
 maps={call('tests.merged_space'),call('tests.moon_frames',nil,'fresh'),call('tests.float_origin')},
 traffic={call('tests.space_traffic'),call('tests.trip_twin'),call('tests.encounter_handoff')},
 cyclers={call('tests.cyclers'),call('tests.space_traffic')},
 whale={call('tests.whale','quick')},
 deadspace={call('tests.deadspace')},
 freight={call('tests.freight_recovery'),call('tests.loaded_freight'),call('tests.cargo_tags'),call('tests.player_contract_loss'),call('tests.tractor_flow')},
 factions={call('tests.faction_travel'),call('tests.faction_combat'),call('tests.aggression'),call('tests.notables')},
 economy={call('tests.station_markets'),call('tests.pricing'),call('tests.retool'),call('tests.facility_prune'),call('tests.npc_base_orders')},
 salvage={call('tests.wreck_haul',nil,'game')},
 outposts={call('tests.outposts'),call('tests.station_acts')},
 captains={call('tests.comms',nil,'fresh'),call('tests.hail'),call('tests.hires')},
 screens={call('tests.screens','quick','fresh')},
 ui={call('tests.windows',nil,'fresh'),call('tests.icon_model',nil,'game'),call('tests.hotbar')},
 sound={call('tests.sound')},
 editor={call('tests.editor_content',nil,'fresh'),call('tests.content_refs')},
 crashnet={call('tests.crash_net',nil,'fresh'),call('tests.container_life',nil,'fresh')},
}
return A
