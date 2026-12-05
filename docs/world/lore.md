# Setting and lore

The writing bible for Threshold: news, comms, hails, quest text, station blurbs.
Everything here is meant to hang off something the game already does. Where a
line of lore has a mechanic behind it, the mechanic is named in *italics* so a
writer knows what's real and a designer knows what the words promise. When the
game and this doc disagree, the game wins and this doc gets fixed.

Station names always carry their location, as in the rest of the docs:
"Kyrakos (Jupiter)", "Abaddon (Titan, Saturn)". The registry is
[`docs/stations.md`](../stations.md).

## Tone

Dry, satirical, played straight. Nobody in this setting is in on the joke:
the powers believe their own copy, the papers print it with a straight face,
and the joke is the distance between what they say and what the freight board
shows. Keep the rough edge of a video game. Your ship is a truck with guns,
the economy is a machine, and people are numbers on a manifest; the writing
can notice this without winking at it.

Rules of thumb:

- **Say less.** One flat sentence beats a paragraph of colour. Let the
  reader do the arithmetic.
- **Institutions talk, people mutter.** Officials speak in their power's
  voice; crews, dockhands and drifters undercut it.
- **No villains, only interests.** Every power is doing something awful for
  a reason it finds obvious.
- **Never explain the setting to the player.** They're a local. Nobody says
  "as you know, the Accord was signed..."
- **The numbers are the truth.** Prices, shortages and wrecks are what's
  real; everything said about them is spin.

## The premise

Humanity filled the solar system slowly and then stopped. There is no faster
than light, no aliens, no lost tech. Travel between planets is slow and
scheduled: you ride the cyclers, great ships on fixed loops that never stop,
and you fly your own hull only inside a planet's space. *(Cyclers:
`data/cyclers.lua`, [`cyclers.md`](cyclers.md).)* Whoever owns a loop owns
the timetable, and the timetable is politics.

Four powers sit in a long equilibrium that is dependency, not peace. None of
them can make everything it needs, each of them holds something the others
can't do without, and none can afford a war that would stop the cyclers. Each
runs on a belief that can't be disproved and a paper that repeats it daily.
*(Supply chain: one major supplier per good with one or two minors, so losing
a station slows a chain but doesn't stop it. That's the equilibrium in
mechanical form.)*

Between and beyond the powers: two companies, one cartel, one neutral port,
and a lot of people working for whoever's paying this week.

## The four powers

Each power has the same five headings so a writer can find things fast.

- **Lives on**: what it actually makes and holds, from the station data.
- **Tells itself**: the belief that justifies it.
- **To you**: how it treats the player in play (law, contraband, the paper).
- **Voice**: how its officials, ads and comms sound.
- **Names**: places, people, terms to reuse.

### The Estates (Earth, Venus, Mercury, Luna)

**Lives on.** Old Earth's money and the Inner System's high-tech: electronics,
composites and medicine from Jita Orbital Logistics (Earth), superconducting
coils from Thule Prime (Luna, Earth), avionics from Kepler Avionics Works
(Luna, Earth). Venus is the Garden, a terraformed world that stays habitable
only through constant maintenance, and the maintenance contracts are the
economy. Mercury is the foundry nobody visits: steel, engines and drones from
Terminator Station (Mercury) and Ashgrove Drone Foundry (Mercury). The Estates
run the Estates loop (Earth, Venus, Mercury, Antichthon).

**Tells itself.** That civilisation is a matter of manners, and the Estates
are where the manners are kept. Rank is not power, it's *taste*, and taste
can't be bought (though it can be inherited, married or awarded). The Houses
hold the Court; the Season is where rank is set in public; the Chancery hands
out the contracts. Mercury's technicians are free citizens who happen to be
redundant, and it would be impolite to mention them.

**To you.** You're a guest. Guests are welcome, guests are noticed, and
guests are written down. Standing with the Estates is gossip with
consequences. They outlaw the cartel's drugs and embargo Milliways outright:
the labs run on medicine bought out from under the Garden, and that's an
insult before it's a crime. *(Contraband: `T.drugBan`, embargo:
`Rep.STANCE`, police scan with Deep Scanners.)*

**Voice.** The Estates sniff and snoop. Warm, attentive, faintly appalled.
Every courtesy is also a record. Officials never say no; they say "how
interesting" and make a note.

