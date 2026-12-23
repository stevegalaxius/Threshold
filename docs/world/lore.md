# Threshold: setting and lore

This is the setting bible for *Threshold*. It describes the institutions, interests and habits that generate the game's news, communications, contracts and encounters. It is not an encyclopedia and should not name every station, ship or person. Those belong in the game data. Where this document establishes a name or fact, the game should follow it.

## Tone and writing

The setting is dry, satirical and played straight. Institutions present their interests as principle; newspapers repeat the approved account; prices, shortages and wrecks tell a less flattering story. Some people know perfectly well that they are selling a fiction. Others believe their own explanations. Nobody turns to the player to explain the joke. It is still a game about hauling cargo and shooting people for money; the writing need not disguise that or wink at it.

- **Be concise.** A flat sentence is usually stronger than a paragraph of colour.
- **Institutions speak in their own language.** Officials use the vocabulary of their power. Workers, crews and drifters have their own slang and rarely speak in slogans.
- **Interests come before alignment.** A faction can do useful work, keep its promises and still behave appallingly. Its motives should make sense to the people benefiting from them.
- **The player is local.** Do not explain ordinary institutions, customs or political assumptions as though the player has never encountered them.
- **Material facts cut through the rhetoric.** Prices, inventories, delivery dates, shortages and wrecks are more reliable than official statements.
- **Do not make every faction self-deceiving.** Some sincerely believe their public account; others use it knowingly. The important thing is that they all have reasons to keep using it.

## The premise

Humanity spread through the solar system slowly and then stopped. There is no faster-than-light travel and no lost technology waiting to be found. Until a year or two ago, there was no alien life either. The system is settled, industrialized and interdependent, but distance still governs it.

A mummified alien megafauna — enormous, inert, biologically opaque and materially worthless — is in orbit around Pluto. Nobody disputes that it is there or that it was once alive. No one can say what it was for, how it lived, or where it came from, and study has yielded nothing. The argument is over what it means, and each power manages that in its own way: the Estates file it as unclassifiable, the Diwan denies it belongs to anyone. As the game begins, the reactions are coming to a head. It reads as flesh with no word — the form of something that meant something, with no meaning anyone can get out of it. It is the engine of the four faction questlines ([questlines.md](questlines.md)).

Travel between planets is slow and scheduled. Passengers and bulk cargo travel on cyclers: large ships that follow fixed loops and do not stop. Smaller ships operate within planetary space and handle local traffic and transfers. Each loop has an owner, and that owner controls its schedule and access.

Four states maintain a long equilibrium because none can supply everything it needs and each controls goods, infrastructure or routes the others cannot readily replace. They compete constantly, but a war that stopped the cyclers or destroyed a critical supply chain would hurt the aggressor as much as its enemies.

The Brand operates outside that arrangement. It is a cartel with its own territory, commercial network and armed protection. Beyond the four states and the Brand are independent companies, neutral ports, smaller operators and people who work for whoever is paying.

## The opening and the player

A year or two before the game (kept vague on purpose), a small outfit hired a tug crew to catch what looked like a metallic asteroid passing Pluto and push it into orbit. Metal is a prize that far out. It moved too easily for its size, and it was not an asteroid. One of the crew told a journalist on Providence, and the major papers picked the story up, each in its own version.

Pluto had one cycler, small and poor, because nobody went there. It still runs. Once there was something to sell, Jove built a second, bigger one on the route.

The player sees this in a cutscene and perhaps a few short dialogue scenes before play starts, in the manner of the truck intro in *S.T.A.L.K.E.R.: Shadow of Chernobyl*. The script is still to be written.

- **The player is not in it.** They have no link to the body, the crew or the journalist. They start as nobody, which is why the powers can use them and deny it. Trust is earned by working.
- **People push them into being a savior.** The player never claims it and the game never confirms it. By the end they are the only one who has worked inside all four powers, and others read into that whatever they need.
- **They mirror the body.** Both are blanks that people project meaning onto. Nobody in the game points this out.
- **Exact about the job, vague about the body.** Who hired the crew, what they flew and what went wrong get straight answers. What the body is, where it came from and why it was passing never do.

Catching drifting rocks is meant to be work the player can do too (B-112).

## How the system is organised

**Four powers** each hold a planet and its moons, a navy, a paper and a share of the cycler loops; all but Jove keep a merchant house. None can make everything it needs.

**The Brand** is a cartel, not a fifth state: with territory but no planet. It holds freeports on the margins and lives off the powers' habits and their pirates.

**Secondary powers** are companies or ports with a body or two each. They have a voice but no navy, and they live off contracts with the powers. Only Ceres Concern and Providence field police; Bowman's and Black Hexagon's space is policed by nobody.

