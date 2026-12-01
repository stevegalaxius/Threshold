# Docked station interactions: options ladder

Goal: give docking something to *do* beyond the service tabs (Storage, Contracts, Market, Shipyard, Hangar, Repair, Industry), from a simple bar up to a walkable first-person interior.

## What already exists to hook into

- **Station screen** (`src/ui/cargo.lua` TABS + `offered()`, `src/ui/station.lua` frame/ledgers). New venues can be another tab gated by `Game.stationServices` (`src/station_services.lua`, per-station `services` list in world_layout), e.g. `services={'market','bar'}`.
- **Reputation** (`src/reputation.lua`): faction standing, per-node heat, per-NPC goodwill, read through `Rep.attitude`/`Rep.tier`. Natural gate for who talks to you and what they offer.
- **Quests** (`src/quests.lua`): generators post `{kind, giver, item/subject, reward, expiry}`. A venue is the obvious place to hand these out with a face attached.
- **ALife NPCs**: real records with `state=='docked'` at a node (`src/dock_room.lua` already counts them), homes (`src/npc_home.lua` residents), personality (`src/personality.lua`). The people in the bar can be the actual pilots docked here right now.
- **Economy/events**: shortages, piracy, distress, robbery give true rumours for free.

## The ladder

### 1. Bar tab (menu only)
A "Bar" tab: a list of who is here (docked NPC records + residents), a rumours panel, and a drink button that costs credits.
- Hooks: docked NPC list, `Rep.tier` for each, rumours pulled from real economy/piracy state ("Ceres is short on ice", "pirate seen near X").
- Gives: buy a drink for a pilot for small goodwill; they share a rumour or point you at a quest.
- Effort: small, ~1 to 3 days. Pure UI on existing frame.

### 2. Talk to people (dialogue)
Click a person to get a short dialogue card: greeting set by tier and personality, a few topics (work, rumours, their ship, hire/escort).
- Hooks: quest givers become named NPCs; goodwill changes from choices; hire as wingman/escort later.
- Effort: medium, ~1 to 2 weeks. Needs a small dialogue data format (Lua tables of lines keyed by tier/personality/faction).

### 3. Illustrated venues (station "concourse")
Docking opens a concourse scene: a painted 2D backdrop per faction style (Estates manor, Diwan court, Jovian freeport... matches the existing station mockups) with clickable hotspots: bar, market, shipyard, a back room. Service tabs open from hotspots.
- Hooks: faction look from `Rep.NODES`/areas; venues per station from the services list; some rooms gated by standing or heat (back-room fence, black market).
- Effort: medium to large, mostly art. Code ~1 week, art per faction.

### 4. Top-down walkable interior
Walk a small avatar around a 2D tile map of the station; NPCs (the real docked pilots) stand around at venues.
- Hooks: same as 3 plus NPC placement; reuses the 2D renderer and camera.
- Effort: large, ~3 to 5 weeks (map format, collision, avatar, NPC idle).

### 5. Wolfenstein-style first-person interior
Raycaster in LÖVE (grid map, textured walls via a shader or column draws, billboard sprites for NPCs/terminals). Walk to a counter to open the Market tab, to a person to talk.
- Hooks: same data as 3/4; grid maps per station design, generated from a few modules (corridor, bar, hangar window, terminal room).
- Effort: the raycaster itself is ~1 week; the real cost is content (textures, sprites, maps per faction) and making navigation not slower than clicking a tab. Large, 1 to 2 months to feel good.
- Risk: novelty wears off; every service visit becomes a walk. Needs a "quick menu" fallback.

## Recommended path

Build **1 then 2** first: they make docking meaningful and set up the data (who is here, rumours, dialogue, rep effects) that every higher rung reuses. Then pick one presentation layer on top: **3** if you want it cheap and pretty, **5** if the first-person vibe is the point. Design the venue/people data so the presentation is swappable, and keep the tab menu as the fast path.

## Choices for you
1. Which rung is the dream: illustrated concourse (3) or first-person (5)?
2. Should bar people be the real ALife pilots docked here (my pick), or flavour NPCs?
3. What should a bar *give*: rumours, quests, hireable wingmen, gambling/minigame, reputation repair?
4. Every station gets a bar, or only some (via the services list), with faction flavour?

---

## Decision (Nov 13): venue framework

Stations get a short list of visitable **venues** (usually one or two). First venue type: a **rest area**: a bar, canteen or crew lounge depending on the station, with a job board. The 3D crawler is parked; venue data stays independent of how it is drawn.

### Data shape (world_layout / station design, next to `services`)
```lua
venues = {
  { id='canteen', kind='rest', name='Shift Canteen', style='industrial',
    features={'jobs','people','rumours'}, drink=15 },
  { id='backroom', kind='fence', requires={standing=20} },  -- later
}
```
- `kind`: behaviour module (`rest` first; later `fence`, `temple`, `office`...).
- `style`: picks backdrop and wording (industrial canteen / freeport dive bar / Estates lounge). Default from faction if missing.
- `features`: which panels the room shows.
- `requires`: optional gate on `Rep` standing, max heat, or a quest flag.
- No `venues` = no Venues tab (like `services`).

### Rest area features
- **Job board**: quests (`src/quests.lua` offers for this giver) plus the freight board, shown as notices on a wall.
- **People**: ALife records docked here + residents (`npc_home`), up to ~6, with tier from `Rep.attitude`. Click for a short talk card: greeting by tier/personality, one rumour, any quest they give.
- **Rumours**: built from real state: shortages (economy), recent piracy/distress near this node, price gaps.
- **Buy a round**: credits for small goodwill with everyone present (cooldown per visit).

### Code plan
- `src/venues.lua`: resolve a station's venues, gates, and who is present.
- `src/rumours.lua`: generate a few true rumour lines from world state.
- `src/ui/venue.lua`: one tab "Venues" in `cargo.lua` TABS (gated like other services), a room picker if >1, then the room panel using `Station.frame/body`.
- Add `venues` to a few stations to test (e.g. one mining station canteen, one freeport bar).

Effort: about a week for venues + rest area with job board and people; talk cards and rumours a few days more.
