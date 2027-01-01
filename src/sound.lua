--[[
	Sound: watches the game and tells the audio thread what should be heard.
	Every sound is made from numbers, there are no audio files: one-off
	sounds from the recipes in data/sounds.lua, steady ones (engines, beams,
	drills, wind) worked out live in src/sound/voices.lua. How it fits
	together, and how to add a sound, is in docs/sound.md.

	  Sound.start()            a real session begins (not tests or probes)
	  Sound.update(game, quiet)   once a frame; game is nil in the main menu,
	                           quiet while the world is paused
	  Sound.ui(id, gain)       a screen sound
	  Sound.at(id, scale, gain, x, y, reach, murky)   one in the world
	  Sound.fireSound(slot)    a weapon's sound and scale

	It only reads the game: nothing here may change the simulation or draw on
	its random numbers. Without an audio device, or in a test run, start is
	never called or fails, and everything else does nothing.
]]
local events = require("src.events")
local data = require("src.data")
local Live = require("src.live_ships")
local Sides = require("src.side_maps")
local T = require("src.tuning")
local Babble = require("src.sound.babble")
local sqrt, min, max, abs, exp, floor, cos, pi = math.sqrt, math.min, math.max, math.abs, math.exp, math.floor, math.cos, math.pi

local Sound = { on = false, volume = 0.7 }
local thread, inbox, outbox
local game                       -- the map you're in, from the last update
local voices, shots = {}, {}     -- this frame's message, flat lists (src/sound/mixer.lua)
local nVoice, nShot = 0, 0
local recent = {}                -- when each sound last started, so a volley doesn't stack up
local ids, nextId = setmetatable({}, { __mode = "k" }), 0
local near, nearAt = {}, -1      -- ships close enough to hear, looked up a few times a second
local camera = { x = 0, y = 0, half = 1000, far = 1 }

-- A number for a ship or a missile, to follow it from frame to frame.
local function idOf(o)
	local id = ids[o]
	if not id then nextId = nextId + 1; id = nextId; ids[o] = id end
	return id
end

-- A fixed 0..1 for a name, so each hull, weapon and world sounds like itself.
local chars = {}
local function charOf(name)
	name = tostring(name)
	local c = chars[name]
	if not c then
		local h = 5381
		for i = 1, #name do h = (h * 33 + name:byte(i)) % 1000003 end
		c = h % 997 / 997
		chars[name] = c
	end
	return c
end

-- What it sounds like from here ------------------------------------------------

-- Gain, direction, how much of the treble survives, how much of the space
-- around it you hear, and how far off it is (0..1), for something at x, y.
-- Distance is counted in half screens, so what you see is what you hear at
-- any zoom. reach: how much further it carries.
-- You listen from a little above the map, facing up the screen: what passes
-- close by swings across smoothly, and what's below you is behind you, so duller.
local ABOVE = 0.3
local function heard(x, y, reach)
	local dx, dy = (x - camera.x) / camera.half, (y - camera.y) / camera.half
	local d = sqrt(dx * dx + dy * dy)
	local pan = dx / sqrt(d * d + ABOVE * ABOVE)
	local behind = max(0, dy / sqrt(d * d + ABOVE * ABOVE))
	d = d / (reach or 1)
	if d > 4 then return nil end
	local edge, far = 1 - d * d / 16, d / (d + 0.9)
	return edge / (1 + 1.7 * d * d) * camera.far, pan, (400 + 17600 * exp(-1.2 * d)) * (1 - 0.45 * behind), 0.1 + 0.6 * far, far
end

local function voice(id, kind, scale, char, gain, pan, cutoff, echo, bend, p1, p2, p3, far)
	local v, i = voices, nVoice
	v[i + 1], v[i + 2], v[i + 3], v[i + 4], v[i + 5], v[i + 6] = id, kind, scale, char, gain, pan
	v[i + 7], v[i + 8], v[i + 9], v[i + 10], v[i + 11], v[i + 12], v[i + 13] = cutoff, echo, bend, p1, p2, p3, far or 0
	nVoice = i + 13
