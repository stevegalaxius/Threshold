# Ship manufacturers: design

What each ship maker is for in play. Individual hull designs are out of scope. Data of record: `data/manufacturers.lua`; generated table: [`docs/manufacturers.md`](../manufacturers.md).

Status: draft for review (January 2027).

## Goal

A maker should change how a hull plays and what it costs to own, not just its stats. Four things set makers apart:

1. **Bonuses.** Flat bonuses on every hull the maker builds (table below).
2. **Upkeep.** Repair cost and availability depend on how far you are from the maker's home space.
3. **Access.** Who sells the hull, to whom, and where.
4. **Role.** Each maker covers a clear slice of the market (class, price tier, job).

Each maker belongs to a faction and follows that faction's rules for trade and access. Makers are not factions.

## Current gaps

- Eight hull makers is too few; the aim is as many as the game can hold.
- Jove, Bowman, Black Hexagon and the Brand build no hulls.
- Red Furnace's line (errand boats, one freighter) doesn't match Zhuhai as the builder of the heaviest hulls.
- Providence Shipyard (Providence), Red Meridian Shipyard (Triton, Neptune) and UAE-5 (Uranus) are shipyards with no assembly hall.
- Briggs MFG and Nova Syndicate hulls have no maker entry.
- Nothing but stats distinguishes makers in play.

## Roster

Home is the station that builds the hulls. Tier sets defaults for price, reliability and resale (see "Growing the roster").

### The Estates

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Angelmaschinenwerft | Angelmaschinenwerft Atelier (Venus) | boutique | sport runabouts, yachts; titanium | buyers with Estates standing |
| Ferrous Collective | Ferrous Collective Shipyard (Earth) | big house | errand boats, freighters; steel | anyone |
| Brute Industries | Brute Industries Shipyard (Mercury) | big house | mining and industrial hulls; steel | anyone |
| Estates Military | Estates Naval Yards (Earth) | service | police and courier hulls; titanium | Estates fleet only |
| Kepler Avionics | Kepler Avionics Works (Luna, Earth) | modules | the utility line (computers, scanners, tug beams), renamed from Estates Military so it can sell openly | anyone |
| Apollo Heritage | The Apollo Heritage Foundation (Luna, Earth) | boutique | reissues of old hull designs at high prices | buyers with Estates standing |
| Cloudline Research | Cloudline Station (Venus) | boutique | medical and survey ships | anyone |

Four competing Estates hull yards is deliberate: each is a different House's interest. Estates hulls are cheapest to repair in Estates space, and Angelmaschinenwerft's cost much more abroad.

### Zhuhai

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Red Furnace | Red Furnace Shipyard (Mars) | big house | the heaviest steel hulls: ore haulers, barges, heavy freighters | anyone |
| Intaki | Zhongke Intelligent Manufacturing (Mars) | big house | fast titanium fighters and gunships for export | anyone |
| Tunyue Heavy Yard | Tunyue Chang (Deimos, Mars) | regional | mining barges and ore crushers | anyone |
| Mandate Defence Works | a Mars station, to pick | service | police and courier hulls | Zhuhai fleet only |

Red Furnace's line should move up to the heavy end (a barge, a heavy hauler), with the Crane kept as its small hull. Intaki hulls could fail more often under sustained stress, if we want a reliability mechanic.

### Ceres Concern

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| MACK | MACK Industrial Works (Ceres) | big house | modular steel trucks in three sizes, with carrier variants | anyone, Brand ports included |
| Ontonagon Reclamation | Ontonagon Campus (Ceres) | regional | salvage tugs, wreck haulers, repair tenders | anyone |
| Keystone Yard Incorporated | Keystone Yard Incorporated (Quarry, Providence) | regional | rock tugs and mining hulls | anyone |

MACK is the cheapest hull to keep: repairs near base price at every station with a market.

### The Diwan

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Diwan Military Yards | Ezion-Geber (Saturn) | service | composite frigates and destroyers | Diwan fleet only |
| Zebulun Tenders | Zebulun's Bounty (Saturn) | regional | civilian hulls | Diwan only; visible to the player, never for sale |

A Diwan hull in anyone else's hands draws Diwan recovery crews.

### Jove

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Kyrakos Yards | Kyrakos (Jupiter) | big house | gas tankers and tug tenders; also builds other makers' hulls under licence, a bit cheaper and a bit worse | anyone |
| Huygens Marine | Huygens Station (Ganymede, Jupiter) | big house | mid-market general hulls | anyone, on credit |
| Galilean Salvage Auctions | a Jovian station, to pick | used lot | impounded and written-off hulls of every maker, some with debts attached | anyone |

Huygens sells on credit: small deposit, payments per game hour, repossession if you fall behind. Loki Laboratories (Callisto, Jupiter) stays a laser maker only.

### Black Hexagon

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Red Meridian | Red Meridian Shipyard (Triton, Neptune) | tuner | tuned versions of other makers' work hulls; a few bespoke science ships; Black Hexagon's cold-storage freighters | anyone |

Red Meridian is a tuner, like Saleen or RUF. It takes haulers and work hulls (MACK, Ferrous, Brute, Red Furnace; never fighters or Intaki) and rebuilds them: composite parts, better drives, higher price, better resale.

**Import and upgrade mechanic:**
- Red Meridian buys donor hulls wherever they're cheap (dealers, the Jovian auction) and ships them to Triton. Those runs are freight and wreck-haul jobs on the shared board, open to NPCs and the player. A shortage of donors slows the yard.
- The player can bring their own hull: pay, leave it for some minutes, collect the tuned version. It keeps its original maker's name and bonuses. Each model can be tuned once; each model's upgrades are a data table, not code.
- Parts are cheapest at Triton.

