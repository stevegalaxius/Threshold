# How captains talk

The voice for captains' lines, and the plan for how the game picks them. The
owner approved the voice from the nine lines marked with a star below; the
others are drafts in the same voice, still to be cut. None of it is built yet:
what captains say today is in [captains.md](../npc/captains.md#conversation).

## The mood

The people round the campfires in STALKER: tired people at work who talk about jobs,
money and who didn't come back. You're left to guess what they're like.

## Writing a line

- **Carry one thought through a whole sentence.** People join the pieces with
  *because*, *so*, *but*, *since* and *and then*. A row of short sentences
  reads as written by a machine.
- **Don't end on a punchline.** Let the line finish on an ordinary detail,
  such as being given the far berth after a long wait.
- **Never announce the personality.** No line says that its speaker is brave,
  greedy or a loner. Write the situation, and leave the rest out.
- **Nobody is flustered.** Stammering, taking things back and explaining
  yourself to a stranger read as anime.
- **Only say what the game knows.** Players act on prices and places, so a
  line can't claim anything the simulation hasn't recorded.
- **Clipped lines need a reason:** the captain is being shot at, or doesn't
  want to talk to you.

| Not this | This |
|---|---|
| "Ate my lunch waiting for a berth. Ate my dinner." | "I was waiting so long for a berth at Providence that I ended up eating dinner in the queue, and then they put me at the far end anyway." |
| "I didn't go near it." | "There's a wreck off Io that looked pretty recent, but I was on my own so I didn't stop to see whose it was." |

## How a line gets picked

- Lines are written by hand and each lists what must be true for it to be said.
  The line that fits the most of what's true wins, with a plain one as the
  fallback. Nothing is generated while the game runs: models small enough to
  ship get facts wrong.
- **Lines about a captain's own situation** are written per situation, never
  per personality. Personality only tips which of several true things comes up.
- **Lines about where they've been** can lean on personality, because two
  captains at the same place notice different things. You ask about a place,
  and only someone who has been there can tell you much.
- **Personality changes what a captain wants from you:** to know if you're
  competition, company on a fight, an escort, or to be left alone.
- Captains can call you first, but only when they want something or have
  history with you.

What a captain says should lead to something the player can do.

## Lines: their own situation

| When | Line |
|---|---|
| Nearly broke ★ | "If you come across any small freight jobs I'd appreciate it if you left them for me, because I can't really cover anything bigger right now." |
| Nearly broke, buying | "If you're selling anything I'll have a look, but it'd have to be cheap because I've got about enough left for fuel." |
| On a badly paid job | "It doesn't pay well, but it was the only thing on the board going my way so I took it." |
| Doing well | "I've had a good run lately and I'd rather it didn't get around, because the last time I told somebody they were on the same route the next time I went out." |
| Tired ★ | "Sorry, can you say that again, I've been flying since Ceres and I'm not really taking anything in." |
| Low on fuel | "I can talk for a minute but I'm lower on fuel than I'd like, so I need to keep moving after that." |
| Was stranded ★ | "I ran dry on the way out here and sat there for ages watching ships go past before anybody stopped." |
| Got shot up recently | "I'd go around Ganymede if you can, because somebody opened up on me there and I still don't know what they wanted." |
| Ran from a fight | "I turned around as soon as they started shooting, since there's nothing in this hold that's worth getting killed over." |
| Lost someone they fly with ★ | "There used to be three of us on this run but we lost Mensah out by Ganymede, so now it's just the two of us and it takes longer." |
| Just bought a ship | "I finally bought the Bison I was saving for, and it handles so badly that I'm still scraping the dock every time I leave." |
| Pays a crew | "I've got two pilots on wages now, so I end up taking whatever's on the board whether I like it or not." |
| No work | "There's been nothing on the board since I got here, so I'm going to head home and try again from there." |
| Going home | "I'm on my way home and I'm not taking anything else on until I've had some proper sleep." |
| Carrying contraband | "It's spare parts, or at least that's what it says on the form they gave me, and I didn't open any of it to check." |

## Lines: what's between you

| When | Line |
|---|---|
| You brought them fuel | "You're the one who brought me fuel that time, so if you need something moved and it's on my way I'll take it." |
| You shot at them | "I remember your ship from when you were shooting at me, so I'd like you to stay over there while we talk." |
| Quit your crew unpaid ★ | "You still owe me from when I was flying for you, so unless you're calling about that I don't think we've got much to talk about." |
| You let them go | "I haven't found anything steady since you let me go, so if you're ever short a pilot again I'd probably say yes." |

## Lines: where they've been

| Place and what was going on | Line |
|---|---|
| Ceres, short of food ★ | "If you can get hold of any food you should take it to Ceres, since they're nearly out and they'll pay pretty much whatever you ask." |
| The same, more cautious ★ | "I'd stay away from Ceres until they get some food in, because when I was docked there people kept coming over to ask what I was carrying." |
| The same, delivered food there | "I brought some food into Ceres and they'd started unloading it before I'd even finished shutting the engines down." |
| Providence, long wait to dock ★ | "I was waiting so long for a berth at Providence that I ended up eating dinner in the queue, and then they put me at the far end anyway." |
| The same, likes to be alone | "Providence was full when I went by, so I kept going and did my business somewhere with fewer people in it." |
| Io, a fresh wreck ★ | "There's a wreck off Io that looked pretty recent, but I was on my own so I didn't stop to see whose it was." |
| The same, after the money | "There's a wreck off Io with cargo still floating around it, and I'd have gone back myself if I had any room left." |
| Luna, searched by police | "They searched me on the way into Luna and it took so long that I nearly missed my delivery, and then they didn't find anything." |
| Mars, extra shifts and drug use up | "They've got everybody on Mars working double shifts at the moment, and most of the people I dealt with looked like they hadn't slept." |
| Ganymede, wildcats not found yet | "There was a ship sitting out past Ganymede with its lights off, and I thought about calling it but I decided I'd rather not know." |
| Came in by cycler | "I came in on the cycler and slept through most of it, so I couldn't tell you much about the trip." |
| Nothing going on | "It was pretty quiet when I was there, and I was only in long enough to unload and get something to eat." |
| Never been | "I've never actually been out there, but I've heard it's a long way to go if you don't already have a job lined up." |

## What it needs from the code

- **A list of recent places on each captain,** with what was going on there,
  saved as they pass through. `r.log` (`src/simulation_history.lua`) keeps only
  the last five events, and docking and leaving fill it in a trip or two.
- **Checks on what is recorded.** Long waits for a berth, police searches of
  captains, and passing a wreck may need recording before their lines can be used.
- **Lines that read the history** in `src/npc_history.lua` (B-074, B-068). It
  doesn't yet say whether a captain who quit was unpaid or poached.
- **Deals:** escorts, splitting a bounty and trading ship to ship don't exist yet.