- "Welcome to Elysium. We hadn't expected you, which is always delightful."
- "Your cargo has been admired by customs. They'll want to admire it again."
- The Gazette doesn't report crimes, it reports *lapses*.

**Names.** The Inner Worlds Gazette (Cressida Hale). Lord Chancellor Aurelian
Vane of the Chancery. Idris Calder, Master Founder of Mercury. The Venusian
Trust, the Estates' merchant house. Elysium and Daybreak Commons are where
people live; Estates Naval Yards (Earth) is where the navy is fitted out.
Ships are elegant, fragile and expensive to keep flying, like everything
else here.

### Zhuhai (Mars, Phobos, Deimos)

**Lives on.** Heavy industry. Steel, hull frames, guns and artillery come
from the Heaven-Ladder (Mars); actuators ship up through Zhuhai Logistics
(Mars). Shipyards on and around Mars build the heaviest hulls in the system.
Zhuhai runs the works loop (Mars, the Belt, the Shoals, Jupiter), which is
how its stims reach the spokes and how Jupiter's nitrates reach its
ammunition lines.

**Tells itself.** That labour is the only honest thing, and a state built on
it can't be wrong for long. The founding conglomerates rotate through the
Mandate so no single one can rule, which means none can decide anything.
Creed: "cast the mountains into the sea; boil the sea into heaven." Workers
are bound to their contracts but essential, which they're told is the
opposite of Mercury.

**To you.** You're a suspect who hasn't been charged yet. Every shortage is
sabotage and somebody did it; the Signal will find out who, and it may be
you. Zhuhai outlaws the cartel's drugs on paper and stays ambivalent to
Milliways in practice: the Mandate can't agree on a crackdown, and the spokes
run on stims. *(`Rep.STANCE`: ambivalent. Amphetamine crises follow
production pressure: [`drug-crises.md`](drug-crises.md).)*

**Voice.** Zhuhai accuses. Urgent, collective, slogan-heavy, always mid-
campaign. The first person plural is mandatory. Gratitude is mandatory too.

- "The Mandate thanks you for your contribution to the steel quota. The
  Mandate notes it was late."
- "Who benefits from the actuator shortage? Red Signal asks the question."
- Workers mutter in Dust-Worker slang; officials never repeat it.

**Names.** Red Signal (Lin Meirong). Delegate Wen Shaoqing, Speaker of the
Mandate. Gao Jiancheng, chairman of the Heaven-Ladder conglomerate. Zhuhai
Mandate Trading. Classes: Contract-Bearers, Dust-Workers, Ring-Rats. The poor
live in the spokes, the rich on the sunlit tier, and everyone visits the
Home-Gazing Terrace to look at Earth. The Star-Breaking Mine (Phobos, Mars)
and the Moon-Swallowing Yard (Deimos, Mars) are named the way Zhuhai names
everything: as if the moon had it coming. Ships are heavy and overbuilt.

### Jove, the Olympian Accord (Jupiter system)

**Lives on.** Atmosphere and service. Olympus (Jupiter) skims hydrogen and
deuterium; the Galilean moons each have a trade: Io acids, ceramics and
lasers at Pele Works and Loki Laboratory (Io, Jupiter); Europa water and
salt; Ganymede fertilizer, medicine and pods at Galileo Regio, Uruk Station
and Ganymede Outfitting Works (Ganymede, Jupiter); Callisto food and records.
Above all Jove sells *access*: it clears the big contracts, runs two loops
(the Jovian loop to Mars and Providence, the Accord outer run to Neptune and
Uranus), and takes a percentage of everything that passes. Every moon has a
customs house.

**Tells itself.** That it rules no one; it was hired. The Accord is a
federation of station-states with no capital and no head of state, a council
that rotates and deadlocks, and a navy that employs more people than it
protects. It holds together because a paying customer is cheaper than a war.
It is fair because it is priced, and anything priced is fair.

**To you.** You're a customer, which is the best and worst thing to be. Jove
tolerates the cartel (a customer is a customer and customers pay duty) and
outlaws its drugs mostly for the fine. Its police don't buy Deep Scanners;
Kyrakos doesn't spend on it. What Jove does not tolerate is arrears: miss a
payment and the Callisto Registry prints your impoundment as public record.
*(`T.policeNoScanner`: Jovian patrols inspect by eye. Milliways stance:
ambivalent.)*

