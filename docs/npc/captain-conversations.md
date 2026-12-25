# Captain conversations: the design

How talking to a captain should work. This is a design, not built: what the
game does today is in [captains.md](captains.md#conversation). A playable
prototype with made-up captains is in the project folder
(`notes/dialog/captain-conversations.html`).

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
| **Your own business** | Where you're going, what you need | "I'm going to Io after this. Have you been there lately?" "I'm looking for food. Have you got any?" "I'm flying to Io. Do you want to go together?" "I could use another pilot. Are you looking for work?" |
| **What you can see** | The hull, its faction, which way it's going, damage | "What's it like in there right now?" to a ship leaving the port you're outside. "Your hull's in a bad way. What happened?" |
| **Your scanner** | The hold, once a Deep Scanner has finished (`src/ship_scan.lua`) | "I can see you've got food. Is any of it for sale?" It also saves calling ships that have none |
| **What you've been told, or saw yourself** | Trouble at a port | "Are you going in? They're searching everybody." to a ship on its way in |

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

## Build order

1. The menu, topics and asides with what works today: conditions, hiring and marks.
   Add `talkative` and the eye. It needs little new simulation.
2. A short memory of the last stop and what was going on there (`r.knows`).
3. Warnings that change a captain's course, online and offline alike. Check with a soak
   that it doesn't move traffic or prices.
4. Flying together, then buying cargo ship to ship.
5. Quest offers as reasons to call (B-068, B-069).

## Risks

- **Promises the game doesn't keep.** If a captain says they'll change course and then
  doesn't, nobody is believable any more. Don't offer a reply until the simulation can carry it out.
- **Every pilot the same menu.** If each call offers the same reasons, players stop
  reading. Show a reason only when it fits this pilot now.
- **Repeats.** The business lines are heard most, so they need the most versions.
