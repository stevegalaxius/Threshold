# Ship manufacturers: place in the world

A design doc, not a spec. It says who the shipbuilders are, why each exists, and what owning one of their hulls should mean in play. Individual hull designs are out of scope. The data of record is `data/manufacturers.lua`; the generated table is [`docs/manufacturers.md`](../manufacturers.md); the powers themselves are in [`lore.md`](lore.md). Where this doc and the lore disagree, the lore wins until the lore is changed.

Status: second draft (January 2027), after review: the Estates, Zhuhai and MACK sections are agreed; Jove gets two or three yards; Red Meridian is a tuner of workhorse hulls with a few bespoke science ships; the Brand gets its own hulls; the roster should be as large as possible. 

## The thesis

**A hull is its power's economy made visible.** Every maker should answer three questions the player can feel without reading anything:

1. **What does it cost to keep?** Purchase price is the smallest part. Repairs, parts and where you can get them are the real price.
2. **Where is it welcome?** A hull carries its maker's politics. Police, dealers and repair docks should notice.
3. **What is it good at, and what does it pretend to be good at?** The gap between the brochure and the hull is where the setting's satire lives, the same gap every faction has between its idea and its lie.

A maker is never a fifth faction. It is a piece of one, and it behaves the way its owner behaves.

## What exists today, and what doesn't fit

Eight makers build hulls: four for the Estates (Ferrous Collective, Angelmaschinenwerft, Brute Industries, Estates Military), two for Zhuhai (Red Furnace, Intaki), one for Ceres (MACK) and one service yard for the Diwan. Five module lines have named makers (Gilgal Arsenal, Zhongke Ordnance, Ashgrove Foundry, Loki Optics, Ceres Concern).

Gaps and mismatches worth fixing in the lore or the data:

- **The lore and the line-ups disagree.** The lore says Zhuhai builds "the heaviest hulls in service", but Red Furnace's line is two errand boats and one freighter. The lore says Estates ships are "precise, capable, expensive to maintain", but two of its four yards build plain steel workhorses.
- **Three powers build nothing.** Jove, Bowman and Black Hexagon have no ship maker, and the Brand has none either; the Brand especially needs hulls of its own.
- **Too few makers.** Eight builders make the market feel thin. The aim now is as many as the game can hold.
- **Yards with no builder.** Providence Shipyard (Providence), Red Meridian Shipyard (Triton, Neptune) and UAE-5 (Uranus) are shipyards with no assembly hall.
- **Orphans.** Briggs MFG (Dagger, Stiletto) and Nova Syndicate (the Dart drone) appear in hull files with no place in the world.
- **Nothing distinguishes makers in play** beyond stats and the faction whose NPCs prefer them. Upkeep, repair access, resale and reception are the same for every hull.

## The levers

Things a maker can differ on that the game can express. Most exist already; the rest are proposals in the last section.

| Lever | Exists? | What it says |
|---|---|---|
| Price tier | yes | who the hull is for |
| Frame material (steel, titanium, composite) | yes | which supply chain the yard depends on, and what a shortage delays |
| Performance vs toughness | yes (stats) | the maker's philosophy |
| Slot layout, modularity | partly | whether owners are expected to customise |
| Who sells it, and to whom | partly (`service`) | standing gates, invitations, embargoes |
| Repair cost and where it is cheap | no | the real price of ownership |
| Resale and the used market | partly (`dealers.lua`) | how the hull holds value, and whose lot it ends up on |
| Reception by police and docks | no | what flying it says about you |
| Order-to-build (deposit, build time in minutes) | no | small, proud, slow yards |
| Voice for ads and billboards | partly | how the maker sells itself |

## The roster

One entry per maker, grouped by power. Each says who owns it, what it believes, how that shows in play and what is open.

### The Estates: too many yards, on purpose

The lore says the Houses compete for contracts and prestige and that "their rivalry encourages waste, duplication and the concealment of failure." Four Estates yards is that sentence made concrete. **Each yard is a different House's patronage**, and they compete with each other harder than with Zhuhai. Estates hulls share one trait: they are best repaired in Estates space, by Estates technicians, at Estates rates.