**Voice.** Polite to the point of cruelty. Jove doesn't threaten and doesn't
lie; it informs you of consequences that already exist.

- "The Accord has no position on your cargo. It has a position on your
  invoice, which is overdue."
- Everything is framed as a service, including the navy.
- The Ledger reports bad news as a change in price and never adds an
  adjective.
- Olympus, Asgard, Valhalla, Kyrakos, Uruk: the mythic names are branding,
  not faith. Jove never says god, freedom or empire.

**Names.** The Jovian Ledger (Marisol Achterberg). Councillor Teodor Vey,
Presiding Councillor of the Accord. Hesper Okonkwo, skimmer baron of Olympus.
Kyrakos (Jupiter) is the customs house and the dispute court; docking law
nobody understands and everybody cites lives there. Ships are modular and
repairable, because Jove expects to bill you for the repair.

### The Diwan (Saturn, Titan, Enceladus)

**Lives on.** Chemistry. Titan is the chemical moon: Ephraim's Bounty
(Titan, Saturn) extracts the system's main supply of nitrates and
hydrocarbons; Abaddon (Titan, Saturn) turns them into explosives,
fertilizer and plastics; Gilgal Arsenal (Titan, Saturn) builds the missiles.
Rephidim (Enceladus, Saturn) makes siloxanes; Sinai Deep (Enceladus, Saturn)
works the brine. Nobody else makes enough of any of it. The Diwan runs the
Garden run (Venus, Saturn, Providence) and the Trust run (Saturn, Neptune,
Providence), so its goods reach everyone on the Diwan's timetable.

**Tells itself.** That it is a small, besieged, chosen people, keeping faith
in a hostile wilderness, owed a birthright the rest of the system keeps
trying to steal. That the moons were given, not taken. That every embargo
against it is persecution and every embargo it imposes is self-defence. The
faith is never named and is older and stranger than its public face; it
reads as vaguely Abrahamic and should stay that way. *(Writers: the
influences show through the names, the genealogies, the tithe, the cult of
the founding trek and the claim of victimhood from a position of strength.
Never state them.)*

Ephraim is the ruling tribe, on Titan; Manasseh the working tribe, on
Enceladus. The Trust holds the reserves as a sacred stewardship; the Qibla
Fund is its speculative arm. Outsiders are sojourners: welcome to trade,
never to belong. The Diwan seceded from Jove after a tariff war over its
exports and has never stopped describing that as an escape.

**To you.** You're a sojourner. You may buy, at their price. The Diwan
outlaws the cartel's drugs and embargoes Milliways outright: the cartel's
brine and chemistry are smuggled off its moons, which the Courier calls
theft from the faithful. *(`Rep.STANCE`: hostile. Hostile patrols shoot
hostile crews on sight in their own space.)* Its ships are sealed, precise
and not for sale.

**Voice.** Smug, spiteful, superior, and wounded about it. The Diwan
apologises for nothing and remembers everything. Officials speak as though
reading from a much older document.

- "The Diwan extends to the sojourner the courtesy owed to strangers. It is
  noted that this courtesy is rarely returned."
- "Nitrate prices reflect the burden of the faithful."
- The Courier publishes in two languages. The domestic edition argues with
  the government and is never translated.

**Names.** The Diwan Courier (Tamar Gilad). Grand Vizier Asher ben-Ephraim.
Elisheva Dor, mistress of the Enceladus brine works. Hyrum & Cohen, the
smallest of the four merchant houses, arbitraging small, frequent and careful
from Saturn Logistics (Saturn). Shiloh (Saturn) is the habitat; Zebulun's
Bounty (Saturn) the farm; Diwan Military Yards (Saturn) the shipyard. New
place names come from the same well as Gilgal, Rephidim and Sinai: wilderness
stops, camps, wells, borders.

## The others

**Ceres Concern (Ceres, Providence).** The Belt's company. Ice, water, drills
and reactors from Ceres Dock (Ceres); explosives from Ceres Logistics (Ceres);
deuterium cracking and canisters at the new quarry works (Ceres quarry,
Ceres); electronics and coils at Lumen Fabrication (Providence). Named for
the goddess of agriculture and the worry that comes with explosives. Valentina
Roux is Chief Executive. The Beltway (Desmond Achebe) is the only paper read
everywhere, because it only prints prices. *(`everywhere = true` in
`data/outlets.lua`.)* Voice: chirpy shareholder letter.

