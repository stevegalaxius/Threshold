# Captain conversations: the design

How talking to a captain should work. This is a design, not built: what the
game does today is in [captains.md](captains.md#conversation). A playable
prototype with made-up captains is in the project folder
(`notes/dialog/captain-conversations.html`), and the owner approved how it feels.

Generate the conversation, not the sentence. Joining facts into one long line
was tried several ways and always read as written by a machine. Here a captain
gives one piece of what they know per reply, and the variety comes from what
they know, what they choose to do with your question, and what you ask next.

## How a reply is made

1. **What they know.** Each captain carries a short list of facts: things that
   happened to them, and things they were told. A fact has a kind (a queue, an
   attack, a wreck) and splits into **pieces**: the headline, then one piece per
   question you could ask about it. A captain who was told about something may
   have only some of the pieces.
2. **How open they are.** One number from what they think of you, how this call
   has gone, and how independent they are. Each piece has a **guard**, the
   openness it takes to get it. Where a ship was attacked is nearly free; what a
   price was, or how a friend died, isn't.
3. **The move.** Open enough, they tell you. If not, personality picks how they
   hold back:

   | Captain | Move |
   |---|---|
   | Ambitious, and it's worth money | Asks what you'll give for it: credits, or news of your own |
   | Anything private, or a very independent captain | Shuts the subject down |
   | Aggressive | Wants to know why you're asking |
   | Anyone else | Says they don't know |

4. **The words.** A short line for that one piece, from a few versions, not the
   one used last.

Three more things make it an exchange:

- **They want things.** Partway through, a captain may ask what you're hauling
  (ambitious), whether you're going their way (timid, after an attack), or if
  you have work (short of money).
- **Patience.** Each question costs some, and news they can use gives some back.
  At zero they leave.
- **News travels.** You can repeat what one captain told you to another. It can
  change where they go, and they remember who warned them. Captains tell each
  other things too, so news reaches people second-hand with parts missing, and
  a lie can get back to the one you lied to.

## Learning how the world works

The player should pick up how each power runs its space by talking, without a
list of topics to work through. **There is no topic list.** A question about the
world only exists because something was just said:

- **An event raises it.** A captain mentions being searched at Luna, and you can
  ask if everybody gets searched there. You can also raise it yourself by
  passing on news. At most one such question is offered, and only until the talk
  moves on. If you don't ask, it comes round again when somebody else mentions
  something like it.
- **The answer depends on where they're from** (`r.origin`). An outsider tells
  you how it looks from outside, and someone from there tells you how it feels to
  live with. Neither is the truth, and the game never says which to believe.
- **You can take one version to the other side.** Once an outsider has told you
  Zhuhai always finds a saboteur, the question to somebody from Zhuhai becomes
  "I heard they always find a saboteur", and they answer that.
- **One answer can lead to the next,** from the missed quota to the pills to who
  sells them, with each step more guarded.
- **What you've heard, you don't ask again.** So the questions run out as the
  player learns.

Each world fact is a table entry: which power it's about, what raises it, the
question, the outsider's answer, the insider's answer, the reply to hearsay, and
what it leads to. Its source is [lore.md](../world/lore.md). A few lines each is
enough, because the player only ever hears one or two.

A new system that behaves differently from one power to the next (police scans,
berth rent) should come with its world fact. It turns a rule the player ran into
into something they can ask about.

## Where it plugs into the game

| Piece of the design | What exists | What's missing |
|---|---|---|
| Facts from the simulation | `Chat.FACTS` (`src/npc_chat.lua`) already finds a captain's job, wildcats, heat and stories | Facts kept on the captain: `r.log` holds only five events, so a short `r.knows` list is needed |
| What happened to them | `src/simulation_history.lua` notes fights, deaths, deliveries, low fuel, ships bought | Searches and long waits for a berth, if nothing records them |
| Openness | `Rep.attitude`, `src/npc_history.lua` | A value for how this call is going |
| Personality | `ambition`, `aggression`, `independence` (`src/personality.lua`) | Nothing |
| The exchange itself | `src/comms.lua` channels, options and `Comms.extend`; `src/dialogs/chat.lua` | The move picker, in place of the "what have you seen" row |
| Words | `data/chat.lua` | Pools per piece and per move |
| News between captains | | A swap when two are docked at the same station, the same online and offline |
| Acting on news | Routing and the job board | A captain avoiding a place, or going after a chance, because of something they were told |

Facts point at real records. A captain can be out of date (the wreck they saw may
be gone), and the game can check the record to know that they are. Keep
`r.knows` short and let old facts drop out, since it's saved for every captain.

## Growing it

Everything a captain can talk about is an entry in a table, and the engine never
names a kind. In rising order of work:

- **More wordings:** add lines to a pool.
- **A new subject:** one entry with its pieces, a question and a guard for each,
  and the place in the simulation that records it. Every captain can then tell
  it, hide it, sell it and pass it on. For example, a drug crisis:

  ```lua
  crisis = { tone = 'danger', pieces = {
    head   = { guard = .1, say = { "..." } },
    what   = { q = "What are they on?",       guard = .3, say = { "..." } },
    seller = { q = "Who's bringing it in?",   guard = .8, worth = true, say = { "..." } },
  } }
  ```

- **A new want:** when it comes up, what they ask, and what each answer does. This is
  where escorts, loans and quest offers go.
- **A new way to hold back:** a move, when it's used, and the options it gives you.
- **Who's talking:** an origin or faction can add its own lines to a pool, or raise
  the guard on what it doesn't discuss. Notables can have pieces only they know.

**The rule for a new system:** when a feature ships, ask what a captain would
have seen of it, and add that as a subject in the same PR.

**What stays handwritten:** arcs and side quests. They can still use a piece
with a high guard as the way in.

## Build order

1. `r.knows`, pieces and guards, with the subjects the game already records.
2. The four ways to hold back, patience, trading news, and questions about the world.
3. Captains telling each other things, and acting on what they hear, online and
   offline alike. Check with a soak that it doesn't move traffic or prices.
4. Wants, starting with ones the game can already honour (work, flying together).
5. Quest offers as wants (B-068, B-069).

## Risks

- **Repeats.** The prototype has about two wordings for most lines, and that
  shows quickly. Openers, goodbyes and "nothing to tell" wear out first.
- **Tips that do nothing.** If a captain says they'll avoid Io and then flies
  there, the whole thing stops being believable. Don't ship a reaction before
  the simulation can carry it out.
- **Too guarded.** If most questions are refused, players stop asking. Tune the
  guards so the first two or three questions nearly always get something.
