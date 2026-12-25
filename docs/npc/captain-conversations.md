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

A call is one thread. It starts with the trip they're on, and **each answer is
what makes the next question natural:**

| Step | You ask | They answer with |
|---|---|---|
| 1 | Where are you coming from? | Their last stop, from their route |
| 2 | What did you see there? | Something that happened to them there, or else something they noticed |
| 3 | Did you see anything interesting on the way? | A sight, or news from another captain |
| 4 | Where are you from yourself? | The place, and one small thing |

Only the next step is offered, never the whole list. Beside it there's at most:

- **"Where are you headed now?"**, once you know where they've been. The answer
  opens a **warning** if you know of trouble there.
- **Goodbye.** Stopping early is fine.

So there are three options at most, or four with a warning. The next time you call they've been on another
trip, so the thread starts again with new answers, and step 4 becomes "Do you get back
to Ganymede much?" for another small thing.

A captain can also want something from you, and their question replaces the
options until you answer it.

**An option is only offered if there's a real answer behind it.** Nobody says "I
don't know" or "not really". An earlier version let the player question every
detail, and the further you went the emptier the answers were.

**Keep it between strangers.** This is two pilots on a radio. They'll tell you
about a noodle stall, but not why they left home or how their family is. An earlier
version did that and it felt too intimate.

## Small details that belong to one person

The player learns the world from **small things a particular pilot noticed,** never
from an explanation. If a line would fit in an encyclopedia, it's wrong. "All the
clocks on the dock are a few minutes apart, depending on who owns that berth" says
more about Ganymede than an account of how Jove is run.

Two things make them differ from person to person:

- **Everybody has an eye for something:** food, ships, money, people or odd things.
  It's picked once from the record id, like the origin, and it decides what they
  notice at every stop. Somebody who talks about the food on Mars talks about
  the food on Luna next time. A place needs one detail per eye.
- **Details are dealt out like cards.** Sights and home details each go to one captain
  and nobody else tells you the same one until they've all been used.

Because the details are separate from the steps, all of them can be rewritten
without touching the system. **Every line in the prototype is a placeholder,** and the
world details in them haven't been checked with the owner.

## What they've seen

Each captain carries a short list of facts: things that happened to them and
things they were told. They tell you the whole of one at once.

- **What happened beats what they noticed.** If something happened at their last
  stop, that's the answer to step 2.
- **An ambitious captain who doesn't know you well** says there's something worth
  having and asks what it's worth. This is the one way they hold news back.
- **News travels.** Captains tell each other things, so step 3 is sometimes
  second-hand, with the name of who saw it.
- **You can warn them.** If they're headed into something you know about, they change
  course, and thank you for it next time. An aggressive one goes anyway.

## What they want

Asked by them, at most once in a call, and when the thread has just led there:
company on a route after being attacked (low aggression), or work (short of
money). Loans, deals and quest offers belong here.

## What they think of you

Warnings, favours and listening to them raise it a little. It decides whether they
want paying and how they greet you.

## Where it plugs into the game

| Piece of the design | What exists | What's missing |
|---|---|---|
| Facts from the simulation | `Chat.FACTS` (`src/npc_chat.lua`) already finds a captain's job, wildcats, heat and stories | Facts kept on the captain: `r.log` holds only five events, so a short `r.knows` list is needed |
| What happened to them | `src/simulation_history.lua` notes fights, deaths, deliveries, low fuel, ships bought | Searches and long waits for a berth, if nothing records them |
| What they think of you | `Rep.attitude`, `src/npc_history.lua` | A value for how this call is going |
| Personality | `ambition`, `aggression`, `independence` (`src/personality.lua`) | A use for independence, which this version doesn't have yet |
| Where they're from | `r.origin` with its sub-origin (`src/origins.lua`) | A pool of small home details per sub-origin |
| What they notice | Nothing | An eye per captain, made from the record id, and a detail per place for each eye |
| Where they've been and are going | The captain's route and job | Nothing, if the last stop is kept |
| The exchange itself | `src/comms.lua` channels, options and `Comms.extend`; `src/dialogs/chat.lua` | The thread, in place of today's menu |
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
- **Another small detail,** about a place, a sight or home. One line each, and the
  cheapest way to add more world.
- **Another eye:** one line per place, and every captain who has it is somebody new.
- **A new kind of news:** how it's told first-hand and second-hand, how you'd pass
  it on as a warning, and the place in the simulation that records it.
- **A new want:** when it comes up, what they ask, and what each answer does.

**The rule for a new system:** when a feature ships, ask what a captain would have
seen of it, and add that as news in the same PR. If it differs by faction, add a
small detail for the places where it shows.

**What stays handwritten:** arcs and side quests. They can begin as a want.

## Build order

1. The thread, eyes and small details, using the captain's real route. It needs
   little new simulation, so it can come first.
2. `r.knows` and telling news whole, with the kinds the game already records.
3. Warnings and captains telling each other things, online and offline alike.
   Check with a soak that captains changing course doesn't move traffic or prices.
4. Wants, starting with ones the game can already honour (work, flying together).
5. Quest offers as wants (B-068, B-069).

## Risks

- **Repeats.** Once the details have all been dealt out they come round again. The
  first thing to write in bulk is sights, since they fit anywhere.
- **Tips that do nothing.** If a captain says they'll turn around and then doesn't, the
  whole thing stops being believable. Don't ship a reaction before the simulation can
  carry it out.
- **Creep.** Every new feature will want its own question. It goes in as news, a want
  or a small detail, and the thread keeps its four steps.
