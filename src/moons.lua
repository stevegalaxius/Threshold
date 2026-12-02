--[[
	Moons, and getting to them. Each moon is its own small map (Fields.moons
	in src/fields.lua lists them); you don't take a mass driver there.

	  ways out  every planet with moons has a stretch of its map's edge for
	            each one (T.departArc wide), at a fixed corridor bearing. The
	            corridor stays put while the moon orbits. A moon's map has
	            one return corridor toward
	            its planet, plus one toward each sister moon of the
	            same planet (Fields.moonLink gives its bearing and length). The map's edge lets you through there.
	  departure fly out past the edge there and it plays like a mass
	            driver's coast: you swing onto the bearing at your own
	            speed while the camera pulls wide, then you're in
	            transit (Game:launchTrip, a short lane, the moon's gap). You
	            come out of it into the moon's map flying as you were.

	Everything comes from a moon's data entry (parent, period, phase,
	gap), so a new moon needs no code here.

	Added to Game by src/game.lua: require("src.moons")(Game).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local Locations = require("src.locations")

local sqrt, cos, sin, pi, abs = math.sqrt, math.cos, math.sin, math.pi, math.abs


return function(Game)

-- Fixed corridor exits: { to, label, a, x, y, length }.
-- x, y is the edge of the map in the direction of the moon (or planet).
function Game:spawnMoonGates()
	self.moonGates = {}
	local id, F = self.fieldId, self.field
	-- in a system space the moons are flown to, not gated
	-- (src/system_space.lua): only a cartel grid off it keeps its gate
	local open = Fields.openEdge(id)
	local Dark = require("src.dark")
	local function add(to, length)
		if open and Fields.systemOf(to) then return end
		-- an unfound dark grid has no way out to it on the player's map
		if not Dark.charted(self.universe, to) then return end
		table.insert(self.moonGates, { to = to, label = Fields[to].name, locationId = id .. "/to_" .. to, length = length })
	end
	for _, m in ipairs(Fields.moonsOf(id)) do
		add(m, Fields.moons[m].gap)
	end
	local moon = Fields.moons[id]
	if moon then
		add(Fields.laneEnd(id), moon.gap)
		-- sister moons: a direct highway, no stop at the planet
		for _, sister in ipairs(Fields.siblingMoons(id)) do
			local _, length = Fields.moonLink(id, sister)
			add(sister, length)
		end
	end
	self:placeMoonGates()
end

function Game:placeMoonGates()
	local clock = self.universe and self.universe.clock or 0
	for _, g in ipairs(self.moonGates or {}) do
		g.x, g.y, g.a = Locations.position(g.locationId, clock)
	end
end

-- Which way out (x, y) is heading for, if it's off the map's edge toward
-- a moon (or back toward the planet).
function Game:moonGateAt(x, y)
	local a = math.atan2(y, x)
	local arc = T.departArc / 2 / self.arenaRadius
	for _, g in ipairs(self.moonGates or {}) do
		if abs((a - g.a + pi) % (2 * pi) - pi) < arc then return g end
	end
end

function Game:onMoonRoad(x, y) return self:moonGateAt(x, y) ~= nil end

-- Build in slices on approach. A save can open directly beside the
-- mouth, in which case the first frame already needs its lane.
function Game:prepareMoonLane(x,y)
 local gate=self:moonGateAt(x,y)
 local near=gate
 local view=self:viewReach()
 local reach=view+10000
 if not near then
  local best=reach^2
  for _,candidate in ipairs(self.moonGates) do
   local d=(x-candidate.x)^2+(y-candidate.y)^2
   if d<best then near,best=candidate,d end
  end
 end
 -- Prepare the fixed mouth even on a tangential approach or at rest.
 -- The translation belongs to the two grids, independent of the pilot.
 if near and (x-near.x)^2+(y-near.y)^2<reach^2 and not (self.trail and self.trail.to==near.to) then
  local stage=self:stageLane(near.to,{bearing=near.a,length=near.length},nil,near.x,near.y)
  if not stage.scene and (x-near.x)^2+(y-near.y)^2<view^2 then self:finishLaneStage() end
 elseif self.laneStage and self.laneStage.trip.moon then
  self:dropLaneStage()
 end
 return gate
end

-- Crossing a moon exit is a scene handoff, not a scripted launch.
-- The retained origin and translated camera preserve the view.
function Game:updateMoonGates(dt)
 if not self.moonGates or #self.moonGates==0 then return end
 self:placeMoonGates()
 local p=self.player
 if not p or p.dead or p.dockState or self.state~="playing" or self.lane then return end
 -- a mass-driver shot is already bound for another planet; flying out
 -- through a moon exit on the way must not hijack it
 if p.launch or p.driverTractor or self.driverMenu or self.pendingFlight then return end
 local x,y=p.body:getPosition()
 local gate=self:prepareMoonLane(x,y)
 if not gate or x*x+y*y<self.arenaRadius^2 then return end
 local vx,vy=p.body:getLinearVelocity()
 if vx*x+vy*y<=0 then return end
 local moon={bearing=gate.a,length=gate.length}
 if not (self.trail and self.trail.to==gate.to) then
  self:stageLane(gate.to,moon,nil,gate.x,gate.y)
 end
 self:launchTrip(gate.to,moon)
 self:toast(("TRANSIT TO %s"):format(Fields[gate.to].name:upper()),2.5)
end

end
