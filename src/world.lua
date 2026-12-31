local Sides = require("src.side_maps")
--[[
	The universe: everything that lasts while levels come and go, and the
	game's way between them.

	  universe  game.universe = { stations = { [key] = { storage, hangar,
	            market } }, home = { field, key }, credits, clock } (markets
	            and credits: src/market.lua). Authored station keys are stable location IDs
	            (src/locations.lua), independent of display name and spawn order. home is where you last docked.
	  levels    each named field keeps selected world objects in universe.areas
	            (src/persistence.lua). Wrecks, containers and loose cargo follow
	            the orbital current while unloaded. Scenery and unmanaged NPCs regenerate on visits;
	            Station traders persist as A-Life records (src/alife.lua);
	            a lane's contents are laid out fresh, but a save made in one
	            loads you back into it (state.trip).
	  travel    mass drivers and the transit lane between planets: see
	            src/transit.lua.
	  hangar    every station has a hangar bay: a grid (T.hangarW x
	            T.hangarH cells) where each ship takes a footprint the size
	            of its hull. The ship you're docked in has a spot too
	            (player.bay). Fly any parked ship out, and the one you came
	            in stays parked where it was. Each record keeps its spot in
	            rec.bay = { x, y, rot }.
	  respawn   lose your ship and you wake as a clone docked at home (any
	            level) for T.cloneFee, in a ship parked there or a free
	            shuttle; at the start if you've never docked.
	  saving    Game:saveState() is one plain table of all of the above plus
	            your ship and where it is; Game:loadState() puts it back.
	            src/save.lua writes and reads it. F5 saves, F9 loads, and
	            docking autosaves.

	Added to Game by src/game.lua: require("src.world")(Game).
]]

local data = require("src.data")
local T = require("src.tuning")
local Ship = require("src.ship")
local Paint = require("src.paint")
local Fields = require("src.fields")
local Locations=require("src.locations")
local Hold = require("src.inventory.hold")
local Save = require("src.save")
local Grid = require("src.inventory.grid")
local Persistence = require("src.persistence")
local Aggression = require("src.aggression")
local events = require("src.events")

local sqrt, cos, sin, pi, max = math.sqrt, math.cos, math.sin, math.pi, math.max

return function(Game)

function Game:editWorldLayout(edit) return require("src.world_authoring").apply(self,edit) end

function Game:newUniverse()
	if self.universe then require("src.mining").unload(self) end
	self.miningNext = nil
	self.alifeOnline = {}
	self.alifeActiveArea = nil
	self.universe = { stations = {}, areas = {}, nextObjectId = 0, npcs = {}, npcAreas = {}, nextNpcId = 0, home = nil, credits = T.startCredits, clock = 0 }
	-- a new game's stations run their layout's own industry (src/retool.lua)
	require('src.retool').apply(self.universe)
end

-- The lasting record for a station: its storage and its hangar.
function Game:stationRecord(st)
	local u = self.universe.stations
	local r = u[st.key]
	if not r then
		r = {
			storage = require("src.stockpile").newStorage(st.key),
			hangar = {},
		}
		u[st.key] = r
	end
	return r
end

-- Economy/storage use the canonical station; physical parking uses its anchor.
function Game:stationParkingRecord(st)
 local record=self:stationRecord(st)
 local access=st.locationId or st.key
 if access==st.key then return record end
 record.accessHangars=record.accessHangars or {}
 record.accessHangars[access]=record.accessHangars[access] or {hangar={}}
 return record.accessHangars[access]
end

