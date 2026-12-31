--[[
	Live tuning knobs. Every value here shows up as a slider in the debug
	panel (F1), so flight feel can be tuned while playing. When something
	feels right, copy the number back into the defaults below.
]]

local T = {}

-- The money root (data/pricing.lua): credits for one crew-hour of work.
-- Wages, fees, bounties and upkeep below are counted in it, the same as
-- every derived goods price, so incomes and costs move together.
local HOUR = require("data.pricing").hour
T.hour = HOUR

T.specs = {
	{ key = "thrustScale",    label = "Thrust",                 min = 0.2, max = 3,    value = 1,    precision = 2 },
	{ key = "sideScale",      label = "Maneuvering thrusters",   min = 0,   max = 3,    value = 1.5,    precision = 2 },
	{ key = "dragScale",      label = "Drag (sets top speed)",  min = 0,   max = 3,    value = 0.03,   precision = 2 },
	{ key = "navLookahead",   label = "Nav fallback: lookahead (s)", min = 1, max = 8, value = 2, precision = 1 },
	{ key = "guidanceCone",   label = "Guidance fallback: cone (deg)", min = 5, max = 90, value = 25, precision = 0 },
	{ key = "droneRecall",    label = "Drone: idle secs before docking", min = 2, max = 30, value = 10, precision = 0 },
	{ key = "aiCruise",       label = "AI: fighting speed (px/s)", min = 100, max = 2500, value = 750, precision = 0 },
	{ key = "traderCruise",   label = "AI: trader cruise (px/s)", min = 100, max = 2500, value = 600, precision = 0 },
	{ key = "aiResponse",     label = "AI: speed error for full thrust", min = 20, max = 800, value = 200, precision = 0 },
	{ key = "linearDamping",  label = "Linear damping (drift)", min = 0,   max = 2,    value = 0.04, precision = 2 },
	{ key = "massScale",      label = "Mass",                   min = 0.25, max = 3,   value = 1,    precision = 2 },
	{ key = "turnScale",      label = "Turn torque",            min = 0.1, max = 3,    value = 1,    precision = 2 },
	{ key = "maxTurnRate",    label = "Max turn rate (rad/s)",  min = 1,   max = 15,   value = 6.5,  precision = 1 },
	{ key = "aimGain",        label = "Aim snappiness",         min = 1,   max = 30,   value = 9,    precision = 1 },
	{ key = "turnResponse",   label = "Turn controller gain",   min = 1,   max = 60,   value = 18,   precision = 1 },
	{ key = "knockbackScale", label = "Hit knockback",          min = 0,   max = 4,    value = 1,    precision = 2 },
	{ key = "recoilScale",    label = "Recoil",                 min = 0,   max = 4,    value = 3,    precision = 2 },
	{ key = "ramDamage",      label = "Ram damage (x mass x speed change^2)", min = 0, max = 0.00003, value = 0.0000028, precision = 7 },
	{ key = "ramGrace",       label = "Ram: free speed change (px/s)", min = 0, max = 300, value = 60, precision = 0 },
	{ key = "boostThrust",    label = "Afterburner thrust (x main)", min = 1, max = 6, value = 3,  precision = 2 },
	{ key = "boostDrain",     label = "Afterburner drain (capacity/s)", min = 0, max = 2, value = 0.15, precision = 2 },
	{ key = "boostRelight",   label = "Afterburner capacitor reserve (capacity)", min = 0, max = 1, value = 0.3, precision = 2 },
	{ key = "boostReserve",   label = "Afterburner on reserve (share of its extra thrust)", min = 0, max = 1, value = 0.75, precision = 2 },
	{ key = "thrustRecharge", label = "Power recharge while thrusting", min = 0, max = 1, value = 0.35, precision = 2 },
	{ key = "surfacePull", label = "Surface inward pull (px/s2)", min = 0, max = 100, value = 35, precision = 0 },
	{ key = "surfacePullRange", label = "Surface pull reach (px)", min = 200, max = 5000, value = 2200, precision = 0 },
	{ key = "gasPullScale", label = "Cloud-top pull multiplier", min = 0, max = 8, value = 4, precision = 2 },
	{ key = "currentScale",   label = "Planet current speed",   min = 0,   max = 3,    value = 1,    precision = 2 },
	{ key = "gunFalloff",     label = "Gun rounds: damage lost at max range", min = 0, max = 1, value = 0.6, precision = 2 },
	{ key = "artilleryFuse",  label = "Artillery proximity fuse (x splash)", min = 0, max = 1, value = 0.2, precision = 2 },
	{ key = "asteroidToughness", label = "Asteroid toughness (hp per r^2)", min = 0.005, max = 0.3, value = 0.05, precision = 3 },
	{ key = "asteroidImpact", label = "Asteroid impact damage", min = 0, max = 20, value = 8, precision = 1 },
	{ key = "huskToughness",  label = "Husk toughness (x ship armor)", min = 0.05, max = 2, value = 0.5, precision = 2 },
	{ key = "tractorBase",    label = "Tractor beam base range", min = 50, max = 800, value = 260, precision = 0 },
	{ key = "lootHoldAt",     label = "Looting: beam holds it within (x range)", min = 0.2, max = 1.2, value = 0.6, precision = 2 },
	{ key = "lootHoldAccel",  label = "Looting: beam pull on something your own mass (px/s^2)", min = 0, max = 4000, value = 1200, precision = 0 },
	{ key = "enemyDamage",    label = "Enemy damage",           min = 0,   max = 2,    value = 0.7,  precision = 2 },
	{ key = "camLead",        label = "Camera lead",            min = 0,   max = 0.6,  value = 0.3,  precision = 2 },
	{ key = "shake",          label = "Screenshake",            min = 0,   max = 2,    value = 1,    precision = 2 },
	{ key = "sellRate",       label = "Market: sell price (x list)", min = 0, max = 1, value = 0.5, precision = 2 },
	{ key = "timeScale",      label = "Game speed",             min = 0.1, max = 2,    value = 1,    precision = 2 },
}

for _, s in ipairs(T.specs) do T[s.key] = s.value end

function T.reset()
	for _, s in ipairs(T.specs) do T[s.key] = s.value end
end

-- Fixed conversion factors between data units and physics units.
T.FORCE_PER_KN = 100      -- 1 kN of engine thrust = this much force in pixel units
T.TORQUE_PER_TURN = 1000  -- 1 point of "turn" = this much torque

-- Share of a dead ship's fitted modules that survive in its husk.
T.moduleSalvage = 0.75
-- Rock chips and rare ore (src/rock_chips.lua).
T.chipHp = 4              -- one more hit pops it
T.chipPerRadius = 10      -- a rock sheds one chip per this many px of radius
T.chipMax = 12            -- ...but never more than this many
T.chipLife = 180          -- seconds before a chip nobody collects fades
T.drillOreMult = 2        -- ore from a chip a drill broke, against 1 when shot
T.rareChance = { rock = 0.06, ice = 0.08 }   -- chance a big rock has a gold core, big ice a crystal
-- Only some belt rock carries iron: the rest is barren stone that chips to
-- dust, so a miner has to look for the rusty ore rocks. A gold core can sit
-- in either kind, and shows nothing until a cut reaches it.
T.oreRockChance = 0.3
T.coreScanEvery = 0.5      -- seconds between deep-scanner sweeps for hidden gold
T.rareMinRadius = { rock = 55, ice = 30 }    -- only pieces this big carry one (ring ice runs small)
T.rareCovetRange = 6000   -- miners go after loose rare ore this close
-- NPCs detouring for rare ore (src/prospect.lua)
T.prospectRange = 2500    -- how close it has to pass to notice
T.prospectThink = 1.5     -- seconds between looks
T.prospectStandoff = 320  -- a gun's distance from the rock it cuts
T.prospectEager = { miner = 1, pirate = 1, trader = 0.35, patrol = 0, other = 0.35 }
T.prospectGiveUp = 60      -- seconds at one rock before a ship gives it up
T.prospectOffline = 0.06  -- offline: chance per leg into a belt, for a keen ship
T.rareCore = 0.4          -- the core's size, as a share of the rock's radius
T.rareChipShare = 0.3     -- a chip this much core is rare ore
T.chunkRadius = 14        -- a cut-off piece this big is a rock that chips on
T.cutMin, T.cutMax = 0.15, 0.55   -- how deep one cut goes, as a share of radius
T.wreckShotRecovery = 0.5 -- each cargo unit survives shooting a wreck; drilling preserves all

-- Station storage grid, in 1 m3 cells (every station has its own).
-- default station storage; a station sets its own with storage = { w, h }
-- (narrow and tall, so it stands under your hold and beside the market)
T.storageW, T.storageH = 9, 32

-- Looting and towing. A tap of the tractor key (shorter than tapTime
-- seconds) on a wreck or container opens it; holding it tows a container
-- on a towLength pixel line, and you can't fly faster than towSpeed.
T.tapTime = 0.25
T.towLength, T.towSpeed = 70, 220
T.towStiffness, T.towDamping = 15, 6
-- Loose loaded containers drifting in each field.
T.fieldContainers = 6