| Faction | Kind | Holds | Runs | Stance to the Brand |
|---|---|---|---|---|
| The Estates | power (Houses, a Chancery) | Earth, Luna, Venus, Mercury | Estates loop | hostile |
| Zhuhai | power (state conglomerate, the Mandate) | Mars, Phobos, Deimos | Zhuhai works loop | ambivalent |
| Jove | power (federation of station-states, the Accord) | Jupiter and the Galileans | Jovian loop, Accord outer run | ambivalent |
| The Diwan | power (dynasty, the Trust holds reserves) | Saturn, Titan, Enceladus | Garden run, Trust run | hostile |
| The Brand | cartel | Tombstone, Antichthon, Cordelia Drift (Uranus), Milliways (Pluto) | Pluto run | n/a |
| Ceres Concern | company | Ceres, and Quarry Ore Depot (Quarry, Providence) | none | neutral |
| Bowman Atmospherics | company | Uranus, Titania | Bowman charter | hostile |
| Black Hexagon | warehouse and debt holder; Red Meridian is its shipbuilding ward, a lore name under the same umbrella | Neptune's space and Triton | none | neutral |
| Providence | neutral port | the Providence area, Lumen Fabrication (Providence) included | Ring loop | neutral |

A Brand-hostile faction embargoes its stations and its patrols shoot its crews on sight. Ambivalent and neutral factions trade with it like anyone else.

## The cyclers

**What they are.** There are no private interplanetary drives. A cycler is a huge wheel of a station on a fixed loop of planets that it rides one way forever without stopping. Nine loops run (`data/cyclers.lua`); each belongs to a faction, which names it and decides what it is for.

**How they move.** At each stop a hull makes one pass through the planet's space: it drifts in slowly from the edge on the bearing of the planet it came from (the boarding window, 60 to 90 s), falls toward the planet faster and faster, is flung round the far side, and leaves toward its next stop. In a belt system (Ceres, Providence, Tombstone) it arcs above or below the rock instead. Then it rides deep space to the next stop: about 1 to 6 minutes, longer the further apart the planets are at that moment. Busy loops run several hulls spaced evenly, so a stop sees one every 6 to 10 minutes; the Pluto run has a single hull.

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
| Zhuhai works loop | Zhuhai | Mars, Ceres, Tombstone, Jupiter |
| Jovian loop | Jove | Jupiter, Mars, Providence |
| Garden run | Diwan | Venus, Saturn, Providence |
| Trust run | Diwan | Saturn, Neptune, Providence |
| Accord outer run | Jove | Jupiter, Neptune, Uranus |
| Pluto run | the Brand | Uranus, Pluto, Neptune |

Mechanics and code: [cyclers.md](cyclers.md).

## The four powers and the Brand

The four states are the Estates, Zhuhai, Jove and the Diwan. The Brand is not a fifth state and is not part of their equilibrium. It is a cartel whose commercial network has acquired some of the attributes of a state: territory, rules, transport, protection and the ability to enforce its agreements.

Each major faction is described through the same questions. **The idea** is the principle it uses to justify itself. **How it works** explains its material basis. **Internal order** describes who holds authority and how it is exercised. **The bargain** identifies what the faction genuinely provides and what people must accept in return. **The lie** is the gap between its public account and its conduct; the faction may or may not believe its own account. **The ethical conflict** is what the faction genuinely does well, set against what it costs. **External relations** describes what it needs from other powers and what it is prepared to do to them. **Territory and protection** explains how its authority is enforced. **Dealing with them** describes the player's practical position. **Economics** is what it makes, needs and lives on (to be filled in). **Voice** guides the writing.

Not every entry needs every heading in every future revision. Add a section only when it explains something distinct. Do not repeat the same fact under several headings.

### The Estates (Earth, Venus, Mercury, Luna)

**The idea.** Money buys things. Taste decides what is worth having, and taste cannot be bought.

**How it works.** The Estates are the hereditary Houses of Old Earth and the owners of the Inner System's legacy technology empire. Their wealth is tied up in property, institutions, patents and assets whose value depends on the reputation of the Houses that control them. They paid to terraform Venus into the Garden, a cultivated world that remains habitable only through constant maintenance. Mercury is the automated industrial centre that supplies much of the Garden's material foundation, kept running by a skeleton crew of engineers in a single habitat. It is essential, unpleasant and beneath the notice of anyone who can afford not to visit. The Estates' advanced ships, avionics and medicine come out of this system: precise and capable, but expensive to maintain and dependent on specialist knowledge.

**Internal order.** The Houses are hereditary and competitive, not a united aristocracy. They contend for appointments, contracts, marriages, prestige and access to the Chancery. A House name opens doors, but reputation determines which doors remain open. Technical knowledge is real and accumulated over generations; command of it is still filtered through lineage and social standing. The Houses preserve institutions that few others can operate, but their rivalry encourages waste, duplication and the concealment of failure. Experts do the work. The Houses decide who is entitled to direct it and take credit for it.

**The bargain.** The Estates maintain institutions of medicine, engineering and research that are among the best in the system. Their accumulated expertise would be impossible to reproduce elsewhere. In return, access is controlled by status, money and personal favour. The system protects rare knowledge while reserving its best benefits for people the Houses consider worthy of them.

