# Captain conversations: the design

How talking to a captain should work. This is a design, not built: what the
game does today is in [captains.md](captains.md#conversation). A playable
prototype with made-up captains is in the project folder
(`notes/dialog/captain-conversations.html`), and the owner approved how it feels.

Generate the conversation, not the sentence. Joining facts into one long line
was tried several ways and always read as written by a machine. The variety
comes from who you're talking to, what has happened to them, and what you've
done for each other.

## The shape of a call

A call offers at most four things to say, including goodbye:

1. **Where are you from?** This is how the player learns the world.
2. **What have you seen out there?** Their news, up to two pieces in a call.
3. **Something that matters to them right now,** when you have it: "Don't go to
   Luna, they're searching everybody on the way in". One in a call.
4. **Goodbye.**

A captain can also want something from you, and their question replaces the menu
until you answer it.

**An option is only offered if there's a real answer behind it.** A captain never
says "I don't know" or "not really". When there's nothing left to say, the option
isn't there. An earlier version let the player question every detail, and the
further you went the emptier the answers were.

**Going deeper has to give you more, not less.** A chain is two or three steps
long, and each step is more personal or more useful than the last. Then it stops.

## Where they're from

This is the world-building conversation. It hangs on the captain's origin
(`r.origin`), and is written whole for each sub-origin, in four parts:

| Part | What it does | When |
|---|---|---|
| Open | Where they grew up, through one thing about their own life | First |
| The place | How it works, as somebody who lived there saw it | Next |
| Themselves | Why they left, or whether they'd go back | Once they're open enough with you |
| For a pilot | What it means if you fly there: searches, berths, how you'll be treated | After the place |

The last part must match the game's rules, since the player will act on it. If a
rule changes, its line changes with it.

If you leave partway through, you can pick it up later in the call or next time.
Two captains from the same power disagree because their lives were different: one
from the top of the Heaven-Ladder (Mars) and one from the spokes grew up in the
same place and describe two. The facts come from [lore.md](../world/lore.md).

One set of four lines per sub-origin will repeat, because many captains share
one. Each needs several lives (a berth kid, a stallholder's child, somebody who
lost the ship), picked once per captain from the record id like the rest of
`src/origins.lua`.

## What they've seen

Each captain carries a short list of facts: things that happened to them and
things they were told. They tell you the whole of one at once, with what you'd need to act
on it. Bad news says where and what to watch for. Good news says what and how much.

- **Personality picks what comes first.** Ambitious captains lead with money.
- **An ambitious captain who doesn't know you well** says there's something worth
  having and asks what it's worth. This is the one way they hold news back.
- **News travels.** Captains tell each other things, so you hear some second-hand
  with the name of who saw it.
- **You can warn them.** If they're headed into something you know about, they change
  course, and thank you for it next time. An aggressive one goes anyway.

## What they want

Asked by them, at most once in a call and never in the middle of talking about home:
company on a route after being attacked (low aggression), or work (short of
money). Loans, deals and quest offers belong here.

## What they think of you

Warnings, favours and listening to them raise it a little. It decides whether they
talk about themselves, whether they want paying, and how they greet you.

## Where it plugs into the game

| Piece of the design | What exists | What's missing |
|---|---|---|
| Facts from the simulation | `Chat.FACTS` (`src/npc_chat.lua`) already finds a captain's job, wildcats, heat and stories | Facts kept on the captain: `r.log` holds only five events, so a short `r.knows` list is needed |
| What happened to them | `src/simulation_history.lua` notes fights, deaths, deliveries, low fuel, ships bought | Searches and long waits for a berth, if nothing records them |
| What they think of you | `Rep.attitude`, `src/npc_history.lua` | A value for how this call is going |
| Personality | `ambition`, `aggression`, `independence` (`src/personality.lua`) | A use for independence, which this version doesn't have yet |
| Where they're from | `r.origin` with its sub-origin (`src/origins.lua`) | The four parts for each, with several lives |
| The exchange itself | `src/comms.lua` channels, options and `Comms.extend`; `src/dialogs/chat.lua` | The four rows, in place of today's menu |
| Words | `data/chat.lua` | Lines per kind of news, first-hand and second-hand |
| News between captains | | A swap when two are docked at the same station, the same online and offline |
| Acting on news | Routing and the job board | A captain avoiding a place, or going after a chance, because of something they were told |

Facts point at real records. A captain can be out of date (the wreck they saw may
be gone), and the game can check the record to know that they are. Keep
`r.knows` short and let old facts drop out, since it's saved for every captain.

## Growing it

Everything a captain can say is an entry in a table, and the engine never names a
kind. In rising order of work:

- **More wordings** for news that comes up often.
- **Another life for a sub-origin:** four lines. This is the cheapest way to add more world.
- **A new kind of news:** how it's told first-hand and second-hand, how you'd pass
  it on as a warning, and the place in the simulation that records it.
- **A new want:** when it comes up, what they ask, and what each answer does.

**The rule for a new system:** when a feature ships, ask what a captain would have
seen of it, and add that as news in the same PR. If it differs by faction, check
whether anybody's "for a pilot" line needs changing too.

**What stays handwritten:** arcs and side quests. They can begin as a want.

## Build order

1. Where they're from, with several lives for each sub-origin. It needs no new
   simulation, so it can come first.
2. `r.knows` and telling news whole, with the kinds the game already records.
3. Warnings and captains telling each other things, online and offline alike.
   Check with a soak that captains changing course doesn't move traffic or prices.
4. Wants, starting with ones the game can already honour (work, flying together).
5. Quest offers as wants (B-068, B-069).

## Risks

- **Repeats.** Home is the first thing a player asks, so the same life twice will be
  noticed straight away. Write more lives before anything else.
- **Tips that do nothing.** If a captain says they'll turn around and then doesn't, the
  whole thing stops being believable. Don't ship a reaction before the simulation can
  carry it out.
- **Creep.** Every new feature will want its own row in the menu. Four is the limit:
  it goes in as news, a want or a line about home.
