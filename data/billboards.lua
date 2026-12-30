--[[
	Billboards: which ads show where. This is the only list there is.

	An ad is an ordinary prop, one file each: data/wrecks/ad_*.lua. Open one
	in the Shipyard (F2) to move its shapes, recolour it or change its words
	(pick a part, then Text). To make a new ad, copy a file or save a prop
	under a new id, and add the id below.

	They're scenery: nothing collides with them.
]]
return {
	size = 1.5,     -- how big they are (1 = as drawn in the Shipyard)

	-- Along the buoy lanes: one beside every so many buoys.
	every = 3,
	offset = 1100,  -- px to the side of the lane

	-- What the lanes show, by who holds the space, in turn. The names are the
	-- faction ids in src/reputation.lua (Rep.AREAS says who holds what). Repeat
	-- an ad to see it more often. An empty list is a bare lane.
	lanes = {
		estates    = { "ad_beauty", "ad_bowman" },   -- (no soda: the Estates ban it)
		zhuhai     = { "ad_quota" },
		jove       = { "ad_casino", "ad_waterpark", "ad_soda", "ad_liquor", "ad_bowman" },
		diwan      = {},                             -- (advertising is banned)
		bowman     = { "ad_bowman" },
		hexagon    = { "ad_hotel" },
		ceres      = { "ad_soda", "ad_bowman" },
		providence = { "ad_beauty", "ad_soda", "ad_bowman", "ad_casino" },
		milliways  = { "ad_milliways", "ad_soda" },
	},

	-- Off stations: x and y are px from the station's middle (y is down).
	-- Station ids are in docs/stations.md.
	stations = {
		{ station = "station:venus_1",   ad = "ad_beauty",    x = 0, y = -3000 },   -- Cytheria (Venus)
		{ station = "station:earth_1",   ad = "ad_bowman",    x = 0, y = -3000 },   -- Jita Orbital Logistics (Earth)
		{ station = "station:mars_5",    ad = "ad_quota",     x = 0, y = -3000 },   -- Ziwei Huan (Mars)
		{ station = "station:belt_5",    ad = "ad_soda",      x = 0, y = -3000 },   -- Ceres Commons (Ceres)
		{ station = "station:ring_1",    ad = "ad_casino",    x = 0, y = -3000 },   -- Providence (Providence)
		{ station = "station:jupiter_3", ad = "ad_casino",    x = 0, y = -3000 },   -- Caudecus Prime (Jupiter)
		{ station = "station:europa_3",  ad = "ad_waterpark", x = 0, y = -3000 },   -- Port Nemo (Europa, Jupiter)
		{ station = "station:uranus_3",  ad = "ad_bowman",    x = 0, y = -3000 },   -- UAE-L (Uranus)
		{ station = "station:pluto_1",   ad = "ad_milliways", x = 0, y = -3000 },   -- Milliways Freeport (Pluto)
	},
}