end

local function shot(id, scale, gain, pan, cutoff, echo, far, rate)
	-- three of one sound within a few hundredths of a second is a volley;
	-- more only makes it louder
	local now, r = love.timer.getTime(), recent[id]
	if not r then r = { 0, 0, 0 }; recent[id] = r end
	if now - r[1] < 0.045 or gain < 0.01 then return end
	-- the same thing again and again, off somewhere, sinks into the background
	if far and far > 0.12 and now - r[1] < 0.35 then gain = gain * 0.75 end
	r[1], r[2], r[3] = r[2], r[3], now
	local s, i = shots, nShot
	s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5], s[i + 6], s[i + 7], s[i + 8] = id, scale, gain, pan, cutoff, echo, rate or 1, far or 0
	nShot = i + 8
end

function Sound.ui(id, gain)
	if Sound.on then shot(id, 1, gain or 1, 0, 20000, 0) end
end

-- murky: something that happens to someone else's hull, heard through space
-- and not through your own. However close, it's dull and mostly echo.
function Sound.at(id, scale, gain, x, y, reach, murky)
	if not Sound.on then return end
	local g, pan, cutoff, echo, far = heard(x, y, reach)
	if g and murky then cutoff, echo, far = min(cutoff * 0.5, 2500), 0.35 + 0.55 * far, max(far, 0.3) end
	if g then shot(id, scale, g * gain, pan, cutoff, echo, far) end
end

-- Where a map's own coordinates sit in the map you're in; nil if it's not
-- one you can see into (a map being built ahead of you).
local function origin(scene)
	if scene == game then return 0, 0 end
	if not game or not Sides.any(game) then return nil end
	for _, m in ipairs(Live.maps(game)) do if m.scene == scene then return m.x, m.y end end
end

local function place(e)
	if not e.body or e.body:isDestroyed() then return nil end
	return Live.pose(game, e)
end

-- Weapons ----------------------------------------------------------------------

local KIND = { gun = "fire_gun", artillery = "fire_artillery", missile = "fire_missile", torpedo = "fire_torpedo", drone = "fire_drone" }

-- What goes in or out of the hold sounds as big as all of it is together (m3).
function Sound.cargo(kind, item, count)
	local def = data.items[item]
	local size = (def and def.volume or 0.5) * (count or 1)
	return kind .. (size < 0.3 and "_tiny" or size < 2 and "_small" or size < 10 and "_medium" or "_large")
end

-- What a weapon sounds like comes from what it fires and how hard it hits,
-- so every one has a sound without being given one, a mod's included.
function Sound.fireSound(slot)
	local w = slot.w
	if w.kind == "laser" then return w.sound or "fire_pulse", max(0.4, ((w.damage or 20) / 30) ^ 0.45) end
	local item = slot.ammo and data.items[slot.ammo]
	if not item or not item.shot then return nil end
	local s = item.shot
	local id = w.sound or (s.pellets and "fire_scatter") or KIND[item.family]
	if s.hull then return id, item.size == "L" and 2 or item.size == "M" and 1.35 or 0.9 end
	local hit = (s.damage or 10) * (s.pellets and s.pellets * 0.6 or 1)
	local usual = item.family == "gun" and 30 or item.family == "torpedo" and 220 or item.family == "missile" and 40 or 90
	return id, max(0.45, min(3, (hit / usual) ^ 0.5))
end

local function onFire(e, slot)
	if not game or slot.w.beam then return end      -- (a beam is a steady sound)
	local id, scale = Sound.fireSound(slot)
	local x, y = place(e)
	if not id or not x then return end
	if e.isPlayer then
		-- from the side of the ship it's mounted on
		local mount = slot.slot
		local px = e.body:getPosition()
		local mx = e.body:getWorldPoint(mount and mount.x or 0, mount and mount.y or 0)
		shot(id, scale, 0.75, max(-0.35, min(0.35, (mx - px) / max(20, e.halfLength or 40) * 0.5)), 20000, 0.12)
	else Sound.at(id, scale, 0.6, x, y, 1 + 0.25 * scale) end