**Providence (the Belt).** The neutral port, built jointly by the Estates and
Zhuhai as a gesture of reconciliation and run by a commission that agrees on
nothing. It's the hinge of the system: four loops call there, and most of
Saturn's goods change cyclers there. *(Ring loop, Garden run, Trust run,
Jovian loop.)* The one place where both inner powers' favour matters at once.

**Bowman Atmospherics (Uranus).** A chartered company town of shareholder
families: UAE-4, UAE-7 and UAE-9, numbered not named. Industrial gases,
hydrogen, plastics and a little of everything chemical. Plain, practical,
suspicious of outsiders; crews are contractors on fixed rotations. Ingrid
Bowman-Tsai is Chief Executive. Bowman runs its own charter line to its
customers (Earth, Providence, Uranus). Voice: a safety briefing.

**Milliways (the Shoals, Cordelia, Antichthon, Pluto).** The cartel, though
it would say hospitality group. Cinder Works (the Shoals) makes the drugs and
most of the system's cheap ammunition; Antichthon Gardens grows the moss;
Shoals Freeport, Cordelia Freeport (Cordelia Drift, Uranus) and Milliways
Freeport (Milliways, Pluto) are where anyone can dock and the grey market
lives. Marcus Quell is the Proprietor; Dr. Imre Kasza, the Chemist; The Black
Sheet (Juno Sable) is the paper. Pirates call it home and raiders don't raid
there. *([`cartel.md`](cartel.md), [`drug-crises.md`](drug-crises.md).)*
Voice: a good host who knows exactly what you owe.

**Triton (Neptune).** The last stop. Hydrocarbons from the ice, bonded
warehouses, cold storage for cargo and people who don't want to be found.
Black Hexagon Group trades out of here. Nobody owns Triton, which everyone
treats as an oversight.

**Thule Prime (Luna, Earth).** Settled by the descendants of an old ideology,
isolated for centuries, now an Estates coil works and a shabby remnant nobody
takes seriously. Also on Luna: the Apollo Heritage Foundation (Luna, Earth),
the far-side Clavius observatories (the system's deep-space tracking network)
and an Estates legation that works as a tripwire in a nice suit.

**The Hollow (unbuilt).** Abandoned Belt stations where people who left the
economy for good live; nothing there can be owned. A fit for a hidden site
(`data/sites.lua`).

## How the lore maps to play

| The lore says | The game does |
|---|---|
| The equilibrium is dependency | One major and one or two minor suppliers per good; losing one slows a chain |
| Jove clears the big contracts | Jupiter's logistics and customs stations; the Jovian Ledger covers prices |
| Whoever owns a loop owns the timetable | Each cycler loop has an owner faction (`data/cyclers.lua`) |
| Stims run the spokes, fentanyl follows hunger, moss follows peace | Drug crises driven by docked traffic, food, and wildcat absence |
| Jove's police don't look hard | `T.policeNoScanner.jove` |
| The papers repeat the belief | Each power's outlet (`data/outlets.lua`) and its editor notable |
| Kill a notable, change the world | `src/worldstate.lua`, [`notables.md`](notables.md) |
| Hostile powers shoot on sight | `Rep.stance` hostile: patrols fire on crews in their own space |

## Timeline

Order only, until a calendar is chosen:

1. Venus is terraformed; the Houses that paid for it become the Estates.
2. Mars declares independence and fights over the Ladder.
3. The Jovian stations fight their wars and sign the Accord.
4. The Diwan secedes from Jove; a tariff war settles into cold peace.
5. The first cyclers run; the loops are divided among the powers.
6. Providence is built as a reconciliation; the commission begins disagreeing.
7. The Long Equilibrium, which is now.

## Open questions

- The Estates' merchant house is the Venusian Trust, and the Diwan's reserve
  is also the Trust (and owns the Trust run). One of them should be renamed.
- The Hollow and any Neptune faction exist only on paper.
- Bowman, Ceres and Providence voices are sketched in one line each.

## Not used

- **The "Standing / Quiet / Bloom" cult**: a placeholder Shoals faction from
  before the Shoals existed. Dropped.
- **Mass drivers**: replaced by cyclers.
- **Reactor tiers (chemical / fission / fusion)**: a systems question, not
  lore.
