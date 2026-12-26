# Writing: how lore and quest ideas are worked out

This folder is the workshop for story content: plot, side quests, dynamic
quests and faction quests. It exists so ideas have somewhere to grow that is
not `docs/backlog.md`. The backlog stays a list of code work; this folder is
where an idea is shaped, tested against the game's mechanics and the canon,
and only then turned into code work.

## Where things live

| Kind of thing | Where | What goes in it |
|---|---|---|
| Canon: settled facts about the world | [`../world/lore.md`](../world/lore.md) | Factions, institutions, timeline, voice. Changed only by promoting a card (below). |
| The big authored arcs | [`../world/questlines.md`](../world/questlines.md) | The four faction lines around the body at Pluto (B-070). |
| The cast that already exists in code | [`../world/notables.md`](../world/notables.md), [`../world/world-state.md`](../world/world-state.md) | Leaders, editors, magnates and what their deaths do. |
| Raw ideas, one or two lines each | [`inbox.md`](inbox.md) | Anything, unsorted. Cheap to add, cheap to throw away. |
| An idea being worked out | [`cards/`](cards/), one file per idea, from [`card-template.md`](card-template.md) | Premise, beats, the mechanics it uses, what it changes, open questions. |
| What a quest can actually do in the game | [`levers.md`](levers.md) | The catalogue of mechanics a quest can read and pull, each marked built or not. |
| How captains talk, and draft lines for them | [`captain-voice.md`](captain-voice.md) | The voice rules, and earlier lines kept for their details. |
| The sentence halves those lines are built from | [`captain-fragments.md`](captain-fragments.md) | Set aside; replaced by [captain-conversations.md](../npc/captain-conversations.md). |
| Code a card needs that doesn't exist | [`../backlog.md`](../backlog.md) | One `B-###` per missing lever, not per quest. The card links to it. |

The rule that keeps the backlog clean: **a quest is never a backlog item.** A
backlog item is a missing lever (a mechanic, an event hook, a dialogue
feature). Many cards can wait on the same lever, and when it ships they all
become buildable at once.

## The four kinds of quest

Every quest idea fits one of these. Dynamic quests are written by the
simulation from templates; the other three are authored.

| Kind | Who writes the specifics | Triggered by | Scale | Backlog |
|---|---|---|---|---|
| **Dynamic** | The simulation, from a template | A world condition: a shortage, a crisis, a wreck, a missed summit | One job, minutes long, repeatable | B-069 |
| **Side questline** | A person | A place, a person, standing, or a flag from another quest | An authored story of any length, done once; not about the body | (cards) |
| **Faction work** | A person, with template slots | Standing with one faction | A ladder of jobs that show how that faction does business | B-050, B-070 |
| **Arc** | A person | Faction work plus world state | The four B-070 lines; changes the world for good | B-070 |

They are not a strict ladder: any kind can lead to any other. A dynamic quest
can spawn more dynamic quests, and an authored line can unlock new dynamic
quest categories or new outcomes for existing ones. Each card records its
links in both directions (**Grows from**, **Unlocks**); that is enough while
the set is small, and a map of the whole graph can come later. Roughly how the
kinds relate:

- **Dynamic quests are the floor.** They use the sim's own state, so they are
  always true. Faction flavour comes from the faction kit (below): the same
  "station is short of medicine" template reads differently from an Estates
  Chancery clerk than from a Zhuhai quota office.
- **Side questlines are authored stories outside the body problem.** They
  have their own cast, plot and ending, and can be as long as they need. What
  keeps them grounded is that their steps run on the same levers as
  everything else, and their people and places are ones the sim already has
  (a notable, a station, a captain) or that the card adds to canon.
- **Faction work teaches the faction.** Before an arc asks the player to do
  something terrible for the Estates, faction work has shown how the Estates
  operate day to day. It is stage 1 of every arc ("the principle") spread over
  hours of play, not a single scene.
- **Arcs spend what the other layers built up**: the player's standing, the
  people they've met, what the papers have said about them.

## The faction kit