end

local lastHit = setmetatable({}, { __mode = "k" })
local function onHit(e, amount, source, cause)
	if not game or cause == "splash" or cause == "exhaust" or cause == "ram" or cause == "drill" or amount < 0.5 then return end
	-- a beam, heat and crushing clouds hurt every step: the beam has its own
	-- sound, and the rest tick
	local now = love.timer.getTime()
	if now - (lastHit[e] or 0) < (amount < 3 and 0.12 or 0.05) then return end
	lastHit[e] = now
	local x, y = place(e)
	if not x then return end
	local burn = cause == "laser" or cause == "heat" or cause == "crushed"
	local scale = max(0.6, min(2, (amount / 20) ^ 0.35))
	if e.isPlayer then
		-- on the side of whoever did it
		local sx, sy
		if type(source) == "table" and source ~= e then sx, sy = place(source) end
		local dx, dy = (sx or x) - x, (sy or y) - y
		shot(burn and "burn_own" or "hit_own", scale, 0.9, dx / sqrt(dx * dx + dy * dy + 1) * 0.55, 20000, 0.12)
		return
	end
	Sound.at(burn and "hit_burn" or "hit_other", scale, 0.6, x, y, 1, true)
end

local lastBlast, lastBlastX, lastBlastY
local function onExplosion(scene, x, y, radius, damage, cause)
	local ox, oy = origin(scene)
	if not ox then return end
	lastBlast, lastBlastX, lastBlastY = nShot, x, y
	if cause == "airburst" then Sound.at("airburst", (radius / 90) ^ 0.6, 0.55, x + ox, y + oy) return end
	Sound.at("explosion", max(0.35, min(3.5, (radius / 90) ^ 0.8)), damage > 0 and 1.6 or 1, x + ox, y + oy, 1.2 + radius / 150)
end

local function hullScale(e) return max(0.35, min(3.5, ((e.hull and e.hull.mass or 95) / 95) ^ 0.5)) end

local function onKill(e)
	if not game then return end
	local ox, oy = origin(e.alifeGame or (e.isPlayer and game) or game)
	if not ox or not e.body or e.body:isDestroyed() then return end
	local x, y = e.body:getPosition()
	-- (its blast was just reported: this one takes its place)
	if lastBlast and lastBlastX == x and lastBlastY == y then nShot = min(nShot, lastBlast) end
	Sound.at("ship_death", hullScale(e), 2, x + ox, y + oy, 1.8 + hullScale(e) * 0.4)
end

