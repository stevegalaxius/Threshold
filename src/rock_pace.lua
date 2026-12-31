-- How much rock slows a ship down. In a dense field (the belt round Ceres,
-- Ceres Quarry, a giant's rings) a ship at full cruise can't turn away from
-- a rock in time, so NPCs fly slower there: online by the rock actually
-- round the ship (P.here), offline by the same rule over the map's rock as
-- it lies by distance from the planet (P.leg), so a record's offline pace
-- matches what its ship does when woken.
--
-- Rock is measured as cover: the share of the area round a point that rock
-- takes up; from it and the ship's handling comes the speed it can still
-- dodge at (P.safeSpeed). Rocks bigger than T.rockPaceBigRock are obstacles to steer
-- round, not part of the field, and don't count.
local T = require('src.tuning')
local P = {}
local profiles = {}   -- area -> { bin = px, cover = { [ring] = share } }

-- How a ship handles, for its safe speed: how hard it can brake, and how
-- long it takes to start a dodge (a hull that turns to steer has to swing
-- its nose round first). From its fit alone, so a record offline gets the
-- same answer as its woken ship.
-- Kept per fit (the loadout table, weakly, with a copy of what was in it):
-- two ships of one hull with other thrusters handle differently, and a
-- loadout changed in place since is worked out again.
local handling = setmetatable({}, { __mode = 'k' })
local NOFIT = {}   -- hull -> an empty fit of its own
-- (raw pairs: asked for every edge a route search weighs, and the order
-- doesn't matter to a yes or no)
local rawPairs = require('src.ordered').raw
local function sameFit(kept, fit)
 for k, v in rawPairs(fit) do if kept[k] ~= v then return false end end
 for k, v in rawPairs(kept) do if fit[k] ~= v then return false end end
 return true
end
local function handlingOf(ship)
 local data = require('src.data')
 local hull = ship and data.hulls[ship.hull]
 if not hull then return 300, T.rockReactTurn, 60 end
 -- (a hull with no fit at all keeps its own slot, so ships of two such
 -- hulls don't keep pushing each other's answer out)
 local fit = ship.loadout or hull.loadout or NOFIT[ship.hull]
 if not fit then fit = {}; NOFIT[ship.hull] = fit end
 local kept = handling[fit]
 if kept and kept.hull == ship.hull and sameFit(kept.fit, fit) then
  local h = kept.h
  return h[1], h[2], h[3]
 end
 local s = require('src.stats').compute(hull, ship.loadout or hull.loadout)
 local m = math.max(1, (s.mass or 1) * T.massScale)
 local turn = false -- NPCs always fly strafe helm (Ship.turnHelm)
 local force = math.max((s.retroThrust or 0) * T.sideScale, turn and 0 or (s.sideThrust or 0) * T.sideScale, (s.thrust or 0) * .5)
 local brake = math.max(30, force * T.FORCE_PER_KN * T.thrustScale / m)
 local h = { brake, turn and T.rockReactTurn or T.rockReactStrafe, hull.radius or 60 }
 local copy = {}
 for k, v in pairs(fit) do copy[k] = v end
 handling[fit] = { hull = ship.hull, fit = copy, h = h }
 return h[1], h[2], h[3]
end
P.handling = handlingOf

-- The fastest a ship can fly through rock of this cover and still dodge:
-- reacting, then braking, inside a share of the open run between rocks
-- (the mean free path for its size). math.huge in open space.
function P.safeSpeed(ship, cover)
 if not cover or cover <= 0 then return math.huge end
 local brake, react, radius = handlingOf(ship)
 local R = T.rockPaceRockR
 local run = math.pi * R * R / (cover * 2 * (R + radius)) * T.rockPaceRoom
 return brake * (-react + math.sqrt(react * react + 2 * run / brake))
end

local function counts(e)
 return e.kind == 'asteroid' and (e.radius or 0) <= T.rockPaceBigRock
end

-- The map's rock by distance from its middle, from what's in the map now
-- (awake and asleep). Kept per area, so records there are paced by it
-- while the player is elsewhere too.
function P.build(game)
 local area = game and game.fieldId
 if not area or game.lane or game.space and not game.space.core then return end
 -- this map's own area, and each moon built into it (T.mergedMoons), each
 -- by distance from its own body
 local areas = { [area] = { x = game.well and game.well.x or 0, y = game.well and game.well.y or 0,
  R = game.space and game.field.radius or math.huge } }
 for id, reg in pairs(game.regions or {}) do areas[id] = { x = reg.cx, y = reg.cy, R = reg.R } end
 local bin = T.rockPaceBin
 local sums = {}
 local function add(x, y, radius)
  -- (only rock in an area's own map: the space built round a planet's map
  -- has its own terrain, src/space_nav.lua)
  local id = game.regions and game:areaAt(x, y) or area
  local a = areas[id]
  local d = math.sqrt((x - a.x) ^ 2 + (y - a.y) ^ 2)
  if d > a.R then return end
  local sum = sums[id] or {}
  sums[id] = sum
  local i = math.floor(d / bin) + 1
  sum[i] = (sum[i] or 0) + math.pi * radius * radius
 end
 for _, e in ipairs(game.entities or {}) do
  if counts(e) and e.body and not e.removed then local x, y = e.body:getPosition(); add(x, y, e.radius) end
 end
 for _, e in ipairs(game.sleepers or {}) do
  if counts(e) and not e.removed then local x, y = game:sleeperPos(e); add(x, y, e.radius) end
 end
 for id in pairs(areas) do
  local cover = {}
  for i, a in pairs(sums[id] or {}) do cover[i] = a / (math.pi * bin * bin * (i * i - (i - 1) * (i - 1))) end
  profiles[id] = { bin = bin, cover = cover }
 end
end

-- The map's cover at (x, y) (planet at the origin); 0 for a map never built.
function P.cover(area, x, y)
 local p = profiles[area]
 if not p then return 0 end
 -- (round the area's own body: a merged moon's sits off its map's middle)
 local cx, cy = require('src.fields').center(area)
 x, y = x - cx, y - cy
 return p.cover[math.floor(math.sqrt(x * x + y * y) / p.bin) + 1] or 0
end

-- How fast a record flies a straight leg: the speed that gives the same
-- time as flying each stretch at its own safe speed (or its own speed,
-- where that's slower).
local observed = {}   -- area -> share of its own speed live ships fly at
-- A live ship travelling in `area` flew at `share` of its record's speed:
-- folded into a slow average, so offline records there keep the pace the
-- live ones actually do (rock, avoidance, slowing for stops and all).
function P.observe(area, share)
 if not area or not share or share ~= share then return end
 share = math.max(.05, math.min(1.2, share))
 local o = observed[area]
 if not o then observed[area] = { share = share, n = 1 }; return end
 o.n = math.min(o.n + 1, T.rockPaceSamples)
 o.share = o.share + (share - o.share) / o.n
end
function P.share(area) local o = observed[area]; return o and o.n >= 20 and o.share or nil end

function P.leg(area, ship, speed, ax, ay, bx, by)
 local seen = P.share(area)
 if seen then return speed * seen end
 if not profiles[area] then return speed end
 local n, slow = 8, 0
 for i = 1, n do
  local t = (i - .5) / n
  slow = slow + 1 / math.min(speed, P.safeSpeed(ship, P.cover(area, ax + (bx - ax) * t, ay + (by - ay) * t)))
 end
 return n / slow
end

-- The safe speed for a live ship from the rock round it now.
function P.here(game, e, ship)
 if not (game.world and e.body) then return math.huge end
 local x, y = e.body:getPosition()
 local r = T.rockPaceLook
 local rock, seen = 0, {}
 game.world:queryBoundingBox(x - r, y - r, x + r, y + r, function(fixture)
  local o = fixture:getUserData() or fixture:getBody():getUserData()
  if o and not seen[o] and counts(o) and not fixture:isSensor() then
   seen[o] = true
   local ox, oy = o.body:getPosition()
   if (ox - x) ^ 2 + (oy - y) ^ 2 < r * r then rock = rock + math.pi * o.radius * o.radius end
  end
  return true
 end)
 local v = P.safeSpeed(ship, rock / (math.pi * r * r))
 -- Out in the system space round the planet's own map (one map with it,
 -- T.mergedPlanetSpace), most of the belt's rock is asleep and in no
 -- query: the space's terrain says how much is there, as it does for the
 -- ships flying it on a cycler leg (src/ai.lua).
 if game.space and game.space.core and not (x * x + y * y < (game.field.radius or 0) ^ 2 or game:areaAt(x, y) ~= game.fieldId) then
  local SN = require("src.space_nav")
  local planet = game.space.system
  local cover = SN.terrain(planet, SN.toWheel(planet, x, y, game.universe.clock))
  if cover > 0 then v = math.min(v, P.safeSpeed(ship, cover)) end
 end
 return v
end

function P.forget(area) profiles[area] = nil end

return P
