# Ship manufacturers: place in the world

A design doc, not a spec. It says who the shipbuilders are, why each exists, and what owning one of their hulls should mean in play. Individual hull designs are out of scope. The data of record is `data/manufacturers.lua`; the generated table is [`docs/manufacturers.md`](../manufacturers.md); the powers themselves are in [`lore.md`](lore.md). Where this doc and the lore disagree, the lore wins until the lore is changed.

Status: proposal for review (January 2027). Sections marked **Decision** need the designer's call.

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
- **Three powers build nothing.** Jove, Bowman and Black Hexagon have no ship maker, and the Brand has none either. Some of that is right (see below), but it should be on purpose.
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

**Red Furnace** (Red Furnace Shipyard, Mars). The state works. Steel, overbuilt, heavy, grandly named. This is where the lore's "heaviest hulls in service" should live. *Play:* the toughest steel hulls in the game, slow, cheap to repair anywhere Zhuhai steel reaches, and short on comfort (smaller crew quarters, worse fatigue). Red Furnace should own the heavy end of the market: the ore haulers, the barges and later the heaviest freighters. **Decision:** shift Red Furnace's line upward (add a heavy hauler or barge, let the Crane stay as the quota runabout) so the lore's claim is true in the data. *Voice:* "The Mandate builds for the next hundred years. Please wait for your allocation."

**Intaki** (Zhongke Intelligent Manufacturing, Mars). Zhuhai's face abroad: titanium hulls built to impress foreign buyers, sold at every dealer that will have them. Fast, glamorous and known for killing their pilots (the Archangel's "high pilot death counts"). *Lie:* the export line is built on the same quotas as everything else, only faster. Intaki ships look superb in a brochure and have the highest failure rate in the system. *Play:* the best speed and firepower for the money; components fail under sustained stress more often than other makers' (a small chance of a module going offline when overheated, if we want that). *Voice:* "Intelligent manufacturing for an intelligent pilot."

**Zhongke Ordnance** builds the guns and artillery. Zhongke is the state conglomerate's technical arm; Intaki is its brand. Keep both names.

### Ceres Concern: MACK

**MACK** (MACK Industrial Works, Ceres). The American truck of the system: Mustang, Burro, Longhorn. Modular, steel, reliable, unglamorous. The Concern sells to every power and to the Brand, so MACK parts are everywhere. *Play:* the **cheapest hull to keep running**: repairs at near base price at every station that has a market, including Brand ports. MACK holds resale value best. The modular line (small, medium and large of the same family, carrier variants) should be the game's clearest upgrade path. *Lie:* MACK is sold as the independent spacer's truck; every MACK sale also sells the Concern's parts, its insurance and its paper. *Voice:* "Proud supplier to everyone." The Beltway runs MACK ads in every issue.

### The Diwan: hulls that are never sold

**Diwan Military Yards** (Ezion-Geber, Saturn). Composite frames from Diwan works (Enceladus, Titan), service only. Keep it this way: the Diwan sell nitrates, not ships. *Hook:* any Diwan hull in anyone else's hands is "Trust property". A captured Cherubim draws Diwan recovery crews, not police (fits the wreck-claims note in `docs/writing/inbox.md`). **Gilgal Arsenal** (Titan, Saturn) builds the missiles, which fits Titan's nitrates.

### Jove: no yard, the biggest lot

Jove rules no one and makes nothing it can tax instead. **Proposal: Jove builds no hulls on purpose, and sells more ships than anyone.** Impounded ships (the lore: "the impoundment is advertised for resale") and insurance write-offs go to a Jovian auction house that runs the system's largest used market, at a Jovian station. Every maker's hulls turn up there, some with debts still attached. This gives the Accord a ship economy that matches its idea exactly, and gives the player a place to find rare hulls (a decommissioned Whisper, an AMW from a ruined House) at a price with fees.

**Loki Optics** (lasers; works at Svarog Laboratories, Io, Jupiter) stays: Jove exports beams because they sell.

**Decision:** the inbox note suggests a Jovian science-ship builder. Recommendation: no. Let science ships go to Red Meridian (below) or an Estates research firm, and keep Jove as the broker. A Jovian yard that builds other makers' designs under licence would be the one compromise worth considering.

### Black Hexagon: Red Meridian

