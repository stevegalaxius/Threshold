-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_casino", name = "Ad: Casino",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.12, 0.05, 0.18 }, layer = "glow", collide = false },
		{ name = "chip", shape = { -178, 0, -185, 35, -205, 65, -235, 85, -270, 92, -305, 85, -335, 65, -355, 35, -362, 0, -355, -35, -335, -65, -305, -85, -270, -92, -235, -85, -205, -65, -185, -35 }, color = { 0.85, 0.2, 0.3 }, layer = "detail", collide = false },
		{ name = "chip middle", shape = { -206, 0, -211, 24, -225, 45, -246, 59, -270, 64, -294, 59, -315, 45, -329, 24, -334, 0, -329, -24, -315, -45, -294, -59, -270, -64, -246, -59, -225, -45, -211, -24 }, color = { 0.95, 0.92, 0.85 }, layer = "detail", collide = false },
		{ name = "diamond", shape = { -270, -46, -238, 0, -270, 46, -302, 0 }, color = { 0.85, 0.2, 0.3 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.2, 0.08, 0.3 }, layer = "glow", text = "EVERYBODY WINS", textColor = { 1, 0.8, 0.35 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.12, 0.05, 0.18 }, layer = "glow", text = "CREDIT AVAILABLE AT THE DOOR", textColor = { 1, 0.8, 0.35 }, collide = false },
	},
}
