--[[
	Acceleration gates to deadspace (src/deadspace.lua): where each stands.

	One fixed gate per planet, placed by hand in the open space round it and
	the same in every world. angle is its bearing from the planet's middle
	in degrees (screen angles: 0 right, 90 down), dist how far out in px.
	Each spot is well clear of the planet's stations, rings and moons, the
	buoy chains, and the way the cyclers come through. The gate points
	straight out from the planet.

	A new gate needs only a line here, but a planet has one: the location is
	"<planet>/gate".
]]
return {
	mercury = { name = "Mercury gate", angle = 45,  dist = 59100 },
	venus   = { name = "Venus gate",   angle = 135, dist = 72500 },
	earth   = { name = "Earth gate",   angle = 180, dist = 73200 },
	mars    = { name = "Mars gate",    angle = 105, dist = 69800 },
	jupiter = { name = "Jupiter gate", angle = 45,  dist = 112800 },
	saturn  = { name = "Saturn gate",  angle = 300, dist = 141600 },
	uranus  = { name = "Uranus gate",  angle = 345, dist = 93000 },
	neptune = { name = "Neptune gate", angle = 105, dist = 93000 },
}
