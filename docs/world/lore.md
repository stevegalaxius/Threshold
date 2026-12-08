# Setting and lore

The writing bible for Threshold: the ideas behind each power, written so news, comms, hails and quests can hang off them. It deliberately names almost nothing. Stations, ships and people in the game are placeholders that live in the game data; when this doc invents a better name, the game follows the doc.

## Tone

Dry, satirical, played straight. Nobody in this setting is in on the joke: the powers believe their own copy, the papers print it with a straight face, and the joke is the distance between what they say and what the freight board shows. Keep the rough edge of a video game. The player hauls cargo and shoots people for money, and the writing can admit that without winking.

- **Say less.** One flat sentence beats a paragraph of colour.
- **Institutions talk, people mutter.** Officials speak in their power's voice; crews, dockhands and drifters undercut it.
- **No villains, only interests.** Every power is doing something awful for a reason it finds obvious.
- **Never explain the setting to the player.** They're a local.
- **The numbers are the truth.** Prices, shortages and wrecks are what's real; everything said about them is spin.

## The premise

Humanity filled the solar system slowly and then stopped. No faster than light, no aliens, no lost tech. Travel between planets is slow and scheduled: you ride the cyclers, great ships on fixed loops that never stop, and fly your own hull only inside a planet's space. Each loop belongs to a power, which sets its schedule and decides who rides it.

Four powers sit in a long equilibrium of mutual interdependency. None can make everything it needs, each holds something the others can't do without, and none can afford a war that would stop the cyclers. Each runs on a belief that can't be disproved and a paper that repeats it daily.

Between and beyond them: the Brand, three companies, a neutral port, and a lot of people working for whoever's paying this week.

## How the system is organised

**Four powers** each hold a planet and its moons, a navy, a paper, a merchant house and a share of the cycler loops. None can make everything it needs.

**The Brand** is the fifth faction: a cartel with territory but no planet. It holds freeports on the margins and lives off the powers' habits and their pirates.

**Secondary powers** are companies or ports with a body or two each. They have a voice but no navy, and they live off contracts with the powers. Only Ceres Concern and Providence field police; Bowman's and Black Hexagon's space is policed by nobody.

| Faction | Kind | Holds | Runs | Stance to the Brand |
|---|---|---|---|---|
| The Estates | power (Houses, a Chancery) | Earth, Luna, Venus, Mercury | Estates loop | hostile |
| Zhuhai | power (state conglomerate, the Mandate) | Mars, Phobos, Deimos | Zhuhai works loop | ambivalent |
| Jove | power (federation of station-states, the Accord) | Jupiter and the Galileans | Jovian loop, Accord outer run | ambivalent |
| The Diwan | power (dynasty, the Trust holds reserves) | Saturn, Titan, Enceladus | Garden run, Trust run | hostile |
| The Brand | cartel | the Shoals, Antichthon, Cordelia Drift (Uranus), Milliways (Pluto) | Pluto run | n/a |
| Ceres Concern | company | Ceres, and Quarry Ore Depot (Quarry, Providence) | none | neutral |
| Bowman Atmospherics | company | Uranus, Titania | Bowman charter | hostile |
| Black Hexagon | warehouse and debt holder; Red Meridian is its shipbuilding ward, a lore name under the same umbrella | Neptune's space and Triton | none | neutral |
| Providence | neutral port | the Providence area, Lumen Fabrication (Providence) included | Ring loop | neutral |

A Brand-hostile faction embargoes its stations and its patrols shoot its crews on sight. Ambivalent and neutral factions trade with it like anyone else.

## The cyclers

**What they are.** There are no private interplanetary drives. A cycler is a huge wheel of a station on a fixed loop of planets that it rides one way forever without stopping. Nine loops run (`data/cyclers.lua`); each belongs to a faction, which names it and decides what it is for.

**How they move.** At each stop a hull makes one pass through the planet's space: it drifts in slowly from the edge on the bearing of the planet it came from (the boarding window, 60 to 90 s), falls toward the planet faster and faster, is flung round the far side, and leaves toward its next stop. In a belt system (Ceres, Providence, the Shoals) it arcs above or below the rock instead. Then it rides deep space to the next stop: about 1 to 6 minutes, longer the further apart the planets are at that moment. Busy loops run several hulls spaced evenly, so a stop sees one every 6 to 10 minutes; the Pluto run has a single hull.

