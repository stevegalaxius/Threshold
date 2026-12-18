# Station industry, buy orders and ownership

The plan that joins B-084 (what each station can make), B-086 (NPC buy
orders, munitions not stocked everywhere) and B-065 (setting the industry of
a station you own). Nothing here is built yet; this is the design to build
against. Game time is game hours (`u.clock` in seconds; the economy's rates
are per hour, `E.halfLife` four hours).

## Approach: an engine, not a balance

The economy's design is still growing (luxury goods, B-090; reactors and
fuels beyond today's one fuel; more to come), so the goal is not a tuned
economy but an engine any new system plugs into as data, without retuning
the rest:

- **Demand as data.** A good says who uses it and why: a hull burns its fuel
  type, a gun its round, a thriving station wants luxuries. The engine turns
  that into orders on the one freight board. No recorded baseline of demand
  (`data/economy_baseline.lua`) and no per-good tuning numbers.
- **Supply as data.** Recipes and station slots say what can be made where;
  a plant decides whether to run from price and its own stock.
- **Content-blind health checks.** Tests that hold for any set of goods:
  no good's stock grows without bound, a lost supplier shows up as a
  shortage and recovers, prices settle rather than swing, money stays
  bounded. They judge behaviour, so padding a buffer can't turn them green.
- **Balance stays loose** until the design settles: numbers only need to be
  sane.

Things that held the economy at rest: plants never ran below 25% and
stations paid for surplus they didn't want (both removed). Munitions now open with no fixed reserve and patch kits with a half stack
per supplies station ( and a buyer turned away from an empty shelf counts as demand,
`E.demand`); fuel and steel reserves are unchanged. (The
recorded `data/economy_baseline.lua` is read only by the static model,
`love . --econmodel`, never by the running game: it shapes the check, not
the economy.)

The existing goods move onto the engine first, one family at a time:
industrial goods first (they have real use; steel already settles on its
own), then reactor fuel and food, then munitions, whose use waits on how
much NPCs fight (a gameplay question, not the engine's). New systems such as luxuries come only after, as
more data on the same engine. Station industry, NPC buy orders and
ownership below are uses of the engine, not special cases.

## The shared gap

A station's economy is fixed data nobody controls. Facilities are hardcoded
per station in `src/world_layout.lua`, nothing records what a station could
run, and NPCs can only buy what is already on a shelf, so every station has
to carry every munition (the Armory storefront in `src/stockpile.lua`). The
player alone has buy orders (`src/buy_orders.lua`).

## Owner, slots, standing orders

Every station works the same way, whoever owns it:

1. **Slots (B-084).** Industry slots come from the station's layout and the
   body it orbits. Facilities fill slots.
2. **Owner (B-065).** Whoever controls the station (its faction, or the
   player at 100%, `Stakes.ownsAll`) chooses what fills them.
3. **Standing orders (B-086).** Everything a station needs, plant inputs and
   supplies for the captains based there, goes on the one freight board as
   buy orders paid from a named account, the same orders the player places.

### Capability list (B-084, built)

- Each facility type has a slot kind (`D.slots.kind` in `data/industry.lua`):
  extract, skim, refine, chem, farm, fab or yard. Residents' use (water,
  `use_*`) takes no slot.
- A station's slots come from its role (or `minor` for any minor station),
  then a layout's own counts for the kinds it is built for, then one-off
  overrides by station id (the Heaven-Ladder (Mars)). Cloud cities count as
  layout `cloud_city`.
- Extract and skim facilities also need their resource on the body
  (`D.slots.needs`, `D.slots.bodies`): no extract slots where the body has
  nothing to dig, no skim slots away from a gas giant.
- `src/station_slots.lua` works it out (`Slots.of`, `capabilities`,
  `problems`, `describe`); `Industry.capabilities(key)` in game.
  `tests/station_slots.lua` checks every station's present industry fits,
  and `docs/stations.md` has a Slots column. No behaviour change.

### One buy-order system (B-086: NPC munition orders built)

