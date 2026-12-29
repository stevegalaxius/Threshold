# Acceleration gates and deadspace

Off-map dungeons: every planet has one acceleration gate, and a gate fires you to places on no map. What stands there today is the **complex**, three pockets of hostile ships that several crews race to clear. Code in `src/deadspace.lua`, tuning in `T.deep*` and `T.gateCoast*`, tests in `tests/deadspace.lua` (`love . --deadspacetest`), and `love . --probe complexes` for how the NPC crews do.

The jobs, crews and names are placeholders. Who posts the contracts and why is left open: today it is any trade station in the gate's system.

## Gates
- One on each of the eight planets from Mercury to Neptune, hand-placed in `data/gates.lua`, in the same spot in every world. None at Ceres, Providence, Tombstone, Antichthon or Pluto.
- Each is a waypoint node (`<planet>/gate`, `Fields[planet].gateId`) that routes may end at but never pass through. It is always on the system map (M), in the locations list and on the HUD.
- Flying into the breech opens the list of destinations you know there (`src/ui/gate_list.lua`), or says "no known destinations".
- It is the same acceleration gate as the ones inside sites (`Game:spawnSiteGate`, drawn as a small mass driver in `src/render.lua`); the breech, aim and shot are the mass drivers' (`src/transit_drivers.lua`).

## The shot
The gate fires you into the coast (`Fields.coast`): `T.gateCoast` seconds of open starfield on a fixed course and speed. You keep your rotation, so you can line up a braking burn. Then you come out gliding into the pocket (`T.deepArriveSpeed`). The way home is the same and puts you beside the planet's gate. A save made on the way resumes it.

## The complex
- A site (`data/sites.lua`, template `complex`, `deep = true`) that `src/sites.lua` and `src/wildcats.lua` handle like a hideout, except that it is in nobody's space, never raids, has no base and doesn't count as a hideout or its crew as part of the wildcat population.
- Three pockets with 1 to 2, 2 to 3 and 3 to 4 ships. The gate on opens when the pocket is clear.
- The first pocket has an open gate home. Going past it warns you, then locks you in until everyone in the complex is dead.
- Dying in there works as it does anywhere, and the complex stays open for the others.
- Cleared, it is gone for everyone once the last ship leaves.

## Contracts
- An **open contract**: `Tasks.post` with `open = true, cap, holders`. Up to `T.deepCrews` (3) crews hold it at once. You and your hires are one crew. B-121 can use the same offer for hideouts.
- On the board it is "Clear the complex" (`src/complex_quests.lua`). Taking it puts the complex on that gate's list. Dropping it takes it off.
- The crew that kills the last ship is paid `T.deepPay`. Everyone else's contract ends. Each ship also has a bounty that pays whoever kills it.
- The world keeps up to `T.deepMax` complexes, one a gate. An untaken one closes after `T.deepSiteLife` (1 h). A taken one closes an hour after the last crew still on it signed, and never while somebody is inside.

## Your hires
Hires following you go through the gate with you, and through every gate after it. One that was elsewhere flies to the gate and comes in after you. Orders to hold, dock or go home are refused in there.

## NPC crews
- Bounty hunters take the contract from the same task board (kinds `complex` and `complex_crew`). A hunter signs only if it can raise a crew strong enough (`D.upTo`, `T.deepDare`) of up to `T.deepCrewMax`, from its squad and the nearest free hunters. A contract somebody already holds looks better to it.
- They meet at the gate, wait up to `T.deepMuster`, and go in. The first ones through hold back until the rest arrive. In the first pocket a ship that breaks may leave; past it nobody does.
- Offline, each shot takes as long as yours and the pockets are fought round by round (`W.round`). Between pockets they reload out of the wrecks. Where you can see them, they fly into the gates and fight as live ships.
- Rival crews leave each other and you alone, unless you shoot them.

## Grudges
Only the captain minds, never its faction (`D.grudges`).

| When you finish first | What it does |
|---|---|
| Still on its way there | Nothing |
| It was inside | Loses goodwill (`T.deepLossInside`), more if it is ambitious |
| It lost a crewmate or barely survived | More again (`T.deepLossBad`) |
| You fought the same pocket together | Roughly evens out (`T.deepBeside`) |
| It was nearly dead when you were in there with it | It likes you more (`T.deepSaved`) |
| You shot it | The usual penalty for that, on top |

Good history softens the loss and bad history deepens it. One race never makes an enemy (`T.deepLossFloor`). A captain who already hates you and has the temper (`T.deepHothead`) comes after you; the calm ones only show it when hailed. It all goes in the captain's history.

## Later
- Who posts these and why, better crews and more templates.
- Goods delivered to a complex, by NPCs and the player.
- Hideout bounties on open contracts (B-121).
