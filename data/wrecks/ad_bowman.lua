-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_bowman", name = "Ad: Bowman's",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.37, 0.08, 0.07 }, layer = "glow", collide = false },
		{ name = "top bun", shape = { -355, -10, -345, -55, -310, -82, -230, -82, -195, -55, -185, -10 }, color = { 0.86, 0.58, 0.25 }, layer = "detail", collide = false },
		{ name = "filling", shape = { -362, 0, -178, 0, -178, 24, -362, 24 }, color = { 0.55, 0.3, 0.14 }, layer = "detail", collide = false },
		{ name = "greens", shape = { -365, 26, -175, 26, -190, 40, -215, 30, -240, 42, -270, 30, -300, 42, -330, 30, -350, 40 }, color = { 0.35, 0.65, 0.25 }, layer = "detail", collide = false },
		{ name = "bottom bun", shape = { -355, 48, -185, 48, -195, 85, -345, 85 }, color = { 0.86, 0.58, 0.25 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.62, 0.13, 0.12 }, layer = "glow", text = "BOWMAN'S No. 14", textColor = { 1, 0.95, 0.85 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.37, 0.08, 0.07 }, layer = "glow", text = "IT IS OUR PLEASURE TO SERVE YOU", textColor = { 1, 0.95, 0.85 }, collide = false },
	},
}
