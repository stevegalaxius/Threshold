# Acceleration gates and deadspace (design, not built)

Agreed with the user on 26 and 27 Dec 2026; build it as backlog **B-120**, then **B-121**. Nothing here exists in the code yet. PR 283 and an earlier shelved draft ([deadspace-archive/](deadspace-archive/README.md)) guessed at this design and were dropped: follow this page, not them.

## Gates
- Fixed structures in planetary space. One to two per planet, hand-placed. Same spots in every world.
- Always shown on the system map (M) and the HUD.
- Their own look (not the planet-to-moon mass drivers), reusing the driver launch code underneath.
- No transit lane and no rock walls. The gate fires you (the existing breech, aim and shot in
  `src/transit_drivers.lua`), then a few seconds (`T.gateCoast`, about 4 to 6 s) of scripted flight
  through empty starfield: the driver sets your path and speed, but you keep rotation, so you can
  turn round for a reverse burn. Then you arrive coasting into the pocket with the arrival animation,
  and a burn you line up during the coast helps you brake. Exits work the same way back. Pocket maps must be big enough for the coast-in.
  NPCs simply hop on the same timing, online and offline.
- Flying up to a gate opens a list of destinations you know at that gate. None known: "no known destinations".

## Destinations (deadspace complexes)
- A complex is a chain of pockets on no map, reached only through its gate.
- Destinations are unlocked only by missions. Stations keep posting new missions, each pointing to a
  different complex at some gate.
- Not replayable: once cleared, a complex is gone for everyone.
- Locked in: once past the first pocket there is no way out until the crew is beaten. Then the exit
  gate puts you back beside the planet's gate.

## Who knows a coordinate
- The holder of the mission, plus the holder's NPC hires. Nobody else, and it can't be sold or traded.

## NPCs
- NPCs take the same missions from the same job board (rule 4) and run complexes with the same rules,
  online and offline (rule 2). Offline needs a twin: a crew's run resolves on the sim's own clock.
- A complex mission is an open contract: many crews (player and NPCs) can take the same one at once
  and each gets the coordinate. Whoever clears the complex first is paid; for everyone else it
  disappears and the mission ends. The job board today gives each offer one owner (`o.owner` in
  `src/tasks.lua`, made so two ships never haul the same cargo), so this needs a new multi-holder
  offer kind, with a cap on takers.
- Beating an NPC to it can annoy them: goodwill toward that captain (and maybe their faction) drops.
  Open: how much, and whether it can turn into a fight inside the complex.

## First content (placeholder)
- One gate per planet to start.
- One placeholder mission type: "survey these coordinates", posted by stations, unlocks a complex.
- One placeholder complex: three pockets, placeholder crews, cleared when all are beaten.
- Later: missions to deliver goods to a complex, by NPCs and the player.

## Decided for implementation (27 Dec)
- One to two gates per planet, at different spots in open space, clear of moons and stations.
- Cap of 3 crews per open contract (you plus your hires count as one).
- The contract is winner takes all. Per-ship bounties still pay whoever kills the ship.
- Unclaimed contract lasts `T.deepSiteLife` (1 h), then the complex closes.
- Pocket 1 has a return gate; going past it warns, then locks you in.
- Dying inside works as anywhere else; the complex stays open for other crews.
- A beaten NPC loses goodwill with you; past a threshold they may attack you.

## Left open on purpose
- Who posts complex missions and why. For now a placeholder poster: stations in a system with a gate.
  The real reasons plug in later.

## Build order
1. Gates on the map, the destination list, the shot and arrival, an empty pocket, the way home. One test.
2. Missions that unlock a destination, shared with hires.
3. The placeholder complex, the lock, clearing, and the exit.
4. NPCs taking the missions, online and offline, and the race.
5. Move wildcat hideout bounties onto open contracts too, replacing the `T.bountySlots` copies of
   `site_bounty` (docs/world/wildcats.md steps 7 to 9). Separate PR.