**Angelmaschinenwerft** (Angelmaschinenwerft Atelier, Venus). The Estates' idea in a hull: taste over money. A House atelier that builds sport runabouts and yachts in titanium, finished by hand, beautiful, quick and fragile. *Play:* best performance per tonne in the game, worst repair bill outside Estates space; an AMW that limps into a Zhuhai dock pays double and waits. Sold only to buyers with some Estates standing ("by introduction"). *Lie:* the Garden is failing, and so is the Atelier's supply of the specialists it depends on. Later hulls have more quiet faults than the early ones, and the Houses' paper never mentions it. *Voice:* "Some vessels are bought. Ours are entrusted."

**Ferrous Collective** (Ferrous Collective Shipyard, Earth). The yard the Houses own and do not visit. A chartered guild of Earth tradespeople building steel errand boats and freighters, cheap and tough. The Houses take the dividends and the Season's society pages never mention it. *Play:* the plainest, cheapest upkeep of any Estates hull, sold to anyone. The Estates' own haulers fly Ferrous and their officers fly AMW. *Tension:* the Collective's workers are the people who "maintain the civilization and receive very little of its benefits". Good quest ground (a strike, a House trying to sell the charter to Jove). *Voice:* "Built on Earth. Built to be used."

**Brute Industries** (Brute Industries Shipyard, Mercury). Mercury's automated works, a skeleton crew and the machines. Brute builds mining and industrial hulls that are big, heavy and better handled than they look. *Play:* the miner's hull: drill and bay up front, toughest frame per credit among Estates yards. Because the works are automated, Brute is the one Estates yard that keeps building through a labour dispute, and the first that stops when parts run short. *Voice:* "Brute. It works." (Nobody at Brute wrote that. The machines ran the tagline.)

**Estates Military** (Estates Naval Yards, Earth). House commissions, titanium, service only. Its hulls go to Estates police and couriers and are never sold. Keep as is. *Hook:* a decommissioned Whisper or Rapier on a used lot should be a scandal: somebody's House sold naval stock.

**Ashgrove Foundry** (Ashgrove Drone Foundry, Mercury) builds the drone bays, and the utility line (computers, scanners, tug beams) is badged Estates Military. The Estates' real export advantage is electronics and avionics, so **Decision:** should the utility line carry a civilian Estates name instead of "Estates Military", so it can be sold openly abroad?

### Zhuhai: quota hulls and export hulls

Zhuhai builds more hulls than anyone, and splits them the way a planned economy does: one line to meet the plan, one to earn foreign currency.

**Red Furnace** (Red Furnace Shipyard, Mars). The state works. Steel, overbuilt, heavy, grandly named. This is where the lore's "heaviest hulls in service" should live. *Play:* the toughest steel hulls in the game, slow, cheap to repair anywhere Zhuhai steel reaches, and short on comfort (smaller crew quarters, worse fatigue). Red Furnace should own the heavy end of the market: the ore haulers, the barges and later the heaviest freighters. Agreed: shift Red Furnace's line upward (add a heavy hauler or barge, let the Crane stay as the quota runabout) so the lore's claim is true in the data. *Voice:* "The Mandate builds for the next hundred years. Please wait for your allocation."

**Intaki** (Zhongke Intelligent Manufacturing, Mars). Zhuhai's face abroad: titanium hulls built to impress foreign buyers, sold at every dealer that will have them. Fast, glamorous and known for killing their pilots (the Archangel's "high pilot death counts"). *Lie:* the export line is built on the same quotas as everything else, only faster. Intaki ships look superb in a brochure and have the highest failure rate in the system. *Play:* the best speed and firepower for the money; components fail under sustained stress more often than other makers' (a small chance of a module going offline when overheated, if we want that). *Voice:* "Intelligent manufacturing for an intelligent pilot."