**How you ride one.**

1. Check the Cyclers tab at any station: the next departures on each loop, where each goes and when it gets in.
2. Fly out into system space. The passing hull is a wheel on the screen, on the compass strip and on the system map with its pass dotted.
3. Catch it during the slow drift and match its speed. Then you cross into its map and are carried along. Too fast and you bounce off the hull.
4. Dock at one of its berths (it has no hangar, no market and no services yet), or just stay inside its map. You stay with it through the ride.
5. At your stop, undock and fly out into that planet's space while it passes. Change loops at any stop to reach anywhere; the longest trip, Ceres to Pluto, is under two hours.

NPCs ride the same hulls on the same schedule, online or offline, so a hull arriving brings traders, haulers and raiders with it.

**Why they matter.** The cyclers are the setting's spine. Every good and every person between planets rides a power's loop, on its timetable, so owning a loop is owning a trade route, and stopping the cyclers would starve everyone. That is the equilibrium. For the player, the timetable is the rhythm of the game: you plan trades round departures, and a missed hull costs ten minutes.

| Loop | Owner | Stops |
|---|---|---|
| Estates loop | Estates | Earth, Venus, Mercury, Antichthon |
| Ring loop | Providence | Earth, Mars, Providence |
| Bowman charter | Bowman | Earth, Providence, Uranus |
| Zhuhai works loop | Zhuhai | Mars, Ceres, the Shoals, Jupiter |
| Jovian loop | Jove | Jupiter, Mars, Providence |
| Garden run | Diwan | Venus, Saturn, Providence |
| Trust run | Diwan | Saturn, Neptune, Providence |
| Accord outer run | Jove | Jupiter, Neptune, Uranus |
| Pluto run | the Brand | Uranus, Pluto, Neptune |

Mechanics and code: [cyclers.md](cyclers.md).

## The four powers and the Brand

Each power is written the same way: **the idea** everything hangs off, **how it works**, **the lie** where the idea and reality part, **dealing with them** as an outsider, **economics**, and **voice**.

### The Estates (Earth, Venus, Mercury, Luna)

**The idea.** Power doesn't come from money, it comes from *taste*, and taste can't be bought.

**How it works.** The Estates are Old Earth's hereditary Houses: the people who control the money and the Inner System's legacy technology empire. The Houses paid to terraform Venus into a modern day Versailles - a world that stays habitable only through constant maintenance. Mercury is the fully automated industrial centre that makes the Garden possible: a skeleton crew of engineers in one habitat keeps the machines running, and nobody else would be caught dead visiting. The Estates' high technology, their ships, their avionics and their medicine all come out of this arrangement: elegant, fragile and expensive to keep flying, like everything else here.

**The lie.** The Estates are the oldest power and, in real terms, the poorest. The Houses are deep in debt to Jove and the Diwan, and they keep borrowing because their lenders believe they're still rich. Venus is quietly starting to rot and no House will admit it, because admitting it would cost them everything.

**Dealing with them.** You're a guest. Guests are welcome, as long as they follow the rules and expectations, but every single thing you do is under the watchful eye of people ready to stab you in the back. Your standing with the Estates depends on what people say about you. They ban the cartel's drugs and won't trade with the cartel at all: the drug labs run on medicine bought out from under the Garden, and the Estates take that personally. Their police scan thoroughly.

**Economics.** _To write._ Makes: ships and avionics (Mercury, Venus, Earth yards), electronics, medicine, titanium, food. Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Venusian Esteem, at Venus Logistics (Venus). How it pays for itself: _to write_.

**Voice.** The Estates sniff and snoop. Warm, attentive, faintly appalled. Condescending by default, always gossiping, and happy to ruin you when it's worth their while.

- "The Chancery has your application. It will be considered if none of the applicants are preferred."
- "We heard about your last contract before you did. Such a shame."
- Their paper is a society column: who's in favour this Season, who's been dropped, and which House won which contract.

### Zhuhai (Mars and its moons)

**The idea.** Labour is the only honest thing, and a state built on labour is the most honest state of all.

**How it works.** Zhuhai is a nationalized corporate conglomerate run by a board of directors that built the heavy industry of the solar system centuries ago. Steel, frames, big guns, and the heaviest hulls in the system. Its workers are celebrated, but little more than indentured servants - the opposite of Mercury. The poor live in the cramped and dark spokes, the rich on the sunlit tier. Ships are heavy and overbuilt. Zhuhai names things the way it builds them - grandiose and under-engineered. "Cast the mountains into the sea; boil the sea into heaven."

