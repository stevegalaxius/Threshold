# Card: how each faction answers the same event

- **Status:** parked, 2026-12-22. The wreck rules felt contrived once written out side by side. Don't build from this card; the "How they answer" sections in the kits wait on a new direction.
- **Kind:** lore (shared by every faction kit)
- **Replaces:** the "signature mechanic" sections in the first draft of the kits (B-050)
- **Grows from:** the "Corporations per faction" entry in [inbox.md](../inbox.md)

## The framing

The first kits gave each power one private gimmick. That made five separate
systems to build, and the player only met one after settling into that
faction's space.

Instead: **take something that already happens everywhere, and let each faction
answer it differently.** The player learns a faction by doing the same thing in
its space and getting a different result. One system is built once, with a rule
per faction, and NPCs live under the same rules.

Each faction has a **habit**, the reflex behind all its answers. A new answer
should follow from the habit. Two factions whose answers feel alike means one
of them is wrong.

| Faction | Habit | When it reaches you |
|---|---|---|
| Estates | Look away from what is beneath them | Never |
| Jove | Send a bill | Now, and you pay |
| Diwan | Claim a right they grant to nobody else | Now, and they take it |
| Zhuhai | Write it down, and need a culprit later | Later |

## The first event: a wreck

From the inbox discussion. Jove's is the least settled of the four.

- **Estates: nobody cares.** Dealing with wrecks would mean paying someone, so
  anyone may strip them.
- **Jove: a wreck is collateral.** Its owner's debt is recorded and the hull is
  seized and sold. You buy the claim or pay a fee to salvage it. Strip it
  anyway and the debt is yours. A chartered salvage and insurance firm collects.
- **Diwan: the right of recovery.** They preach that a wreck belongs to its
  people wherever it falls. Their crews enter other factions' space to take
  Diwan hulls, and any wreck carrying Diwan chemicals ("Trust property", even
  after sale), over local claims. They refuse Jove's bills and call them
  persecution. An outsider's wreck in Diwan space is forfeit, and is sold back
  to its owner at their price.
- **Zhuhai: free, but logged.** Nobody stops you and there is no fee. Every
  piece you take is filed. When a shortage hits Mars, the investigation pulls
  the logs, and past salvagers face hard scans, refused docking or a summons.
- **Unpoliced space** (Black Hexagon's, Bowman's): no watchers, no rule.

**Watchers.** The communications satellites round each planet see loose wrecks
and cargo and report who takes them. They are how a faction knows. Knocking
some out costs standing and opens a blind spot until the repair job is done.
Zhuhai's network is the densest.

### Quests this gives us

- **Clear your name (Zhuhai).** Pay it off, name an NPC salvager from the same
  logs, or prove the real cause.
- **Whose wreck is it? (Jove, Diwan).** A Diwan crew arrives at a hull the
  Jovian firm has already claimed. Both want you to have seen it their way.
- **Blind spot (any).** Someone pays to have the watchers over one wreck fail
  for a few minutes. The repair job goes on the same board.

## Other events to run through the same habits

Taken from `lore.md` where it already has an answer. Blanks are open.

| Event | Estates | Jove | Diwan | Zhuhai |
|---|---|---|---|---|
| A shortage | Conceal it | Raise the price and take a cut | Use it as leverage; call the price "the burden of the faithful" | Name a saboteur |
| Brand drugs in your hold | A thorough scan, then you are dropped | A fine, or sell them the cargo | No trade with the cartel at all; its brine was stolen from them | Banned on paper, ignored while quotas are tight |
| Unpaid debt | Theirs is never mentioned | Impound and resell | | |

The Brand and Black Hexagon answer shortages too: the Brand sells drugs into
them, and Black Hexagon holds the stock and names the price.

## One signature company each

A separate idea from the habits: a named firm that makes the faction visible on
the lanes, with salaried pilots.

| Faction | Company | State |
|---|---|---|
| Black Hexagon | Itself, as a logistics firm flying insulated Red Meridian freighters | agreed |
| Estates | A privatized research order with a charitable face | agreed, unnamed |
| Jove | The chartered salvage and insurance firm | agreed, unnamed |
| Zhuhai | | open |
| Diwan | Not resorts: too insular | open |

## What the game has, and what it needs

| Piece | Status |
|---|---|
| Wrecks, the salvage board, NPC salvagers, hauling whole wrecks | built ([wreck-hauling.md](../../npc/wreck-hauling.md)) |
| Your own wreck is yours for a while (`claimUntil`) | built; nobody else's wreck has a claim |
| Communications satellites, with refuel and replacement jobs | built; they watch nothing (`src/satellites.lua`) |
| Heat, standing, patrol scans | built |
| Berth rent, arrears and impound | built, the same everywhere (`src/berth_rent.lua`); a rate per faction is B-034 |
| A wreck rule per faction | missing |
| Watchers that report salvage | missing |
| A log of what each pilot salvaged, and a check on it when Mars runs short | missing |
| Diwan recovery crews | missing |
| A quest with a choice in it | missing (also needed by B-070) |

NPC salvagers need the same rules, online and offline (design rules 2 and 4).

## Open questions

- **Wreck bounties contradict the Estates rule.** Today every system's
  authority pays whoever clears a wreck (`src/wreck_bounty.lua`). "Nobody is
  paid to deal with it" suggests the Estates post none. Jove might pay the
  bounty only to the claim holder.
- **How late is "later" in Zhuhai?** The inbox says weeks, but the game clock is
  real time. An hour or two of play after the salvage is probably the most a
  player will connect to its cause.
- What are the Brand's rule for wrecks in its own space, and its habit?
- What do the Diwan and Zhuhai do about unpaid debt?

## Parked from the first kits

Not in use. Each could return as a faction's answer to "an outsider arrives".

- **Introductions (Estates):** better services need a House to vouch for you.
- **The sojourner's permit (Diwan):** timed entry with a buying allowance.
- **Contribution record (Zhuhai):** hauling into a shortfall protects you. The
  suspicion half of it lives on in the salvage log.