**Zhongke Ordnance** builds the guns and artillery. Zhongke is the state conglomerate's technical arm; Intaki is its brand. Keep both names.

### Ceres Concern: MACK

**MACK** (MACK Industrial Works, Ceres). The American truck of the system: Mustang, Burro, Longhorn. Modular, steel, reliable, unglamorous. The Concern sells to every power and to the Brand, so MACK parts are everywhere. *Play:* the **cheapest hull to keep running**: repairs at near base price at every station that has a market, including Brand ports. MACK holds resale value best. The modular line (small, medium and large of the same family, carrier variants) should be the game's clearest upgrade path. *Lie:* MACK is sold as the independent spacer's truck; every MACK sale also sells the Concern's parts, its insurance and its paper. *Voice:* "Proud supplier to everyone." The Beltway runs MACK ads in every issue.

### The Diwan: hulls that are never sold

**Diwan Military Yards** (Ezion-Geber, Saturn). Composite frames from Diwan works (Enceladus, Titan), service only. Keep it this way: the Diwan sell nitrates, not ships. *Hook:* any Diwan hull in anyone else's hands is "Trust property". A captured Cherubim draws Diwan recovery crews, not police (fits the wreck-claims note in `docs/writing/inbox.md`). **Gilgal Arsenal** (Titan, Saturn) builds the missiles, which fits Titan's nitrates.

### Jove: two rival yards

Jove rules no one, and that includes its shipbuilders. **Its biggest station-states each run a yard under their own flag**, and they compete with each other for orders, charge each other tariffs on parts and undercut each other at every dealer. Two yards is enough: there is no "Jovian hull", only rival brands that all want your money and all offer finance. The common Jovian trait is the deal, not the ship: every Jovian hull can be bought on credit, and every one can be repossessed.

**Kyrakos Yards** (Kyrakos, Jupiter). The Accord's biggest commercial yard and the system's licence builder: it builds anyone's design for a fee, badged as Kyrakos, a little cheaper and a little worse. Its own line is gas tankers and skimmer tenders for Olympus (Jupiter). *Play:* Kyrakos versions of other makers' hulls at a discount, with slightly lower stats. This is also the cheapest way to put many makers in the game without new art. *Voice:* "Your design. Our price."

**Huygens Marine** (Huygens Station, Ganymede, Jupiter). The mid-market family hull, sold almost entirely on credit. *Play:* the easiest ship to buy (small deposit, payments per game hour) and the easiest to lose: miss payments and a repo crew comes for it. *Voice:* "Fly today. Pay as you go. Keep going."

**Loki Laboratories** (Callisto, Jupiter) stays a module maker only (Loki Optics beams). Science ships are Red Meridian's.

**Galilean Salvage Auctions** (a Jovian station, to pick). Impounded and written-off hulls of every maker, some with debts attached (the lore: "the impoundment is advertised for resale"). Not a builder, but Jove's biggest ship seller and the place rare hulls turn up.

### Black Hexagon: Red Meridian

**Red Meridian** (Red Meridian Shipyard, Triton, Neptune). A tuner, like Saleen or RUF: it takes other makers' workhorse hulls and rebuilds them into something faster, tougher and far more expensive, and it builds a few ships of its own that nobody else would. The Harland family's pet project: small, skilled, proud, never quite profitable, kept afloat by Black Hexagon.