**The lie.** A state that can't decide anything still has to explain why nothing works, so every shortage is sabotage and somebody did it. The Mandate can't agree on a crackdown on the cartel's stims, because the workers in the spokes need them to meet their quotas.

**Dealing with them.** You're a suspect who hasn't been charged yet. The drugs are illegal on paper and tolerated in practice; Zhuhai neither embargoes the cartel nor trusts it. When production is pushed hard, the stims flow, and the paper goes looking for someone to blame. It may be you.

**Economics.** _To write._ Makes: hulls, steel, guns and ammunition on the Heaven-Ladder (Mars), titanium (Phobos). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Zhuhai Mandate Trading, at Zhuhai Logistics (Mars). How it pays for itself: _to write_.

**Voice.** Zhuhai accuses. Urgent, collective, slogan-heavy, always mid-campaign. Officials always say "we" and always expect thanks.

- "The Mandate thanks you for your contribution to the steel quota."
- "Who benefits from the shortage? We ask the question."
- Workers mutter in slang; officials never repeat it.

### Jove, the Olympian Accord (Jupiter)

**The idea.** Jove rules no one. It was hired.

**How it works.** The Accord is a federation of laissez-faire station-states sitting on the biggest resource pool in the solar system that sees no need to tap into it at all when they can just tax you instead. It manufactures on what people need - fuel and high volume commodities, because that's how you get people to visit.  Jupiter is skimmed for gases, and each Galilean moon has a trade: Io acids and ceramics, Europa water and salt, Ganymede fertilizer and fittings, Callisto food. Above all Jove takes a percentage of everything that passes. There's no mythology here, Olympus, Asgard, Valhalla, are brands, not beliefs.

**The lie.** Jove believes its system is fair because it's priced, and anything priced is fair. It holds together because trading with someone is cheaper than fighting them. The Diwan was once part of the Accord and left after a tariff war over its exports; Jove still doesn't understand why they left.

**Dealing with them.** You're a customer. Jove tolerates the cartel: a customer is a customer, and customers pay duty. The drugs are illegal mostly for the fine, and its police don't even buy scanners. What Jove does not tolerate is arrears. Miss a payment and your impoundment is printed as an advertisement for someone to buy it.

**Economics.** _To write._ Makes: fuel and gases (Olympus, Jupiter), acids and ceramics (Io), water and alkalines (Europa), fertilizer and fittings (Ganymede), food (Callisto). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none, by design: Jove taxes the trade instead of speculating in it. How it pays for itself: _to write_.

**Voice.** A salesman. Greed is said out loud and treated as a virtue; everything is a deal, and every deal comes with fees.

- "What's in the hold? I might have a buyer. For a cut."
- "The fine is two thousand. Or sell me the cargo, and there's no fine."
- "You hauled for the Diwan last month. What did they pay you? We'll pay more."

### The Diwan (Saturn)

**The idea.** A small, besieged, chosen people, keeping faith in a hostile wilderness, owed a birthright the rest of the system keeps trying to steal.

**How it works.**  A closed dynasty organized by tribalism. The Trust holds the reserves as a sacred stewardship and sells the system just enough to keep everyone dependent that sees no moral quandary in sabotage.  Titan gives up the system's main supply of nitrates and hydrocarbons and turns them into explosives, fertilizer, plastics and missiles; Enceladus works brine and siloxanes. Nobody else makes enough of any of it, and the Diwan runs the cycler loops that carry it, so its goods reach everyone on the Diwan's timetable.

**The lie.** The moons were given, not taken. Every embargo against the Diwan is persecution and every embargo it imposes is self-defence. It seceded from Jove after a tariff war and has never stopped describing that as an escape. The faith is never named and is older and stranger than its public face; it reads as vaguely Abrahamic and should stay that way.

**Dealing with them.** You're a sojourner. You may buy, at their price. The Diwan bans the cartel's drugs and won't trade with the cartel: the cartel's brine and chemistry are smuggled off its moons, which its paper calls theft from the faithful. Its patrols shoot enemies on sight.

**Economics.** _To write._ Makes: nitrates, hydrocarbons, explosives, fertilizer, plastics, missiles (Titan), brine and siloxanes (Enceladus). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Hyrum & Cohen, at Saturn Logistics (Saturn). How it pays for itself: _to write_.