-- access: which access point of a station that has several (the
-- Heaven-Ladder's anchors); left out, the first found.
function Game:findStation(key, access)
	local first
	for _, e in ipairs(self.entities) do
		if e.kind == "station" and e.key == key then
			if not access or e.accessIndex == access then return e end
			first = first or e
		end
	end
	return first
end

-- Where you'd respawn: { field, key, name }, or nil.
function Game:homeStation()
	return self.universe.home
end

-- Called when the player finishes docking: this is home now, and the game
-- autosaves.
function Game:playerDocked(st)
	self:givePlayerBay(st)
	-- (a cycler moves on: home stays the last station that stays put)
	if not (self.field and self.field.cycler) then
		self.universe.home = { field = self.fieldId, key = st.key, name = st.name }
	end
	local _, message = require("src.player_contracts").finishRecovery(self)
	if message then self:toast(message, 2.5) end
	local taken = require("src.player_contracts").collectLapsed(self)
	if taken then self:toast(taken, 3) end
	self:autosave()
end

-- Restore a completed dock, including its exterior berth when supplied.
function Game:dockInstantly(e, st, placement)
	placement = placement or {}
	local d = placement.dock or (st.docks or {})[placement.dockIndex] or st.dock
	local side = placement.side or 1
 local parking=placement.parking
 if not parking and placement.bay then parking={bay=placement.bay} end
 if not parking and placement.parkingMooring then parking={mooring=placement.parkingMooring} end
 local wantsBerth=parking and parking.mooring or placement.berth or placement.mooring
 -- (a big ship aboard a cycler rides on a berth while there's one free)
 if not wantsBerth and not (parking and parking.bay) and Game.ridesOutside(st.locationId,e.hull.id) and self:freeBerth(st,e) then wantsBerth=true end
 if not wantsBerth then
  local fit=self:hangarFit(st,e.hull.id,e)
  if fit then
   local preferred=parking and parking.bay
   parking={bay=preferred and self:hangarFree(st,e,e.hull.id,preferred) and preferred or fit}
  else parking=nil;wantsBerth=true end
 end
 local berth
 local previous=st.def.berths and st.def.berths[placement.berth]
 if parking and parking.mooring then
  local slot=self:stationMoorings(st)[parking.mooring]
  if slot then previous=st.def.berths[slot.berth] end
 end
 if previous then e.body:setPosition(st.body:getWorldPoint(previous.x,previous.y)) end
 if wantsBerth then
  -- (the berth it asked for, while that's free; else the first free one)
  local free=self:freeBerths(st,e)
  berth=free[1]
  for _,b in ipairs(free) do if b==placement.berth then berth=b;break end end
  if not berth then
   -- Old overflow assignments are not valid parking. Leave the ship at
   -- the station entrance, under player control, rather than restoring them.
   local x,y=self.dockWorld(st,side,d.x2+e.halfLength+60,0,d)
   e.body:setPosition(x,y);e.body:setActive(true)
   e.body:setLinearVelocity(st.body:getLinearVelocityFromWorldPoint(x,y))
   e.dockState=nil;e.bay,e.mooring,e.parkingMooring,e.bayStation=nil,nil,nil,nil
   if e==self.player then
    self:applyParking(e,nil);self.state='playing'
    self.camera.x,self.camera.y=x,y
    self:toast('NO SUITABLE FREE BERTH',2)
   end
   return false
  end
  parking={mooring=berth}
 end
 if parking and parking.bay and not self:fitsDock(e,d) then
  for _,candidate in ipairs(st.docks or {st.dock}) do if self:fitsDock(e,candidate) then d=candidate;break end end
 end
 self:applyParking(e,parking);e.bayStation=st.locationId or st.key
	e.dockState = { station = st, phase = "done", done = true, t = 0, dock = d, side = side, berth = berth,
		mooring = berth and self:berthPose(st, berth, e.hull.id) or nil }
 for i,candidate in ipairs(st.docks or {st.dock}) do if candidate==d then e.dockState.dockIndex=i end end
	e.body:setActive(false)
	if berth then
		local b = e.dockState.mooring or st.def.berths[berth]
		e.body:setPosition(st.body:getWorldPoint(b.x, b.y))
		e.body:setAngle(st.body:getAngle() + math.rad(b.heading))
	else
		e.body:setPosition(self.dockWorld(st, side, (d.x1 + d.x2) / 2, 0, d))
		e.body:setAngle(self.dockAngle(st, side, d) + pi)
	end
	e.body:setLinearVelocity(0, 0)
	e.body:setAngularVelocity(0)
	if e == self.player then
		self.state = "docked"
		self.camera.x, self.camera.y = e.body:getPosition()
		if parking then self:applyParking(e,parking);e.bayStation=st.locationId or st.key else self:givePlayerBay(st) end
	end
 return true
end

-- Spawn the player in a level that's already built (see Game:loadField
-- for rec and at).
function Game:placePlayer(rec, at)
	local p = self:spawnPlayer(rec)
	at = at or {}
	if at.station then
		local st = self:findStation(at.station, at.access)
		if st and st.dock then self:dockInstantly(p, st, at) return p end
	end
	if at.driver and self:placeAtDriver(p, at.exit) then return p end
	if at.x then
		p.body:setPosition(at.x, at.y)
		p.body:setAngle(at.angle or 0)
		p.body:setLinearVelocity(at.vx or 0, at.vy or 0)
		self.camera.x, self.camera.y = at.x, at.y
	end
	return p
end

-- Levels ----------------------------------------------------------------------

-- The level's enemies, scattered away from where the player arrives.
function Game:spawnFieldEnemies()
	if not self.field.instance then return end
	local sx, sy = self.field.spawn[1], self.field.spawn[2]
	for _, group in ipairs(self.field.enemies or {}) do
		for _ = 1, group[2] do
			for _ = 1, 20 do
				local a = love.math.random() * pi * 2
				local d = 1500 + love.math.random() * (self.arenaRadius - 2500)
				local x, y = cos(a) * d, sin(a) * d
				if (x - sx) ^ 2 + (y - sy) ^ 2 > (T.aggroRange + 800) ^ 2 and self:isClear(x, y, 150) then
					self:spawnEnemy(group[1], x, y, { idle = true })
					break
				end
			end
		end
	end
end

-- Hangar ----------------------------------------------------------------------

-- Physical occupancy includes dealer stock without granting player ownership.
function Game:stationRoster(st)
 local list={}
 for _,rec in ipairs(self:stationParkingRecord(st).hangar) do list[#list+1]=rec end
 if st.locationId and st.locationId~=st.key then return list end
 -- NPC-owned hulls parked here (src/npc_assets.lua)
 for _,rec in ipairs(self:stationRecord(st).tenants or {}) do list[#list+1]=rec end
 local key=require('src.stockpile').key(st)
 local dealer=self.universe.dealers and self.universe.dealers[key]
 if not dealer then dealer=require('src.dealers').state(self.universe,st) end
 for _,lot in ipairs(dealer and dealer.lots or {}) do list[#list+1]=lot end
 return list
end
function Game:hangar(st)
 local list=self:stationParkingRecord(st).hangar
 for _,rec in ipairs(self:stationRoster(st)) do
  if rec.bay and not self:hangarFree(st,rec,rec.hull,rec.bay) then rec.bay=nil end
  if rec.mooring and not self:mooringFits(st,rec.mooring,rec.hull,rec) then rec.mooring=nil end
  if not rec.bay and not rec.mooring then self:applyParking(rec,self:shipParkingFit(st,rec.hull,rec)) end
 end
 return list
end

-- A hull's footprint in a hangar bay, in cells: its length and width over
-- T.hangarCell pixels (hull.hangar = { w, h } overrides). Rotated, it's
-- the other way round.
function Game.hangarFootprint(hullId, rot)
	local hull = data.hulls[hullId]
	local w, h
	if hull.hangar then
		w, h = hull.hangar[1], hull.hangar[2]
	else
		local nx, tx, wy = 0, 0, 0
		for i = 1, #hull.shape, 2 do
			nx, tx = max(nx, hull.shape[i]), math.min(tx, hull.shape[i])
			wy = max(wy, math.abs(hull.shape[i + 1]))
		end
		w, h = math.ceil((nx - tx) / T.hangarCell), math.ceil(wy * 2 / T.hangarCell)
	end
	if rot then w, h = h, w end
	return w, h
end

-- One occupied grid for stored ships and docked player/NPC ships, including
-- ships currently being pulled inside. Leave out `ignore` when checking itself.
function Game:hangarGrid(st, ignore)
	local w,h=Game.hangarSize(st)
	local g = Grid.new(w,h,"Interior hangar")
	local function put(owner, hullId, bay)
		if owner == ignore or not bay then return end
		-- A ship on an exterior berth takes no interior cells, even if an
		-- old bay assignment is still attached to it.
		if owner.mooring or owner.parkingMooring or owner.dockState and owner.dockState.berth then return end
		local w, h = Game.hangarFootprint(hullId, bay.rot)
		if Grid.isFree(g, bay.x, bay.y, w, h) then Grid.place(g, { x = bay.x, y = bay.y, w = w, h = h, owner = owner }) end
	end
	for _, rec in ipairs(self:stationRoster(st)) do put(rec, rec.hull, rec.bay) end
	for _, claim in ipairs(require('src.dealer_parking').claims(self.universe, st.locationId or st.key)) do
		if claim ~= self.ignoredDeliveryParking then put(claim, claim.hull, claim.bay) end
	end
	for _,e in ipairs(self.entities) do
		if e.kind=='ship' and not e.dead and not e.removed and e.dockState and e.dockState.station==st then
			put(e,e.hull.id,e.bay)
		end
	end
 if ignore and ignore.dealerStock then require('src.dealer_parking').mask(st,g) end
	return g
end

-- The first free spot for a hull (unrotated first), or nil if it's full.
function Game:hangarFit(st, hullId, ignore)
 local hull=data.hulls[hullId];local width=0
 for i=2,#hull.shape,2 do width=max(width,math.abs(hull.shape[i])) end
 local access=false
 for _,dock in ipairs(st.docks or {st.dock}) do if width+10<=dock.hw then access=true;break end end
 if not access then return nil end
	local g = self:hangarGrid(st, ignore)
	for _, rot in ipairs({ false, true }) do
		local w, h = Game.hangarFootprint(hullId, rot)
		local x, y = Grid.firstFit(g, w, h)
		if x then return { x = x, y = y, rot = rot } end
	end
end

-- Can this ship (a record, the player, or an NPC) sit at bay?
function Game:hangarFree(st, owner, hullId, bay)
	local w, h = Game.hangarFootprint(hullId, bay.rot)
 if owner and owner.dealerStock and not require('src.dealer_parking').bayAllowed(st,bay,w,h) then return false end
	return Grid.isFree(self:hangarGrid(st, owner), bay.x, bay.y, w, h)
end

-- The ship you're docked in takes a spot in the bay (if it hasn't one
-- here already). A full bay leaves it on the landing pad: docked, but
-- not on the grid.
function Game:givePlayerBay(st)
 local p=self.player
 if p.bayStation==(st.locationId or st.key) and self:shipParkingValid(st,p,p.hull.id) then return end
 p.bayStation=st.locationId or st.key
 local ds=p.dockState
 local selected
 if ds and ds.berth then
  for i,slot in ipairs(self:stationMoorings(st)) do
   if slot.berth==ds.berth and self:mooringFits(st,i,p.hull.id,p) then selected={mooring=i};break end
  end
 elseif ds and ds.mooring and ds.mooring.slot then selected={mooring=ds.mooring.slot} end
 self:applyParking(p,selected or self:shipParkingFit(st,p.hull.id,p))
end

-- A brand-new ship of a hull, parked in this station's hangar (the debug
-- panel's way of getting ships until there's a market). nil if the bay
-- has no room for it.
function Game:addToHangar(st, hullId, paintName, loadout)
	local parking=self:shipParkingFit(st,hullId)
	if not parking then self:toast("NO SUITABLE FREE PARKING",1.4) return nil end
	local e = Ship.new(self, { hull = hullId, grid = true, loadout = loadout, color = paintName and Paint.preset(paintName) or nil })
	local rec = Ship.record(e)
	e.body:destroy()
	self:applyParking(rec,parking)
	table.insert(self:hangar(st), rec)
	return rec
end

-- Fly parked ship i out of this station. The one you're in stays parked
-- where it was (or, if it was on the landing pad, goes to the first spot
-- the departing ship leaves room for).
function Game:flyFromHangar(i)
	local p = self.player
	local st = p and p.dockState and p.dockState.done and p.dockState.station
	if not st then return false end
	local list = self:hangar(st)
	local rec = list[i]
	if not rec then return false end
 local Rent=require('src.berth_rent')
 if not Rent.settle(self.universe,rec) then
  self:toast(('SETTLE BERTH RENT FIRST (%d CR OWED)'):format(Rent.owed(rec)),1.6);return false
 end
 local old=Ship.record(p)
 local oldParking={bay=p.bay,mooring=p.parkingMooring}
 if not oldParking.bay and not oldParking.mooring then
  oldParking=self:shipParkingFit(st,p.hull.id,p)
  if not oldParking then self:toast('NO ROOM TO PARK YOUR SHIP',1.4);return false end
 end
 local newParking={bay=rec.bay,mooring=rec.mooring}
 if not newParking.bay and not newParking.mooring then
  newParking=self:shipParkingFit(st,rec.hull,rec)
  if not newParking then self:toast('NO SUITABLE FREE PARKING',1.4);return false end
 end
 self:applyParking(old,oldParking)
 list[i]=old
 local ship=self:spawnPlayer(rec)
 self:applyParking(ship,newParking);ship.bayStation=st.locationId or st.key
 self:dockInstantly(ship,st,self:parkingPlacement(st,newParking))
	events.emit("swapship", ship, st)
	return true
end

-- Respawn ---------------------------------------------------------------------

-- After losing your ship you wake as a clone in a clone bay (src/clones.lua):
-- the one you registered at (the Clone bay tab), else the station you last
-- docked at if it has one, else the nearest bay to it
-- (travelling there if it's in another level), or at the level's start if
-- you never docked anywhere. Waking costs T.cloneFee, paid to the bay's
-- station even into debt: credits can go negative and later income pays
-- it off. It uses one of the bay's cell stock if it has any; an empty bay
-- still wakes you (the player is never left dead for want of stock).
-- Everything you own is kept; what was aboard is in the wreck, for you to
-- fetch before scavengers do. You wake in the first ship you have parked
-- here, or, with none, in a free station shuttle (T.starterHull).
function Game:respawn()
	if self.state ~= "dead" then return end
	local u = self.universe
	u.credits = (u.credits or 0) - T.cloneFee
	local Clones = require("src.clones")
	local home = u.home
	local L = require("src.locations")
	-- the bay you registered at (src/ui/clonebay.lua), else the nearest one
	local bay = Clones.hasBay(u.cloneRegistration) and u.cloneRegistration or home and Clones.bayFor(nil, L.canonical(home.key))
	if bay and not (home and bay == L.canonical(home.key)) then
		home = { key = bay, field = L.get(bay).area, name = L.get(bay).name }
	end
	if bay then
		require("src.accounts").receive(u, bay, T.cloneFee, "sold", "clone")
		Clones.useStock(u, bay)
	end
	local rec, owned
	local record = home and u.stations[home.key]
	local Rent = require("src.berth_rent")
	for i, parked in ipairs(record and record.hangar or {}) do
		if Rent.owed(parked) <= 0 then rec = table.remove(record.hangar, i); owned = true; break end
	end
	rec = rec or { hull = T.starterHull }
	if home and home.field ~= self.fieldId then
		self:loadField(home.field, { player = rec, at = { station = home.key } })
	else
		self:placePlayer(rec, home and { station = home.key })
	end
	self.wakeStart, self.wakeTime = nil, love.timer.getTime()
	require("src.hires").playerWoke(self)
	local where = home and home.name:upper() or "THE STATION"
	self:toast(("CLONE REVIVED AT %s · %d CR%s"):format(where, T.cloneFee, owned and "" or " · SHUTTLE ISSUED"), 3)
end

-- Saving ----------------------------------------------------------------------

local saveShip
function saveShip(rec)
	return {
		hull = rec.hull, loadout = rec.loadout, triggers = rec.triggers, hotbar = rec.hotbar, loads = rec.loads, armor = rec.armor, color = rec.color, bay = rec.bay, mooring=rec.mooring,
		fuelCharge=rec.fuelCharge, fuelInitialized=rec.fuelInitialized, power=rec.power,
		repairOrder=rec.repairOrder,
		hold = rec.hold and Hold.serialize(rec.hold) or nil, cargo = rec.cargo,
		carried = require('src.berths').save(rec.carried, saveShip),
		-- a wreck riding to a salvage yard stays a wreck (src/wreck_haul.lua)
		wreck = rec.wreck and Persistence.copy(rec.wreck) or nil,
	}
end

local function saveShop(m)
 local out={}
 for k,v in pairs(m) do if k~='hold' then out[k]=Persistence.copy(v) end end
 out.hold=m.hold and Hold.serialize(m.hold)
 return out
end

local function known(id) return data.items[id] ~= nil end

-- NPC records keep their ship as plain ids. Renamed hulls and modules take
-- their new ids, modules follow a hull whose slots moved, and an engine or
-- reactor slot an older build emptied takes its profile's part again, so
-- the ship isn't left drifting with fuel it can't burn.
local function repairNpcShip(r)
	local s = r and r.ship
	if not s then return end
	if data.renamedHulls[s.hull] then s.hull = data.renamedHulls[s.hull] end
	local hull = data.hulls[s.hull]
	if not hull then return end
	for i, id in pairs(s.loadout or {}) do
		if data.renamedModules[id] then s.loadout[i] = data.renamedModules[id] end
	end
	s.loadout = data.fitLoadout(hull, s.loadout)
	local preset = require('src.npc_profile').of(r)
	local want = preset and data.fitLoadout(hull, preset.loadout or hull.loadout) or {}
	for i, slot in ipairs(hull.slots) do
		if not s.loadout[i] and (slot.family == "engine" or slot.family == "reactor") and want[i] then
			s.loadout[i] = want[i]
		end
	end
end

local loadShip
function loadShip(t)
	if t and data.renamedHulls[t.hull] then t.hull = data.renamedHulls[t.hull] end
	if not t or not data.hulls[t.hull] then return { hull = T.starterHull } end
	-- the Cargo Pod XL is gone: a save that fitted one gets a Cargo Pod
	for i, id in pairs(t.loadout or {}) do if id == "hold_pod_m" then t.loadout[i] = "hold_pod_s" end end
	-- renamed weapons (and torpedo tubes, now missile racks) take their new ids
	for i, id in pairs(t.loadout or {}) do
		if data.renamedModules[id] then t.loadout[i] = data.renamedModules[id] end
	end
	return {
		hull = t.hull, loadout = t.loadout, triggers = t.triggers, hotbar = t.hotbar, loads = t.loads, armor = t.armor, color = t.color, bay = t.bay, mooring=t.mooring,
		fuelCharge=t.fuelCharge, fuelInitialized=t.fuelInitialized, power=t.power,
		repairOrder=t.repairOrder,
		hold = t.hold and Hold.deserialize(t.hold, known) or nil, cargo = t.cargo,
		carried = require('src.berths').load_saved(t.carried, loadShip),
		wreck = t.wreck,
	}
end

-- The whole game as one plain table (see src/save.lua).
function Game:saveState()
	require("src.economy").finish(self.universe)   -- a half-done minute update can't be saved
	require("src.mining").captureResources(self)
	self:captureALife(false)
	self:captureArea()
	require("src.comms").capture(self)   -- hails in progress (src/comms.lua)
	-- the maps alive beside this one (src/transit.lua) are saved as they are
	for _, side in ipairs(Sides.of(self)) do
		local scene = side.scene
		scene:captureALife(false)
		if not side.trail then
			require("src.mining").captureResources(scene)
			scene:captureArea()
		end
	end
	local stations = {}
	for key, r in pairs(self.universe.stations) do
		local hangar = {}
		for _, rec in ipairs(r.hangar) do table.insert(hangar, saveShip(rec)) end
  local accessHangars={}
  for id,parking in pairs(r.accessHangars or {}) do
   local ships={};for _,rec in ipairs(parking.hangar) do ships[#ships+1]=saveShip(rec) end
   accessHangars[id]={hangar=ships,moorings=Persistence.copy(parking.moorings)}
  end
		local shops = {}
		for i, m in pairs(r.shops or {}) do shops[i] = saveShop(m) end
		stations[key] = { storage = Hold.serialize(r.storage), hangar = hangar, tenants = Persistence.copy(r.tenants), accessHangars=accessHangars, shops = shops, shop = r.shop, moorings=Persistence.copy(r.moorings), repairMaterial=r.repairMaterial, food=Persistence.copy(r.food),usage=Persistence.copy(r.usage),shortages=Persistence.copy(r.shortages) }
	end
	local u = self.universe
	-- saved mid-lane: you load back into the same lane (state.trip), where
	-- you were on it
	local field = self.fieldId
	-- out in a system space: written as the nearest moon's (or planet's)
	-- map, with you outside its edge (src/system_space.lua)
	local spaceField, spaceX, spaceY, spaceVX, spaceVY = self:spaceSaveFrame()
	if spaceField then field = spaceField end
	local trip = self.trip
	local state_trip = nil
	if trip and self.lane then
		state_trip = { from = trip.from, to = trip.to, au = trip.au, length = trip.length, rot = trip.rot,
			bearing = trip.bearing, destination = Persistence.copy(trip.destination),
			moon = trip.moon, origin = trip.origin and { x = trip.origin.x, y = trip.origin.y },
			gate = trip.gate, deep = trip.deep, shot = trip.shot }
	end
	local state = { field = field, trip = state_trip, kills = self.kills, home = u.home, stations = stations,
		dealers=Persistence.copy(u.dealers),markets=Persistence.copy(u.markets),facilities=Persistence.copy(u.facilities),
		credits = u.credits, clock = u.clock, areas = Persistence.copy(u.areas), nextObjectId = u.nextObjectId,
		simulationHistory = Persistence.copy(u.simulationHistory), aggression=Aggression.snapshot(u), salvage=Persistence.copy(u.salvage),
		piracy = Persistence.copy(u.piracy), reputation = (require('src.reputation').prune(u) or Persistence.copy(u.reputation)), alifeWrecks = Persistence.copy(u.alifeWrecks), encounterNext = u.encounterNext,
		worldLayoutSignature=u.worldLayoutSignature,worldLocations=Persistence.copy(u.worldLocations),
        populationSpawns = Persistence.copy(u.populationSpawns), mining = Persistence.copy(u.mining),
		sites = Persistence.copy(u.sites), nextSiteId = u.nextSiteId, discovered = Persistence.copy(u.discovered),
		tasks = Persistence.copy(u.tasks), quests = Persistence.copy(u.quests), jobs = Persistence.copy(u.jobs), npcs = Persistence.copy(u.npcs), npcAreas = Persistence.copy(u.npcAreas), nextNpcId = u.nextNpcId, queues = Persistence.copy(u.queues), satellites = Persistence.copy(u.satellites),
		nextLooseId = u.nextLooseId, merchants = Persistence.copy(u.merchants), industry = Persistence.copy(u.industry),
		arbiter = Persistence.copy(u.arbiter), fleetSeeded = Persistence.copy(u.fleetSeeded), satWearAt = u.satWearAt, squads = Persistence.copy(u.squads), accounts = Persistence.copy(u.accounts), wreckBounty = Persistence.copy(u.wreckBounty), madeAt = Persistence.copy(u.madeAt), supplyOutflow = Persistence.copy(u.supplyOutflow),
		helmModes = Persistence.copy(u.helmModes), news = Persistence.copy(u.news), notifications = Persistence.copy(u.notifications),
		comms = Persistence.copy(u.comms), contraband = Persistence.copy(u.contraband), blockade = Persistence.copy(u.blockade),
		deadspace = Persistence.copy(u.deadspace), worldstate = Persistence.copy(u.worldstate), notables = Persistence.copy(u.notables),
		-- station ownership, stalls, buy orders and retools (these weren't saved before)
		stakes = Persistence.copy(u.stakes), stakeOffers = Persistence.copy(u.stakeOffers), stalls = Persistence.copy(u.stalls),
		buyOrders = Persistence.copy(u.buyOrders), retool = Persistence.copy(u.retool),
		stationMagazines = Persistence.copy(u.stationMagazines), shakedowns = Persistence.copy(u.shakedowns), standoffs = Persistence.copy(u.standoffs), shakeBarred = Persistence.copy(u.shakeBarred),
		wreckContractNotice = self.state == "dead" and self.wreckContractNotice or nil }
	local p = self.player
	if p and not p.dead then
		local where
		if p.dockState and p.dockState.phase ~= "tractor" and p.dockState.station and not p.dockState.station.sat then
			local ds = p.dockState
			local dockIndex
			for i, d in ipairs(ds.station.docks or {}) do if d == ds.dock then dockIndex = i; break end end
			where = { station = ds.station.key, access = ds.station.accessIndex, bay = p.bay, parkingMooring=p.parkingMooring, berth = ds.berth, mooring = Persistence.copy(ds.mooring), side = ds.side, dockIndex = dockIndex }
		else
			local x, y = p.body:getPosition()
			local vx, vy = p.body:getLinearVelocity()
			where = { x = x - (spaceX or 0), y = y - (spaceY or 0), angle = p.body:getAngle(), vx = vx - (spaceVX or 0), vy = vy - (spaceVY or 0) }
			-- in a lane, x/y are the lane's own coordinates (rebuilt from state.trip)
			if self.trip and not self.lane then where = { driver = self.trip.from, exit = self:laneExit() } end
			if self.lane then where.laneEntered = p.laneEntered end
		end
		state.player = { ship = saveShip(Ship.record(p)), at = where }
	end
	return state
end

function Game:loadState(state)
	-- (hires flying with you when it saved come up beside you however far
	-- back they were: src/hires.lua)
 require("src.comms").reset()
 -- the maps kept alive beside a lane go with the game they belonged to
 for _,side in ipairs(Sides.of(self)) do side.scene:releaseScene(true) end
 self.trail,self.laneStage=nil,nil
 if self.trip then self.trip.originScene,self.trip.dest,self.trip.returning=nil,nil,nil end
 -- Detach the outgoing scene while it still owns its universe. Capturing old
 -- bodies after installing the snapshot can overwrite incoming NPC/resource data.
 require('src.mining').unload(self)
 self:captureALife(true)
	self:newUniverse()
	self.universe.areas = Persistence.copy(state.areas or {})
	self.universe.nextObjectId = state.nextObjectId or 0
	self.universe.piracy = Persistence.copy(state.piracy)
	self.universe.reputation = Persistence.copy(state.reputation)
	self.universe.news = Persistence.copy(state.news)
	self.universe.worldstate = Persistence.copy(state.worldstate)
	self.universe.deadspace = Persistence.copy(state.deadspace)
	self.universe.notables = Persistence.copy(state.notables)
	self.universe.stakes = Persistence.copy(state.stakes)
	self.universe.stakeOffers = Persistence.copy(state.stakeOffers)
	self.universe.stalls = Persistence.copy(state.stalls)
	self.universe.buyOrders = Persistence.copy(state.buyOrders)
	self.universe.retool = Persistence.copy(state.retool)
	-- station guns' rounds and recent shakedowns (src/station_arms.lua, src/shakedown.lua)
	self.universe.stationMagazines = Persistence.copy(state.stationMagazines)
	self.universe.shakedowns = Persistence.copy(state.shakedowns)
	self.universe.standoffs = Persistence.copy(state.standoffs)
	self.universe.shakeBarred = Persistence.copy(state.shakeBarred)
	-- retooled stations' facilities, before anything reads the layout
	require('src.retool').apply(self.universe)
	self.universe.notifications = Persistence.copy(state.notifications)
	self.universe.contraband = Persistence.copy(state.contraband)
	self.universe.blockade = Persistence.copy(state.blockade)
	self.universe.comms = Persistence.copy(state.comms)
	require("src.comms").load(self)
	require("src.notify").clear()
	self.universe.alifeWrecks = Persistence.copy(state.alifeWrecks)
	self.universe.encounterNext = state.encounterNext
	self.universe.simulationHistory = Persistence.copy(state.simulationHistory)
	self.universe.aggression = Persistence.copy(state.aggression)
 self.universe.salvage=Persistence.copy(state.salvage)
	self.universe.pirateSpawns = Persistence.copy(state.pirateSpawns)
	self.universe.populationSpawns = Persistence.copy(state.populationSpawns)
	self.universe.worldLayoutSignature=state.worldLayoutSignature
 self.universe.worldLocations=Persistence.copy(state.worldLocations or state.worldStations)
	self.universe.mining = Persistence.copy(state.mining)
	self.universe.jobs = Persistence.copy(state.jobs)
	self.universe.dealers=Persistence.copy(state.dealers)
 self.universe.markets=Persistence.copy(state.markets)
 self.universe.facilities=Persistence.copy(state.facilities)
 require('src.industry').prune(self.universe)
	self.universe.tasks = Persistence.copy(state.tasks)
	self.universe.quests = Persistence.copy(state.quests)
	self.universe.npcs = Persistence.copy(state.npcs or {})
	self.universe.npcAreas = Persistence.copy(state.npcAreas or {})
	for _, r in pairs(self.universe.npcs) do repairNpcShip(r) end
	self.universe.nextNpcId = state.nextNpcId or 0
	self.universe.queues = Persistence.copy(state.queues or {})
	self.universe.satellites = Persistence.copy(state.satellites or {})
	self.universe.merchants = Persistence.copy(state.merchants)
	self.universe.industry = Persistence.copy(state.industry)
	self.universe.arbiter = Persistence.copy(state.arbiter)
	self.universe.fleetSeeded = Persistence.copy(state.fleetSeeded)
	self.universe.squads = Persistence.copy(state.squads)
	self.universe.accounts = Persistence.copy(state.accounts)
	-- bounties earned but not yet paid out, and what each plant has made
	self.universe.wreckBounty = Persistence.copy(state.wreckBounty)
	self.universe.madeAt = Persistence.copy(state.madeAt)
	self.universe.supplyOutflow = Persistence.copy(state.supplyOutflow)
	self.universe.satWearAt = state.satWearAt
	self.universe.nextLooseId = state.nextLooseId or 0  -- loose items keep their ids (src/loose.lua)
	do -- book the legs under way that never got a turn (src/queue.lua)
		local Q = require("src.queue"); Q.universe = self.universe
		for _, r in pairs(self.universe.npcs) do
			if r.state == "travel" and r.route and not r.queue then Q.leg(r) end
		end
	end
	for key, r in pairs(state.stations or {}) do
		local hangar = {}
		for _, t in ipairs(r.hangar or {}) do table.insert(hangar, loadShip(t)) end
  local accessHangars={}
  for id,parking in pairs(r.accessHangars or {}) do
   local ships={};for _,rec in ipairs(parking.hangar or {}) do ships[#ships+1]=loadShip(rec) end
   accessHangars[id]={hangar=ships,moorings=Persistence.copy(parking.moorings)}
  end
		self.universe.stations[key] = {
			storage = r.storage and Hold.atLeast(Hold.deserialize(r.storage, known), require("src.stockpile").storageSize(key))
				or require("src.stockpile").newStorage(key),
			hangar = hangar, accessHangars=accessHangars, tenants=(function() local out={};for _,t in ipairs(r.tenants or {}) do if data.renamedHulls[t.hull] then t.hull=data.renamedHulls[t.hull];if t.ship then t.ship.hull=t.hull end end;if data.hulls[t.hull] then out[#out+1]=Persistence.copy(t) end end;return out end)(), moorings=Persistence.copy(r.moorings), repairMaterial=r.repairMaterial,food=Persistence.copy(r.food),usage=Persistence.copy(r.usage),shortages=Persistence.copy(r.shortages),
			shop = r.shop,
		}
		-- shops; a save from before shops had one market, which is shop 1
		local shops = {}
		for i, m in pairs(r.shops or (r.market and { r.market }) or {}) do
			local restored={}
			for k,v in pairs(m) do if k~='hold' then restored[k]=Persistence.copy(v) end end
			restored.hold=m.hold and Hold.atLeast(Hold.deserialize(m.hold,known),T.marketW,T.marketH);restored.next=restored.next or {}
			shops[tonumber(i)]=restored
		end
		self.universe.stations[key].shops = shops
	end
	self.universe.home = state.home
	self.universe.credits = state.credits or T.startCredits
	self.universe.helmModes = Persistence.copy(state.helmModes or {})
	self.universe.clock = state.clock or 0
	self.kills = state.kills or 0
	self.universe.sites = Persistence.copy(state.sites or {})
	self.universe.nextSiteId = state.nextSiteId or 0
	self.universe.discovered = Persistence.copy(state.discovered or {})
	local Sites = require("src.sites")
	Sites.restore(self.universe)
	-- saved mid-lane: back into the same lane, if both its ends still exist
	-- (a site can have closed); otherwise out at the far end as before
	local trip = state.trip
	local laneOk = state.field == "lane" and trip and Fields[trip.to] and Fields[trip.from]
	Sites.prune(self.universe, laneOk and trip.to or state.field)
	laneOk = laneOk and Fields[trip.to] and Fields[trip.from]
	if state.field == "lane" and not laneOk then
		state.field = trip and Fields[trip.to] and trip.to or Fields.start
		if state.player then state.player.at = nil end
	end
	self.trip = laneOk and Persistence.copy(trip) or nil
	local field = Fields[state.field] and state.field or Fields.start
	local pl = state.player
 if pl and pl.at and pl.at.station then
  local place=Locations.byId[pl.at.station]
  if place then field=place.area
  else
   local replacement=Locations.station(field,'trade')
   pl.at=replacement and {station=replacement} or {x=Fields[field].spawn[1],y=Fields[field].spawn[2]}
  end
 end
	self:loadField(field, { player = pl and loadShip(pl.ship), at = self:restoreLaneCourse(pl and pl.at), skipCapture = true })
	local p = self.player
	if p and self.lane and pl.at then
		p.laneEntered = pl.at.laneEntered
	end
	local st = p and p.dockState and p.dockState.station
	if st and pl.at.bay and self:hangarFree(st, p, p.hull.id, pl.at.bay) then p.bay = pl.at.bay end
	if not pl then
		self.state = "dead"
		self.wreckContractNotice = state.wreckContractNotice
	end
	-- (hires flying with you when it saved come up beside you however far
	-- back they were, for the first moments: src/hires.lua)
	self.hireLoaded = self.universe and self.universe.clock or 0
end

function Game:saveTo(slot)
	local ok, err = Save.write(slot, self:saveState())
	if ok then self:toast(slot == "auto" and "AUTOSAVED" or "GAME SAVED", 1.2, "pickup")
	else self:toast("SAVE FAILED: " .. tostring(err), 2) end
	return ok
end

-- slot nil: whichever save is newest (F5's or the autosave).
function Game:loadFrom(slot)
	slot = slot or Save.newest()
	if not slot then self:toast("NO SAVE YET", 1.4) return false end
	local state, err = Save.read(slot)
	if not state then self:toast(("CAN'T LOAD: %s"):format(tostring(err):upper()), 2) return false end
	self:loadState(state)
	self:toast("GAME LOADED", 1.2, "pickup")
	return true
end

-- Start over: no saves, an empty universe, the first level.
function Game:newGame()
	Save.delete("quick")
	Save.delete("auto")
	self:newUniverse()
	self.kills = 0
	self:loadField(Fields.start, { skipCapture = true })
	self:giveStartKit()
end

-- A new game's hold (T.startCargo): rounds for the starting gun, so it fires.
function Game:giveStartKit()
	local p = self.player
	if not p then return end
	local Ship = require("src.ship")
	for id, n in pairs(T.startCargo or {}) do Ship.addCargo(p, id, n) end
end

function Game:autosave()
	if self.autosaveOff then return end
	self:saveTo("auto")
end

end