-- The ship you're given when you start out or lose yours.
T.starterHull = "clone_shuttle"   -- issued free on waking at a station where you have no ship parked
T.wreckClaimTime = 900   -- game seconds your own wreck is off limits to salvage crews (pirates still loot it)
T.wakeOut, T.wakeFade = 0.4, 0.4   -- waking as a clone: seconds to fade to white after pressing R, then back in (src/hud.lua)
T.cloneFee = math.floor(HOUR * 25 / 3)  -- CR charged each time you wake as a clone; credits may go negative (owed)
T.cloneBayHold = 7200  -- seconds a dead NPC pilot's clone waits at its bay for stock and a ship before it lapses (src/clones.lua)
T.cloneGrowTime = 120  -- seconds a clone bay takes to grow a body
T.cloneBayTick = 10    -- seconds between clone bay checks
-- Level enemies leave you alone until you come this close (or shoot them).
T.aggroRange = 2600
-- Site ships with nothing to fight drift round their post (src/ai.lua AI.siteIdle)
T.siteWander, T.siteWanderSpeed, T.siteWanderPause = 900, 160, 9
-- What an idle site ship sees (src/ai.lua pickTarget): out to
-- T.siteSightRange inside a cone of +-T.siteSightCone radians off its
-- nose, and T.siteNearSense all round.
T.siteSightRange, T.siteSightCone, T.siteNearSense = 4200, 0.8, 1200
T.siteGroupSize = 3            -- wildcats per group: one aggroing brings the group
-- Mass drivers (src/transit_drivers.lua): the capture ring's radius, seconds to
-- line up and to fire, the speed you leave and arrive at, how long after
-- arriving before a driver will take you again, and the fare in credits
-- (a base plus a little per AU).
T.driverRadius = 260
-- The approach behind the breech where its tractor takes you (length and
-- half-width), how fast it reels you in, and the most it can slow you
-- (px/s^2): come in faster than it can stop and you overshoot.
T.driverZone, T.driverZoneWidth = 600, 110
T.driverBarrel = 1000                -- the barrel's length
T.driverReel = 450
-- The tractor beam that catches ships (src/beam.lua): the most it can slow
-- the player (px/s^2) at a station's runway or a driver's breech. NPCs are
-- held without a cap.
T.beamGrip = 360
T.driverAlign, T.driverFire = 1.2, 0.25
-- how fast a driver's barrel swings round to its firing bearing (rad/s),
-- and its speed round the planet as a share of the current there
T.driverSlew, T.driverOrbitScale = 0.6, 1
T.driverExitSpeed = 16000
T.laneEntrySpeed = 2600
-- After the barrel: T.driverCoast seconds climbing to driverCoastSpeed with
-- the camera pulling out to cineZoom; then into the lane on a run-up of
-- laneRunup px short of its mouth, braking to laneEntrySpeed.
T.driverCoast, T.driverCoastSpeed, T.cineZoom, T.laneRunup = 0.7, 24000, 0.15, 20000
-- share of the driver's speed you still have as you enter the lane
T.laneKeep = 0.4
-- a cut that can't be avoided (fired at something solid, a map that
-- couldn't be built ahead) hidden in the lane's glow: seconds for it to
-- wash over, and to clear once the new level is in (Game:coverThen)
T.laneCoverIn, T.laneCoverOut = 0.18, 0.55
-- the map at a lane's far end is built ahead of you, a slice per frame
-- (seconds of each frame it may take), starting this far from the end
-- (px, on top of what's in view); the map you left goes once you're this
-- far past its edge (px, on top of what's in view)
T.laneStageBudget = 0.004
T.laneStageAhead = 60000
T.laneDropBehind = 8000
-- fastest you come out of a lane into a site's pocket (at its spawn point)
T.siteArriveSpeed = 600
-- how far past a map's edge the lanes (unused now) keep its scene in view
-- (px). Maps used to carry a ring of loose rock this far out past their
-- edge; every map is in a system space now, so that's gone.
T.mapOuter = 16000
-- The current reaches as far out as the body's map once did (its radius),
-- easing off to nothing over this share of that reach, from well inside
-- it: a taper with distance, with no line where it stops (and so it's
-- still where a moon's own current takes over)
T.edgeCurrentFade = 0.6
-- how fast the Heaven-Ladder's ring and elevators turn about Mars, in radians a second. They run
-- against the planet's current (which turns clockwise on screen).
T.elevatorSpin = 0.006
-- seconds over which lane drag comes back after you enter, so the kick
-- carries you a good way down the road
T.laneCarryTime = 20
-- the seconds a driver's extra kick takes to settle back to the lane's
-- speed (laneFlow: the lane carries you, and its traffic, src/transit_lane.lua)
T.laneKickTime = 6
T.driverCooldown = 6
T.gateLaneLength = 20000   -- between a site's pockets
-- acceleration gates (src/sites.lua): small single-target mass drivers
T.gateBarrel, T.gateHalfWidth, T.gateRadius = 520, 46, 300
-- an acceleration gate's shot: out of the barrel at gateExitSpeed, climbing
-- to gateCoastSpeed (a driver's are driverExitSpeed and driverCoastSpeed)
T.gateExitSpeed, T.gateCoastSpeed = 5000, 6500
T.gateZone, T.gateZoneWidth = 900, 170
-- A planet's gate to deadspace (src/deadspace.lua, data/gates.lua) is a
-- site's acceleration gate (the gate* sizes above), with nothing loose
-- within deepGateClear of it.
T.deepGateClear = 7000
-- Its shot (and the gates inside a complex): out of the barrel, then
-- straight on across the system to its far side (out past the furthest moon
-- or outpost, deepShotMargin beyond; a pocket's edge inside a complex). The
-- further that is, the faster: deepShotSpeed px/s for a crossing of
-- deepShotReach px, by the square root of the distance, between deepShotMin
-- and deepShotMax; so a longer crossing takes longer too. The ship is moved
-- along the line by hand, since Box2D won't move a body faster than
-- 15,360 px/s.
T.deepShotSpeed, T.deepShotReach, T.deepShotMargin = 24000, 100000, 15000
T.deepShotMin, T.deepShotMax = 16000, 60000
-- The lane picks up at the shot's speed and takes deepLaneTime s: carried
-- down steadily to deepLaneEnd (about a ship's own afterburner pace) over
-- all but its last deepLaneFree px, where you're on your own and can turn and
-- burn. It comes out deepStandOff px short of the edge of the map ahead,
-- room enough to stop before it.
T.deepLaneTime, T.deepLaneFree, T.deepLaneEnd = 7, 4000, 4500
T.deepStandOff = 6000
-- The lane home from a complex comes out deepHomeIn px inside the edge of
-- the planet's whole system space, heading in.
T.deepHomeIn = 3000
-- your hires are fired after you, deepHireGap s apart
T.deepHireGap = 0.3
-- How fast you're going shows on the shot and in its lane (src/render.lua,
-- Game:deepTells): dust fixed in space streaking past, deepDust specks in
-- each deepDustCell px square, each streak as long as you go in
-- deepDustStreak s; streaks off your ship as long as you go in deepTrail s;
-- and the view shaking, harder the faster, up to deepShakeMax at
-- deepShakeAt px/s.
T.deepDustCell, T.deepDust, T.deepDustStreak = 1400, 3, 0.04
T.deepTrail = 0.03
T.deepShakeAt, T.deepShakeMax = 50000, 0.55
-- The complexes behind them. Up to deepMax are open at once, one a gate; a
-- new one comes up about every deepEvery. Each is an open contract
-- (src/tasks.lua) posted by a station in the gate's system: up to deepCrews
-- crews take it, the first to beat everyone inside is paid deepPay, and it
-- closes deepSiteLife after the last crew signed on (or after it was posted).
T.deepMax, T.deepEvery = 5, 600
T.deepCrews = 3
T.deepPay = 20 * HOUR
T.deepSiteLife = 3600
-- NPC crews in them: a hunter takes the contract, and its squad, if it has
-- one, waits at the gate with it up to deepMuster s. Crossing
-- a pocket to its next gate takes deepGateTime where nobody's watching. One
-- locked in with nothing left to shoot is lost after deepStuckTime.
T.deepMuster = 600
T.deepGateTime = 20
T.deepStuckTime = 1500
T.deepGateGiveUp = 150         -- s a live one tries for a gate before it just goes
T.deepSeen = 15000            -- px from you inside which one coming home is seen to arrive
-- What losing the race to you costs you with a rival captain (points of
-- goodwill, before its temper and your history with it), by what it cost it:
-- it was inside; and how much worse if it lost a crewmate or barely got out
-- (under deepHurt of its armour). Fighting the same crew side by side, or
-- pulling it out of a losing fight, counts for you.
T.deepLossInside, T.deepLossBad = 14, 1.7
T.deepHurt = 0.35
T.deepBeside, T.deepSaved = 14, 30
T.deepLossFloor = -40         -- one lost race never takes a captain below this (hostile is -50)
T.deepHothead = 0.6           -- aggression from which a captain you've made an enemy of comes after you

-- Orbits: seconds of game clock for Earth's year (the other planets keep
-- their real years relative to it).
T.pickupInstant = 50 -- px from the hull: within this, E takes an item aboard at once
T.pickupDrag = 1.5 -- shared by live pickups and unloaded orbital catch-up
T.yearLength = 7200

-- Cyclers (src/cyclers.lua, data/cyclers.lua). A ride between two stops
-- takes cyclerRideBase s x AU^cyclerRidePower, never under cyclerRideFloor;
-- past cyclerRideTailAU it grows on a flat tail to cyclerRideCap at
-- cyclerRideCapAU, so the outer planets are a longer ride but not much.
-- cyclerTestRide, when set, makes every ride that many seconds instead.
-- A pass through a stop's space: a slow drift in from the edge (the
-- boarding window) of cyclerBoardTime s in the smallest space (Mercury's)
-- up to cyclerBoardTimeMax in the biggest (Saturn's), a fall toward the
-- planet of cyclerFallTime to cyclerFallTimeMax s (by size), speeding up, and a fling round it and out of
-- cyclerFlingTime s. The pass is part of the leg's ride: the deep-space
-- part is the ride less the pass, never under cyclerDeepMin s.
T.cyclerRideBase, T.cyclerRidePower, T.cyclerRideFloor = 42, 0.87, 45
T.cyclerRideTailAU, T.cyclerRideCapAU, T.cyclerRideCap = 9.5, 40, 360
T.cyclerTestRide = nil
-- (the fall is long enough to feel like gravity building up: it starts
-- at the drift speed and gains a few hundred px/s a second at first, so
-- a fast ship can chase it for a while)
T.cyclerFallTime, T.cyclerFallTimeMax = 35, 55
T.cyclerFlingTime, T.cyclerDeepMin = 20, 20
T.cyclerBoardTime, T.cyclerBoardTimeMax = 60, 90
-- A pass through a planet's system space: a wide parabola that comes in
-- from the stop it left, swings round the far side of the planet like a
-- gravity assist, and goes out toward the next, never nearer than
-- cyclerPassGap px outside the planet's map. Through its boarding window
-- it drifts in at cyclerSlowSpeed px/s (still moving: you have to chase it
-- down); after that it falls in and is flung out fast. It starts
-- and ends cyclerApproach px outside the space's edge. If the stops it
-- comes from and goes to lie within cyclerMinSpread (radians) of each
-- other, its ends are spread that far apart so it doesn't double back on
-- itself. In a belt (the space's band runs across) the path is a straight
-- line past the planet instead, with the same speeds.
T.cyclerPassGap, T.cyclerApproach, T.cyclerMinSpread = 15000, 20000, 1.2
-- A pass keeps its hull's bubble at least cyclerBodyGap px clear of every
-- other bubble in the space (moons, quarries, hideouts), swinging its
-- curve round or out to do it (src/cyclers.lua). In a belt the passes run
-- down fixed lanes across it, cleared of rock cyclerLaneClear px either
-- side.
T.cyclerBodyGap, T.cyclerLaneClear = 3000, 8000
T.cyclerSlowSpeed = 1800
-- In a belt (an arc, slowest at its apex) the boarding window is the
-- middle cyclerBeltWindow of the pass.
T.cyclerBeltWindow = 0.35
-- Slack for a ship flying out to its merge point: arriving this many s
-- early (and its run allowed 15% over), so it's settled before the hull.
T.cyclerFlySettle = 10
-- Off a cycler, bound for a place out past the planet's own map (a moon's
-- station): how close counts as there, on as an ordinary leg
T.cyclerArriveNear = 3000
-- A hull's own map (the cycler in open space, a moving bubble during a
-- pass): its radius in px, and how close to the hull's speed a ship has
-- to be to cross into it (catch up and you're swept along; otherwise it
-- goes by).
T.cyclerMapRadius, T.cyclerBoardSpeed = 7000, 800
-- How a hull points and burns through a pass (Cyclers.course and engines).
-- It has swung its nose to the way out by the last cyclerTurnSettle of the
-- fling. Its main engines take cyclerBurnLight s to light, and ease between
-- full, the cyclerCruiseBurn (0 to 1) of deep space and the braking burn
-- over cyclerBurnEase s; braking is done cyclerBrakeShare of the way
-- through the boarding window.
T.cyclerTurnSettle, T.cyclerBurnLight = 0.4, 3
T.cyclerCruiseBurn, T.cyclerBurnEase, T.cyclerBrakeShare = 0.16, 10, 0.35
-- From far off a hull is never drawn shorter than cyclerFarSize screen px.
T.cyclerFarSize = 34
-- Ships up to this long (px) park inside a cycler; longer ones take its berths.
T.cyclerHangarLength = 200
-- Changing cyclers at a stop: the next one has to leave at least this long
-- after the first gets in.
T.cyclerTransfer = 60
-- An NPC catching a cycler (src/npc_cycler.lua) gets onto the hull's pass
-- this far ahead of the hull as its slow stretch begins, then speeds up
-- evenly along it so the hull comes up behind it just as their speeds
-- match. Each ship's run is up to cyclerMergeSpread longer and up to
-- cyclerMergeSide to one side of the pass (inside the bubble), so ships
-- catching one hull don't all meet it in one spot.
-- The merge ends cyclerMergeLead px ahead of the hull, inside its bubble
-- (with cyclerMergeSide, under cyclerMapRadius - spaceHandoff) but clear of
-- the hull, so ships don't cross in on top of the station.
T.cyclerMergeLead = 4000
-- A merging ship more than cyclerMergeSlack px off its merge point closes on
-- it faster than the gentle boarding pull (src/npc_cycler.lua CT.steer).
T.cyclerMergeSlack = 1500
-- A ship undocking aboard a hull crosses out into the space only once it's
-- cyclerHullClear px past the station's edge (src/alife_game.lua).
T.cyclerHullClear = 1500
-- A station with no radius of its own is taken as stationRadiusDefault px
-- across from its middle (cycler starts and the hull clear check,
-- src/npc_cycler.lua). A ship flying a cycler's way counts a way point
-- reached once it's within cyclerWayReach px of it.
T.stationRadiusDefault, T.cyclerWayReach = 1500, 1500
T.cyclerMergeRun, T.cyclerMergeSpread, T.cyclerMergeSide = 6000, 3000, 2500
-- Each ship's way out to its merge runs up to cyclerWaySpread px to one
-- side of the shared way, easing out and back over cyclerWayRamp px at
-- each end (sampled every cyclerWayStep px), so a crowd catching one hull
-- flies abreast rather than nose to tail (src/npc_cycler.lua spreadWay).
T.cyclerWaySpread, T.cyclerWayRamp, T.cyclerWayStep = 1500, 5000, 1500
-- A ship waiting docked for its hull (CT.hold) reckons its flight out to
-- the merge round the planet's map, stretched this much for the rock.
T.cyclerHoldDetour = 1.0
-- Ships catching one hull set off from the stop over this many seconds,
-- by id, rather than all at once (src/npc_cycler.lua CT.lead).
T.cyclerDepartSpread = 40
-- ...and fly out from among the waiting ships at no more than this (px/s)
-- until cyclerWaitSpread * 1.5 px out, speeding up past it.
T.cyclerDepartCrawl = 250
-- (the crawl only after a wait longer than this, s: shorter, no crowd formed)
T.cyclerCrowdWait = 20
-- Docked at a station with a cycler to catch, an NPC stays docked until
-- it's time to go and meet the hull (any wait longer than the margin)
-- away; it leaves cyclerHoldMargin s early.
T.cyclerHoldMargin, T.cyclerHoldStagger = 20, 40
-- Changing loops, a ship with longer than this (s) to wait for its next
-- hull flies to the planet's cycler stop and waits there, not out where it
-- got off (src/npc_cycler.lua).
T.cyclerTransferWait = 45
-- Ships waiting at a cycler stop spread out round it, each to its own
-- place up to cyclerWaitSpread px off, easing out over cyclerWaitEase s (as far as it gets at
-- cyclerWaitRate px/s on average, on a short wait), and fly on from there
-- (src/npc_cycler.lua CT.waitPoint). A ship pushed off its spot drifts back
-- at no more than cyclerWaitPull px/s, at no more than cyclerWaitThrottle,
-- so its burn doesn't scorch its neighbours.
T.cyclerWaitSpread, T.cyclerWaitPull, T.cyclerWaitThrottle, T.cyclerWaitRate = 3000, 150, 0.25, 150
T.cyclerWaitEase = 20
-- A ship come for service to a station with no place for it waits outside
-- and asks again this often (src/upkeep.lua).
T.serviceBerthRetry = 15
-- ...and gives up on that station after this long, going on its way.
T.serviceBerthGiveUp = 180
-- NPCs slow down in dense rock (src/rock_pace.lua) to a speed they can
-- still dodge at: reacting (React, longer for a hull that turns to steer)
-- then braking within Room of the open run between rocks of radius RockR.
-- Cover is the share of the area that's rock: online within Look of the
-- ship, offline from the map's rock by distance from the planet in rings
-- Bin wide. Rocks over BigRock are obstacles to steer round, not field.
-- (off until turn-helm hulls can carry out a dodge: slowing alone didn't
-- stop the hits, and it slows every trade route through the belt)
T.rockPaceOn = true
T.rockReactTurn, T.rockReactStrafe = 1.2, .5
T.rockPaceRockR, T.rockPaceRoom = 60, .15
T.rockPaceLook, T.rockPaceBin, T.rockPaceBigRock = 2500, 1000, 300
-- Offline pace in a map follows how fast its live ships really fly there,
-- averaged over about this many samples (src/rock_pace.lua P.observe).
T.rockPaceSamples = 400
-- Flying between a planet's cycler stop (on its map's edge) and a hull's
-- pass, a ship keeps at least this far outside the map, going round it
-- rather than back across it (src/npc_cycler.lua).
T.cyclerStopClear = 3000
-- How fast a ship crosses open space to and from a pass (px/s, at least:
-- one that cruises faster keeps its own speed). Ships boost out there, so
-- a merge point round the far side of a big planet isn't minutes away.
-- Not tied to the cyclers' own speeds.
T.cyclerFlySpeed = 2400

-- The transit lane: length (base + per AU of distance), the radius of its
-- arc (at least; long lanes bend more gently), how far each side of the
-- median a lane runs and how soft the median is. The rest (buff, how
-- much is on the road) are live sliders in the debug panel: T.laneSpecs
-- below.
T.laneBase = 20000
T.laneArc = 60000
T.laneWidth, T.laneMedian = 2400, 400
-- Past laneFarAU, each extra AU of a trip adds only laneFarScale of an
-- AU of lane, so Neptune is a long haul but not minutes of road.
T.laneFarAU, T.laneFarScale = 5, 0.25

-- Gas giants: how far below the cloud tops you can go before the crush
-- starts, how much deeper it reaches full strength, its damage per
-- second there, and its drag.
T.crushStart = 2000
T.crushDepth, T.crushDamage, T.crushDrag = 8000, 260, 1

-- Cloud cities drift round their spot: this far across (px, each way),
-- and over these periods (s) across and up and down (the up and down
-- range is the layer between the cloud tops and the crush).
T.cityDriftAcross, T.cityDriftAcrossPeriod, T.cityDriftUp = 2500, 330, 260

-- Sleeping debris (Game:updateSleepers): rocks further than sleepFar
-- from the player stop being simulated and just follow their orbit, and
-- wake inside sleepNear; checked every sleepEvery steps.
-- A-Life prototype, separate from the debris sleep band.
T.alifeNear, T.alifeFar = 18000, 22000
-- A station this far (px, past its hull) from you is taken out of the
-- physics, and put back once it's within the second figure
-- (Game:streamStations). Beyond where live ships are woken, so none meets
-- one out of the physics.
T.stationStreamOut, T.stationStreamIn = 28000, 25000
T.alifeMoonEvery = 3  -- one in this many traders takes an eligible moon round trip
-- Legs between stops on one orbit follow it (src/alife.lua followOrbit):
-- a carrot this many radians ahead while the ship is within this fraction
-- of the stop's orbital radius. .2 rad keeps the chord's sag under 0.5%
-- of the radius (400 at Saturn's track, inside the Cassini division).
T.alifeArcStep,T.alifeArcBand=.2,.06
-- a ship woken from the abstract sim starts at no more than this x its cruise
T.alifeWakeSpeed=1
T.alifeGateExit = 2000  -- online ships fly beyond the existing moon gate before transfer
T.alifeSpread = 1500  -- persistent cross-track variation, fading at destinations
T.alifeLocalTick, T.alifeRemoteTick, T.alifeStay = 0.5, 2, 60
T.alifeSweepBudget = 0.00075 -- wall seconds before deferring the rest of an offline batch
-- Test, soak and probe runs (main.lua) turn this off so a run never depends
-- on how fast the machine is: map staging and the A-Life sweep then finish
-- their work instead of stopping at a wall-clock budget.
T.wallClockBudgets = true
-- In play, an error in one ship's update or in a world update is logged and
-- that ship dropped instead of ending the session (src/crash_net.lua, B-132).
-- Test, soak and probe runs turn it off so errors still fail them.
T.crashNet = true
-- seconds an unclaimed cargo container drifts before it is cleared (B-133)
T.containerLife = 30 * 60
T.alifeSweepStep = 1 / 120 -- offline record visits are spread over the tick in steps this long (see Game:updateALife)
T.securityThink, T.securityRange = 0.5, 6000
T.aggressionWindow = 90 -- game seconds to retain recent attacks for local response
T.aiSteerEvery, T.aiClearance = 0.2, 12
-- Steering keeps this share of the way covered between two looks
-- (speed x aiSteerEvery) as extra room round loose rock and wrecks
-- (src/local_navigation.lua Nav.steer, B-096).
T.aiLooseMarginShare = 1
-- A turn-helm hull slides with no side thrust: past this much speed
-- error across its route it turns its engines onto the error (px/s), and
-- goes back to facing the route once the error is under the release.
T.aiSlideCorrect, T.aiSlideRelease = 80, 30
-- An NPC moving to work faces the target once within this far of its
-- standoff, and its route before that (src/npc_actions.lua A.move).
T.npcFaceWorkWithin = 1500
-- Avoidance holds a ship to a speed it can stop from within this share of
-- the open run ahead (src/local_navigation.lua).
T.aiStopRoom = .6
T.npcDecisionInterval,T.npcControlInterval,T.npcCombatInterval=1,.2,.1
T.npcCruiseInterval=1
T.npcCrowdLook,T.npcCrowdMargin=2,800  -- replan at the combat rate when something solid is within 2 cruise replans of travel (+800px)
T.dockApproachRange=2500  -- inside hull radius + half length + this, an NPC flies its planned dock route (src/docking.lua)
T.npcDockCone,T.npcDockMarker=.35,700  -- dock approach: lined-up cone width per px out; marker distance beyond the hull
T.aiBoostCruise, T.aiBoostStopMargin = 3, 1800
T.aiPassingRoom = 300  -- extra room a ship passing (not docking at) a station keeps off its hull
T.aiAroundCornerSpeed = 200  -- passing a station on a planned way round: speed at each bend
T.aiPassBlindSpeed = 250    -- faster than this past a station, local avoidance watches its hull as well as the way round
T.aiStationSlowRange, T.aiStationSpeed = 5000, 450  -- dock approach: no burner inside this range, easing down to this speed by half of it
T.patrolInspect, T.pirateLinger = 10, 60
T.patrolDockEvery,T.patrolDockStay,T.patrolStandOff=3,45,450
-- Squads and battlegroups (src/squads.lua)
T.squadTick = 2              -- s between squad upkeep passes
T.policeWage = 3.75 * HOUR   -- credits an hour each police ship is paid by its faction, out of faction tax: a crew of three on hazard pay
T.squadSweepHold = 20        -- s a squad holds at each stop of its beat
T.squadRespondCount = 2      -- squads sent when a flagship calls
T.squadRespondTime = 180     -- s a called squad stays on the call
T.squadRespondHold = 30      -- s it holds at the call point before checking again
T.squadRegroupArmor = 0.4    -- leader armour share below which the squad goes home
T.squadRegroupStay = 120     -- s a regrouping squad waits at home for recruits
T.squadRegroupTries = 3      -- waits before it goes back out under strength
T.squadHitMemory = 8         -- s a hit on a live ship counts as 'under attack'
T.flagshipRebuild = 1800     -- s before a lost flagship is replaced
T.couriersPerSystem = 1      -- faction couriers per owned planet with a service fleet
T.minerCrewWage = .75 * HOUR       -- credits an hour a crew boss pays each member (each crew 0.8x to 1.2x this)
T.hunterCrewWage = 1.25 * HOUR      -- credits an hour a hunter boss pays each member (each crew 0.8x to 1.2x)
T.crewFounderAmbition = 0.7  -- ambition from which a captain founds a crew of its own
T.crewFounderCredits = 20000 -- credits it needs to found one (a busy miner has this in a few hours)
T.crewHireHours = 6          -- hours of a member's wage a boss must have to take one on
T.crewIndependence = 1       -- weight of independence in the roll to join crews: a ship joins if its roll >= independence x this
T.squadBossCut = 0.25        -- share of a crew member's ore pay that goes to its boss
T.squadJoinLoyalty = 0.6     -- loyalty a new member starts with (0..1)
T.squadLoyaltyPaid = 0.05    -- loyalty gained per hour paid
T.squadLoyaltyUnpaid = 0.5   -- loyalty lost per hour unpaid: about an hour of missed pay and they quit
T.squadLoyaltyPull = 0.15    -- loyalty lost per hour while a clearly better-paying crew is in the system
T.squadPoachMargin = 0.1     -- another crew's wage must beat yours by this share to pull or poach
T.squadPoachLoyalty = 0.35   -- below this loyalty a better-paying crew with room takes the member
T.squadQuitRest = 1800       -- s a ship that quit works alone before joining another crew
T.hireMax = 4                -- ships the player can hire at once (src/squads.lua)
T.hireWage = HOUR             -- default credits an hour a hire is paid, out of the player's credits
-- Hires on the player's wing (src/hires.lua, AI.wing in src/ai.lua)
T.hireWingBack = 260         -- px each pair of hires sits behind the one ahead
T.hireWingSpread = 240       -- px each pair sits out to the side
T.hireWingGain = 1.2         -- 1/s: how hard a hire closes on its slot
T.hireWingSlack = 120        -- px off its slot that counts as in it
T.hireCatchUp = 2000         -- px/s a hire closes at, on top of the player's own velocity (afterburner and all)
T.hireHeadingSpeed = 60      -- px/s: slower than this, the wedge faces where the player's nose points
T.hireLeash = 3000           -- px from the player past which a hire breaks off a fight and comes back
T.hireLossKeep = 8           -- hires lost (killed, quit) the roster remembers
T.hireDeathLoyalty = .35     -- loyalty each hire loses when the player dies; at zero it walks out
T.hireEscortRange = 4000     -- px: a following hire this close to the player travels with it (src/hires.lua)
-- A hire further than hireNavFar px from its slot in a planet's map
-- catches up along a way on the nav mesh (AI.hireWay, src/ai.lua), planned
-- again once the slot has moved more than hireNavDrift of the distance off
-- the way's end.
T.hireNavFar, T.hireNavDrift = 8000, 0.35
T.hireEscortSettle = 1       -- s between moving its record's node along with the player
T.hireFeeHours = 1           -- a recruit's signing fee, in hours of its wage (src/npc_chat.lua)
T.recruitMinAttitude = 0      -- what a captain must think of you (Rep.attitude) to sign on
T.hailRange = 2500            -- px: C hails an A-Life ship this close to you (src/npc_chat.lua)
T.hailCursorRange = 400       -- px: ...preferring the one this close to the cursor
T.hailLeash = 1.5             -- a call drops past hailRange times this
T.chatHoldRange = 450        -- px: a captain on a call closes to this from the player, then keeps station
T.chatHoldSpeed = 160        -- px/s it closes at, on top of the player's own velocity
T.originHomePull = .45        -- share of captains from the power their home system belongs to (src/origins.lua)
T.historyKeep = 12            -- entries a captain keeps of what passed between it and you (src/npc_history.lua)
T.historyMerge = 600          -- s: the same thing again this soon folds into the last entry
T.chatRehail = 120            -- s of universe clock a captain you hung up on ignores your hails
T.chatRest = 6 * 3600         -- s of universe clock before a captain forgets what it told you
T.chatHeat = 20               -- police heat at your node before captains mention it
T.chatDisliked = -15          -- faction standing at which its captains warn you
T.chatNewsChance = .35        -- chance a captain brings up a story the papers ran here
T.squadOddsPenalty = 0.15    -- raider's odds lost per ally of its prey in the area
T.npcRepairThreshold,T.npcRepairPerSecond=.7,4
T.stationOpeningCredits=60000 -- what a station's account opens with (src/accounts.lua)
T.factionOpeningCredits=2000000 -- and a faction's
T.factionFlowHours=6 -- half-life of a faction's rolling surplus/deficit (src/accounts.lua A.flow)
-- Station stakes (src/stakes.lua)
T.stakePublicCap = 0.49      -- most of a busy (public) station the player can own
T.stakeStrategicHomes=500 -- homes from which a station is strategic and never sold whole (src/stakes.lua)
T.stakePercentPublic = 40000 -- credits per percent of a busy station
T.stakePercentPrivate = 15000 -- credits per percent of a quiet one
T.stakeOfferShare = 0.1      -- share a station in debt puts up
T.stakeOfferBelow = 30000    -- account balance under which a station offers a stake
T.npcBaseStockLoads = 2     -- reserves of each munition an NPC's forward base keeps for its ships (src/npc_assets.lua)
T.npcBaseOrderReserve = 1000 -- credits a captain keeps back from its base's munition orders, so it can still pay the base's fuel (T.npcBaseUpkeep)
T.armoryOrderRate = 0.1    -- units an hour of a munition a station's captains order before its Armory shelves it (src/stockpile.lua)
T.retoolCost = HOUR * 125       -- credits to retool one slot of a station you own (src/retool.lua)
T.retoolTools = 12          -- crates of industrial tools the station needs delivered first
T.retoolMinutes = 20        -- minutes a slot stands idle while it is refitted (the clock runs in real time)
T.stakeOfferDays = 7         -- game days an offer stays up
T.stakePayout = 0.5          -- share of a day's account gain paid out as dividends
T.stationFloor,T.factionFloor=20000,500000 -- accounts pay down to these; past them the faction, then its home economy, pays (src/accounts.lua)
T.factionTax=.35 -- share of a station's takings paid to its faction (stations piled up money while their factions ran down at .25)
T.residentFoodPay=1.5 -- residents pay this multiple of the food list price for what they eat (src/food.lua)
-- Crew fatigue and shore leave (src/crew_fatigue.lua). Fatigue runs 0..1.
T.fatigueRate=.035          -- fatigue a minute underway (about 20 min from rested to the soft limit)
T.fatigueTransit=1.5        -- times that on an interplanetary crossing
T.fatigueFight=.05          -- added per fight
T.fatigueDamage=.1          -- added per whole hull's worth of armor lost
T.fatigueSoft=.7            -- a captain of middling ambition books shore leave here
T.fatigueAmbitionSpread=.3  -- ambition 0..1 moves that by -/+ half this
T.fatigueHard=.95           -- past this, no new jobs until it has rested
T.restSecondsPerFatigue=260 -- seconds of shore leave a whole unit of fatigue takes (at an ordinary station)
T.restMinStay,T.restMaxStay=60,600
T.restBaseRate=HOUR/20           -- credits a minute at an ordinary station, for a hull of 4 hangar cells or fewer (bigger hulls pay by the square root of their size)
T.restCrowding=.5           -- price rises this much as resting crews fill the station's places
T.restResidentialPrice,T.restResidentialSpeed=.6,1.5
T.restDepotPrice,T.restDepotSpeed=1.3,.7 -- faction-run depots (hubs, customs houses)
T.restDarkPrice=1.8
T.restHomePrice,T.restHomeSpeed=.5,1.2 -- at the ship's own home station
T.restHomeLoyalty=.5        -- how much a timid captain favours resting at home over a nearer station
T.restTimeValue=.6          -- credits a second of travel to a rest stop is worth, at middling ambition
T.restReserve=200           -- credits a crew keeps back rather than spend on shore leave
T.restHomeXp=1              -- rank experience for a full rest at home (src/npc_rank.lua)
T.fatigueHomeward=.8        -- from this share of its rest threshold a crew favours jobs ending in its home system
T.fatigueAwayPenalty=.5     -- how much a job ending away from home loses, at full fatigue (src/transport.lua)
T.restFoodPerCrew=.5        -- food crates a game hour each resting crew eats (src/station_needs.lua)
T.restWaterPerCrew=.3       -- water tanks a game hour each resting crew drinks
T.orderLotTargetMul=3 -- a consumer's order lot is at most this many times its target (src/economy.lua orderLevel)
T.basisMax=1.35 -- a landed cost counts toward the resale floor up to this many times list (src/markets.lua)
T.resaleMargin=.1 -- a station prices goods it bought in at least this much over their landed cost (src/markets.lua)
T.hubMarkup=.3 -- a logistics hub sells on what it imports at this markup (src/transport.lua)
T.npcStartingCredits=2000 -- what an arriving NPC has left after buying its ship
T.npcSavings=8000 -- over this an NPC refits or trades up its ship more readily (src/npc_refit.lua)
T.npcSupplyRetry=30 -- seconds before rechecking a dockside stock or price shortage
T.npcSupplyReserve=200 -- credits an NPC keeps back when buying ammo and flares
T.npcAmmoThreshold,T.npcAmmoSeconds=.2,10 -- seek supplies below 20%; fallback reserve = 10s of fire
T.pirateLootUnits,T.pirateLootTime,T.pirateLootRange=5,25,3000
T.pirateRetreatHealth,T.pirateRest=.35,30
-- Fencing (piracy.lua): share of its home station's bid a pirate gets for stolen goods
T.pirateFenceRate=.6
-- Raid targeting (piracy.lua P.wants): odds bonus for prey carrying what the raider's home station is short of
T.raidShortageBias=.25
-- Pirate berths (security.lua S.berths): a dark base with a shipyard keeps as
-- many raiders as its fuel stock covers, fuelReserves full reserves each, up to max
T.pirateBerths={max=10,fuelReserves=2}
-- One NPC cruise speed; hulls vary it by at most npcCruiseSpread either way.
T.npcCruise,T.npcCruiseSpread=650,.15
-- Passenger speed bonus: full share for a ship this much (fraction) faster
-- than the reference hull over a trip (src/passengers.lua P.speed).
T.passengerSpeedRange=.5
T.npcCruiseReferenceHull='ferrous_mule' -- the hull that cruises at exactly T.npcCruise (stock fit)
T.directLinkAngle=math.pi*.8 -- NPCs fly straight (round the planet) between nodes up to this far apart (at 2/3 pi,
-- two stations just past it with nothing between went the long way round);
-- kept well short of half the planet, where 'which way round' flips frame to frame
T.ramAggroShare=.15 -- a ram this share of max armour (or more) makes the victim hostile
T.npcIdleHomeDelay=60 -- seconds without work before returning to the assigned home station
-- NPC property (src/npc_assets.lua): spare hulls parked at home
T.npcSpareHulls=1        -- spare hulls one NPC keeps
T.npcSpareSavings=20000  -- savings over which a captain may buy a spare for other work
T.npcSpareReserve=5000   -- credits it keeps after buying one (the rent)
T.npcSpareChance=0.25    -- chance a look at the lot buys one
T.npcAssetCheck=300      -- s between one NPC's looks at its property
T.npcSwapIdle=90         -- s without work at home before swapping into a spare
-- NPC forward bases (src/npc_assets.lua): independent captains keep their
-- spares at a base of their own. Few in civilized space, many out past it.
T.npcBaseIndependence=.6 -- independence from which a captain wants a base over a hangar
T.npcBaseSavings=60000   -- savings it needs to buy and put one up
T.npcBaseUpkeep=HOUR/3     -- credits a base's owner pays to refuel it, each time it runs low
T.npcBaseSeedShare=.6    -- of a frontier area's base cap, how many are up at game start
T.npcBaseSeedWindow=7200 -- s after the start that seeding goes on, as later crews turn up
T.npcBaseOffMin=4000     -- a base sits this far off a node of its field ...
T.npcBaseOffMax=7000     -- ... at most this far
T.npcBaseClear=3000      -- and at least this far from every station and buoy there
T.npcBaseSpaceShare=.5   -- of the bases NPCs put up, how many go out in the system space round the map
T.npcBaseSpaceCap=3      -- NPC bases out in one system space at most
T.npcBaseSpaceGap=6000   -- and that far apart from every other satellite out there
T.npcBaseStay=20         -- s on its base's berth for a hull swap
T.npcPlanLife=2700     -- s an NPC's base errand job (src/npc_assets.lua) may take before it's dropped
T.npcDeliveryWait=1800 -- s an NPC's spare waits for a hauler before the order is called off
T.npcBaseCaps={
 civilized=1,            -- every other area
 frontier={antichthon=5,belt=4,ring=4,quarry=3,ceres_quarry=3,shoals=4,cordelia=3,milliways=3,
  jupiter=3,io=2,europa=2,ganymede=2,callisto=3,saturn=3,enceladus=2,titan=2,
  uranus=3,titania=2,neptune=3,triton=2,pluto=3},
}
T.offlineCombatTick, T.offlineCombatHit, T.offlineCombatRounds = 4, 0.15, 12
T.offlineCombatSegment, T.offlineRetreat = 0.12, 90
-- Offline combat rule (encounters.lua): pirates attack only at these odds or
-- better; faster prey escapes with chance (speed ratio - 1) x gain, capped;
-- armour fraction where each kind of ship breaks off.
T.offlineEngageOdds, T.offlineEngageWindow = 0.6, 60
T.offlineEscapeGain, T.offlineEscapeMax = 1.5, 0.8
-- Robbery (robbery.lua): share of trade goods a pirate demands, seconds to
-- comply, seconds a complying ship is spared afterwards.
T.robberyShare, T.robberyWindow, T.robberySpare = 0.5, 20, 120
T.robberyHaggle, T.robberyHaggleCut = 0.4, 0.6   -- chance a haggle cuts the demand, and to what share
-- Distress (distress.lua): how far a stranded ship's call reaches online,
-- seconds between calls, seconds a helper has to deliver, and the share of
-- its normal fuel reserve a stranded ship asks for.
T.distressRange, T.distressRetry, T.distressWindow, T.distressShare = 20000, 30, 120, 0.5
T.distressMinSpare = 3   -- units of fuel a helper must be able to spare
T.offlineStationAccuracy = 0.5   -- turret hit chance offline
T.offlineCivilianBreak, T.offlinePirateBreak, T.offlinePatrolBreak = 0.6, 0.4, 0.3
-- Ship losses: the chance a robbed civilian is destroyed anyway, and the
-- chance any other side that breaks off a fight doesn't get away. Lost
-- ships are replaced from the shipyards, which is what keeps ships,
-- modules and ammo selling.
T.pirateScuttleChance, T.offlineBreakKill = 0.5, 0.5
T.alifeWreckLifetime = 1800
-- The fixed fleet (src/arbiter.lua): haulers and miners across the whole
-- system. With ~46 police, the pirate bases' launches and a few couriers,
-- about 300 ships fly.
T.fleet = { hauler = 190, miner = 55 }
T.population = {
 -- pirates have no per-region target: dark bases launch them (T.pirateBerths)
 pirate={minDelay=180,maxDelay=300},
 hauler={minDelay=180,maxDelay=300},
 patrol={minDelay=180,maxDelay=300},
 courier={minDelay=240,maxDelay=420},
 technician={minDelay=240,maxDelay=420},
 miner={minDelay=180,maxDelay=300},
 hunter={minDelay=300,maxDelay=600},
}
-- Wildcat sites (src/sites.lua Sites.tick, src/wildcats.lua)
-- Sized to the population: wildcat crews make up about T.siteShare of the
-- living NPCs (hunters not counted; they follow the wildcats). Short of that, a site opens every
-- T.siteSpawnEvery; a world (or save) with none gets its share at once.
T.siteShare = 0.09
T.siteSpawnEvery = 120        -- s between new sites while crews are short of their share
T.sitesPerPlanet, T.sitesMax = 3, 16
T.wildcatSortieEvery = 900    -- s between a posted wildcat's raids (give or take 40%)
T.wildcatSortieTime = 900     -- s a wildcat raids before heading home empty-handed
T.wildcatIdleHome = 120      -- s a wildcat out raiding waits with no raid to take before heading home
T.wildcatSortieHealth = 0.8   -- share of armour a wildcat wants before it goes out
T.wildcatPatchRate = 0.5      -- share of full armour patched per hour at the site
T.hoardFenceAt = 30           -- units of stolen goods on a site's hoard that send one wildcat to fence it
-- Bounties: every wildcat is worth this much to whoever lands the last hit
-- (plus a little per point of its hull's armour), paid by its system's
-- paying station; the player's are paid in one lump every bountyNoticeSeconds
T.bountyNoticeSeconds = 300
T.huntersPerWildcat = 0.5     -- the hunter population follows the wildcats alive
T.bountyPerHead, T.bountyPerArmor = 5 * HOUR, HOUR / 120
T.siteSalvageLife = 2700      -- s a cleared site stays open as a salvage area, at most
T.siteSalvageSlots = 3        -- salvage jobs posted per cleared site, by way of its hideout
T.hideoutWreckSteel = 40      -- steel a wrecked hideout is cut down to once it's stripped
T.factionFleetShare = .85     -- chance a faction crew flies the faction's own service hull (where it has any)
T.pirateWantedHours = 6     -- a pirate who robs a ship where a station keeps the law is wanted this long after its last robbery (src/pirate_bounty.lua)
T.pirateBountyPerRobbery = HOUR * 5 / 3 -- each further robbery adds this to its bounty
T.warrantSearchBase = 1500   -- a bounty job's search circle round the last sighting, px
T.warrantSearchGrowth = 400  -- and how much wider per minute the sighting ages
T.warrantSearchMax = 9000
T.bountyJobDeadline = 3600 -- a held bounty job on a wildcat (no warrant clock) runs this long
T.headBountyStanding = 2   -- standing with the paying faction for each wanted ship you kill, job taken or not
T.wreckBountyStanding = 0.5 -- and for each posted wreck you clear
T.wreckBountyMarkRange = 600 -- the ring round a held wreck bounty's wreck, px
T.bountySlots = 3             -- hunters the board sends at one site at once
-- On top of the heads, clearing a hideout under bounty pays the crew that
-- lands the last kill, if it's on the hideout's contract (src/wildcats.lua
-- W.contract): hideoutClearBase plus hideoutClearPerHead per wildcat the
-- site had when the bounty went up. Hunters on a slot are on it; the player
-- signs it on the Bounties pane.
T.hideoutClearBase, T.hideoutClearPerHead = 4 * HOUR, 2 * HOUR
T.huntersPerSystem = 3        -- bounty hunters per owned system with a trade station
T.hunterReadyHealth = 0.8     -- share of armour a hunter wants before it takes a bounty
T.hunterRangeAU = 12          -- AU a hunter travels for a site bounty (its own system's first)
T.hunterBreakKill = 0.3       -- chance a hunter that breaks inside a site doesn't get out
T.hunterAssaultTime = 3600    -- s a hunter stays inside a site before it gives up and pulls out
T.npcWarpDuration = 1.5
T.npcDriverArrivalTime = 20   -- s after leaving a driver lane that an NPC waking up comes in along the rail
T.npcArrivalBeyondEdge = 1500 -- px past the map edge where an NPC off a driver lane comes in, on its origin planet's bearing
T.npcArrivalWidth = 4000     -- px across (and half that deep) the band driver arrivals spread over, by id
T.sleepFar, T.sleepNear, T.sleepEvery = 7000, 6000, 12
T.sleepViewMargin = 1000   -- px past the screen's edge that debris is kept awake (zoomed out)
-- Cloud-city launches: how long the city's beam carries a departing NPC up
-- out of the cloud-top pull at most (Game:cloudClimbing), in seconds.
T.cloudClimbTime = 60
-- and how near a cloud city its inbound traffic is held up the same way (px)
T.cloudHoldRange = 4000

-- Berth ship capacity is independent of the authored pad/editor marker size.
T.berthShipScale = 3

-- Hangar bays: cells across and down, and how many pixels of hull length
-- or width one cell stands for (a Wisp is 4 x 2, a Bastion 14 x 5).
T.hangarW, T.hangarH, T.hangarCell = 12, 10, 20
T.repairRate = 6          -- credits per armor point at a station repair bay (station def repairRate overrides)

-- Markets (src/market.lua, data/markets.lua). Credits you start with; the
-- trade grid and a station's shelf, in cells; how long something you sold
-- stays for sale before it's sold on; and how long one more stack takes to
-- come in, by kind (seconds of game time).
T.startCredits = 5000
T.startCargo = { rounds_s = 200 }   -- a new game's hold: rounds for the starting Gun S

-- How far the camera zooms out (mouse wheel), as a scale.
T.minZoom = 0.17 / 1.5   -- pulled out with T.mapScale
T.dockPan = 9000         -- how far you can look from your parked ship (src/ui/desk.lua)
T.dockPanSpeed = 900     -- W A S D while docked: screen pixels a second
T.smallMapAcross = 24000 -- the small map's width in world units, before zooming

T.tradeW, T.tradeH = 7, 17
-- (your inventory and the market fit side by side on a 1920 px screen)
T.marketW, T.marketH = 12, 28
T.resaleTime = 600
T.restockAmmo, T.restockS, T.restockM, T.restockL = 180, 300, 600, 1200

-- Developer cheats, toggled from the debug panel.
T.dev = { god = false, infiniteAmmo = false, showHold = false }

-- Fresh out of a driver (src/transit_drivers.lua): no drag until you're slower
-- than coastSpeed, and the planet's current pushes you by coastDrift.
T.coastSpeed = 900
T.coastDrift = 0.12

-- Transit lane knobs, shown as sliders in the debug panel's Transit lane
-- section. laneRamp: how far past the lane's edge the buff and the
-- current fade out. Rocks and derelicts are laid out when you enter.
T.laneSpecs = {
	{ key = "laneRocks",       label = "Rocks on the road (per 10k px)", min = 0,  max = 15,    value = 1,     precision = 0 },
	{ key = "laneHazardDepth", label = "Moon rock belt minimum depth (px)", min = 8000, max = 60000, value = 24000, precision = 0 },
	{ key = "laneOffroad",     label = "Rocks off-road (per 10k px)",   min = 0,    max = 60,    value = 12,    precision = 0 },
	{ key = "laneDerelicts",   label = "Derelicts (per 100k px)",       min = 0,    max = 10,    value = 1,     precision = 1 },
	{ key = "laneFlow",        label = "Lane speed (px/s)",             min = 300,  max = 12000, value = 6000,  precision = 0 },
	{ key = "laneThrust",      label = "Lane buff: thrust x",           min = 1,    max = 6,     value = 3,     precision = 2 },
	{ key = "laneDrag",        label = "Lane buff: drag x",             min = 0.05, max = 1,     value = 0.25,  precision = 2 },
	{ key = "laneRamp",        label = "Off-road falloff (px)",         min = 0,    max = 8000,  value = 3000,  precision = 0 },
	{ key = "lanePerAU",       label = "Lane length per AU (px)",       min = 2000, max = 100000, value = 50000, precision = 0 },
}
for _, s in ipairs(T.laneSpecs) do T[s.key] = s.value end

function T.resetLane()
	for _, s in ipairs(T.laneSpecs) do T[s.key] = s.value end
end


-- Moons (src/moons.lua): the way out toward a moon is departArc px of the
-- map's edge. Crossing it outward hands off immediately without taking
-- control or zooming the camera. The lane mouth starts rampLead ahead.
T.departArc = 9000
T.moonLaneMemory = 180 -- seconds out of view before discarding the last moon corridor
T.rampLead = 1500
-- Past a map's edge (Game:applyBoundary): outward speed bleeds away at up
-- to edgeBrake per second, reaching full strength edgeSoft px out, and a
-- drift of edgeDrift px/s^2 carries you slowly back in.
T.edgeBrake, T.edgeSoft, T.edgeDrift = 1.5, 3000, 40
-- System space (src/system_space.lua, docs/world/open-space.md): a planet
-- whose moons sit as bubbles in one big open space around it, with no
-- walls. radius: the space's own soft edge, from the planet's centre;
-- orbits: each moon's distance from the planet (px), on the bearing of
-- the planet's gate to it at clock 0.
-- Each moon's orbit is the planet's map radius, the open gap between the
-- two maps' edges, and the moon's map radius. Saturn's rings out past its
-- map (whose own C, B and A rings end at the edge, about 2.8 Saturn radii
-- as on the real one): the narrow F ring, the faint G ring, then the wide
-- E ring, fed by Enceladus's plumes and thickest along its orbit. rock: per
-- million px^2 (streamed in cells round you, Game:updateRing); ice: how
-- strongly the band's ice is drawn (src/render.lua); peak, spread: where a
-- band is thickest and how fast it thins (Fields.ringShape). The buoy
-- chains run through on corridors cleared of rock.
T.systemSpace = {
	-- no moons: open space round the map all the same, for the cyclers to
	-- pass through
	mercury = { radius = 130000, orbits = {} },
	venus = { radius = 150000, orbits = {} },
	-- the belt (Ceres and Providence): a stretch of it, a thick band of
	-- rock running straight across the space (across: the band is measured
	-- off its centre line, not round the middle), `half` of the space's
	-- radius either side of that line (Fields sets the edge once the
	-- radius is final) and thickest along it. Above and below it the space is
	-- open: the cyclers pass through there (src/cyclers.lua's lanes).
	-- still: the space doesn't turn (its quarry and hideouts stay put).
	-- The quarry is a bubble out in the rubble; the buoy chain to it is a
	-- corridor cleared through. mix: what the rock is; size: smallest and
	-- largest rock (px); big: the chance a rock is a boulder instead, and
	-- the smallest and largest boulder (px); dust: the haze's colour.
	belt = { radius = 160000, still = true, orbits = { ceres_quarry = 108000 },
		ring = { { 0, 100000, rock = 0.9, ice = 0.06, across = true, half = 0.45, peak = 0, spread = 150000, floor = 0.5,
			mix = { rock = 9, ice = 1 }, size = { 28, 160 }, big = { 0.1, 200, 480 }, dust = { 0.78, 0.68, 0.56 } } } },
	ring = { radius = 160000, still = true, orbits = { quarry = 112000 },
		ring = { { 0, 100000, rock = 0.85, ice = 0.05, across = true, half = 0.45, peak = 0, spread = 150000, floor = 0.5,
			mix = { rock = 1 }, size = { 28, 160 }, big = { 0.1, 200, 480 }, dust = { 0.78, 0.68, 0.56 } } } },
	-- the Shoals: the cartel's freeport on the belt's orbit, in the same
	-- belt as Ceres and Providence (no quarry of its own)
	shoals = { radius = 160000, still = true, orbits = {},
		ring = { { 0, 100000, rock = 0.9, ice = 0.04, across = true, half = 0.45, peak = 0, spread = 150000, floor = 0.5,
			mix = { rock = 9, ice = 1 }, size = { 28, 160 }, big = { 0.1, 200, 480 }, dust = { 0.72, 0.6, 0.52 } } } },
	-- Antichthon: Earth's orbit across the Sun, open and empty
	antichthon = { radius = 130000, orbits = {} },
	pluto = { radius = 140000, orbits = { milliways = 100000 } },
	earth = { radius = 290000, orbits = { luna = 168000 } },
	mars = { radius = 245000, orbits = { phobos = 96000, deimos = 141000 } },
	jupiter = { radius = 420000, orbits = { io = 160000, europa = 215000, ganymede = 270000, callisto = 340000 } },
	saturn = { radius = 500000, orbits = { enceladus = 200000, titan = 373000 },
		ring = {
			{ 128600, 134000, rock = 0.6, ice = 0.16 },                                    -- F
			{ 150000, 165000, rock = 0.02, ice = 0.045 },                                  -- G
			{ 170000, 285000, rock = 0.12, ice = 0.11, peak = 200000, spread = 32000 },    -- E
		} },
	uranus = { radius = 320000, orbits = { cordelia = 150000, titania = 202000 } },
	neptune = { radius = 335000, orbits = { triton = 216000 } },
}
-- Seconds for a system's moons to go once round their planet. They turn
-- together as a rigid wheel (Fields.systemTurn): you see them move, but
-- the distances between them never change. 0 holds them still.
-- Wildcat hideouts (Fields.hideoutSpot): open space between a system's
-- outermost moon and the nearest a hideout can be, and how much further out
-- one can be (px). The space reaches T.hideoutGap past the furthest.
-- Round each map out in a belt (Ceres, Providence, their quarries and
-- hideouts) the belt's rock thins a little over this far past the map's
-- edge (px), easing from the map's own rock into the belt's.
T.beltHalo = 12000
-- Rock per million px^2 (before T.mapDensity) at the edge of Ceres's and
-- Providence's maps, thickening to meet the belt outside, and all through
-- the belt's quarries. Lanes are cut through it toward each linked body
-- (Fields.beltLanes), starting this far out (a fraction of the radius) in
-- a map with a current; and the quarries' drill rocks keep this much room
-- round them (px).
T.beltEdgeDensity = 1.8
T.quarryBeltDensity = 1.4
T.beltLaneFrom = 0.45
T.quarryDrillRoom = 2500
T.hideoutGap = 30000
-- An outpost's bubble (Fields.outposts): one minor station and a little rock.
T.outpostRadius = 18000
-- Outpost traffic (docs/world/station-roles.md): homes at each outpost's
-- station open to NPCs of its planet (src/npc_home.lua), and how often a
-- wildcat's sortie goes to rob an outpost in its system instead of raiding traffic.
T.outpostHomes = 2             -- NPC homes per outpost station
T.wildcatOutpostRaidChance = 0.25
-- Shakedowns (src/shakedown.lua): anyone armed threatening a station.
T.shakedownShare = 0.3         -- share of each shelved good an unarmed station hands over, hold allowing
T.shakedownStandFirm = 2       -- a station whose guns' dps is this many times the demander's refuses; less armed, it pays less
T.stationArmsMax = 4            -- most guns a station mans (src/station_arms.lua)
T.stationDpsMax = 300           -- most damage per second a station's guns do together
T.stationTurretTurn = 30        -- degrees a second a station turret turns at most: fast ships can outrun it
T.stationMagazineRounds = 120  -- rounds each station gun keeps in its magazine, topped up off the station's shelves
T.shakedownHeat = 80           -- heat at the station for the player who made the demand
T.shakedownStanding = 10       -- standing lost with the station's owner
T.shakedownCooldown = 600      -- s before the same station can be shaken down again
T.shakedownBar = 1800          -- s a station won't let a ship that shook it down dock
T.shakedownWindow = 60         -- s a station has to give in before its answer stands
T.shakedownPressure = 3000     -- damage on a station that matches its full nerve
T.shakedownHelpNerve = 0.6     -- nerve police on their way (before the deadline) add
T.shakedownCounter = 0.4       -- a counter-offer's cut of the share before any pressure
T.shakedownTakeCut = 0.5       -- an NPC takes a counter worth this share of its demand, or presses
T.shakedownPoliceClose = 20    -- s out: police this close count as at the station
T.shakedownGuess = 0.5         -- how far off (either way) a crew's guess at a station's guns can be
T.hideoutSpread = 90000
-- The moons hold still round their planet (0). A period in seconds turns them
-- as one rigid wheel; that put every moon's stations in a moving frame for
-- little gameplay, and a still system can later become one continuous world.
T.moonOrbitPeriod = 0
-- how much further a system space's maps stretch their open space (on top
-- of T.mapScale), debris thinned to keep the same counts
T.spaceMapStretch = 1.6
-- how far past a map's edge you cross into space, or inside it you cross
-- back (px; either way, so you never flicker at the line)
T.spaceHandoff = 600
-- Floating origin (src/float_origin.lua): in a system space the physics
-- origin moves to the player once they're this far from it (px, on each
-- axis), snapped to a grid; 0 turns it off.
T.floatOriginRebase, T.floatOriginGrid = 40000, 10000
-- One world per planet, first slice (docs/world/one-space-per-planet.md):
-- the planet's own map and its system space are built as one map, so
-- flying out past the planet's edge is no handoff. Moons, outposts and
-- hideouts are still bubbles. False brings back the planet's map and its
-- space as two maps with a handoff between them.
T.mergedPlanetSpace = true
-- Second slice: each moon's map built into its planet's too, at its place
-- (Fields.center), so only cyclers, outposts and hideouts are still
-- bubbles. Needs T.mergedPlanetSpace and still moons (T.moonOrbitPeriod 0).
-- False brings back each moon as a map of its own. A save made with it on
-- keeps its moons' things in the planet's map, so turning it off later
-- leaves them where they were saved, away from the moon.
T.mergedMoons = true
-- Outposts built into their planet's map as regions too, like its moons
T.mergedOutposts = true
-- And the wildcat hideouts, built and dropped as their sites come and go
T.mergedHideouts = true
-- A wreck or base goes from a map into the system space once it's this
-- far (px) past the map's edge, and back in once it's this far inside.
T.spaceObjectHandoff = 200
-- Forward bases (src/satellites.lua Sat.badOrbit, Sat.badSpaceSpot): one
-- put up in a map keeps this far (px) past any station's hull, so bases
-- don't crowd the stations' own space; one out in system space keeps this
-- far clear of the planet's map and of the ring each moon's map sweeps.
-- The player may have T.fobSpaceCap bases out in system space on top of
-- Sat.fobCap in orbit.
T.fobStationClear, T.fobSpaceClear, T.fobSpaceCap = 8000, 4000, 2
-- A base out in the space that's been towed this far (px) and come to
-- rest takes its travel-graph node with it (src/satellites.lua Sat.syncNodes).
T.fobNodeMove = 1500
-- Deliveries out to a base in system space (its node, src/fields.lua
-- Fields.setBaseNodes) pay for the run out past the planet's map: every
-- T.fobPxPerAU px of it counts as an AU of route in the freight quote
-- (src/transport.lua) and the ship-delivery fee (src/ship_delivery.lua),
-- on top of a flat out-of-the-way charge per m3 of goods or per hull.
T.fobPxPerAU, T.fobFreightPerM3, T.fobShipFee = 100000, HOUR / 80, HOUR * 25 / 12
-- loose rock in system space (per 100M px^2), and the nav buoys laid
-- from the planet's edge to each moon's (px apart)
T.spaceDebris, T.spaceBuoySpacing = 0.35, 15000
-- The system-space nav mesh (src/space_nav.lua, docs/world/space-nav.md):
-- the lattice's spacing is the space's radius over navCells, kept between
-- navSpacingMin and navSpacingMax px; nodes link to others within
-- navLinkReach spacings; an edge's terrain is sampled every navEdgeSample
-- px; nodes and doors keep navBubblePad px off a map's edge. navCaution:
-- seconds of detour a ship would trade for one fewer boulder in its way.
T.navCells, T.navSpacingMin, T.navSpacingMax, T.navLinkReach = 22, 6000, 24000, 1.05
T.navEdgeSample, T.navBubblePad, T.navCaution = 1500, 2000, 20
-- A cycler plan's mesh searches are kept by their ends rounded to this
-- (wheel-frame units), at most this many before the store is cleared (B-095)
T.cyclerWayCacheStep, T.cyclerWayCacheSize = 400, 2000
-- Over an open planet's map the mesh keeps navPullClear px past the body's
-- pull band; belt rock is never laid within navBodyRockClear px of a body
-- (src/space_nav.lua).
T.navPullClear, T.navBodyRockClear = 300, 1500
-- and how far the mesh keeps off the whale at Pluto (px)
T.navSolidClear = 200
-- How fast the whale turns where it lies (rad/s): once in 10 minutes.
T.whaleSpin = 2 * math.pi / 600
-- Round such a body the mesh is rings, the first navInnerSpacing px apart
-- just off its pull band, each next one navInnerGrowth times further out
-- until they're as far apart as the lattice; each node is linked to those
-- within navInnerReach spacings of its ring.
T.navInnerSpacing, T.navInnerGrowth, T.navInnerReach = 4000, 1.25, 1.6
-- Flying it (src/space_flight.lua): each ship keeps navLaneMin to
-- navLaneMax px to its own side of its route, aims navLook px (or two
-- seconds) ahead along it, and flies in rock mode (dodge speed, a plan
-- round the rock near it, no burner) where the cover is navRockCover or
-- more, or there are boulders.
T.navLaneMin, T.navLaneMax, T.navLook, T.navRockCover = 250, 800, 5000, 0.002
-- A woken ship on a record's way keeps to the record's leg clock
-- (SF.pace, B-094): its planned pace on the stretch, times 1 plus navPaceGain
-- times how far behind the clock it is (as a share of the leg), held
-- between navPaceMin and navPaceMax of the planned pace.
T.navPaceGain, T.navPaceMin, T.navPaceMax = 4, 0.4, 1.6
-- Within navPaceClear px of the hull of the station it left, a ship ahead of
-- its record's clock still flies at cruise (src/ai.lua): crawling there left
-- it to the station's spin (B-097).
T.navPaceClear = 3000
-- Nav mesh work kept off any one sim step (src/space_nav.lua, B-095): a
-- rebuild after a hideout opens or closes runs navRebuildSlice terrain
-- samples a step (0: all at once, as a first build does); a profile's
-- handling is rounded to navProfileBrakeStep so fits that brake about
-- alike share their routes; and records from an old save without a way
-- find at most navLazyWays of them a step (the rest are drawn straight
-- until their turn).
T.navRebuildSlice, T.navProfileBrakeStep, T.navLazyWays = 400, 25, 2
-- Route planning asks the mesh how long a leg takes (src/travelgraph.lua
-- G.meshTime) and keeps each answer this long (s of game time): the
-- stations move slowly on their orbits.
T.navPlanKeep = 600
-- A job out in a planet's map further than this (px) from the ship (a
-- wreck, loot, a rock) is flown to over the nav mesh, offline and online
-- (src/npc_actions.lua); nearer ones straight, by local steering.
T.navJobFar = 6000
T.laneBuoysHidden = 2   -- a belt map's lane buoys nearest the hub each way, kept as waypoints but not drawn
-- half the width of the corridor kept clear of rock along each buoy chain
T.spaceCorridor = 3000


-- Surface drills emit bounded batches; both online and offline mining share them.
-- (faster than before the chunks shrank, so a drill still yields the same ore
-- an hour: about 1.3 units a chunk now against 2.1)
T.drillIntervalMin,T.drillIntervalMax,T.drillCap=1.55,5,18
-- drill chunks stay small (iron or ice, never gold), so the belts are where
-- the big ore rocks are
T.drillRockMin,T.drillRockMax=24,56
-- A drill fires each chunk straight out along its rail, inside a narrow
-- cone (drillSpread, radians either side), and it brakes to a stop in the
-- spoil field drillThrowMin..Max px past the muzzle (speed = distance x
-- damping). Miners wait off to one side of that field (mineWorkSide) and
-- go in once a chunk has settled, so nothing is ever fired at them.
T.drillThrowMin,T.drillThrowMax,T.drillSpread=450,1150,.12
T.miningSettleTime=3
T.mineWorkAltitude=1500
T.mineWorkSide=1100
T.minersPerArea,T.miningChunkDamping=3,1.1
-- m3 of ore a mining station may hold over its own target before its mine
-- jobs close until freight takes some away (src/mining.lua)
T.mineDepotM3=600 -- the most ore a mining depot piles up for freight (Economy.supplyShelf sizes it by what it ships)
-- a miner fills its hold before heading home, unless the drill has had no
-- rock for it this long (src/mining.lua)
T.minerIdleReturn=120
T.mineChunksPerCrew=4
-- Belt prospecting (src/quarry.lua): ambitious miners cut wild belt rock
T.quarryAreas={'belt','ring'}  -- Ceres's belt and Providence's
T.quarryCrews=6             -- prospecting jobs open in each belt system
T.quarryPriceSpread=.15     -- a crew sells at any belt station paying within this of the best
T.prospectorAmbition=.6     -- miners this ambitious or more go prospecting
T.quarryRange=7000          -- how far round itself a prospector looks for live rock
T.quarryShift=1800          -- seconds out before it goes to sell
T.quarryRate=.03            -- offline: ore units a second of work
T.quarryRarePerHour=.4      -- offline: rare finds an hour of work -- a drill takes one more crew only while this many chunks a crew wait there
T.miningOrbitDamping=1.1
T.miningScan=.5
T.chuteHold=4 -- s after firing a blocked drill chunk can still be held in the rail (src/mining.lua)
T.chunkClearance=30 -- px a drill chunk keeps from any hull when it comes into the map or is lifted out of one

-- Bounded saved observations; quiet physical fights end after this interval.
T.historyLimit,T.historyQuietTime=256,5

-- Inventory-fuel prototype. One unit provides this much electrical energy.
T.reactorFuelItem,T.reactorFuelEnergy='deuterium_canister',1750
T.idleDrain=0.5  -- share of modules' standing powerDraw a ship actually pulls
T.turnDrain=0.25 -- share of the main-drive load that turning alone costs
T.orderMinLoad=10   -- the smallest part of a goods order a hauler will take
T.orderLotHours=4   -- a buyer orders at least this many hours of its own use at once
T.orderMinFreight=HOUR*2/3 -- and an order pays a hauler at least this over an AU (E.minOrder)
T.orderMaxVolume=200 -- cubic metres in one ordinary (not hub-to-hub) order: a median hauler's hold
T.agendaMaxJobs=4     -- most jobs one NPC holds at once (src/npc_agenda.lua)
T.agendaHoldPerJob=80 -- m3 of hold per extra job it may hold
T.freightStallTime=90 -- seconds of live flight without progress before replanning
T.freightProgressDistance=180 -- px towards the active waypoint
T.freightRelayVolume=800 -- cubic metres of sealed freight per station
T.freightRelayShare=.25 -- maximum fraction of the original fee paid at handoff
T.freightMinRun=12    -- m3 of freight at a pickup, bound for one area, before haulers fly it
T.unmetShortageAge=300 -- s a buyer stays short before its makers count it as unmet, spare stock elsewhere or not (src/economy.lua)
T.unmetShelfLots=4    -- lots a plant may hold while answering unmet demand before it slows (src/economy.lua)
T.freightLeadTime=1800 -- stock coverage to allow pickup and transit
T.freightMaxWait=600  -- seconds an order waits for a fuller load before any hauler takes it
T.freightCreditsPerM3=HOUR/120 -- base payment per cubic metre delivered
-- scarcity premium (src/transport.lua): the share of the source-to-target
-- price gap the destination adds to freight pay, growing by 1x per
-- freightUrgencyHours its shortage goes unserved (to freightUrgencyMax),
-- and never more than freightPremiumCap times the base pay
T.freightGapShare=.5
T.freightUrgencyHours=2
T.freightUrgencyMax=2
T.freightPremiumCap=2
-- NPC job scoring (src/transport.lua): reward (credits/s) is capped at
-- freightScoreCap/100, varied per trader by +-freightScoreJitter, and cut
-- by freightRiskPerAU per AU of interplanetary route for timid traders
T.freightScoreCap=20000
-- urgency*10000 + shortage age*100 tops out here (about ten minutes of
-- shortage), so pay stays in the race; see the transport score
T.freightNeedCap=60000
-- The freight board's shared shortlist (src/tasks.lua): rebuilt this often,
-- holding this many orders per system for haulers there and showing this
-- many of each other system's best to everyone else
T.freightCacheSeconds=5
T.freightCacheLocal=16
T.freightCacheRemote=3
T.freightScoreJitter=.1
T.freightRiskPerAU=.05
-- market goods trade at the station's live price +- this share
T.marketSpread=.05
-- station prices (src/markets.lua): never under priceFloor; up to
-- priceCrisisMax once a shortage has gone priceCrisisHours unserved
-- The price rule: a good's list price is (inputs + the recipe's work) x
-- T.priceMargin (src/economy_model.lua flags a recipe whose inputs alone
-- outprice it). A station's price never falls under cost plus 10%
-- (priceFloor = 1.10 / priceMargin of list), and climbs to about three
-- times cost (priceCrisisMax) once a shortage goes unserved.
T.priceMargin=1.35
T.priceFloor=1.10/1.35
T.priceCrisisHours=2
T.priceCrisisMax=2.2
-- merchant houses (src/merchants.lua): how often they trade; a house
-- under merchantBankrupt of its capital that has sold nothing for
-- merchantStale seconds turns insolvent, sells at anything over
-- merchantFireSale x list, and recovers at merchantRecover of capital
T.merchantTick=300
T.merchantBankrupt=.1
T.merchantStale=6*3600
T.merchantFireSale=1
T.merchantRecover=.3
-- the markup a house wants over what it paid before it will sell
T.merchantMargin=.15
-- the most of one good a house buffers at its hub warehouse
T.merchantBuffer=3000
-- the most unclaimed freight jobs one house keeps posted at once
T.merchantOpenMax=12
-- a house stops buffering surplus below this share of its capital
T.merchantReserve=.5
-- guided munitions: offline a rack fires one load of its tubes every
-- offlineSalvoRounds combat rounds; NPCs carry npcMissileSalvos tube loads
T.offlineSalvoRounds=3
T.npcMissileSalvos=6
-- freight pay also covers the cargo's worth: this share of its value
-- (live market price, else list) per unit carried
T.freightValueShare=.05
T.freightCreditsPerM3AU=HOUR/200 -- additional credits per cubic metre per route AU
T.freightHandlingPerAU=HOUR/8 -- plus this per route AU (src/transport.lua)
T.freightHandling=HOUR/6 -- once per shipment; partial orders earn a proportional share
T.freightListingSeconds=30 -- public listing before NPC reservation
T.trunkMinHold=250 -- hold a ship needs for bulk work (the "bulk" capability)
T.playerFirstLookSeconds=180 -- orders placed at the station you're docked at wait this long for you before NPCs may take them
T.satJobPlayerFirst=600     -- s a satellite launch/refuel job is offered to the player before haulers may take it
-- A faction's own satellite (its communications and news satellites):
-- its technicians have its jobs to themselves for this long, then they
-- spill over to any hauler and to a player in good standing with it.
T.satTechWindow=1800
T.satJobRep=15              -- standing with the owner a player needs for its satellite jobs (Friendly)
T.techniciansPerSystem=1    -- faction technicians per held system with communications satellites
-- Station jobs (src/quests.lua): player work the shared freight board
-- can't express (rescues, satellite and site jobs, ore contracts).
T.questSlots=3           -- open station jobs per station
T.questMaxActive=3       -- station jobs the player can hold at once
T.questOfferLife=1800    -- an unaccepted job is withdrawn after this
T.questDeadline=3600     -- time to finish once accepted
T.questMaxVolume=60      -- m3 asked for in one ore contract
T.questTick=60
T.questKindMax=2         -- open offers of one kind per station
-- (satellite jobs: one each per station, so a system full of relays and
-- hubs can't fill a station's board with refuels: src/sat_quests.lua)
T.questKindMaxBy={sat_refuel=1,sat_launch=1}
T.questCooldown={rescue=120,ore_delivery=300,drug_crisis=900,lounge_supply=600} -- per station, after posting that kind
T.questWeights={rescue=2,sat_launch=2,sat_refuel=2,ore_delivery=1,drug_crisis=1,lounge_supply=1} -- default order when the arbiter can choose; a location's questWeights overrides
T.questStanding=2        -- giver faction standing for a finished job
T.questFailStanding=1    -- and lost for a failed or abandoned one
T.rescueMinAge=60        -- stranded this long before a station posts the rescue
T.rescueBase=HOUR/4       -- flat rescue pay, plus the fuel's worth below
T.rescueFuelMultiple=3
T.rescueRange=2500       -- px: you count as the rescuer if you were this close
T.rescueCredit=120       -- s: ...this recently when it stopped being stranded
T.rescueDeadline=1800
T.reactorFuelStart,T.reactorFuelReserveSeconds=8,600
T.laserReserve=.5 -- laser damage and opacity below the capacitor reserve floor
-- Average throttle of an NPC flying a leg (live flights on Mars, Earth,
-- Saturn and the Belt measured .25-.34): what offline travel is billed at.
T.npcTravelThrottle=.3
-- How far (px) an NPC's own offset from a shared track or holding point can be
T.npcSpread=220
-- Queues at mass drivers and docks (src/queue.lua): how long one ship has the
-- beam (s), and where the line holds: the first spot this far back from the
-- chokepoint along the way in (px), each after it this much further.
T.queueService={driver=10,dock=14}
T.queueStart,T.queueGap=2200,600
-- An offline ship moves to its place in line (and up it) at least this fast
-- (px/s), or its own speed times queueGlidePace if that's more (B-077)
T.queueGlideSpeed,T.queueGlidePace=300,1.25
-- How far a ship holds to the side of its line, as a share of queueGap
-- either way, and how far waiting points by a runway spread out (px).
T.queueSpread,T.dockWaitSpread=.45,700
T.npcFuelLow=.5 -- NPCs head to refuel below half their reactor reserve
-- ...or sooner, when what's left wouldn't cover the rest of the leg plus the
-- trip to the nearest fuel stop (times the margin, plus slack seconds).
-- Checked every npcFuelRangeCheck seconds of game time.
T.npcFuelRangeMargin,T.npcFuelRangeSlack,T.npcFuelRangeCheck=1.5,60,15
-- Seconds before a ship still short of fuel after a supply stop tries another.
T.npcFuelStopRetry=600
-- Extra gap between an undocking ship and traffic at its launch point.
T.launchClearance=60
-- Physics categories: loose pickups collide with world geometry, not ships.
T.collideShip,T.collidePickup,T.pickupRadius=2,3,6
-- Seconds a dead/escaped NPC record lingers (unreferenced) before removal.
T.alifeGoneLinger=300

T.wreckSteelPerTonne = 1 / 40   -- steel plates a drilled wreck yields, per tonne of hull
T.salvagePiecesPerCrew=2 -- a salvage job is open only while its area holds more than this many pieces per crew already on it
T.salvageTripCost=150 -- score a salvage listing loses for flying to another body (src/salvager.lua)
T.npcSalvageRate=.9 -- NPC salvage sells at this share of the station's price (src/salvager.lua)
T.salvagerCollectTime=180   -- salvage jobs fill the hold (src/scavenge.lua)
T.salvagerRange,T.salvagerStay=6000,30
-- Whole wrecks (src/wreck_haul.lua): a salvage crew with a berth that fits
-- takes a dead ship still mostly in one piece to a salvage yard whole.
T.wreckHaulMinFrac=.6        -- share of its hull still on for a wreck to be worth hauling whole
T.wreckClampTime=4           -- seconds alongside to clamp a wreck on
T.wreckHaulGiveUp=3600       -- seconds a hauler waits for a way on to the yard before the wreck is written off
T.wreckHaulIntactRate=.12    -- share of the hull's stock price a yard pays for an intact wreck
T.wreckHaulScrapRate=.05     -- and for one missing pieces (times the share left)
T.wreckScrap={electronics=.02,heavy_metals=.03,industrial_plastics=.02} -- goods a yard gets per tonne of hull it scraps, beside steel plate
T.partsCounterRate=.6        -- a salvage yard's parts counter sells stripped modules at this share of list (above T.sellRate, so no flipping)
T.partsCounterTime=4*3600    -- seconds a stripped module waits on the counter, pawn-shop style (the cap below keeps it from piling up)
T.partsCounterMax=24         -- stripped modules a yard keeps waiting at once (oldest go first)
T.wreckCargoRate=.2          -- share of list price a yard pays for cargo left in a wreck
T.refurbishChance=.4         -- an intact wreck a yard refits and puts on its lot
T.refurbishCondition=.6      -- armour a refurbished ship leaves the yard with
T.wreckBountyBase=HOUR*2/3     -- CR a system's trade station pays for each ship wreck cleared (src/wreck_bounty.lua)
T.wreckBountyPerSteel=HOUR/30   -- plus this per steel plate in the hull
T.oreQuestPremium=1.3       -- ore contracts (src/ore_quests.lua) pay this multiple of the station's price
T.oreQuestMin=5            -- and are only posted for at least this many units short
T.oreQuestReserve=40       -- ore a drill home always wants on hand, even one that ships it all on
T.minerOrePay=.6           -- share of the station's ore price an NPC miner is paid on delivery (src/mining.lua)

-- Playable area: every planet map's open space (edge, belts, rings,
-- station track) is multiplied by mapScale; loose debris, belts and rings
-- are thinned by mapDensity (1/mapScale^2 keeps rock counts unchanged;
-- lower thins further). Pre-alpha test values.
T.mapScale = 1.5
-- rad/s: stations outside a planet's well tumble whole, core and all, at
-- one of these rates (src/fields.lua place.drift); a turn every 3-5 minutes
T.freeStationDrift = { 0.022, 0.03, 0.018 }
T.fenceStock = 300 -- most m3 of each good a fence keeps in its back room
-- Blockade runs across the cartel embargo (src/blockade.lua). One risk per
-- lane: the chance a run is stopped and seized. It starts at runRisk, each
-- recent seizure adds runHeatRisk (heat halves every runHeatHalfLife s),
-- and it never passes runRiskMax.
T.runRisk = 0.15
T.runHeatRisk = 0.12
T.runRiskMax = 0.8
T.runHeatHalfLife = 4*3600
-- The risk priced in: the planner marks a run's cost up by risk*runRiskPay,
-- and the courier is paid that share of the cargo's worth on top of freight.
T.runRiskPay = 1.5
-- A run costs the planner like this many extra AU per unit of risk, for
-- goods with no market price.
T.runRiskAU = 40
-- Drug freight into space that bans it (src/npc_access.lua A.smuggles):
-- cartel crews, and independents at least this aggressive (0..1)
T.smugglerNerve = 0.85
-- A port whose owner is hostile to a crew still serves it, at this markup
-- on fuel, ammo and shore leave (src/npc_access.lua serviceMarkup)
T.hostileServiceMarkup = 1.5
-- Share of crews born or homed in cartel space who sign with the cartel;
-- the rest are independents working out of a free port (src/npc_templates.lua)
T.cartelCrewShare = 0.5
T.mapDensity = 0.3

-- Idle NPCs that may look for a new job in one simulation tick (src/alife.lua).
T.taskChoosePerTick = 4

-- Residential stations and passenger contracts (src/passengers.lua).
-- Demand is a rule, not a population: a station's open passenger
-- contracts (accepted ones still waiting for pickup included) are capped
-- at population / passengerResidentsPerContract, between 1 and
-- passengerMaxOutstanding. Each station posts at most one contract per
-- passengerInterval, staggered by station.
T.passengerInterval=300
T.passengerResidentsPerContract=1000
T.passengerMaxOutstanding=6
T.passengerExpiry=1800      -- an unaccepted contract is withdrawn after this
T.passengerMaxParty=8       -- largest party (one climate cell a passenger)
T.passengerReturnShare=.4   -- share of workplace trips that run back home
-- Fare: per passenger, base + per minute of the journey + per route AU, then a comfort premium
-- (up to passengerComfortMax at comfort 1) and a speed incentive (up to
-- passengerSpeedMax for the fastest cruise, scaled by the share of the
-- journey the ship's own speed actually shortens: driver legs take the same
-- time for everyone). Both lock when the contract is accepted.
T.passengerFareBase=80
T.passengerFarePerMinute=10    -- per passenger per minute of the reference ship's journey
T.passengerFarePerAU=60       -- per passenger per route AU, on top
T.passengerFareMinutesCap=90   -- minutes counted at most (a long cycler wait isn't a windfall)
T.passengerDockSeconds=90      -- docking at each end, counted in the journey
T.passengerStale=900           -- at the cap, an offer unwanted this long makes way for a new one
T.passengerPartySkew=1.4       -- party size draw: 1 is even, higher favours small parties
T.passengerComfortMax=.4
T.passengerSpeedMax=.25
T.passengerDivertShare=.5  -- fare share paid when a closed destination diverts the party
T.passengerPodComfort=.3    -- a Climate Pod with no comfort of its own
T.passengerHoldComfort=.6   -- a hull's climate compartment with none of its own
-- Every good the economy moves is price-driven (src/economy.lua,
-- src/markets.lua): a station's price floats with its own stock plus what
-- is on its way; a maker makes what it has been selling and refills its
-- own shelf (T.makerShelfHours of its sales, at most T.makerShelfLots
-- lots), not by any system-wide tally; and
-- freight is posted only where the buyer's price beats the source's price
-- plus the haul. (The hub-and-customs planner that came before is gone.)
T.makerShelfLots=4
T.makerShelfHours=2     -- a maker refills its shelf to this many hours of its sales (E.makerShelf)
T.makerSalesHours=1     -- a price-driven maker's sales are smoothed over this long
T.makerRestoreHours=1   -- and it refills its shelf over this long
-- a cartel depot (src/economy.lua isDepot: the freeports warehouse
-- contraband) keeps this many units of each drug to pass on; its price
-- moves this fraction as far as an ordinary station's, so the spread from
-- lab to depot to consumer stays open. A consumer short of a good may bid
-- up to T.priceCrisisMax at once.
T.depotStock=60
T.hubPriceBand=.5
-- a price-driven maker's price, from an empty output shelf to a full one
T.makerPriceEmpty,T.makerPriceFull=1.4,.85
T.tradeCourierAfter=300 -- s a trade run waits for a trader before it's posted as a courier contract
T.brokeFreightPull=9 -- a hauler under tradeReserve weights freight this many times over (src/tasks.lua)
T.tradeReserve=500 -- credits a trader keeps back after buying a cargo (src/transport.lua)
-- Courier standing (src/transport.lua Transport.answer): a clean delivery
-- earns courierRepGain with the buyer's faction; losing cargo costs
-- courierRepLoss times the share of the load lost. A courier is trusted
-- with courierTrustValue of cargo at standing 0, doubling every
-- courierTrustDoubling points, and with none at or below courierBanRep.
T.courierRepGain=.5
T.courierRepLoss=10
T.courierTrustValue=20000
T.courierTrustDoubling=20
T.courierBanRep=-40
-- Contraband inspections (src/contraband.lua, src/dialogs/inspection.lua)
T.inspectRange = 1400        -- px: a holding squad leader hails ships this close
T.inspectChance = 0.6        -- chance a holding squad bothers with you
T.inspectChanceMax = 0.95    -- ceiling once a drug crisis adds its heat (src/crisis.lua)
T.inspectWindow = 25         -- s to answer a hail before it counts as running
T.inspectScanTime = 6        -- s a scan takes; you have to stay in range
T.inspectLeash = 2200        -- px: leave this far from the patrol mid-inspection and you're running
T.inspectDetect = 0.9        -- chance a Deep Scanner finds contraband aboard
T.inspectDetectByEye = 0.4   -- a patrol without one, looking by eye (and missing packed containers)
T.inspectFine = 1.0          -- fine, as a share of the seized goods' value
T.inspectStanding = 8        -- standing lost when caught
T.inspectRunStanding = 15    -- standing lost for running
T.wantedTime = 300           -- s that power's police shoot on sight after you run
T.bribeMin, T.bribeShare, T.bribeStanding = 250, 0.4, 5
T.bribeChance = { estates = 0.2, diwan = 0.35, zhuhai = 0.5, jove = 0.85 }   -- by inspecting power
-- Powers that ban the cartel's drugs (src/contraband.lua): their police
-- inspect for them and their markets take them only through a fence.
-- Unowned space (Neptune) has nobody to ban anything.
T.drugBan = { estates=true, diwan=true, zhuhai=true, jove=true }
-- Police yards that issue no Deep Scanner: their patrols inspect by eye.
T.policeNoScanner = { jove=true }   -- Kyrakos doesn't spend on it


-- Station crises: drug demand that follows what a station is going through
-- (src/crisis.lua). A use_* stim or fentanyl facility's authored capacity is
-- its peak; moss runs at its authored rate unless wildcats are about.
T.crisisTick=60               -- s of game clock between crisis updates
T.crisisBaseUse=.3            -- share of the peak a calm station still uses
T.crisisEase=3                -- intensity moves at most this much a game hour
T.crisisHeldDecay=.5          -- a lapse in the condition takes back this much of the time it has held
T.crisisFloor=.25             -- an active crisis is at least this intense
T.crisisTradeCut=.35          -- stock of other goods given up at full intensity (food never)
-- amphetamines: production pressure
T.crisisBusyDocked=7          -- NPC ships docked (a half hour's average) before crews feel it; full at one and a half times this
T.crisisBusyHours=.33          -- game hours that has to last before a crisis starts
T.crisisBusyResolveHours=.25   -- and hours of quiet before it ends
-- fentanyl: food shortage
T.crisisFoodHours=2           -- under this many hours of food in store counts as short
T.crisisFoodCheckHours=.33
T.crisisFoodResolveHours=.25
-- cannabinoid moss: steady leisure use, damped while wildcats are about
T.crisisCalmWildcats=0        -- live wildcats the system can hold and still count as safe
T.crisisThreatHours=.33       -- wildcats about this long before the docks go quiet
T.crisisThreatResolveHours=.5 -- and gone this long before moss use returns
T.crisisThreatUse=.3          -- share of its moss a threatened station still uses
T.mossBoomHours=.5            -- hours without wildcats before the lounges start to fill
T.mossBoomRamp=1.5            -- and hours more to a full boom
T.mossBoomUse=1.6             -- moss use at a full boom, as a share of the authored rate
T.mossBoomHeat=.6             -- police heat a full boom adds (patrols with no wildcats to chase)
T.loungeMin=.5                -- boom before a station posts lounge_supply runs
T.loungeHours=1               -- a run covers this many hours of boom use
T.loungePremium=1.15          -- unit pay as a share of local price
-- what a crisis does beyond the market
T.crisisInspectBoost=.3       -- added to T.inspectChance near a station in an outlawed crisis
T.crisisQuestMin=.4           -- intensity before a station posts a drug_crisis delivery
T.crisisQuestHours=1          -- the delivery covers this many hours of its crisis use
T.crisisQuestMinAmount=6
T.crisisQuestPremium=1.3      -- unit pay as a share of local price, at the crisis floor
T.crisisQuestUrgency=.7       -- added to the premium at full intensity

-- Developer tools: F1 debug panel, F2 editor, F4 traffic, F6 A-Life inspector,
-- teleports from the local map (right-click and the destination list).
-- On while the game is being built; `love . --nodev` plays without them.
T.devTools=true

return T