**Voice.** Smug, spiteful, superior, and wounded about it. The Diwan never apologises and holds grudges. Officials speak in formal, archaic language.

- "The Diwan extends to the sojourner the courtesy owed to strangers. It is noted that this courtesy is rarely returned."
- "Nitrate prices reflect the burden of the faithful."
- Its paper publishes in two languages for a reason, the public face is a cultivated image to manipulate in favor of its internal policies.

### The Brand (the Shoals, Antichthon, Cordelia Drift, Milliways)

**The idea.** Everything the Brand owns carries its mark: its goods, its ships, its stations and its people.

**How it works.** The Brand began as a trading charter for the outer system and took the charter further than any of the powers wanted. Today it is a company with its own fleet, its own territory and its own law: the freeports in the Shoals, at Cordelia, at Antichthon and past Pluto, where anyone can dock and nobody asks questions. It makes and sells stims where crews are overworked, opioids where food is short, and moss where things are quiet. The pirates of the outer system work under its protection: they raid everyone else, sell their loot through its fences, and leave Brand traffic alone.

**The lie.** The Brand calls itself a company, not a state, and certainly not a crime syndicate. It has never declared war on anyone because it's at war with everyone. It profits from the powers' worst habits while actively feeding into them.

**Dealing with them.** The Brand keeps every deal to the letter. Its debts are collected in full, by whatever means it takes. A pilot who owes the Brand is coerced under threat of violence, not taxes. The Estates, the Diwan and Bowman are at war with it and won't trade with its stations; Zhuhai and Jove do business with it quietly. Carrying its product into a power's space is smuggling.

**Economics.** _To write._ Makes: amphetamines and fentanyl at Cinder Works (the Shoals), moss at Antichthon Gardens (Antichthon), ammunition. Needs: medical supplies, nitrates, alkalines, acids, fertilizer. Sells to / buys from: _to write_. Merchant house: none; pirate loot goes through fences. How it pays for itself: _to write_.

**Voice.** Proprietary. Its terms aren't up for discussion. It talks about people, ships and places as things it owns or doesn't own yet, and it is quietly sure that everything ends up under its mark sooner or later.

- "You're carrying our product. That makes you our responsibility."
- "Raiders hit your convoy? They wouldn't have, under our mark."

## The secondary powers

Written the same way as the powers, but shorter.

### The Concern (Ceres)

**The idea.** War profiteering, done openly and on a large scale.

**How it works.** Ceres Concern sells explosives, the precursors of every warhead and shell in the system, to all four powers in bulk. It is the Brand's business partner, selling it chemistry and buying its haulage, then sells the powers the materials to rebuild what the Brand's pirates blew up. Its executives are a revolving door of government advisers from the four government.

**The lie.** The Concern presents itself as the neutral company that keeps the Belt working, but it has a direct financial interest in things falling apart.

**Dealing with them.** The easiest employer in the system for a newcomer. The Concern is always hiring and has the most work right after something goes wrong. It pays well, but slowly.

**Economics.** _To write._ Makes: ice, water, metal, explosives, drills and reactors (Ceres). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none, by design: it sells under contract, not on speculation. How it pays for itself: _to write_.

**Voice.** Everyone's most loyal partner. The Concern is a patriot for whoever it's talking to: it borrows each power's slogans and values, flatters its cause, and means every word, to every side, at the same time.

- In the Estates' paper: "Proud supplier to the Estates navy." The same week, in Zhuhai's: "Proud supplier to the Mandate's defence."
- To a Jovian buyer: "Best rates in the system, and we'll match any quote." To the Diwan: "We stand with the faithful."
- "We supply your patrols and the people they're fighting. Both contracts are delivered on time."

### Bowman Atmospherics (Uranus)

**The idea.** A good company makes good people, and the company decides what good means.

**How it works.** Bowman Atmospherics skims gas and hydrogen from Uranus and makes a little of everything chemical. It was founded by a family who believed industry was a moral project, and the company still runs on that belief. Its stations are numbered, not named, because the founder thought names encouraged vanity. The founding families hold the shares; the crews are contractors on fixed rotations who live in Bowman's housing for as long as Bowman employs them.

**The lie.** Bowman says it looks after its people like a family. It does, as long as they behave: the housing, the schooling and the healthcare all end with the contract. The families call it generosity; the contractors know it's leverage.