**The lie.** The Estates claim that taste, rather than money, determines worth. In practice, inheritance and wealth decide who gets to define taste. The Houses are asset-rich and cash-poor, deeply indebted to Jove and the Diwan, and still borrow against the assumption that their name is good for it. Venus is beginning to fail in ways that cannot be repaired by appearances alone. No House wants to acknowledge the scale of the problem, because their collateral is nearly entirely a confidence game.

**The ethical conflict.** The Estates' social hierarchy actually works remarkably well at preserving certain kinds of expertise and infrastructure. The moral problem is that that access is restricted and the people who maintain the civilization receive very little of its benefits.

**External relations.** The Estates need Zhuhai's heavy manufacturing and depend on Jove and the Diwan for credit, materials, and chemical inputs. They look down on the powers whose products keep their own institutions functioning. Their hostility to the Brand is both political and personal. Brand laboratories buy medical supplies that would otherwise go to the Garden and turn them into illicit drugs. The Houses regard this as theft from an institution they consider part of their inheritance. They will not trade with the Brand, even when doing so would be convenient.

**Territory and protection.** Access is governed by status and invitation. The Estates' police use thorough scanning and formal scrutiny; House influence and private security make it difficult to tell where public authority ends and private interest begins. An outsider can be admitted, watched, favoured or excluded without being told which decision has been made.

**Dealing with them.** You are a guest. A guest is welcome while useful, presentable and properly introduced. Work can improve your standing, but an association can damage it just as quickly. The Estates prohibit Brand drugs and refuse to trade with the cartel. Their police scan thoroughly.

**Economics.** _To write._ Makes: ships and avionics (Mercury, Venus, Earth yards), electronics, medicine, titanium, food. Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Venusian Esteem, at Venus Logistics (Venus). How it pays for itself: _to write_.

**The model.** Continental, French and German, not English: an institution in the manner of Brussels. The Estates are less posh than exclusionary. They consider themselves exemplary, the standard everyone else has failed to meet, while the rot in their own system is plain to anyone outside it.

**Voice.** Attentive, correct and faintly appalled. The Estates gossip as a form of intelligence gathering. They are condescending by default and prefer to exclude someone through access, reputation or procedure rather than make an explicit threat.

- "The Chancery has your application. It will be considered if none of the applicants are preferred."
- "We heard about your last contract... Such a shame."
- The Estates' paper reads like a society column: who is in favour this Season, who has been dropped, and which House secured which contract.

### Zhuhai (Mars and its moons)

**The idea.** Labour is the only honest thing. A state built on labour is therefore the most honest state of all.

**How it works.** Zhuhai is a nationalized industrial conglomerate and the system's principal source of heavy manufacturing. Its works produce steel, structural frames, large weapons and the heaviest hulls in service. The industrial system was built over centuries and is difficult to replace. Zhuhai's ships are heavy and overbuilt. Its names and slogans are grander than its engineering deserves: "Cast the mountains into the sea; boil the sea into heaven." The poor live in the cramped, dark spokes. The powerful and well-connected occupy the sunlit tier.

**Internal order.** The board of directors sets the political line and production priorities. Workers are organized around quotas, skills and production needs. Their status depends on their work, but status does not give them much control over their conditions.  Some take real pride in the work and the scale of what Zhuhai builds. That pride does not make the system less coercive.

**The bargain.** Zhuhai can build, repair and replace equipment at a scale no other power can match. Its output keeps stations, fleets and industrial chains functioning across the system. Workers receive identity, status and a claim to collective achievement. The price is that people are treated as production capacity first and citizens second. Quotas can take precedence over health and choice because the whole system is told that everyone depends on the next shipment.

**The lie.** Zhuhai speaks of the dignity of labour while giving workers little control over the conditions of their labour. It explains shortages as sabotage because a failure of planning is harder to admit and easier to punish. Some sabotage is real, which makes the accusation useful even when it is false. The Mandate cannot agree on a crackdown on Brand stimulants: the drugs are illegal, but the quotas are difficult to meet without them.

**The Ethical Conflict** Its production system is almost frighteningly effective when operating at full capacity, but the quotas are brutal and the working conditions are appalling. Stimulants are widespread. The workers have very little freedom.

**External relations.** Zhuhai sells to powers it distrusts because its factories need orders and its economy needs markets. It needs chemical feedstocks and access to external trade. The Concern supplies munitions and reconstruction materials, including to Zhuhai's enemies. The Brand is officially disapproved of and practically useful: its stimulants circulate when production is pushed beyond what the workforce can sustain. Jove is a market and a route to customers, not an ally.

**Territory and protection.** Industrial capacity is treated as a strategic asset. Works, quotas and supply routes fall under state security, and disruption is readily classified as sabotage. Officials and patrols treat an unfamiliar operator as a possible source of theft or interference before treating them as a customer. When production falls short, an investigation follows. The investigation needs someone to blame.

**Dealing with them.** You are a suspect who has not been charged yet. The drugs are prohibited on paper and tolerated in practice. Zhuhai neither recognizes the Brand nor gives up the benefits of its trade. Work is plentiful when quotas are high; the paperwork tends to arrive after the cargo.

