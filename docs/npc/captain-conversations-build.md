# Captain conversations: what the game can support

An audit of [captain-conversations.md](captain-conversations.md) against the code, and
what each part would take. Nothing here is built, and the design is a prototype set aside for
later. The findings about the game are the useful part. The proposals (port talk, the build order)
were never agreed.

**The short version.** The game already knows where every captain has been, where it's going
and what it carries, online and offline. What it lacks is a memory of what a place was like
when they left it. And a passing captain has rarely been to the one station your job names, so
that question has to change.

## How often could a captain answer?

Measured in three fresh worlds run offline for 1.2 game hours, sampled over the last half
hour, against real freight orders loading in the system the captain was in. Rough numbers: a young
world, and no player in it. The script is in the project folder
(`notes/dialog/audit-probe.lua`), not in `tools/probes/`.

| Question | Share that could answer yes |
|---|---|
| Any last stop on record | 100% of civilians |
| Last stop was in the system you're both in | 97% |
| Been to your job's exact station, in their last three stops | 3% |
| ...when the job is in the same system | 16% |
| ...or anywhere in that planet's system, when it's a different one | 3% |
| Know something under an hour old about that exact station, with **port talk** (below) | 17% |
| Heading for a station at that moment | 38% |
| Own any goods they could sell you | 10% |

**Who you meet:** 38% of the ships out in space are police. Of the civilians, 61% are mining, 16%
quarrying and 20% hauling freight. The prototype is written as if they were all haulers.

**What there is to report:** 79% of stations are short of something for over ten minutes. Lines
of three or more ships are at 2%, full stations under 1%. Across the whole game there are 1 to 6
robberies and about 10 ships lost an hour.

## Where they've been and where they're going

| Need | What exists | What to build |
|---|---|---|
| Last stop | `H.observe` (`src/simulation_history.lua`) sees every dock and undock, live or offline, and writes the station and time to `r.log` | `r.stops`: the last three stations with the time they left. `r.log` keeps five entries of any kind, so a fight or low fuel pushes stops out. Write it in the same place |
| Next stop | `r.route`, and `r.task.target` for its job | Nothing. Read the last node of the route. If it isn't a station, name the drill or the planet |
| "Coming out" or "on its way in" | An `undocked` entry at the station nearest you, or a route that ends there | A small helper that answers in, out or passing |
| Cargo | `r.ship.cargo`, and `r.task` for whose job it is | Nothing |

## What a place was like: port talk

Two small lists, both plain tables that save with the world:

- **`r.knows`:** up to eight things a captain knows, each `{station, kind, clock, vars, from}`.
- **A board for each station:** the same, and nothing older than an hour.

**When a captain undocks,** it takes note of what's really going on there (the table below).
**When it docks,** it leaves what it knows on the board and picks up the freshest of what others left.
That's one step at a dock or undock, the same live or offline, and it never runs per frame.
It carries `from`, so a captain can say who told them.

This is what lifts "Heard anything about Titan?" from 3% to 17% without inventing anything.

What a captain can report:

| News | Real source | Verdict |
|---|---|---|
| Short of a good, and its price | `Economy.shortageAge`, `Markets.price` | Ready. This will be most of the news |
| Line for a berth, or no room | `src/queue.lua` bookings, `DockRoom.occupancy` | Ready, but rare |
| Robbery | `src/robbery.lua`, `src/encounters.lua`. The pirate's record keeps where it was last seen (`r.wanted.seen`) | Add a history entry naming the victim and what was taken. Today only the pirate is recorded |
| Fight or ship lost nearby | `combat_ended`, `npc_died` in the history | Ready |
| Wreck to salvage | `u.alifeWrecks`, with cargo, place and expiry. The salvage board lists them too | Ready. Check it's still there when the player asks |
| Drug crisis | `src/crisis.lua` | Ready. Not in the prototype and should be |
| Wildcats | `src/sites.lua`, already a fact in `src/npc_chat.lua` | Ready |
| Being searched | Police search only the player. The odds rise in a drug crisis (`Crisis.heat`) | Say it only where the odds are raised |
| Summit | `u.notables.summit`, at Providence every three hours for 20 minutes | It's real, but it doesn't fill berths. Drop "you won't get a berth" |
| Behind on quota | Nothing | Drop |
| Ships taken over fees | Only a parked ship behind on berth rent (`src/berth_rent.lua`) | Drop |

