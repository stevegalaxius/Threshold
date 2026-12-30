-- Made in the Shipyard (F2). The frame every billboard uses; the ad's
-- picture (data/billboards/*.png) is drawn over the part named "screen",
-- stretched to its box, so move or resize that part to move the picture.
prop {
	id = "billboard", name = "Billboard",
	armor = 300,
	hold = 0,
	mass = 2000,
	parts = {
		{ name = "backing", shape = { -176, -96, 176, -96, 176, 96, -176, 96 }, color = { 0.29, 0.3, 0.33 }, core = true, collide = false },
		{ name = "screen", shape = { -164, -84, 164, -84, 164, 84, -164, 84 }, color = { 0.05, 0.06, 0.08 }, layer = "detail", collide = false },
		{ name = "top rail", shape = { -190, -106, 190, -106, 190, -96, -190, -96 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false,
			lights = { { kind = "strobe", color = { 1, 0.75, 0.3 }, size = 6, rate = 0.5, phase = 0, x = -190, y = -106 },
				{ kind = "strobe", color = { 1, 0.75, 0.3 }, size = 6, rate = 0.5, phase = 0.5, x = 190, y = -106 } } },
		{ name = "bottom rail", shape = { -190, 96, 190, 96, 190, 106, -190, 106 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "left post", shape = { -190, -106, -180, -106, -180, 106, -190, 106 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "right post", shape = { 180, -106, 190, -106, 190, 106, 180, 106 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "mast", shape = { -3, 106, 3, 106, 3, 150, -3, 150 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "bus", shape = { -22, 150, 22, 150, 22, 178, -22, 178 }, color = { 0.36, 0.37, 0.41 }, collide = false,
			lights = { { kind = "nav", color = { 0.35, 1, 0.5 }, size = 5, x = 0, y = 178 } } },
		{ name = "owner stripe", shape = { -22, 170, 22, 170, 22, 178, -22, 178 }, color = { 0.75, 0.59, 0.24 }, layer = "detail", collide = false },
	},
}
