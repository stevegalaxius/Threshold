# Drug crises

Code: `src/crisis.lua` (the crisis model, with a full description at the top),
`src/crisis_quests.lua` (supply jobs), `src/contraband.lua` (police heat).
Tuning: the `crisis*`, `mossBoom*` and `lounge*` values in `src/tuning.lua`.

Every crewed market station takes the cartel's drugs (`W.defaults.drugUse` in
`src/world_layout.lua`). Each drug's use answers a different question about the station:

| Drug | Driven by | Effect |
|---|---|---|
| Amphetamines | Production pressure: more NPC ships docked than `crisisBusyDocked`, on average | Crisis |
| Fentanyl | Food shortage: food output down, or under `crisisFoodHours` of food | Crisis |
| Cannabinoid moss | Safe skies: no wildcats in the system | A boom, not a crisis. Wildcats nearby damp it |

A condition has to hold for some hours before a crisis starts, and stay gone for
some hours before it ends. Intensity eases in and out; nothing ratchets, and a
station recovers completely.

While a station is in crisis it:

- burns more of the drug, so its stock runs down, it posts freight orders and its price climbs;
- keeps less of everything else except food and food inputs, so its freight board goes quiet;
- may post a **drug crisis** delivery job at a premium that grows with intensity;
- if its power outlaws the drug, gets harder police sweeps. A delivery there is a smuggling run, off the books for standing.

A moss boom doesn't make the station ask for moss. A moss grower posts a
**moss run** instead: load its moss there and run it to the booming station
(a smuggling run where moss is outlawed). The boom also makes the news, and frees the system's patrols to sweep for smugglers. It ends when wildcats return.

Not built from the original design: police raid events on a station with heavy
drug use (backlog B-019).