## What the openers become

| Prototype | Change |
|---|---|
| "I've got a job at Mars. Have you been there lately?" | "Where are you coming from?" is the opener, because every captain has an answer, and it leads into what it was like. "I've got a job at Titan. Heard anything about it?" stays, answered first-hand or from port talk |
| "What's it like in there right now?" | Keep. The best-supported line there is |
| "Are you selling anything?" | Only 10% can say yes. Offer it when your scanner shows goods they own. Otherwise a hauler tells you where their load is going and what it's fetching |
| "Your hull's in a bad way" | Keep. `r.ship.armor` is real, but captains repair early, so it's rare |
| "I'm flying to Mars. Do you want to go together?" | Keep, for captains going there |
| "Where are you headed?" | Keep, and use it with a job as well |
| Nothing for miners | Add "How's the mining out here?": the ore they're on, whether the drill is crowded, where it sells. All of it is on their job already |

## What the replies do

| Reply | What exists | What to build | Size |
|---|---|---|---|
| Mark it on the map | `Chat.mark` points the nav strip at a place in this system | A mark on a point, and on places in another system | Small |
| Hire | `Chat.recruit`, `Squads.hire`, orders, pay | Nothing. Hiring drops their current job, so a captain with a load should finish it first, as the prototype says | Small |
| Pay for a tip or a patch | `u.credits`, `r.credits` | A new kind in `src/npc_history.lua`, and terms | Small |
| Warn them off a place | Jobs are ranked by risk before pay (`Access.jobRisk`, read by `Tasks.choose`) | `r.avoid[place] = until`, counted in `jobRisk`. It changes their **next** job, the same live and offline, and never drops cargo. Run a soak | Medium |
| Buy cargo | `Handover.give` ejects real goods from a hold. `ownedCargo` and trade loads say what's theirs | Take it off the owned count or the trade load, and pay `r.credits`. The buyer at the other end must not be left waiting | Medium |
| Fly together | Hires match your wing, and cross maps with you (`src/hires.lua`), but only once they've joined your squad and dropped their job | **You follow them:** they wait for you, then fly their own route with their own job, and you're allies until they dock. Riding the same cycler is the hard part | Large |

## Who's talking

| Piece | What exists | What to build |
|---|---|---|
| Voice | `r.origin` and sub-origin, saved, the same online and offline | The tables in `data/`. The rules sit in `Chat.say`, which every line already passes through |
| Talkative, and the eye | `P.independence` derives a saved trait from the record id | Two more the same way |
| Terms with you | `r.history` (six kinds), `Rep.attitude` | More kinds: traded, tipped, helped, warned, flew together. Terms are worked out from them |
| Police | `r.workProfile == 'local_police'` | Their own short menu: conditions and warnings |
| Company computers | Courier records already belong to a faction and have a company label ("Jove Logistics"), `src/alife.lua` | A flag on some of them, set from the record id, and names. Not hireable |
| "We" for a crew | Ships have crew fatigue, but no crew count | Only wording |
| Dying as a nuisance | The player wakes as a clone, and captains with money come back as clones too (B-118, `r.cloned`) | Lines to write: B-129 |
| Calling you first | `Comms.open` with the captain as speaker rings the player | When to do it, and a limit on how often |
| Your job | `PlayerContracts.active` and `destination`, `Quests.active` | A helper that lists the places and missing goods of every job you hold. Freight is loaded where you accept it, so "a job that needs food" only fits quest deliveries (`Q.deliveries`) |

## Build order, if it's built as designed

1. **Stops and port talk.** `r.stops`, `r.knows`, the station boards, and a robbery entry. No
   dialog yet. Add the measurements above as a probe, and check save size.
2. **The conversation.** Menu, topics, asides, voices, talkative, police and miner menus, terms.
   Conditions, hiring, tips and marks work from here on.
3. **Warnings.** `r.avoid`, with a soak before and after.
4. **Buying cargo.** With `love . --econhealth` before and after.
5. **Flying together.** Last, since it leans on cyclers.
6. **Captains calling you, company computers, quests as topics** (B-068, B-069). Any order.

Steps 1 and 2 are most of what the prototype feels like. Each step can ship alone, because a
reply isn't shown until the thing it does exists.