-- A captain's line in the call window, spoken. A new line cuts off the last
-- one, and so does the end of the call (no text).
local talk, LEAD = nil, 0.42
local function say(text, who, opening)
	if opening then Sound.ui("comms") end
	local line = text and Babble.line(text, who)
	if talk and not opening and (not line or #line == 0) then shot("say_end", 1, 0.8, 0, 20000, 0) end
	talk = line and #line > 0 and { line = line, next = 1, from = love.timer.getTime() + (opening and LEAD or 0.05) } or nil
end
local function talking(now)
	while talk and now >= talk.from + talk.line[talk.next] do
		local l, i = talk.line, talk.next
		shot(l[i + 1], 1, l[i + 3], 0, 20000, 0, 0, l[i + 2])
		talk.next = i + Babble.STEP
		if talk.next > #l then talk = nil end
	end
end

local function mine(e) return game ~= nil and e ~= nil and e == game.player end

local dryAt, working, workAt = -1, nil, 0

local listeners = {
	fire = onFire, hit = onHit, kill = onKill, explosion = onExplosion,
	impact = function(scene, x, y, target, damage)
		if target.kind == "ship" then return end          -- (reported as a hit)
		local ox, oy = origin(scene)
		if ox then Sound.at(target.kind == "asteroid" and "hit_rock" or "hit_metal", max(0.6, min(2, (damage / 20) ^ 0.35)), 0.35, x + ox, y + oy, 1, target.kind ~= "asteroid") end
	end,
	rock_broken = function(scene, x, y, radius)
		local ox, oy = origin(scene)
		if ox then Sound.at("rock_break", max(0.4, min(4, (radius / 40) ^ 0.7)), 0.6, x + ox, y + oy) end
	end,
	ram = function(a, b, damage)
		if not game then return end
		local x, y = place(a)
		if not x or a.kind == "station" then x, y = place(b) end
		local own = mine(a) or mine(b)
		if x then Sound.at("ram", max(0.5, min(2.5, (damage / 15) ^ 0.35)), (own and 0.9 or 0.4) * min(1, 0.4 + damage / 20), x, y) end
	end,
	pickup = function(e, item, count) if mine(e) then Sound.ui(Sound.cargo("pickup", item, count)) end end,
	eject = function(e, item, count) if mine(e) then Sound.ui(Sound.cargo("eject", item, count)) end end,
	-- (the same for every hull: made deeper for a big one, the airlock sounded wrong)
	dock = function(e) if mine(e) then shot("dock", 1, 0.8, 0, 20000, 0.4) end end,
	undock = function(e) if mine(e) then shot("undock", 1, 0.8, 0, 20000, 0.4) end end,
	-- (a held trigger asks again three times a second: once is enough)
	dry = function(e)
		if not mine(e) then return end
		local now = love.timer.getTime()
		if now - dryAt > 0.5 then shot("dry_fire", 1, 1, 0, 20000, 0.05) end
		dryAt = now
	end,
	flare = function(scene, e)
		local ox, oy = origin(scene)
		if not ox then return end
		local x, y = e.body:getPosition()
		Sound.at("flares", 1, mine(e) and 0.9 or 0.6, x + ox, y + oy, 1, not mine(e))
	end,
	drone_back = function(e) if mine(e) then Sound.ui("drone_back") end end,
	-- Using something from the hold: a second of work, over and over until it's
	-- done (playerSounds). What takes no time has only the work.
	use_finish = function(e)
		if mine(e) then Sound.ui(working and "mend_done" or "mend") end
	end,
	use_cancel = function(e) if mine(e) and working then Sound.ui("mend_off") end end,
	handled = function(what, item, count)
		Sound.ui((what == "fit" or what == "unfit") and what or Sound.cargo(what, item, count))
	end,
	trade = function() Sound.ui("cash") end,
	sellship = function() Sound.ui("cash") end,
	buyship = function() Sound.ui("cash") end,
	-- someone calling you, or a notice about something
	notice = function(n) Sound.ui((n.kind == "comms" or n.kind == "robbery") and "message" or n.paid and "bounty" or "notify") end,
	-- a job from the board, or freight, passengers or a ship you were carrying
	quest_completed = function() Sound.ui("job_done") end,
	quest_failed = function() Sound.ui("job_failed") end,
	contract_done = function() Sound.ui("job_done") end,
	contract_failed = function() Sound.ui("job_failed") end,
	window = function(open) Sound.ui(open and "ui_open" or "ui_close") end,
	said = function(text, who, opening) say(text, who, opening) end,
}

-- Steady sounds ------------------------------------------------------------------

local function closest(list, limit)
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = #list, limit + 1, -1 do list[i] = nil end
	return list
end

-- The ships and the station worth hearing. Four times a second is plenty
-- for who is near; where they are is read every frame.
local function lookAround()
	local ships, station, stationD = {}, nil, math.huge
	local reach = camera.half * 4
	Live.each(game, function(e, x, y, scene)
		if e.kind == "ship" then
			local d = (x - camera.x) ^ 2 + (y - camera.y) ^ 2
			if e ~= game.player and d < reach * reach then ships[#ships + 1] = { e = e, d = d, scene = scene } end
		elseif e.kind == "station" then
			local d = sqrt((x - camera.x) ^ 2 + (y - camera.y) ^ 2) - (e.radius or 300)
			if d < stationD then station, stationD = e, d end
		end
	end)
	near = { ships = closest(ships, 9), station = station, stationD = stationD }
end

-- How much something coming at you or going away is shifted. Sound here
-- travels at 9,000 px/s: far too slow, but the shift is what you'd expect.
local function doppler(x, y, vx, vy)
	local dx, dy = x - camera.x, y - camera.y
	local d = sqrt(dx * dx + dy * dy)
	if d < 1 then return 1 end
	return max(0.75, min(1.3, 1 - ((vx - camera.vx) * dx + (vy - camera.vy) * dy) / d / 9000))
end

local function shipSounds(e, scene, own)
	if e.dead or e.removed or not e.body or e.body:isDestroyed() or e.podHidden then return end
	local ds = e.dockState
	if ds and ds.phase ~= "tractor" then return end
	local x, y, vx, vy = Live.pose(game, e)
	local g, pan, cutoff, echo, bend, far = 1, 0, 20000, 0.06, 1, 0
	if not own then
		g, pan, cutoff, echo, far = heard(x, y)
		if not g then return end
		echo = 0.12 + 0.2 * far
		bend = doppler(x, y, vx, vy)
	end
	local id, scale, char = idOf(e), hullScale(e), charOf(e.hull and e.hull.id)
	local burn = min(1, abs(e.mainBurn or 0))
	local jets = min(1, max(abs(e.sideBurn or 0), e.retroBurn or 0, e.foreBurn or 0, abs(e.turnBurn or 0) * 0.6))
	if own or burn > 0.03 or jets > 0.05 then
		voice("e" .. id, "engine", scale, char, g * (own and 0.42 or 0.36) * scale ^ 0.25, pan, cutoff, echo, bend, burn, e.afterburn and burn or 0, own and jets or jets * 0.6, far)
	end
	for i, slot in ipairs(e.weapons or {}) do
		local w = slot.w
		if w.beam and slot.beams and scene.time - slot.beams.t < 0.06 then
			local hit
			for _, l in ipairs(slot.beams.lines) do hit = hit or l[5] end
			voice("b" .. id .. "." .. i, "beam", max(0.5, (w.damage / 85) ^ 0.5), charOf(slot.module and slot.module.id), g * 0.5 * (slot.beams.alpha or 1), pan, cutoff, echo + 0.06, bend, 1, hit and 1 or 0, 0, far)
		elseif w.kind == "drill" and (slot.extend or 0) > 0.02 then
			voice("d" .. id .. "." .. i, "drill", max(0.6, (w.damage / 25) ^ 0.5), char, g * 0.55, pan, cutoff, echo, bend, slot.extend, slot.drillHit and 1 or 0, 0, far)
		end
	end
end

local missiles = {}
local function missileSounds()
	local n = 0
	for _, p in ipairs(game.projectiles) do
		if p.kind == "missile" or p.kind == "torpedo" then
			local d = (p.x - camera.x) ^ 2 + (p.y - camera.y) ^ 2
			if d < (camera.half * 2.5) ^ 2 then
				n = n + 1
				local m = missiles[n] or {}
				missiles[n], m.p, m.d = m, p, d
			end
		end
	end
	for i = n + 1, #missiles do missiles[i] = nil end
	for _, m in ipairs(closest(missiles, 6)) do
		local p = m.p
		local g, pan, cutoff, _, far = heard(p.x, p.y)
		if g then
			local big = p.size == "L" and 1.8 or p.size == "M" and 1.2 or 0.8
			voice("m" .. idOf(p), "missile", big, 0.5, g * 0.3, pan, cutoff, 0.12 + 0.2 * far, doppler(p.x, p.y, p.vx, p.vy), 1, 0, 0, far)
		end
	end
end

local flying, alarmAt, beeps, nextBeep = false, 1, 0, 0

-- A missile after you: a pulse from the side it's coming from, faster the
-- less time there is.
local nextWarning = 0
local function missileWarning(p, now)
	local x, y = p.body:getPosition()
	local vx, vy = p.body:getLinearVelocity()
	local left, side
	for _, m in ipairs(game.projectiles) do
		if m.target == p and (m.kind == "missile" or m.kind == "torpedo") then
			local dx, dy = m.x - x, m.y - y
			local d = sqrt(dx * dx + dy * dy)
			local closing = max(150, ((vx - m.vx) * dx + (vy - m.vy) * dy) / max(1, d))
			if not left or d / closing < left then left, side = d / closing, dx / max(1, d) end
		end
	end
	if not left then nextWarning = 0
	elseif now >= nextWarning then
		nextWarning = now + max(0.075, min(0.5, left * 0.16))
		shot("missile_warning", 1, 1, side * 0.6, 20000, 0)
	end
end

-- A tractor beam with hold of something, for as long as it has: yours on a
-- container or a ship, or a station's, gate's or mass driver's on you, which is
-- bigger. Still looking for something to hold, or reeling in a pickup, it hums.
local held
local function beams(p)
	local load, pulled = p.towTarget, p.dockState and p.dockState.phase == "tractor" or p.driverTractor
	if load or pulled then voice("tow", "tow", load and 1 or 1.6, 0.5, 0.5, 0, 20000, 0.25, 1, 1, 0, 0)
	elseif p.intent.tractor then voice("tractor", "tractor", 1, 0.5, 0.4, 0, 20000, 0.2, 1, 1, p.tractorTarget and 1 or 0, 0) end
	-- (on your berth: it clamps. A container brought aboard says so itself)
	if held and not load and held.removed and held.kind ~= "container" then Sound.ui("pickup_large") end
	held = load
end

-- The police scanning you: a scanner that goes over your ship from end to end and
-- back, 1.5 s each way, for as long as they do. Without a scanner they only look.
local PASS, scanFrom = 1.5, nil
local function scanned(p, now)
	local ch = p.comms
	local on = ch and ch.scriptId == "inspection" and ch.listener == p and (ch.node == "scanning" or ch.node == "bribeRefused")
	if not on or ch.v and ch.v.scanner == false then scanFrom = nil return end
	scanFrom = scanFrom or now
	local at = 0.5 - 0.5 * cos((now - scanFrom) / PASS * pi)
	voice("scan", "scan", 1, 0.5, 0.5, (at - 0.5) * 1.3, 20000, 0.2, 1, 1, at, 0)
end

-- Your ship in the repair bay: someone at work around the hull while the armor
-- goes up, a few bolts and a while of nothing. You'll be at something else
-- meanwhile, so it stays in the background, and nothing close up marks the end.
-- None while the bay waits for steel. Each: what, seconds to the next, side, how near.
local BOLTS = {
	"wrench_1", 1.5, -0.5, 1, "wrench_2", 2.9, -0.45, 0.9, "wrench_3", 3.4, 0.35, 0.8,
	"wrench_2", 1.1, 0.6, 0.7, "wrench_1", 2.9, 0.55, 0.75, "wrench_3", 4.2, -0.2, 1,
}
local armor, armorAt, bolt, nextBolt = nil, -1, 1, nil
local function repairs(p, now)
	local order = p.repairOrder
	if order and armor and (p.armor or 0) > armor then armorAt = now end
	armor = p.armor
	if not order then nextBolt = nil
	elseif now - armorAt < 1 and now >= (nextBolt or 0) then
		shot(BOLTS[bolt], 1, 0.5 * BOLTS[bolt + 3], BOLTS[bolt + 2], 1700, 0.5)
		nextBolt = now + BOLTS[bolt + 1]
		bolt = (bolt + 3) % #BOLTS + 1
	end
end

local function playerSounds(p, now)
	missileWarning(p, now)
	beams(p)
	scanned(p, now)
	repairs(p, now)
	local c = p.casting
	if not c then working = nil
	elseif (c ~= working or floor(c.t) > workAt) and c.time - c.t > 0.3 then
		working, workAt = c, floor(c.t)
		Sound.ui("mend")
	end
	-- Air: a planet's atmosphere, or the clouds of a gas giant.
	local vx, vy = p.body:getLinearVelocity()
	local speed = sqrt(vx * vx + vy * vy)
	local air = p.reentry and 0.25 + 0.75 * p.reentry or 0
	local w = game.well
	if w and w.gas then
		local x, y = p.body:getPosition()
		local down = w.radius - sqrt((x - w.x) ^ 2 + (y - w.y) ^ 2)
		if down > 0 then air = max(air, min(1, 0.25 + down / 6000) * (0.6 + 0.4 * min(1, speed / 700))) end
	end
	if air > 0 then voice("air", "wind", 1, 0.5, 0.6, 0, 20000, 0.12, 1, min(1, air), 0.12, 0) end
	-- A mass driver or a gate letting go, and the lane after it.
	local shotSpeed = game:deepSpeed() or 0
	local fast = shotSpeed > 0 or p.coasting or p.runup or game.trip and game.lane
	if fast and not flying then shot("launch", 1.4, 0.8, 0, 20000, 0.4) end
	flying = fast and true or false
	if fast then voice("lane", "wind", 1, 0.5, 0.5, 0, 20000, 0.2, 1, 0.35 + 0.65 * min(1, max(speed, shotSpeed) / T.deepShakeAt * 4), 0.85, 0) end
	-- Three beeps when your armour drops under 30%, and again under 15%.
	local left = p.armor / max(1, p.stats.armor)
	if left > 0.3 then alarmAt = 0.3
	elseif left < alarmAt and not p.dockState then alarmAt = left < 0.15 and 0 or 0.15; beeps = 3 end
	if beeps > 0 and now >= nextBeep then beeps = beeps - 1; nextBeep = now + 0.55; Sound.ui("alarm") end
end

-- What's around you: the nearest station's machinery, and open space.
local function surroundings(p)
	local docked = p and p.dockState and p.dockState.done and p.dockState.station
	local st, room = docked or near.station, 0
	if st then
		local close = docked and 1 or max(0, 1 - max(0, near.stationD) / 1500) ^ 2
		if close > 0.01 then
			voice("station" .. idOf(st), "station", 1, charOf(st.locationId or st.key or st.id), 0.55 * (docked and 1 or 0.7), 0, docked and 20000 or 2500, 0.3, 1, close, 0, 0)
		end
		room = docked and 1 or close * 0.4
	end
	local where = tostring(game.fieldId)
	voice("space" .. where, "space", 1, charOf(where), docked and 0.16 or 0.34, 0, 20000, 0.5, 1, 1, 0, 0)
	return room
end

-- Once a frame -------------------------------------------------------------------

local message = {}
function Sound.update(current, quiet)
	if not Sound.on then return end
	local err = thread:getError()
	if err or not thread:isRunning() then
		Sound.failed(tostring(err or "the audio thread ended"))
		return
	end
	Sound.report = outbox:pop() or Sound.report
	game = current
	local room = 0
	if not game then talk = nil end
	if game then
		local now = love.timer.getTime()
		talking(now)
		local cam, p = game.camera, game.player
		camera.x, camera.y = cam.x, cam.y
		camera.half = max(500, love.graphics.getWidth() / 2 / cam.zoom)
		camera.far = min(1, cam.zoom / 0.5) ^ 0.4       -- pulled right back, it's all further off
		camera.vx, camera.vy = 0, 0
		local alive = p and not p.dead and p.body and not p.body:isDestroyed()
		if alive then camera.vx, camera.vy = p.body:getLinearVelocity() end
		if now - nearAt > 0.25 or near.map ~= game then nearAt = now; lookAround(); near.map = game end
		if alive then shipSounds(p, game, true); playerSounds(p, now) end
		for _, s in ipairs(near.ships) do shipSounds(s.e, s.scene, false) end
		missileSounds()
		room = surroundings(alive and p)
	end
	-- a thread that has fallen behind gets no more to do
	if inbox:getCount() < 20 then
		for i = #voices, nVoice + 1, -1 do voices[i] = nil end
		for i = #shots, nShot + 1, -1 do shots[i] = nil end
		message.voices, message.shots = voices, shots
		message.volume, message.room, message.quiet = Sound.volume, room, quiet and 1 or 0
		inbox:push(message)
	end
	nVoice, nShot, lastBlast = 0, 0, nil
end

-- Starting and stopping ------------------------------------------------------------

-- The sounds a session is sure to need, made while it loads: every weapon's
-- with every ammo it takes, and the usual sizes of everything else.
local function wanted()
	local list, seen = {}, {}
	local function want(id, scale)
		local key = id .. floor(math.log(scale) / math.log(2) * 3 + 0.5)
		if seen[key] then return end
		seen[key] = true
		list[#list + 1] = id; list[#list + 1] = scale
	end
	for _, id in ipairs(data.list.sounds) do if not id:match("^fire_") then want(id, 1) end end
	for _, id in ipairs(data.list.modules) do
		local w = data.modules[id].weapon
		if w and not w.beam and w.kind ~= "drill" then
			for _, ammo in ipairs(w.kind == "laser" and { false } or data.ammoOptions(data.modules[id])) do
				local sound, scale = Sound.fireSound({ w = w, ammo = ammo or nil })
				if sound and data.sounds[sound] then want(sound, scale) end
			end
		end
	end
	for _, s in ipairs({ 0.5, 0.8, 1.3, 1.6, 2 }) do want("explosion", s); want("ship_death", s) end
	for _, s in ipairs({ 0.63, 1.6 }) do want("rock_break", s); want("ram", s) end
	return list
end

-- What the audio thread needs of each recipe.
function Sound.recipes()
	local recipes = {}
	for id, r in pairs(data.sounds) do
		recipes[id] = { layers = r.layers, gain = r.gain, drive = r.drive, vary = r.vary, takes = r.takes, max = r.max, room = r.room, shell = r.shell, lp = r.lp, big = r.big, muted = r.muted }
	end
	return recipes
end

-- Content must be loaded. Safe to call again. link stands in for the audio
-- thread in the tests: { inbox, outbox, thread }.
function Sound.start(link)
	if Sound.on then return end
	if not link and not (love.audio and love.sound and love.thread) then
		Sound.problem = rawget(_G, "NO_SOUND") and "started with " .. NO_SOUND or "LÖVE has no audio here"
		return
	end
	if link then inbox, outbox, thread = link.inbox, link.outbox, link.thread
	else
		inbox, outbox = love.thread.newChannel(), love.thread.newChannel()
		thread = love.thread.newThread("src/sound/thread.lua")
		thread:start(inbox, outbox, Sound.recipes())
	end
	inbox:push({ want = wanted() })
	for name, f in pairs(listeners) do events.on(name, f) end
	Sound.on, Sound.problem = true, nil
end

-- The audio thread died. Windows shows nobody what's printed, so the
-- reason also goes in sound.log in the save folder and in the settings
-- menu. It gets two more tries: a device can come and go.
local tries = 0
function Sound.failed(why)
	print("sound stopped: " .. why)
	Sound.on, Sound.problem = false, why
	for name, f in pairs(listeners) do events.off(name, f) end
	love.filesystem.append("sound.log", os.date("%Y-%m-%d %H:%M:%S ") .. why .. "\n")
	tries = tries + 1
	if tries < 3 then Sound.start() end
end

function Sound.stop()
	if not Sound.on then return end
	Sound.on = false
	for name, f in pairs(listeners) do events.off(name, f) end
	inbox:push("quit")
	thread:wait()
end

return Sound