**Dealing with them.** Bowman deals with outsiders because it has to and doesn't hide that it disapproves of them. It follows procedure exactly, checks every figure twice, and expects you to do the same. It wants nothing to do with the Brand's product and considers anyone who carries it a bad influence.

**Economics.** _To write._ Makes: gases, fuel, plastics, engines (Uranus), nitrates, explosives, fertilizer (Titania). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none. How it pays for itself: _to write_.

**Voice.** Wholesome and paternal. Bowman talks to you like a well-meaning headmaster: it wants what's best for you, has already decided what that is, and is disappointed when you disagree.

- "Your contract has been reviewed. Please collect your belongings from company hangar by the end of the rotation."

### Red Meridian (Triton, Neptune)

**The idea.** A family business that was always going to pay off next decade.

**How it works.** The Harland family founded Red Meridian at Triton alongside Black Hexagon, as the industrial half of the same venture: Black Hexagon would store, the Harlands would build. Black Hexagon prospered; the Harlands never did. Red Meridian lays composite hull frames, slowly and expensively, and sells them to anyone who will wait. It has never turned a real profit and has never been popular, and it survives because Black Hexagon keeps buying its debt, its stock and its surplus.

**The lie.** The family talks as if Red Meridian is an independent house of builders with a long tradition. It is Black Hexagon's ward, kept because owning a shipbuilder nobody watches is useful.

**Dealing with them.** Polite, proud and short of money. They take any order and deliver it late.

**Economics.** _To write._ Makes: composite hull frames, hydrocarbons (Triton). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Black Hexagon Group, at Triton Logistics (Triton, Neptune). How it pays for itself: _to write_.

**Voice.** Old money that ran out. Dignified, a little wounded, always about to turn the corner.

- "Our frames are laid by hand, the way they always have been. Delivery is estimated."
- "The family thanks you for your patience, and for your deposit."

## Places

**Providence (the Belt).** The busiest port in the system, built by the Estates and Zhuhai as a gesture of reconciliation. It is run by a commission whose votes are shared out each year by how much cargo each power moved through the port. The founders still hold seats, but the Diwan and Jove ship far more through Providence, so they hold most of the votes. Every power keeps an embassy there, and because nobody can be attacked on Providence, it's where the powers' leaders meet, and where they spy on each other.

**Black Hexagon (Triton, Neptune).** A distant cold storage warehouse and slush fund. Black Hexagon buys whatever is cheap anywhere in the system, stores it in Triton's cold warehouses, and sells only when somewhere runs short, at crisis prices. It also buys up debt, including loans the Estates' Houses owe to Jove and the Diwan, which gives it quiet leverage over the oldest power in the system. Its owners are mysterious and make themselves scarce.

## Timeline

Order only, until a calendar is chosen:

1. Venus is terraformed; the Houses that paid for it become the Estates.
2. Mars declares independence and fights over the Ladder.
3. The Jovian stations fight their wars and sign the Accord.
4. The Diwan secedes from Jove; a tariff war settles into cold peace.
5. The first cyclers run; the loops are divided among the powers.
6. The Estates and Zhuhai build Providence together as a reconciliation.
7. The Long Equilibrium, which is now.

## How the lore maps to play

| The lore says | The game does |
| --- | --- |
| The equilibrium is dependency | One major and one or two minor suppliers per good; losing one slows a chain but doesn't stop it |
| Whoever owns a loop owns the timetable | Each cycler loop has an owner faction (`data/cyclers.lua`) |
| Estates, Diwan and Bowman won't deal with the cartel | Hostile stance and embargo (`Rep.STANCE`) |
| Zhuhai and Jove tolerate it | Ambivalent stance |
| The four powers ban the drugs | `T.drugBan`, plus any faction hostile to the Brand |
| Jove's police don't buy scanners | `T.policeNoScanner` |
| Stims, opioids and moss sell where crews are overworked, food is short, or things are quiet | Drug crises (`docs/world/drug-crises.md`) |
| Each power has a paper that repeats its belief | Outlets and their editors (`data/outlets.lua`, `docs/world/notables.md`) |
| Hostile powers shoot on sight | Hostile patrols fire on crews in their own space |

## Placeholders in the game

Station, ship, company and person names in the game are placeholders. They live in `docs/stations.md` and `data/notables.lua`, not here.
