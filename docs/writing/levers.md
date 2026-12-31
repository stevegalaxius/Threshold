# Levers: what a quest can read and pull

A quest is grounded when every step is carried by something on this list.
**Built** means the code exists today; **missing** names the backlog item that
would add it. When a missing lever ships, update this file, and every card
waiting on it becomes buildable.

Keep this list about what the player experiences, with a pointer to the code;
the system docs hold the detail.

## Triggers: what can make a quest appear

| Lever | Status | Where |
|---|---|---|
| A station short of a good (freight and buy orders on the shared board) | built | `src/economy.lua`, `src/buy_orders.lua` |
| A drug crisis at a station | built | `src/crisis.lua`, `src/crisis_quests.lua`, [drug-crises.md](../world/drug-crises.md) |
| A ship in distress (rescue) | built | `src/quests.lua` (`rescue`) |
| A satellite or site needing work; ore contracts | built | `src/sat_quests.lua`, `src/quest_sites.lua`, `src/ore_quests.lua` |
| A wreck to salvage or haul | built | `src/salvager.lua`, `src/wreck_haul.lua` |
| A notable travelling (VIP run), a summit at Providence, a missed summit (`notable_missed_summit`) | built | `src/notables.lua`, [notables.md](../world/notables.md) |
| A notable dead or captured (faction lines and the ending only: `N.kill`, `N.capture`) | built | `src/worldstate.lua` |
| A world-state flag set by an earlier quest (`WS.set`, `WS.flag`) | built | `src/worldstate.lua` |
| Standing with a faction or outlet passing a threshold | built (reading it); no quest uses it as a gate yet | `src/reputation.lua`, `src/news.lua` |
| A news story being live (`q.news`: the offer is withdrawn when the condition goes false) | built | `src/quests.lua`, `src/news.lua` |
| A cycler arriving or departing | built (the timetable); not yet a quest trigger | `src/cyclers.lua` |
| The director steering events toward a quiet player | missing: B-004, B-005 | |
| Rumours heard in a bar while docked | missing: B-027 | |

## Verbs: what the player does

| Lever | Status | Where |
|---|---|---|
| Haul goods (freight board, contracts) | built | `src/transport.lua`, [player-contracts.md](../player/player-contracts.md) |
| Deliver to a quest (credit and stock levers) | built | `src/quests.lua` |
| Carry passengers, including a VIP | built | `src/passengers.lua`, notables |
| Rough up a VIP: switch on the airlock or a hand-over for one notable (`N.roughUp`); they come back at a cost in standing | built | [notables.md](../world/notables.md#endings) |
| Rescue a crew | built | `src/quests.lua` |
| Mine, prospect, deliver ore | built | `src/mining.lua`, `src/ore_quests.lua` |
| Salvage, clamp and haul a whole wreck | built | `src/salvager.lua`, `src/wreck_haul.lua` |
| Smuggle contraband past scanners | built | `src/contraband.lua` |
| Fight: kill a ship, raid | built as play; the Jobs tab's Bounties pane posts pirate, wildcat and wreck bounties (`src/bounty_quests.lua`); escort and patrol contracts are not built | `src/combat.lua` |
| Hail a captain, recruit a hire | built | `src/npc_chat.lua`, `src/hires.lua`, [captains.md](../npc/captains.md) |
| Talk to a quest giver (a dialogue node that offers or advances a quest) | missing: B-068 (`Comms.extend` exists as the hook) | `src/comms.lua` |
| Buy a share of a station | built (stakes, 49% cap) | `src/stakes.lua` |
| Win or buy a whole station | missing: B-066 | |
| Research assignments for the labs | missing: B-091 | |
| Choose between options inside a quest (sign or refuse, pick a side) | missing: no quest record has branches yet; needed by B-070 | `src/quests.lua` |
| Gather evidence (an item or log that proves who did what) | missing: needed by B-070 | |

## Consequences: what a quest can change

| Lever | Status | Where |
|---|---|---|
| Credits, station stock | built | `src/quests.lua` |
| Faction standing, heat per node | built | `src/reputation.lua` |
| An outlet's standing with the player, and what it prints about them | built | `src/news.lua` |
| A news story, a price shock (`News.shock`, quest-only) | built | `src/news.lua` (`q.onDone`, `q.onFailed`) |
| Lasting world-state effects: output, prices, patrols, inspections at a faction or station | built | `src/worldstate.lua` (`WS.apply`), [world-state.md](../world/world-state.md) |
| A notable's death or capture and its authored fallout | built | `data/notables.lua` |
| A station changing owner (`Rep.setOwner`) | built; nothing calls it yet | `src/reputation.lua` |
| Two factions' stance changing (`Rep.setStance`) | built | `src/reputation.lua` |
| A captain remembering what you did | built in part: B-074 for more kinds | `src/npc_history.lua` |
| Berth rent, arrears and impound | built, the same everywhere; per faction is B-034 | `src/berth_rent.lua` |
| A mechanic only one faction has | missing: B-050 | |
| Debt bondage to the Brand | missing: B-049 | |
| Police raids on a station | missing: B-019 | |