- **Tuned hulls are most of the line.** A Red Meridian Longhorn or Red Meridian Bison starts as a MACK or Ferrous hull bought in, stripped to the frame and rebuilt with composite, better drives and hand-fitted parts. Recognisably the original, clearly better, twice the price. This is badge engineering at the top end (see "How to cram them in"), so most of the line needs no new art.
- **Imports as a mechanic.** Red Meridian has no hull line of its own to feed the tuning shop, so it imports. Donor hulls are bought wherever they're cheap (dealers, the Jovian auction) and hauled to Triton on Black Hexagon's network. Those runs are real freight and wreck-haul jobs on the shared board, so the player or an NPC can earn from them, and a shortage of donors slows the yard. The player can also fly their own ship in: pay, leave it at the yard for some minutes, and collect a Red Meridian version with better stats and its original maker's name still on it. Each hull model can be tuned once, with a per-model upgrade sheet (drive, frame, fitting) kept in the data, not in code.
- **A few bespoke originals.** Science and survey ships (the existing plan), built one at a time for research stations and whoever can pay, plus the occasional halo hull that exists mostly to be talked about.
- **Black Hexagon's haulers.** Cold-storage freighters for Black Hexagon's own runs: the one steady order, built without fuss and never advertised.
- **Built in small numbers.** Parts are cheapest at Triton, deliveries are late, and the tuned versions hold their value better than the hulls they started as.

*Voice:* "We start where the factory stopped." / "Delivery is estimated."

### Bowman Atmospherics: the company's own workhorse

**UAE Utility** (UAE-5, Uranus). Bowman builds a line of plain, very industrial commercial hulls for its own fleet, and sells the surplus for a profit. One jack-of-all-trades design in a few sizes: a modest hold, a drill mount, a tug point, a passenger module and a small gun, none of them the best at anything and all of them good enough. Numbered, not named, because the founder considered names an invitation to vanity: Model 4, Model 6, Model 8.

- *Internal use first.* Every Bowman contractor flies one, and the company's own hauling, mining and crew rotations run on them, so they are everywhere in Uranus space.
- *Sold off by the book.* Outsiders buy the surplus at a fair, fixed, non-negotiable price with a thick service manual, and Bowman services them exactly as written. Good resale, because everyone knows what they are getting.
- *The drives too.* Bowman also builds the engines at UAE-5 that end up in everyone else's bay.

*Voice:* "The Model 6 does what is required of it. So should you." / "Your drive is due for its scheduled inspection. We have scheduled it."

### The Brand: its own hulls

The Brand needs ships that read as the Brand's at a glance: its pirates and its protected traffic should have a silhouette of their own, not just stolen hulls.

**Fuchs Works** (Fuchs Slag Works, Tombstone). The Brand's own yard, in the belt where it makes things. Steel, cheap, heavily armed for the price, built from Tombstone slag and Halloway munitions. Its line covers what the cartel actually does: fast smuggling runners with shielded holds (for scans), raiders for the pirates under Brand protection, and armed escort freighters for protected traffic. *Play:* sold only at Brand freeports; draws hostile scans and fire in Estates and Diwan space on sight, like the crews who fly them. Cheap to repair at any Brand port, refused at Estates and Diwan docks. *Voice:* "Coverage you can see."

**Briggs MFG** (Tombstone). A franchise member, not the Brand itself: cheap, disposable fighters and missile boats (Dagger, Stiletto), sold to pirates and anyone else at Charterhouse (Tombstone). The Brand's cheapest way into a cockpit.

Refits stay too: stolen hulls with serials filed off come out of the Spur Yard (see below), but they are the secondhand trade next to Fuchs's new hulls.

### Providence: everyone's dealer

Providence Shipyard (Providence) has a yard and no maker. **Proposal:** it builds nothing and sells everything: the one dealer where Estates, Zhuhai and Ceres hulls stand side by side, because neutral ground is its whole point. Slightly higher prices (a commission) and no standing gates. This is the newcomer's shipyard.

### More makers: filling the system

The goal is as many makers as the game can hold, so the market feels like a real one: big houses, regional yards, boutiques, chop shops and kit builders. Most of these need no new art at first (see "How to cram them in" below).

**The Estates**
- **Kepler Avionics** (Kepler Avionics Works, Luna, Earth). The civilian name for the utility line (computers, scanners, tug beams) that is badged Estates Military today, so the Estates can sell their best export openly.
- **Apollo Heritage** (The Apollo Heritage Foundation, Luna, Earth). Restores and reissues historic hulls as "continuation series" at absurd prices. Old designs, new frames, a certificate of provenance. The Estates' taste-over-money idea at its most shameless.
- **Cloudline Research** (Cloudline Station, Venus). The privatized, charitable-looking research firm from the writing inbox: medical and survey ships, sold at cost to the worthy and at a great deal more to everyone else.