**Economics.** _To write._ Makes: hulls, steel, guns and ammunition on the Heaven-Ladder (Mars), titanium (Phobos). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Zhuhai Mandate Trading, at the Heaven-Ladder (Mars). How it pays for itself: _to write_.

**Names.** Zhuhai stations use pinyin in game; the characters and meanings are kept here.

| In game | Characters | Meaning |
|---|---|---|
| Ziwei Huan (Mars) | 紫微环 | Purple Forbidden Ring: the pole-star enclosure, the emperor's seat in the sky |
| Suixing Kuang (Phobos, Mars) | 碎星矿 | Star-Breaking Mine |
| Tunyue Chang (Deimos, Mars) | 吞月场 | Moon-Swallowing Yard |
| Wanglou (Mars space) | 望楼 | watchtower |
| Shubian (Mars space) | 戍边 | guarding the frontier |
| Tianwen Station (Mars space) | 天问 | questions to heaven |

**Voice.** Collective, urgent and accusatory. Officials say "we" and expect thanks. Every shipment is a contribution to history; every delay suggests hostile intent. Workers speak in their own slang, which officials do not repeat.

- "The Mandate thanks you for your contribution to the steel quota."
- "Who benefits from the shortage? We ask the question."

### Jove, the Olympian Accord (Jupiter)

**The idea.** Jove rules no one. It was hired.

**How it works.** The Olympian Accord (aka Jove) is a laissez-faire federation of station-states with a shared interest in commerce and a reluctance to surrender local authority. Jupiter contains the system's largest resource pool, but the Accord has learned that controlling the traffic can be more profitable than extracting every available resource. It produces fuel and high-volume commodities because ships need reasons to call at port. Jupiter is skimmed for gases; Io produces acids and ceramics, Europa water and salt, Ganymede fertilizer, fittings and medical supplies, and Callisto food. Above all, the Accord takes a percentage of what passes through its stations. 

**Internal order.** Member station-states retain their own governments, assets and interests, and elect representatives to a parliament. The Accord coordinates passage, tariffs, common agreements and the arrangements that allow one station to trade with another, and its members can frequently bargain with or obstruct anything that they find disagreeable. Authority is practical and local: the station controlling the storage, resource, contract or route has the strongest say. This makes the Accord adaptable and difficult to hold responsible. A member can benefit from the Accord while blaming another member when a deal goes wrong.

**The bargain.** The Accord offers room to move. Someone without the right family, ideology or credentials can make money, start a business and buy access to services. Its markets are more open than those of the Estates or Diwan. The cost is that a person is protected only as far as their money, contract and alternatives allow. Jove treats the absence of a legal barrier as proof that a choice was free, even when the buyer has nowhere else to go.

**The lie.** Jove believes its system is fair because everything has a price, even when one party has several alternatives and the other has none. The Accord holds together because trade is cheaper than war, not because its members agree on much else. The Diwan was once a member of the Accord and seceded after a tariff dispute that distance made impossible to enforce.

**The Ethical Conflict** Everything is a transaction, including things that probably shouldn't be. The people who fail are left with no safety net whatsoever and are preyed upon by the predatory lower rings of Jovian society.

**External relations.** Jove does business with anyone who pays. It lends to the Estates, taxes Zhuhai's trade and regards the Diwan as little more than an unresolved balance. It tolerates the Brand because the cartel brings traffic and pays duty; the Accord can deny endorsement without refusing the revenue. The Concern is another supplier competing for contracts. Jove's representatives are more interested in the next deal than in the history of the last one.

**Territory and protection.** Jove's authority is strongest where it can charge for access or seize property. Its police are comparatively uninterested in intrusive scanning; they do not even buy scanners. This does not make it forgiving about arrears. A missed payment can mean impoundment, and the impoundment is advertised for resale. Enforcement is often treated as another commercial process: the debt is recorded, the asset seized and the asset sold.

**Dealing with them.** You are a customer. Jove tolerates Brand drugs because the trade generates fees, though the products remain illegal on paper. A fine can be another source of revenue. What Jove does not tolerate is arrears. There is usually a price for getting out of trouble, but it may not be the price first quoted.

**Economics.** _To write._ Makes: fuel and gases (Olympus, Jupiter), acids and ceramics (Io), water and alkalines (Europa), fertilizer, fittings and medical supplies (Ganymede), food (Callisto). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none, by design: Jove taxes the trade instead of speculating in it. How it pays for itself: _to write_.

**Voice.** A salesman. Greed is stated plainly and treated as a virtue. Every problem is a deal; every deal has fees. Officials are friendly because friendliness is good for business, not because they owe you anything.

- "What's in the hold? I might have a buyer. For a cut."
- "The fine is two thousand. Or sell me the cargo, and there's no fine."
- "You hauled for the Diwan last month. What did they pay you? We'll pay more."

### The Diwan (Saturn)

**The idea.** A small, besieged, chosen people, keeping faith in a hostile wilderness, owed a birthright the rest of the system keeps trying to steal.

