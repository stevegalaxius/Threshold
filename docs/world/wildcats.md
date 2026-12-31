# Wildcat sites

Wildcat sites are the instanced sites (`data/sites.lua`, `src/sites.lua`) as they
appear in normal play. They open on their own, raid the planet they orbit, and
close once their crew is gone. The code is in `src/wildcats.lua`.

## Layout

Every wildcat site opens on an approach pocket: a few rocks, a return gate beside you as you
arrive (back to the planet), and the gate in. The gate in asks first: a popup
(`src/ui/gate_warning.lua`) shows the template's `warning` text and that there's no way back.
Past it, the crew's pockets have no way out until the whole crew is beaten: the deepest pocket's
return gate has `unlock = "site"`. Sites from before this layout (`Sites.LAYOUT`) are finished on
load and close once you're out of them.

## The cycle

1. **A site opens.** Sites are sized to the population: wildcat crews plus bounty hunters make up
   about `T.siteShare` (15%) of the living NPCs. On the first look (a new world, or a save with
   none) `Sites.tick` opens enough at once; after that it opens one every `T.siteSpawnEvery`
   (2 min, give or take 30%) while crews are short. A site is a `wild` template near a planet that
   has a cycler stop, police and a paying station (`Sites.homes`). The caps are
   `T.sitesPerPlanet` per planet and `T.sitesMax` in all. A site gets its own hideout map at a
   random spot out past the outermost moon in the planet's system space, made when it opens and
   gone when it closes ([open-space.md](open-space.md)): it's on no chart until found or bountied.
2. **Its crew is rolled once.** Each `enemies` piece gives `crew = { min, max }` wildcats. Each one
   is an A-Life record flying a hull rolled the way a pirate's is (`npc_ship_supply.seed`), with
   the raider combat profile. A crew never recruits from the NPC pool and never grows. Damage, ammo
   and cargo persist on each record.
3. **Wildcats raid.** A posted wildcat goes out every `T.wildcatSortieEvery` (15 min, give or
   take 40%). Each sortie picks its target at random from the planet and its
   moons, flies out of the hideout across the open space and runs the ordinary raider brain there: raid legs, robbery demands and fights. It never leaves its site empty, never goes out
   hurt, and stays in while the site is under attack or you're in it.
4. **They come home.** A wildcat heads back to its site when it has loot, when it's hurt, or after
   `T.wildcatSortieTime`. What it stole goes on the site's hoard (`inst.hoard`). At its post it
   patches its hull (`T.wildcatPatchRate`) and rearms.
5. **The hoard is fenced.** Once the hoard reaches `T.hoardFenceAt`, one wildcat carries it to the
   a dark station (any one it can reach, picked at random) and sells it there through the usual fencing, so it turns up as shadow-market
   stock. Wildcats are raiders, so Milliways and the other dark raiders leave them alone. They are
   never Milliways and never move Milliways standing.
6. **Hulls are cycled.** At the fence a wildcat runs the same docked refit as every NPC
   (`src/npc_refit.lua`): if it can afford a better ship on that station's used lot, it trades its
   own in. Wildcats and hunters are scored by the role they buy ships as (pirate, patrol).
7. **A bounty is posted.** The system's paying station (the one that pays the wreck bounty) counts
   what a site's wildcats rob or kill. After `T.bountyLosses` it posts a bounty, and one open contract
   to clear the hideout goes on the board (`W.openContract`, `site_bounty`): the same contract the
   deadspace complexes have ([deadspace.md](deadspace.md)), held by up to `T.hideoutCrews` crews at once.
   Winner takes all: the crew that lands the last kill (or, if that wasn't anyone on it, the one on it
   with the most kills) is paid `inst.pay`, `T.hideoutClearBase` plus `T.hideoutClearPerHead` per wildcat
   the site started with, split among its living members (`D.winner`, `D.settle` in `src/deadspace.lua`).
   Everyone else's contract ends with nothing. You take it as a Hideout job, listed first on the Jobs
   tab's Bounties pane (`src/complex_quests.lua`); your hires count as your crew, and it marks the
   hideout on your map. A save from before the contract gets one on load and loses its old hunter slots.
8. **Kills are paid.** Once a site has a bounty, each of its wildcats is worth `W.perHead` to
   whoever lands the last hit, wherever it dies. An NPC is paid into its credits. The player's pay
   goes on the same tab as the wreck bounty, collected on the Jobs tab at any station in that
   system. Each wildcat of a site under bounty is its own job on the Jobs tab's Bounties pane
   (`src/bounty_quests.lua`); taken, it marks the hideout on your map. The heads are paid whether or
   not you hold the hideout's contract, on top of it.
9. **Hunters go in.** Bounty hunters (template `hunter`, `T.huntersPerSystem` per owned system)
   sign the hideout's contract, fly out to the hideout's door (`W.door`: its holding position) and enter
   the site (`r.assault`). A hunter leading a crew (`src/squads.lua`) signs for all of it: its crewmates
   don't take a place on the contract, and follow it in from the door (`site_crew`, `W.joinAssault`).
   If the one who signed dies in there, a crewmate inside takes the contract over. Offline, `W.tick` rolls
   the fight pocket by pocket with the offline combat rule. A hunter that breaks pulls out and may
   not make it (`T.hunterBreakKill`). When you're in the pocket, both sides are live ships and fight
   there: you can warp in on them mid-fight and help, watch, or loot afterwards.
10. **The site closes.** When no crew is left at any post, the site is done and closes once you're
    out of it. If you killed the last of them, the hoard drops in containers in that pocket. If
    hunters did, what's left goes back to the station that posted the bounty. Wildcats still out
    raiding when their site closes scatter when they get back.

Killing a wildcat gives the usual +3 standing with the faction that owns its planet. The papers
covering that planet report bounties posted and sites cleared.

## Saves

Sites saved before wildcats (with garrisons topped up from the pool) close on load, and old
garrison records are removed.

## Checks

`love . --test` covers the crew roll, a raid and the trip home, the bounty, an offline hunter
fight, warping in mid-fight, save/load and a site opening on its own. `SOAK_FAST=1 love . --soak`
prints a `sites` line each hour.