Each faction gets one card (`cards/kit-<faction>.md`) that every quest for
that faction draws on, so voice and logic stay consistent without rereading all
of `lore.md` each time. Most of the answers already exist in `lore.md`; the kit
collects them and adds the quest-facing parts.

- **The idea, the bargain, the lie** (from `lore.md`, one line each).
- **Ordinary business**: the five or six kinds of job this faction hands out
  on a normal day, and the levers each uses. Zhuhai hands out quota runs and
  "find the saboteur"; Jove hands out arrears collection and certifications.
- **How they ask, how they pay, how they punish**: tone of a job offer, what
  they reward besides credits (standing, access, a berth, a stake), what
  failure or betrayal costs you.
- **Who gives the work**: which notables, which kinds of station officer, and
  the arc questgiver from `questlines.md`.
- **Words**: a short list of their vocabulary and the words they never use.

## Grounding: every quest names its levers

An idea is grounded when every step says which lever in [`levers.md`](levers.md)
carries it. A step that can't be carried by an existing lever either gets
rewritten or names the missing lever, which becomes (or joins) a backlog item.

Questions every card answers before it leaves `draft`:

1. **Trigger.** What in the world makes this quest appear? A sim condition, a
   standing threshold, a flag set by another quest, a place.
2. **Verbs.** What does the player actually do? Haul, carry a passenger, fly
   to a place, fight, salvage, scan, hail, sign or refuse. Each maps to a lever.
3. **Offline twin.** If the player ignores it, what happens? Design rule 2:
   the world goes on without them. Someone else takes the job, the shortage
   bites, the notable dies of something else.
4. **One board.** Could an NPC do this work instead? If yes, it goes on the
   shared board (design rule 4) and the quest is the player's angle on it.
5. **Consequence.** What changes, where, for how long? Standing, heat, a price,
   an owner, a notable, a flag. Local by default (design rule 5).
6. **Refusal.** What happens if the player says no or does it badly? In this
   setting refusal is never neutral (see `questlines.md`).

## The lifecycle of an idea

```
inbox  ->  card: draft  ->  card: grounded  ->  card: approved  ->  built
                                    |                   |
                              missing levers      canon facts move
                              become B-### items  into lore.md
```

- **inbox**: one or two lines in `inbox.md`. No structure needed.
- **draft**: it has a card. Premise and beats written; levers may be vague.
- **grounded**: every step names a lever or a `B-###`. Passes the review list
  below.
- **approved**: the owner has read it and said yes. Any new canon it
  establishes (a name, a fact, a historical event) is copied into `lore.md` at
  this point, and only at this point.
- **built**: it's in the game. The card stays as the design record and says
  where the content lives (`data/...`).

An idea can be **parked** at any stage (kept, not pursued) or **cut**
(kept in the file with a line saying why, so it isn't reinvented).

## Review list

Before a card moves to `grounded`, check it against these. Most come straight
from `lore.md` and `CLAUDE.md`.

- Fits the voice: dry, straight, nobody explains the joke or the theme to the
  player. No speeches.
- Small details do the explaining. A drink, a restaurant or a delivery list
  shows the player how the world works, so nobody has to tell them. For each
  one, say what the player knows after seeing it. If a quest relies on a fact
  about the world, the player should have met it this way first.
- Institutions act out of interest; the people giving the work have reasons
  that make sense to them.
- Doesn't contradict `lore.md`, or flags the contradiction as a proposed
  canon change.
- Doesn't touch the body at Pluto directly (`questlines.md`: no quest moves,
  explains or destroys it).
- Every station named comes with its location, e.g. "Thule Prime (Luna,
  Earth)".
- Every step has a lever; online and offline both make sense.
- Timers in minutes, not days: the game clock is real time.
- Consequences are local unless the card says why they aren't.

## How we work in this folder

- New idea: a line in `inbox.md`. Don't make a card until it's worth an hour.
- Sorting session: go through the inbox, cut or promote to cards, merge
  duplicates.
- Card session: take one card to `grounded`, add any missing levers to the
  backlog.
- Canon session: read approved cards, move their facts into `lore.md`.