**How it works.** The Diwan is a hereditary order organized through dynastic families and tribal affiliation. Its ruling lineages are wealthy, deeply knowledgeable and exceptionally competent. They administer a sophisticated society, preserve technical and institutional expertise, and maintain a high standard of living for those within its order. Titan supplies the system's main source of nitrates and hydrocarbons, which are used for explosives, fertilizer, plastics and missiles. Enceladus works brine and siloxanes. It sells enough to keep other powers dependent without surrendering the resources that give it leverage, and its loops carry those goods on its own timetable.

**Internal order.** Lineage determines political standing, access and obligation. The Diwan's internal obligations have a defined boundary. The ruling class takes responsibility for its own people and does not consider the welfare of outsiders an automatic extension of that duty. A high standard of living within the Diwan does not imply a universal ethic beyond it. The tariff war and secession from Jove were a routine political disagreement turned into an existential grievance simply because they know its useful leverage.

**The bargain.** The ruling class knows that its actions often contradict the public account and does not care, it has no difficulty with the contradiction and does not consider consistency important. This is beneficial to outsiders who want to benefit from the Diwan's material security and competent administration without the baggage of having to develop much more than a transactional professional relationship. The protection it provides is substantial, but it is not universal or ever on your terms. 

**The lie.**  It pursues its interests without accepting the ethical restrictions it encourages others to observe. Every embargo against the Diwan is persecution and every embargo it imposes is self-defence. It will sabotage, embargo, manipulate and exploit when advantageous. It doesn't consider the resulting suffering its responsibility. When outsiders object, they are expected to exercise restraint. The Diwan cultivates the image of a small, chosen people under constant threat because that story is useful abroad.  The purpose of the story is to make foreign powers hesitate, while leaving them to supply the ethical restraint the Diwan does not intend to reciprocate. 

**The Ethical Conflict** The Diwan's moral deficiencies are deliberate boundaries around who deserves consideration. It understands obligations, duties, loyalty, stewardship and responsibility for its citizens, It simply doesn't extend those concepts universally.

**External relations.** The Diwan uses its control of essential chemical resources to make interference with its independence expensive. It restricts exports, imposes conditions and sabotages rivals when it suits its interests, while describing its own conduct as defensive. The Brand threatens the Trust's control of brine and chemistry because its products depend in part on material smuggled from Diwan moons. The Estates and other customers may resent Diwan prices, but cannot easily replace the supply. The Diwan's foreign-facing publications are carefully managed to shape how outsiders respond and to support policy at home.

**Territory and protection.** The Diwan treats its moons, reserves and routes as inherited jurisdiction. Its patrols shoot enemies on sight. A sojourner may be received with formal courtesy, but that courtesy is not membership and carries no claim to the rights enjoyed by the Diwan's own people. Control of extraction sites and cyclers matters more than any foreign protest.

**Dealing with them.** You are a sojourner. You may buy, at their price. The Diwan prohibits Brand drugs and refuses to trade with the cartel because its brine and chemistry are smuggled from Diwan territory, bypassing the Trust's control. Officials will offer the expected language of courtesy, but do not mistake it for an admission of obligation. When the Diwan's conduct contradicts its public position, the outsider is expected to maintain the ethical standard the Diwan has set aside.

**Economics.** _To write._ Makes: nitrates, hydrocarbons, explosives, fertilizer, plastics, missiles at Gilgal Arsenal (Enceladus), brine (Enceladus), siloxanes at Rephidim (Titan). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Hyrum & Cohen, at Saturn Logistics (Saturn). How it pays for itself: _to write_.

**Voice.** Formal, archaic and superior. In public, officials sound wounded, patient and long-suffering. In private, they are direct, administrative and untroubled by contradictions in the foreign account. The Diwan does not apologize and holds grudges.

- "The Diwan extends to the sojourner the courtesy owed to strangers. It is noted that this courtesy is rarely returned."
- "Nitrate prices reflect the burden of the faithful."


### The Brand (Tombstone, Antichthon, Cordelia Drift, Milliways)

**The idea.** Everything people need can be turned into leverage that they owe you for.

**How it works.** The Brand began as a trading charter for the outer system and expanded beyond the authority the charter was meant to grant, and pharmaceutical exploitation quickly became central to its identity. It is a cartel run as a business: a common name and commercial system shared by separate operators who coordinate production, supply, distribution, territory and protection. It sells stims where crews are overworked, opioids where food is short, and moss where life has become quiet and empty. It acquires laboratories and formulations, secures precursor chemicals, buys distribution rights, and enforces agreements with violence if necessary. 

**Internal order.** The Brand is a franchise, its members retain separate owners and operations but accept common rules for markets, distribution, supply and dealings with outsiders. Large operators control laboratories, precursor sources and wholesale routes. Smaller members handle retail, transport, port services, fencing and protection. Brand officers broker agreements, settle disputes, allocate access and enforce the arrangements that prevent members from undercutting one another.  A member that breaks the arrangement can lose access to suppliers, ports, buyers and protection. The cartel's unity is commercial, but it is enforced.

