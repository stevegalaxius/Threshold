-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_quota", name = "Ad: Zhuhai quota",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.33, 0.05, 0.04 }, layer = "glow", collide = false },
		{ name = "bar 1", shape = { -365, 40, -325, 40, -325, 100, -365, 100 }, color = { 0.95, 0.75, 0.25 }, layer = "detail", collide = false },
		{ name = "bar 2", shape = { -315, 5, -275, 5, -275, 100, -315, 100 }, color = { 0.95, 0.75, 0.25 }, layer = "detail", collide = false },
		{ name = "bar 3", shape = { -265, -40, -225, -40, -225, 100, -265, 100 }, color = { 0.95, 0.75, 0.25 }, layer = "detail", collide = false },
		{ name = "bar 4", shape = { -215, -100, -175, -100, -175, 100, -215, 100 }, color = { 1, 0.88, 0.4 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.55, 0.08, 0.07 }, layer = "glow", text = "STEEL QUOTA 104%", textColor = { 1, 0.85, 0.35 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.33, 0.05, 0.04 }, layer = "glow", text = "THE MANDATE THANKS YOU FOR YOUR CONTRIBUTION", textColor = { 1, 0.85, 0.35 }, collide = false },
	},
}
