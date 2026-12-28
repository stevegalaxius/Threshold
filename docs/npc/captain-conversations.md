# Captain conversations: a prototype

**Status: a prototype, set aside to pick up later. None of it is in the game.** What the game
does today is in [captains.md](captains.md#conversation). To try the prototype, open
[captain-conversations-prototype.html](captain-conversations-prototype.html) in a browser. Its
captains, places and prices are made up.

## Before picking this up

The owner likes how the conversations read. What's missing is the reason to have them: this was
designed as conversation first, and then looked for things in the game to attach to. So treat
the rest of this page as a record of what was tried, not a plan to build. The owner's direction:

- **A call should lead to actions the game already has.** Don't invent new systems to give the talk
  something to do.
- **There should still be small talk and world building, the way STALKER has it,** and it has to be
  about something that really exists in the game. Lines that aren't come across as filler.

Read [captain-conversations-build.md](captain-conversations-build.md) first. It lists what the
game can really support, which rules out several of the lines in the prototype.

Generate the conversation, not the sentence. Joining facts into one long line
was tried several ways and always read as written by a machine.

## The shape of a call

Pilots call each other for a reason. A call has three parts, and they never mix:

| Part | What it is | How many choices |
|---|---|---|
| **The menu** | What you'd have reason to say to this pilot | Up to four, and goodbye |
| **A topic** | The one thing you're now talking about | Two to four replies to what was just said, and nothing else |
| **An aside** | Small talk, offered by the captain | None, or one chance to follow it up |

**The menu is wide and a topic is narrow.** Picking a reason closes the menu until
that business is settled. Then the menu comes back without it. After two to four
topics the captain has things to do and ends the call. Talkative captains and ones
on good terms stay longer.

**Every reply in a topic changes something:** a price, a deal, a mark on the map, where
they fly, or what they think of you. If a reply would only get you more talk, it
isn't offered.

## You only open with what you'd know

The player is a pilot looking at another ship. They don't know where it's headed or
what's in the hold, so an opener may never mention something they couldn't know. Each
one names its source:

| Source | What it gives you | Opener |
|---|---|---|
| **Your job** | Where it takes you, and any goods it needs that you haven't got | "I've got a job at Io. Have you been there lately?" "I'm flying to Io. Do you want to go together?" "I've got a job that needs food. Are you selling any?" |
| **What you could ask anybody** | Nothing in particular | "Are you selling anything?" "I could use another pilot. Are you looking for work?" "Where are you headed?" when you have no job |
| **What you can see** | The hull, its faction, which way it's going, damage | "What's it like in there right now?" to a ship leaving the port you're outside. "Your hull's in a bad way. What happened?" |
| **Your scanner** | The hold, once a Deep Scanner has finished (`src/ship_scan.lua`) | "I can see you've got food. Is any of it for sale?" It also saves calling ships that have none |
| **What you've been told, or saw yourself** | Trouble at a port | "Are you going in? They're searching everybody." to a ship on its way in |

**A place or a good is only named when a job names it.** With no job to Io, there's no
question about Io. With no job that needs food, you ask what they're selling, and they
tell you.

**The rest you find out by asking, and it opens the next thing.** Ask somebody to fly to Io
with you and they may say they're taking this to Luna. Now you know where they're going,
so if you've heard about trouble at Luna you can say so. What a captain tells you is
kept for that trip.

**Asking can come to nothing.** They haven't been there, or they've got the wrong cargo.
That's a short answer, and it's what makes the ship that can help worth finding.
Don't ask what you already know: once one captain has told you about a port, that
opener goes away for everybody else.

## Topics

| Topic | What can happen in it |
|---|---|
| Conditions at a port | A queue, a search, a robbery, a shortage, a wreck. You can ask what they'd do, get a mark, go after the robber, or pay for a tip |
| Buying cargo | They name a price, and you take it, offer less or leave it. Ambitious ones hold the price unless you're on good terms |
| Flying together | Timid ones are glad to, ambitious ones charge for waiting, aggressive ones say to keep up |
| Damage | What happened and where. You can pay for a patch, and they remember it |
| Work | A wage, and you hire them or don't |
| A warning | They ask who told you. Say who, and they change course and remember it |

New topics are how the system grows: quests, loans, debts, salvage shares. Each one says
**when it applies and how the player would know**. The menu shows the four that matter most.

## Small talk

**The player can't ask for it.** Nobody hails a stranger to hear where they grew up. A
captain adds an aside after business is settled, and only when all of these hold:

- **It's topical.** The remark is about the place you've just been discussing. They say
  they're from Ganymede when you've been talking about Ganymede.
- **They would.** That depends on how talkative they are, plus how good your terms are.
  A quiet captain never does it with a stranger and might with a friend.
- **Once in a call.** You can follow it up once, if they seem to want to go on, and the
  chance is gone when you move on to other business.

What they remark on is what makes them a person:

- **Everybody has an eye for something:** food, ships, money, people or odd things.
  It's picked once from the record id, like the origin. Somebody who mentions
  the food on Mars mentions the food on Luna next time.
- **Details are dealt out like cards.** A sight or a detail about home goes to one captain,
  and nobody else tells you the same one until they've all been used.
- **The player learns the world from these,** so they stay small. If a line would fit in an
  encyclopedia, it's wrong.

**Every line in the prototype is a placeholder,** and its world details haven't been
checked with the owner.

## Voices

Every line is written once, in plain speech. A voice is a short table for each origin
that changes it with three rules, always in this order:

| Rule | What it does | Size per voice |
|---|---|---|
| **Stock** | About 25 moments that come up in most calls (hello, goodbye, no, a price, "who told you?") use the origin's own line, when it has one | about 30 lines |
| **Habit** | One whole sentence people from there tend to add after news, at most once in a call | 2 to 4 lines |
| **Words** | Swaps, and whether they shorten "do not" to "don't" | a handful |

In the prototype about 70 to 80% of what a captain says comes from their own stock, because
the common moments are the same few. That's why a small table is enough. A new
topic is written once and every voice can say it. Add a stock line only where an
origin would clearly put it differently.

| Voice | In a sentence | What gives it away |
|---|---|---|
| Estates | Polite, and slightly let down by everybody | "I'm afraid", never says no directly |
| Zhuhai | Talks about work | "We" for "I", shifts, loads, quotas |
| Jove | Friendly, and always about to make you an offer | Turns a no into another sale |
| Diwan | Formal, and careful with people they don't know | No contractions, keeps their word, remembers |
| Bowman | Wholesome, exact, a bit of a teacher | Gives advice you didn't ask for |
| Providence | Quick and nosy | Asks you questions, has heard other versions |
| Company computer | Short and exact | No contractions, no small talk, figures instead of impressions |

- **Origin decides how they say it, never what they do.** That's still personality and terms.
- **Never broken grammar, a spelled-out accent or a catchphrase in another language.** It's
  outlook and manners, not an ethnic caricature (see [captains.md](captains.md)).
- **Whole sentences only.** Rules swap or add complete lines. Joining halves was tried and dropped.
- **Small talk skips the rules,** apart from contractions, since it's already personal.
- Sub-origins (`r.origin.sub`) share their origin's voice, and differ in what they say about home.

## Company computers

An idea from the owner: some ships are flown by autonomous computers owned by some of the
factions. They're pilots working for a corporation, not freelancers, and it's mostly a
matter of voice.

- They fly, trade, answer questions and act on warnings like any other pilot.
- They already have an employer, so you can't hire them. Nothing else is off limits.
- No feelings about being a computer, no loneliness, no hints that they're mistreated,
  and no theme about it unless the owner asks for one.

It needs a flag on the record and a company that owns it. Which ones is the owner's call.

## A fourth trait: talkative

Ambition, aggression and independence decide what a captain does, and none of them says
whether they chat. `talkative` (0 to 1) does. It's made from the record id in
`src/personality.lua`, the way `independence` is, and it's only used in conversation,
so it can't shift the simulation. It sets how often they make an aside, how
long they stay on the channel, and how curt their greeting is.

| Trait | In a call |
|---|---|
| Ambition | Sells tips, holds prices, treats you as competition |
| Aggression | Won't wait for you, goes looking for a fight, is short with strangers |
| Independence | Not used yet: should make them turn down work |
| Talkative | Asides, length of the call, greeting |

## Terms with you

One number, moved by what you do: deals, keeping out of their way, flying with them, a
warning that turned out right. It lowers prices, gets you tips for nothing, makes a quiet
captain open up, and changes how they greet you.

## Where it plugs into the game

| Piece of the design | What exists | What's missing |
|---|---|---|
| Facts from the simulation | `Chat.FACTS` (`src/npc_chat.lua`) already finds a captain's job, wildcats, heat and stories | Facts kept on the captain: `r.log` holds only five events, so a short `r.knows` list is needed |
| What happened to them | `src/simulation_history.lua` notes fights, deaths, deliveries, low fuel, ships bought | Searches and long waits for a berth, if nothing records them |
| Terms with you | `Rep.attitude`, `src/npc_history.lua` | A value for how this call is going |
| Personality | `ambition`, `aggression`, `independence` (`src/personality.lua`) | `talkative`, and a use for independence |
| Voices | `r.origin` | The voice tables, in `data/`, and the three rules |
| Where they're from | `r.origin` with its sub-origin (`src/origins.lua`) | A pool of small home details per sub-origin |
| What they notice | Nothing | An eye per captain, made from the record id, and a detail per place for each eye |
| Where they've been and are going | The captain's route and job | Nothing, if the last stop is kept |
| The exchange itself | `src/comms.lua` channels, options and `Comms.extend`; `src/dialogs/chat.lua` | The menu, topics and asides, in place of today's rows |
| Hiring and orders | `Squads.hire`, `Chat.recruit`, `src/hires.lua` | Nothing: it becomes one of the reasons |
| Buying from another ship | | Moving goods and credits between two ships in flight |
| Flying together | Hires fly on your wing | A one-trip agreement with an end, and sometimes a fee |
| What you know | The target's hull and faction, scans, your own jobs and hold | A list of what you've been told, by port, with who said it and when |
| Words | `data/chat.lua` | Lines per kind of news, first-hand and second-hand |
| News between captains | | Later: a swap when two are docked at the same station, the same online and offline |
| Acting on news | Routing and the job board | A captain avoiding a place, or going after a chance, because of something they were told |

Facts point at real records. A captain can be out of date (the wreck they saw may
be gone), and the game can check the record to know that they are. Keep
`r.knows` short and let old facts drop out, since it's saved for every captain.

## Growing it

Everything a captain can say is an entry in a table, and the engine never names a
kind. In rising order of work:

- **More wordings** for news that comes up often.
- **Another small detail,** about a place, a sight or home. One line each, and the
  cheapest way to add more world.
- **Another eye:** one line per place, and every captain who has it is somebody new.
- **A new kind of news:** how it's told first-hand and second-hand, how you'd pass
  it on as a warning, and the place in the simulation that records it.
- **A new topic:** when it applies, how the player would know, what they say, and what each reply
  changes. This is where quests, loans and debts go.

**The rule for a new system:** when a feature ships, ask what a captain would have
seen of it, and add that as news in the same PR. If it differs by faction, add a
small detail for the places where it shows.

**What stays handwritten:** arcs and side quests. They can begin as a reason to call.

## Settled with the owner

- A warned captain picks a different next job or waits. They don't abandon cargo they've promised.
- Cargo bought in flight is dropped in a container for you to pick up. They only sell goods they own.
- Captains don't lie at first. They can be out of date.
- They call you first rarely, and only with a reason: trouble, a warning, or a debt to you.
- Pirates don't answer. Police only talk about conditions and warnings.
- A ship has a small crew, who hardly come up: "we" now and then.
- Dying and being cloned is an expensive nuisance, like a repair bill.
- The body at Pluto comes up occasionally, as rumours that contradict each other. Nobody has an answer.
- Each origin has its own voice (above).

## Build order

Checked against the code, with what each part needs, in
[captain-conversations-build.md](captain-conversations-build.md). It also lists prototype lines
the game can't support yet, and what replaces them.

## Risks

- **Promises the game doesn't keep.** If a captain says they'll change course and then
  doesn't, nobody is believable any more. Don't offer a reply until the simulation can carry it out.
- **Every pilot the same menu.** If each call offers the same reasons, players stop
  reading. Show a reason only when it fits this pilot now.
- **Repeats.** The business lines are heard most, so they need the most versions.