**The bargain.** The Brand supplies drugs reliably and maintains distribution in places that respectable institutions neglect or prohibit. Anyone can dock, and few questions are asked about a ship's origin or cargo. The ports are not lawless. The Brand enforces rules concerning property, contracts, debts, distribution and protected traffic. A ship, outlet, route or operator under their protection has a recognized place in the network and can expect the Brand to defend that interest.

**Territory and protection.** The Brand holds the freeports in Tombstone, at Antichthon, at Cordelia Drift (Uranus) and at Milliways (Pluto), and runs the Pluto run cycler. The pirates of the outer system operate under Brand protection. They are not employees in uniform, they are independent operators whose interests are tied closely enough to the Brand that the cartel can direct their conduct when it needs to. They raid other traffic, sell their loot through Brand fences and leave Brand shipping alone. In return they receive buyers, safe ports, intelligence, repair facilities and access to markets unavailable to unaffiliated crews.


**Tombstone and Antichthon.** Tombstone is the Brand's belt, where it makes things: heavy industry at Fuchs Slag Works, munitions at Halloway Fire Works, drugs at Marlowe Chemical Works, and its open market at Charterhouse. The name is older than the cartel: the first claim crews were told the belt would only ever give them a tombstone, and the Brand kept the name when it took over. Antichthon is where the Brand's people live and its food and moss grow. It began as a Brand business venture, a farm behind the Sun, and grew into a real settlement: Gor, Mondas and Scalehouse around the old Gardens. It is still the Brand's, but the locals resent it and talk about going their own way. If it ever secedes, it simply secedes.

**The lie.** The Brand does not need to own a person outright to treat that person as property. It can control the outlet they depend on, the route they are licensed to use, the customers they may serve, the stock they can obtain or the protection that keeps their business alive. Its products work, its contracts are explicit, and its customers are technically free to refuse. It does not pretend that its practices are respectable, it only insists that the terms were clear.

**The Ethical Conflict** While it prefers to collect through access and commercial pressure, it has no qualms against using violence when those methods fail or when violence is cheaper. The Brand doesn't believe in charity, citizenship or unconditional freedom. Its protection is contractual, and its contracts are designed to be difficult to escape.

**External relations.** The Estates, the Diwan and Bowman refuse to trade with the cartel, and the four states all prohibit its drugs. The Estates object to medical supplies being bought out from under the Garden and diverted into illicit production. The Diwan objects to brine and chemical feedstocks being smuggled from its moons beyond the Trust's control. The Brand treats both disputes as supply problems and both prohibitions as obstacles to be worked around. Zhuhai bans the drugs on paper and tolerates their circulation in practice. Jove does business with the Brand openly enough to collect duty and discreetly enough to deny endorsement. To the Accord, the Brand is taxable traffic; to the Brand, Jove is a market whose access has a known price. Ceres Concern is its business partner: it sells the Brand chemistry and explosives and buys its services, and neither side calls it anything but trade. Bowman wants nothing to do with it.

**Dealing with them.** A pilot can work with the Brand without joining it, but access to its network should not be mistaken for independence from it. You are a customer, contractor or counterparty. The terms are explicit, the price is negotiable and the Brand expects the agreement to be honoured as written. It does not ask what you think of its business. Debts are collected through confiscation, exclusion, seizure of commercial interests or violence. 

**Economics.** _To write._ Makes: amphetamines and fentanyl at Marlowe Chemical Works (Tombstone), moss at Antichthon Gardens (Antichthon), ammunition. Needs: medical supplies, nitrates, alkalines, acids, fertilizer. Sells to / buys from: _to write_. Merchant house: none; pirate loot goes through fences. How it pays for itself: _to write_.

**Voice.** Proprietary and professional. The Brand speaks in the language of accounts, distribution, licensing, coverage, inventory and recovery. It rarely argues that its conduct is good; it argues that the terms were clear. It refers to people by their commercial relationship and treats moral objections as irrelevant to the transaction.

- "The product is genuine. The price reflects availability."
- "Your account is current. Your distribution agreement is not."
- "The Brand recognizes your right to trade independently. The protected distributors do not."
- "Your convoy is outside the protection agreement. That can be corrected."

## Independent companies and institutions

These organizations are smaller than the four states, but they are not merely local colour. Each has a source of leverage that larger powers need or cannot easily remove. They should not read like miniature governments. Describe the business or service that gives them influence, the people who control it and the terms on which others can use it.

### The Concern (Ceres)

**The idea.** War is a market, and reconstruction is the second half of the same contract.

**The model.** An early twentieth-century British arms firm with a newspaper: Basil Zaharoff at Vickers, Undershaft in Shaw's *Major Barbara*. Hearty, self-made and entirely unashamed.

**How it works.** Ceres Concern sells explosives, the precursors of every shell and warhead in the system, to all four powers in bulk, and then sells them the material to rebuild. It also owns the Beltway, a tabloid carried at every station. The Concern sells the guns, the paper prints the war fever, and the Concern sells the repairs. It is the Brand's business partner, not its banker: it sells the cartel chemistry and buys its services. Its accounts have no moral category for any of this.