Built so far: a captain's forward base keeps a stock of its ships' munitions
and orders the shortfall into its locker through the player's buy-order path
(paid by the captain); captains with a
home order there and Armories shelve what was ordered ([ammunition-economy.md](../industry/ammunition-economy.md)).
The order is the home station's want, not a separate record. Buy orders are
one list where every order names its buyer (the player or an NPC record,
`src/buy_orders.lua`). Station input demand stays with the economy's own
allocation pass, which already posts stations' orders and now counts forward
bases' shortfalls as bids: routing it through buy orders as well was dropped.


- A buy order gets a buyer: the player or an NPC record (built). Delivery
  lands in player storage or stall, or a forward base's locker.
- NPC captains short of a munition order it to their home station (or keep
  it at their forward base, built) and pick it up when they dock there,
  online and offline alike.
- An Armory shelf exists only where the station makes munitions, is a full
  market, or has open orders from its regulars. Elsewhere the player sees
  what NPCs see: no shelf, but an order can be placed.

### Retooling (B-065 built; factions later)

`src/retool.lua`. On the station's Industry tab (`src/ui/industry.lua`)
every station shows its slots and what runs in each; at a station you own
outright, each slot has Change (cycle through what it could take, or
empty) and Retool. A retool costs `T.retoolCost` up front, shuts the old
plant at once, and finishes once `T.retoolMinutes` have passed and
`T.retoolTools` crates of industrial tools are on the station's shelf. The
station wants the tools like any good (`E.target` asks `Retool.wants`), so
haulers bring them; they are used up when the plant starts. The new plant
runs at the type's average capacity elsewhere in the world.

Industrial tools (`industrial_tools`) are made at the actuator works from
steel, actuators and electronics. Facilities are layout data; a save keeps
only the stations that changed (`u.retool`), and `Retool.apply` puts them on
the layout and recompiles the recipe rates. Factions use the same call
later, under the stability rules below.

## Stability

Retooling closes the loop the economy lacks: today production is fixed, so
when supply and demand drift apart nothing moves to close the gap. A loop
that reacts too fast overshoots and swings, so:

- **Act slowly, on trends.** A faction retools only after a shortage or glut
  has lasted many game hours, one slot at a time, then waits a cooldown.
- **Equipment as freight.** A retool has to win haulers, so it can't move
  faster than the freight network can carry it.
- **Buffers in hours of use.** Stock targets scale with how fast a station
  uses a good, so short outages are absorbed without retooling.
- **Floors.** Each faction keeps a minimum of its strategic goods and won't
  retool them away.
- **Shocks pay.** A shortage raises prices and posts orders, so fixing it is
  work for the player and the NPCs: disruption makes jobs instead of only
  breaking things.

### Baseline (seed 1, `love . --probe shock`)

| Shock | Result |
|---|---|
| Steel mill at Heaven-Ladder (Mars), the biggest, off 3 h | No dip: fill 98-100%, stations short 0-3 throughout |
| Same mill off for good, 10 h | World steel stock still grows, 2808 to 5553: the other mills more than cover it |
| Same, after removing the 25% floor and glut pay | Stock levels off near 3800 by hour 4: the other mills make what is used |
| Small-missile maker off for good, after munitions keep a starter half stack (was 2 stacks) | World stock opens at 1120 (was 4480) and stays flat: offline NPCs barely fire missiles, so use is still near zero |
| Flare maker at Abaddon (Titan), the only one, off 4 h | No change: no station falls short |
| Small-missile maker at Gilgal Arsenal (Titan), the only one, off for good | Stock flat at 4464; use is near zero, so cover runs from about 1200 h to 14000 h |

So the economy today is not fragile but slack: goods pile up (B-048), use is
thin, and losing even a sole supplier changes nothing a player would see. 45
goods have a single maker, but buffers this deep hide it. The first job of
the rework is therefore to make demand real (NPC munition orders, buffers
sized in hours of use rather than fixed lots) so shocks register at all;
the stability rules above matter once the slack is gone. Re-run the probe
after each step: a healthy result is a visible dip that recovers in a few
game hours.

## Health checks (`love . --econhealth`)