**Red Meridian** (Red Meridian Shipyard, Triton, Neptune). Already in the lore, already has a yard with composite shipworks, and not yet in `data/manufacturers.lua`. The family's money-losing pride: small, skilled, slow, expensive, unconventional. It builds what nobody else will: science and survey ships, cold-storage freighters for Black Hexagon's own runs, long-range specials for the outer system. *Play:* **built to order.** You pay a deposit and the hull is ready in some minutes (see the clock rule in CLAUDE.md), usually later than quoted. Composite frames, long endurance, odd slot layouts, the best hulls for the outer system, and parts only at Triton. *Voice:* "Our frames are laid by hand, the way they always have been. Delivery is estimated." **Decision:** add Red Meridian as the ninth maker, with order-to-build as its signature mechanic.

Name clash: "Red Furnace" and "Red Meridian" are close. One of them could change (Red Furnace is the placeholder-sounding one).

### Bowman Atmospherics: the drive in every ship

Bowman makes engines at UAE-5 (Uranus), a station marked shipyard with no hull assembly. **Proposal:** Bowman builds no hulls for sale; it builds the drives that go in everyone else's, and services them by the book. That is a quiet monopoly in the Bowman manner: correct, procedural, disapproving. An optional small company hull, issued only to Bowman contractors and taken back when the contract ends, would make the "company housing" idea literal. *Voice:* "Your drive is due for its scheduled inspection. We have scheduled it."

### The Brand: no yard, a refit trade

The Brand doesn't build ships; it takes them. **Proposal:** pirate hulls are other makers' hulls, stolen or bought at Jove's auction, refitted at Fuchs Slag Works (Tombstone) with serials filed off and extra guns bolted on. A Brand refit reads in the hull's name ("Longhorn, refit") and gets a cold reception from Estates and Diwan police.

**Briggs MFG** (orphan) could be the Brand-side builder of cheap, disposable fighters and missile boats (Dagger, Stiletto), sold at Charterhouse (Tombstone) and other freeports, no questions. Steel, cheap, agile, fragile. That gives the pirates a recognisable silhouette of their own and gives the two orphan hulls a home. **Decision:** Briggs as a Brand-protected builder at Tombstone, or drop Briggs.

### Providence: everyone's dealer

Providence Shipyard (Providence) has a yard and no maker. **Proposal:** it builds nothing and sells everything: the one dealer where Estates, Zhuhai and Ceres hulls stand side by side, because neutral ground is its whole point. Slightly higher prices (a commission) and no standing gates. This is the newcomer's shipyard.

### Nova Syndicate

Maker of the Dart drone, with no other presence. Fold it into Ashgrove or give it a line in the writing inbox. Low priority.

## Cross-cutting proposals

In rough order of value for the effort.

1. **Home-space repairs.** Each maker has a home (its power's stations; MACK: everywhere). Repair cost and time scale with distance from home: cheap at home, dearer abroad, refused at hostile stations for the proudest makers (AMW at Zhuhai docks). The cheapest, clearest way to make makers feel different. Tuning goes in `src/tuning.lua`.
2. **Dealer gates that follow the faction.** Estates yards sell by standing ("introduction"); Zhuhai sells to anyone who pays in full; Diwan never sells; Providence sells to anyone at a markup; Red Meridian sells to anyone who will wait.
3. **Reception by hull.** Police scans in a power's space weight a little toward rivals' hulls and Brand refits. Light touch: a nudge on scan chance, never an attack.
4. **Supply chains that make news.** Yards already depend on frames and electronics. A steel shortage should delay Ferrous and Red Furnace deliveries and show in the papers, each in its own voice. This mostly exists; the news hook is the new part.
5. **Resale by maker.** MACK holds value, Intaki loses it fast, AMW is worth a lot at home and little abroad. Feeds the used market in `src/dealers.lua`.
6. **Jove's auction house.** New content, bigger job; ties into impoundment and the salvage and insurance firm in the writing inbox.
7. **Red Meridian order-to-build.** New mechanic; small in scope if built as a timed delivery on the existing dealer.

## Decisions wanted

1. Lean into four competing Estates yards as House rivalry (recommended), or merge some.
2. Shift Red Furnace toward the heaviest hulls so the lore is true (recommended), or soften the lore.
3. Jove builds nothing and runs the auction lot (recommended), or gets a science or licence yard.
4. Add Red Meridian as a maker with built-to-order hulls (recommended).
5. Briggs MFG as the Brand-side cheap fighter builder (recommended), or drop it.
6. Bowman makes drives only (recommended), with or without a contractor-only hull.
7. Which of the cross-cutting proposals go to the backlog first (recommended: home-space repairs and dealer gates).

Once decided, the answers go into `lore.md` (a short "Shipbuilders" paragraph per faction and an Economics line), into `data/manufacturers.lua` where data changes, and into `docs/backlog.md` as `B-###` items.