**Internal order.** The Concern is run by people who made their own fortunes and expect to be admired for it. Its senior staff know the purchasing systems and political language of every power, often because they have worked inside them. They do not need to agree on a customer's cause to understand what that customer can be made to buy. A good order book excuses most things.

**The bargain.** The Concern supplies explosives, ice, metal, replacement parts and reconstruction stock that the powers need. Its contracts keep factories working and support livelihoods across Ceres. It is reliable, which is why governments keep using it. It takes little interest in how its workers live, so long as they are cheering.

**The lie.** The Concern presents itself as the plucky supplier that keeps the Belt working, and the Beltway as the voice of the ordinary spacer. It does not need to start wars or arrange every attack. It only needs to be useful before, during and after one, and to own the paper that says which is coming.

**External relations.** The Concern sells to every state and does business with the Brand as an ordinary partner. It is a patriot for whichever customer is in the room. What it cannot buy is acceptance from the Estates, who take its deliveries and do not consider it their equal. It minds this more than it admits.

**Dealing with them.** The Concern is one of the easiest employers for a newcomer to find. It is always hiring and has the most work after something goes wrong. It pays well, but slowly, and with a handshake. Its police patrol Ceres and the quarries. Contracts are usually clear about the work and less clear about when accounts will settle.

**Economics.** _To write._ Makes: ice, water, metal, explosives, drills and reactors (Ceres). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none, by design: it sells under contract, not on speculation. How it pays for itself: _to write_.

**Voice.** Hearty, confident and patriotic on everyone's behalf. It borrows each customer's slogans, flatters each cause and means every word in the moment it says it. Bad news is an opportunity and doubt is poor form. The Beltway says the same things louder.

- In the Estates' paper: "Proud supplier to the Estates navy." The same week, in Zhuhai's: "Proud supplier to the Mandate's defence."
- "Rotten business at the yard. We'll have the steel to you by the next cycler."
- "We supply your patrols and the people they're fighting. Both contracts are delivered on time."

### Bowman Atmospherics (Uranus)

**The idea.** A good company makes good people, and the company decides what good means.

**How it works.** Bowman Atmospherics extracts gas and hydrogen from Uranus and produces a range of industrial chemicals. The Bowman family treats industry as a moral project, and still operates on that conviction. Its stations are numbered rather than named; the founder considered names an invitation to vanity. Crews work fixed rotations and live in company housing for the duration of their contracts. Bowman provides the schools, medical care and ordinary services that make life in a remote installation possible.

**Internal order.** The founding families set the company's standards. Management turns those standards into procedures for work, housing and conduct. Contractors are expected to follow them while employed. Because Bowman is employer, landlord and service provider at once, its influence extends well beyond the worksite. The arrangement can be orderly and genuinely benevolent in daily life; the terms are not negotiated between equals.

**The bargain.** Bowman offers a stable and often comfortable life in a difficult place. Its housing, schooling and healthcare may be better than a contractor could arrange independently, and people can take real pride in the community. The benefits are conditional on employment and good conduct. When a contract ends, the home and services end with it.

**The lie.** The company is privately owned with no upward mobility if your contract doesn't state it. Bowman says it looks after its people like a family, but some people say it resembles a cult. The families call this arrangement generosity, but the contractors know that care is also leverage. Bowman takes the absence of disorder as evidence of consent and regards departure as a rejection of good care.

**External relations.** Bowman deals with outsiders because it has to and makes little effort to conceal its disapproval of them. It follows procedure, checks every figure twice and expects others to do the same. It wants nothing to do with Brand drugs and considers anyone carrying them a bad influence. Its business dealings are documented and usually courteous, even when its opinions are not.

**Territory and protection.** Bowman fields no police. It does not need to claim statehood to exercise authority over its stations. Employment, housing and essential services give it control over most of the choices that matter to residents. A contractor can leave, but departure means giving up the arrangements that made life there possible.

**Dealing with them.** Bowman expects correct paperwork, predictable conduct and compliance with local procedures. It is not looking for a fight, but it will not make an exception because an outsider considers a rule unreasonable.

**Economics.** _To write._ Makes: gases, fuel, plastics, engines (Uranus), nitrates, explosives, fertilizer (Titania). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: none. How it pays for itself: _to write_.

**Voice.** Wholesome and paternal. Bowman speaks like a well-meaning headmaster: it wants what is best for you, has already decided what that is and is disappointed when you disagree. Its language is calm, specific and faintly corrective.

- "Your contract has been reviewed. Please collect your belongings from the company hangar by the end of the rotation."
- "The requested exception is not in your long-term interest. We have therefore declined it."

### Black Hexagon (Triton, Neptune)

**The idea.** Whoever holds the stock when the shortage comes names the price.

Red Meridian, the family's shipyard, is a lore name under Black Hexagon's umbrella, not a faction of its own. Its idea is older: a family business that was always going to pay off next decade.