### Bowman Atmospherics

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| UAE Utility | UAE-5 (Uranus) | big house | jack-of-all-trades industrial hulls in a few sizes, numbered not named (Model 4, Model 6, Model 8) | Bowman's own fleet first; surplus to anyone at fixed prices |

Each UAE hull has a modest hold, a drill mount, a tug point, room for passengers and a small gun: good enough at everything, best at nothing. Bowman's own hauling, mining and crew rotations fly them, so they are common in Uranus space. Bowman also builds engines at UAE-5.

### The Brand

| Maker | Home | Tier | Line | Sold to |
|---|---|---|---|---|
| Fuchs Works | Fuchs Slag Works (Tombstone) | big house | the Brand's own steel hulls: smuggling runners with shielded holds, raiders, armed escort freighters | Brand freeports only |
| Briggs MFG | Tombstone | regional | cheap fighters and missile boats (Dagger, Stiletto, existing) | Charterhouse (Tombstone) and other freeports |
| Spur Yard | The Spur (Tombstone space) | chop shop | stolen hulls refitted, serials removed ("Longhorn, Spur refit") | freeports |
| Rag and Bone | Rag and Bone (Uranus space) | chop shop | hulls built from scrap: cheap, tough, only repairable at chop shops | anyone |

Brand hulls draw hostile scans in Estates and Diwan space and are refused repairs there.

### Independents

| Maker | Home | Tier | Line |
|---|---|---|---|
| Providence Shipyard | Providence Shipyard (Providence) | dealer | sells every open maker's hulls side by side at a small markup, no standing gates; a small line of trainers and first ships |
| Nova Syndicate | to pick | modules | drones; a second drone source beside Ashgrove (see B-101) |
| Kit builders | to pick | kit | flat-pack hulls assembled at any hangar; cheap, slow to get flying |

## Maker bonuses

Every hull a maker builds carries the same flat bonuses. One or two per maker, 20 to 40 percent, no penalties; weaknesses come from base stats and upkeep.

| Maker | Bonuses |
|---|---|
| Angelmaschinenwerft | +30% engine thrust, +20% turn |
| Ferrous Collective | +30% hold |
| Brute Industries | +30% drill yield, +20% armour |
| Estates Military | +30% drone damage, +20% scanner range |
| Red Furnace | +30% armour, +20% artillery damage |
| Intaki | +30% engine thrust, +20% cannon fire rate |
| MACK | -30% repair cost, +20% hold |
| Diwan Military Yards | +30% missile damage |
| Kyrakos Yards | +30% tractor range and power |
| Huygens Marine | -40% laser power draw |
| Red Meridian (tuned) | the base maker's bonuses, plus +15% thrust and +15% armour |
| Red Meridian (science) | +50% scanner range |
| UAE Utility | +10% thrust, hold, armour and power |
| Fuchs Works | -40% chance a scan finds cargo, +20% cannon fire rate |
| Briggs MFG | +30% missile fire rate |

**Implementation.** Hulls already take multipliers in `bonuses` (`src/stats.lua`: thrust, turn, armour, hold, power, tractor, primary fire rate and damage, missile damage). Add a `bonuses` table per maker in `data/manufacturers.lua` and merge it into each hull at load, hull bonuses applying on top. New keys needed: fire rate and damage per weapon family (cannon, artillery, laser, missile, drone), power draw per family, drill yield, scanner range, repair cost, scan evasion. Show bonuses on the ship card and dealer lot. Offline fights and mining read the same fitted stats. Hold and drill bonuses move freight and ore, so run `love . --econhealth` before and after.

## Other mechanics

In rough order of value for effort.

1. **Home-space repairs.** Repair cost and time scale with distance from the maker's home; some makers are refused at hostile stations. MACK is cheap everywhere. Tuning in `src/tuning.lua`.
2. **Dealer gates.** Per maker: open, standing-gated, faction-only or freeport-only (tables above).
3. **Scans by hull.** Police scan rivals' hulls and Brand hulls a little more often. A nudge on scan chance only.
4. **Resale by maker.** Set by tier and maker; feeds `src/dealers.lua`.
5. **Supply delays.** A frame or electronics shortage delays the yards that use it, and the news reports it.
6. **Jovian auction and Huygens credit.** New content; ties into impoundment and the salvage board.
7. **Red Meridian tuning.** Import jobs plus a timed upgrade at the yard.

## Growing the roster

1. **Shared hulls.** One hull model, several makers: a Ferrous Mule, a Kyrakos-built Mule, a Spur refit Mule, a Red Meridian Mule. Each gets its maker's bonuses, a price and a paint. Needs a `base` field on the hull and a stat-delta table per variant.
2. **Tiers.** Big house, regional, boutique, service, tuner, chop shop, kit, used lot. A tier sets default markup, reliability, repair access and resale, so a new maker is mostly a name, a tier, a home and a bonus line.

## Decisions wanted

1. Which makers go in first. Recommendation: bonuses on existing makers, then Fuchs Works, Red Meridian, Kyrakos and Huygens.
2. The bonus numbers.
3. Which hulls Red Meridian tunes first. Recommendation: MACK Longhorn and Ferrous Bison, plus the science-ship plan.
4. Huygens credit and repossession now, or later.
5. How many UAE Utility sizes. Recommendation: three.
6. Shared hulls as the main way to grow the roster. Recommended.

Once decided, the results go into `data/manufacturers.lua` and `docs/backlog.md` (`B-###` items).