**Zhuhai**
- **Tunyue Heavy Yard** (Tunyue Chang, Deimos, Mars). The "Moon-Swallowing Yard": mining barges and ore crushers, the biggest and slowest hulls in the game.
- **Mandate Defence Works** (a Mars station, to pick). Zhuhai's service yard for its own police and couriers, which it lacks today. Heavy, numerous, identical.

**Ceres Concern**
- **Ontonagon Reclamation** (Ontonagon Campus, Ceres). The second half of the Concern's contract: salvage tugs, wreck haulers and repair tenders, sold to everyone after every war.
- **Keystone Yard Incorporated** (Quarry, Providence). An independent rock-tug and mining builder in the Concern's quarry, always about to be bought out.

**The Diwan**
- **Zebulun Tenders** (Zebulun's Bounty, Saturn). Civilian hulls for the Diwan's own people only. A sojourner can see them and never buy one.

**The Brand and the margins**
- **Spur Yard** (The Spur, Tombstone space). A chop shop: stolen hulls, serials filed off, extra guns bolted on. Its work shows in the name ("Longhorn, Spur refit").
- **Rag and Bone** (Uranus space). Hulls built from scrap: mismatched plates, cheap, surprisingly tough, impossible to repair at a proper yard.
- **Cordelia Customs** (Cordelia Freeport, Cordelia Drift, Uranus). Brand-side custom shop for pirate captains who want to be recognized.

**Independents**
- **Providence Shipyard** (Providence) as everyone's dealer, plus a small house line of trainers and first ships for newcomers.
- **Nova Syndicate**. Drones; could grow into a drone-only maker competing with Ashgrove (B-101 wants a second drone source).
- **Kit builders.** One or two garage outfits selling flat-packed hulls you assemble at any hangar: cheap, slow to get flying, beloved by the kind of pilot who names their ship.

### How to cram them in

Three tricks let the roster grow far faster than the art:

1. **Badge engineering.** One hull model, several makers: a Ferrous Mule, a Kyrakos Mule under licence, a Spur refit Mule. Each gets its own stat tweaks, price, paint and name. Needs a `base` hull field and a small stat-delta table per maker.
2. **Tiers, not just brands.** Each maker is a big house, a regional yard, a boutique, a service yard, a chop shop or a kit builder. The tier sets defaults (price markup, reliability, repair access, resale), so a new maker is mostly a name, a tier, a home and a voice.
3. **Paint and voice first.** A maker's livery colours and three ad lines are enough to make it real on billboards, dealer lots and comms before it has a single unique hull.

## Maker bonuses

Every hull a maker builds carries the same flat bonuses, so a maker feels different before you read a stat sheet: an Intaki is fast, a Diwan hull hits hard with missiles, a MACK is cheap to fix. One or two bonuses per maker, 20 to 40 percent each, no penalties (a maker's weaknesses come from its hulls' base stats and the repair rules above).

| Maker | Bonuses | Why |
|---|---|---|
| Angelmaschinenwerft | +30% engine thrust, +20% turn | taste: the quickest hulls money can buy |
| Ferrous Collective | +30% hold | built to be used |
| Brute Industries | +30% drill yield, +20% armour | Mercury's mining machines |
| Estates Military | +30% drone damage, +20% scanner range | Estates avionics and Ashgrove drones |
| Red Furnace | +30% armour, +20% artillery damage | overbuilt, heaviest in service |
| Intaki | +30% engine thrust, +20% cannon fire rate | fast and deadly, for the pilot too |
| MACK | -30% repair cost, +20% hold | parts everywhere |
| Diwan Military Yards | +30% missile damage | Titan's nitrates, Gilgal's missiles |
| Kyrakos Yards | +30% tractor range and power | tankers and tugs for Olympus |
| Huygens Marine | -40% laser power draw | wired for Loki beams as standard |
| Red Meridian (tuned) | keeps the base maker's bonuses, plus +15% thrust and +15% armour | "we start where the factory stopped" |
| Red Meridian (science) | +50% scanner range | survey and research |
| UAE Utility (Bowman) | +10% thrust, hold, armour and power | jack of all trades |
| Fuchs Works (Brand) | -40% chance a scan finds cargo, +20% cannon fire rate | smugglers and raiders |
| Briggs MFG | +30% missile fire rate | cheap missile boats |

**How it fits the code.** Hulls already take multipliers in `bonuses` (`src/stats.lua`: thrust, turn, armour, hold, power, tractor, primary fire rate and damage, missile damage). The change is to put a `bonuses` table on each maker in `data/manufacturers.lua` and merge it into each of its hulls when the data loads, with a hull's own `bonuses` still allowed on top. New keys needed for the rest: fire rate and damage per weapon family (cannon, artillery, laser, missile, drone), power draw per family, drill yield, scanner range, repair cost and scan evasion. The bonuses should show on the ship card and dealer lot ("Intaki: +30% engine thrust"). Offline NPC fights and mining read the same fitted stats, so they follow without extra work, but the economy needs a check (`love . --econhealth`) because hold and drill bonuses move freight and ore.

## Cross-cutting proposals

In rough order of value for the effort.

1. **Home-space repairs.** Each maker has a home (its power's stations; MACK: everywhere). Repair cost and time scale with distance from home: cheap at home, dearer abroad, refused at hostile stations for the proudest makers (AMW at Zhuhai docks). The cheapest, clearest way to make makers feel different. Tuning goes in `src/tuning.lua`.
2. **Dealer gates that follow the faction.** Estates yards sell by standing ("introduction"); Zhuhai sells to anyone who pays in full; Diwan never sells; Providence sells to anyone at a markup; Red Meridian sells to anyone who will wait.
3. **Reception by hull.** Police scans in a power's space weight a little toward rivals' hulls and Brand refits. Light touch: a nudge on scan chance, never an attack.
4. **Supply chains that make news.** Yards already depend on frames and electronics. A steel shortage should delay Ferrous and Red Furnace deliveries and show in the papers, each in its own voice. This mostly exists; the news hook is the new part.
5. **Resale by maker.** MACK holds value, Intaki loses it fast, AMW is worth a lot at home and little abroad. Feeds the used market in `src/dealers.lua`.
6. **Jove's auction house.** New content, bigger job; ties into impoundment and the salvage and insurance firm in the writing inbox.
7. **Red Meridian tuned hulls.** Other makers' hulls rebuilt at Triton, as a stat and price upgrade on the base hull.
8. **Badge engineering and tiers.** The roster multiplier (see "How to cram them in").

## Decisions wanted

1. Which new makers go in first. Recommendation: Red Meridian, Kyrakos and Huygens (Jove), the Brand's Fuchs line, Briggs and Spur Yard (the Brand), Kepler Avionics, then the rest.
2. Badge engineering (one hull, several makers) as the main way to grow the roster. Recommended.
3. Which hulls Red Meridian tunes first. Recommendation: the MACK Longhorn and Ferrous Bison, plus the existing science-ship plan. Only haulers and work hulls (MACK, Ferrous, Brute, Red Furnace), never fighters or Intaki's export line.
4. Huygens finance and repossession as a mechanic, or lore only for now.
5. Bowman's UAE Utility line: how many sizes (recommended three), and whether one is a first ship for newcomers.
6. The bonus table above: the numbers, and whether to build it next (recommended: yes, it is the cheapest way to tell makers apart).
7. Which cross-cutting proposals go to the backlog first (recommended: home-space repairs and dealer gates).

Once decided, the answers go into `lore.md` (a short "Shipbuilders" paragraph per faction and an Economics line), into `data/manufacturers.lua` where data changes, and into `docs/backlog.md` as `B-###` items.