**How it works.** The Harland family founded Red Meridian and Black Hexagon at Triton to try and capture the outer reaches of the solar system; mostly unsuccessfully. Black Hexagon Group prospered and Red Meridian Shipyard did not, it has never made a real profit and survives because Black Hexagon keeps it afloat.

**Internal order.** Black Hexagon is a privately owned logistics company and cold storage warehouse run without shareholder meddling. Its considerable wealth allows it to manipulate markets as a primary income source. Red Meridian's workforce is small and skilled, organized around a narrow production line that cannot be expanded or made cheap without changing the business itself. The family still bankrolls Red Meridian as a status flex and because it's immensely useful, but it's certainly not profitable.

**The bargain.** Red Meridian produces unconventional and extremely high quality ships and Black Hexagon is a competent and financially successful enterprise ready to buy at a low price. It accepts orders a larger producer might not prioritize and offers service to customers who value unconventional methods. 

**The lie.** The family presents Red Meridian as an independent house of builders. In practice they rely almost entirely on imported electronics and advanced materials because they do not have a supply chain, only a logistics network. Their shipyard is small and inefficient and the hulls are expensive. Black Hexagon hoards essential supplies during times of scarcity to sell them at maximum profit.

**External relations.** Black Hexagon buys and stores across the system, then sells into shortages wherever they appear. Red Meridian sells to anyone willing to wait and can refuse few orders, and Black Hexagon invests heavily into the market of every major power. It buys debt, including what the Estates' Houses owe Jove and the Diwan, along with stock and surplus, and resells them at exorbitant prices. The shipyard produces useful science and specialist vessels that nobody else wants to or can afford to.

**Dealing with them.** Black Hexagon holds Neptune's space and Triton but fields no police: nobody enforces anything out there. It is patient and opaque. It may offer a good price when a seller needs immediate cash, then become the only holder of stock when the market turns. Deposits matter; delivery estimates are aspirational.

**Economics.** _To write._ Makes: composite hull frames, hydrocarbons (Triton). Needs: _to write_. Sells to / buys from: _to write_. Merchant house: Black Hexagon Group itself, warehoused at Triton Logistics (Triton, Neptune). How it pays for itself: _to write_.

**Voice.** Sparse and impersonal. Black Hexagon does not boast about their leverage and Red Meridian does not boast about their capabilities.

- "Our frames are laid by hand, the way they always have been. Delivery is estimated."
- "The family thanks you for your patience, and for your deposit."


### Providence (Providence)

**The idea.** Neutral ground is worth more to everyone than any one power's advantage.

**How it works.** The busiest port in the system, on its own stretch of belt across the Sun from Ceres, was built by the Estates and Zhuhai as a gesture of reconciliation. It is governed by a commission whose votes are allocated each year by the volume of cargo each power moves through the port. The founders keep their seats, but Jove and the Diwan now move more freight through Providence and hold most of the votes. It runs the Ring loop and keeps its own police.

**External relations.** Each of the four states keeps an embassy there. Its neutrality is protected by the agreement of the powers: no state can attack another there without putting the port and its trade at risk. It is where leaders meet, commercial disputes are staged as diplomacy and every embassy spies on the others. Every merchant house may buy and store stock at its exchange.

## Timeline

The order is established; dates and durations are not yet fixed.

1. Venus is terraformed. The Houses that financed it become the Estates.
2. Mars declares independence and fights over the Ladder.
3. The Jovian stations fight their wars and sign the Accord.
4. The Diwan secedes from Jove; a tariff war settles into a cold peace.
5. The first cyclers begin running and their loops are divided among the powers.
6. The Estates and Zhuhai build Providence as an act of reconciliation.
7. The Long Equilibrium begins. It is the present era.
8. A tug crew pushes the body into orbit around Pluto, and the story gets out. The game begins a year or two later.

## How the lore maps to play

| The lore says | The game does |
| --- | --- |
| The four-state equilibrium depends on trade | Each good has one major and one or two minor suppliers; losing one slows a chain but does not stop it |
| A power that owns a cycler loop controls its timetable | Each loop has an owner faction (`data/cyclers.lua`) |
| The Estates, the Diwan and Bowman refuse Brand trade | Hostile stance and embargo (`Rep.STANCE`) |
| Zhuhai and Jove tolerate Brand trade to different degrees | Ambivalent stance |
| Drug products are prohibited by law, but enforcement differs | `T.drugBan` and faction stance |
| Jove's police do not use scanners | `T.policeNoScanner` |
| Stims, opioids and moss sell where crews are overworked, food is short or life is quiet | Drug crises (`docs/world/drug-crises.md`) |
| Each major power has a paper that repeats its public account | Outlets and editors (`data/outlets.lua`, `docs/world/notables.md`) |
| Hostile patrols fire on crews in their own space | Hostile patrol behaviour |

## Names and placeholders

Station, ship, company and person names in the game may still be placeholders. They live in `docs/stations.md` and `data/notables.lua`, not here. Names established in this document should be treated as canon and checked against those files.