`tests/econ_health.lua` runs a fresh world offline for 4 game hours (about
3 min; `ECON_HOURS=N` for longer) and judges every good the same way, by
behaviour, naming no good or station:

- **stock**: no good's world stock is still climbing more than 10% an hour,
  steadily through the last hour.
- **shock**: an hour in, the biggest maker of each of the three most-used
  goods is shut for an hour. Fill (stock against target, over every trade
  station) has to drop at least 5% and be back to 95% of where it was by the
  end. A shock nobody notices fails too: that's slack, not health.
- **prices**: no station price makes 3 or more reversals of 15% in the
  second half of the run.
- **money**: the world's money (station and faction accounts, captains, the
  player) changes less than 5% in the last hour; subsidy drawn is reported.

It isn't part of `love . --test`: it's slow, and today it fails. The same
seed doesn't yet give the same world from run to run, so compare a change
over two or three runs rather than one. First results (Dec 2026):

| Check | Seed 1 | Seed 2 |
|---|---|---|
| stock | 6 of 96 goods climbing (hydrocarbons, titanium ore and plate, industrial gases, gold ore, hull frames) | the same 6, plus iron ore (7,884 to 19,247) |
| shock: iron ore, Tunyue Chang (Deimos, Mars) | dips 51% to 46%, recovers | 61% to 54%, recovers |
| shock: empty canisters, Heaven-Ladder (Mars) | 100% to 58%, still 49% at the end | 92% to 72%, 60% at the end |
| shock: deuterium canisters, biggest maker | Olympus (Jupiter): 97% to 94%, doesn't show | UAE-4 (Uranus): 97% to 93%, doesn't show |
| prices | 1 of 1,220 swinging | 3 of 1,230 |
| money | +1.4% in the last hour, no subsidy | +1.3%, no subsidy |

After the industrial goods moved onto the engine (every extractor, refinery
and frame works adaptive, maker shelves and mining depots sized in hours of
what they ship): hydrocarbons, titanium ore, hull frames and iron ore stop
climbing. Three runs left 3 or 4 goods: gold ore (mined and bought, used by
nothing), industrial gases (two small skimmers still filling to their
minimum shelf of one order each, slow at 5 and 11 an hour) and titanium plate
(piling at Haephestus Logistics (Mercury) while Thule Prime (Luna, Earth)
sat short). Empty canisters still don't recover from the
shock because Heaven-Ladder (Mars) holds about 4,000 that freight doesn't
move once its press stops, not for want of production. The shock fill dips
and price swings vary from run to run (0 to 11 swinging prices on one seed).

Then makers stopped holding a full lot back before shipping:
titanium plate stops piling up, and an 8-hour run shows hydrocarbons,
silicon and industrial gases levelling off rather than climbing. The canister
shock recovers on seed 1 but not seed 2 (B-102). When a shock doesn't
recover, the run lists who is still short and the cheapest stock landed there.

## Order of work

1. B-084: slots and the capability list (done).
2. Buyer on buy orders; NPC munition orders and the Armory rule (done);
   buffers in hours of use.
3. B-065: retool pane for owned stations, tools as orders (done).
4. Faction retooling under the stability rules.

Run the `threshold-economy-check` skill and the shock probe before and after
steps 2 to 4.

## Decisions (Dec 2026)

- **Slots come from role and size**, with the body adding mine and skimmer
  slots, and a layout may add or remove slots where its design calls for
  it. This gives freeports empty slots, so a station bought outright has
  something to set (B-065).
- **No special plant equipment.** A broad commodity, industrial tools, is
  used by retooling and by some production chains alongside their other
  inputs.
- **Only NPCs with a home or a forward base order munitions.** Established
  captains order to their home station, where the order lands on the shelf;
  a captain with a forward base keeps stock in the base's locker instead; a
  vagabond with neither just buys at another station that has stock.
- **Station accounts can go negative.** Standing orders never stop for want
  of money; debt has its own consequences (stake offers already open below
  `T.stakeOfferBelow`). Today `Accounts.canPay` is always true and a
  station's shortfall is drawn from its faction, so this is close to what
  exists.

Still open: how thin the faction-level retool logic can stay under design
rule 6.

