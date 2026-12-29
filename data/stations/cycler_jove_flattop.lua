-- The Accord's cycler: one spine, bays cut in along both sides, and stretches plated
-- over solid wherever a member yard liked, no two alike. The hangar is the bow.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_jove_flattop", name = "Accord flat-top",
	role = "shipyard",
	color = { 0.66, 0.65, 0.56 },
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
	},
	hangar = { h = 46, w = 28 },
	berths = {
		{ heading = 270, size = 200, x = -1170, y = -205 },
		{ heading = 270, size = 200, x = -858, y = -205 },
		{ heading = 270, size = 200, x = -546, y = -205 },
		{ heading = 270, size = 200, x = 220, y = -205 },
		{ heading = 270, size = 200, x = 532, y = -205 },
		{ heading = 270, size = 200, x = 844, y = -205 },
		{ heading = 270, size = 200, x = 1156, y = -205 },
		{ heading = 270, size = 200, x = 1468, y = -205 },
		{ heading = 90, size = 200, x = -1830, y = 435 },
		{ heading = 90, size = 200, x = -1518, y = 435 },
		{ heading = 90, size = 200, x = -960, y = 435 },
		{ heading = 90, size = 200, x = -648, y = 435 },
		{ heading = 90, size = 200, x = -336, y = 435 },
		{ heading = 90, size = 200, x = -24, y = 435 },
		{ heading = 90, size = 200, x = 288, y = 435 },
		{ heading = 90, size = 200, x = 1240, y = 435 },
		{ heading = 90, size = 200, x = 1552, y = 435 },
		{ heading = 90, size = 200, x = 1864, y = 435 },
	},
	parts = {
		{ name = "spine", shape = { -2100, 0, 2270, 0, 2270, 230, -2100, 230 }, shade = 0.78, color = { 0.62, 0.63, 0.58 } },
		{ name = "spine plate 1", shape = { -2036, 24, -1204, 24, -1180, 48, -1180, 182, -1204, 206, -2036, 206, -2060, 182, -2060, 48 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1990, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1878, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1766, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1654, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1542, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1430, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -1318, y = 52 },
		} },
		{ name = "spine plate 2", shape = { -1126, 24, -584, 24, -560, 48, -560, 182, -584, 206, -1126, 206, -1150, 182, -1150, 48 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = -1080, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = -968, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = -856, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = -744, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = -632, y = 52 },
		} },
		{ name = "spine plate 3", shape = { -506, 24, 396, 24, 420, 48, 420, 182, 396, 206, -506, 206, -530, 182, -530, 48 }, shade = 0.95, color = { 0.74, 0.62, 0.36 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -460, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -348, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -236, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -124, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = -12, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 100, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 212, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 324, y = 52 },
		} },
		{ name = "spine plate 4", shape = { 474, 24, 1106, 24, 1130, 48, 1130, 182, 1106, 206, 474, 206, 450, 182, 450, 48 }, shade = 0.95, color = { 0.46, 0.56, 0.64 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = 520, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = 632, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = 744, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = 856, y = 52 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 11, x = 968, y = 52 },
		} },
		{ name = "spine plate 5", shape = { 1184, 24, 2036, 24, 2060, 48, 2060, 182, 2036, 206, 1184, 206, 1160, 182, 1160, 48 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1230, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1342, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1454, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1566, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1678, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1790, y = 52 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 11, x = 1902, y = 52 },
		} },
		{ name = "solid n1", shape = { -1830, 0, -1830, -610, -1560, -610, -1330, -390, -1330, 0 }, shade = 0.92, color = { 0.72, 0.44, 0.33 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1700, y = -575 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1390, y = -360 },
		} },
		{ name = "rack n1 floor", shape = { -1330, -390, -386, -390, -386, 0, -1330, 0 }, shade = 0.55, color = { 0.2, 0.21, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n1 tooth 1", shape = { -1330, 0, -1292, 0, -1292, -364, -1303.4, -390, -1318.6, -390, -1330, -364 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1311, y = -356 },
		} },
		{ name = "rack n1 sill 1", shape = { -1292, -9, -1048, -9, -1048, 9, -1292, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n1 line 1", shape = { -1175, -370, -1165, -370, -1165, -30, -1175, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1270, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1070, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1270, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1070, y = -40 },
		} },
		{ name = "rack n1 tooth 2", shape = { -1048, 0, -980, 0, -980, -364, -1000, -390, -1028, -390, -1048, -364 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1014, y = -356 },
		} },
		{ name = "rack n1 sill 2", shape = { -980, -9, -736, -9, -736, 9, -980, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n1 line 2", shape = { -863, -370, -853, -370, -853, -30, -863, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -958, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -758, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -958, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -758, y = -40 },
		} },
		{ name = "rack n1 tooth 3", shape = { -736, 0, -668, 0, -668, -364, -688, -390, -716, -390, -736, -364 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = -702, y = -356 },
		} },
		{ name = "rack n1 sill 3", shape = { -668, -9, -424, -9, -424, 9, -668, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n1 line 3", shape = { -551, -370, -541, -370, -541, -30, -551, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -646, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -446, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -646, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -446, y = -40 },
		} },
		{ name = "rack n1 tooth 4", shape = { -424, 0, -386, 0, -386, -364, -397.4, -390, -412.6, -390, -424, -364 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -405, y = -356 },
		} },
		{ name = "solid n2", shape = { -386, 0, -386, -430, -350, -466, 24, -466, 60, -430, 60, 0 }, shade = 0.92, color = { 0.74, 0.62, 0.36 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -270, y = -432 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -60, y = -432 },
		} },
		{ name = "rack n2 floor", shape = { 60, -390, 1628, -390, 1628, 0, 60, 0 }, shade = 0.55, color = { 0.2, 0.21, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 tooth 1", shape = { 60, 0, 98, 0, 98, -364, 86.6, -390, 71.4, -390, 60, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 79, y = -356 },
		} },
		{ name = "rack n2 sill 1", shape = { 98, -9, 342, -9, 342, 9, 98, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 line 1", shape = { 215, -370, 225, -370, 225, -30, 215, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 120, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 320, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 120, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 320, y = -40 },
		} },
		{ name = "rack n2 tooth 2", shape = { 342, 0, 410, 0, 410, -364, 390, -390, 362, -390, 342, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 376, y = -356 },
		} },
		{ name = "rack n2 sill 2", shape = { 410, -9, 654, -9, 654, 9, 410, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 line 2", shape = { 527, -370, 537, -370, 537, -30, 527, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 432, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 632, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 432, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 632, y = -40 },
		} },
		{ name = "rack n2 tooth 3", shape = { 654, 0, 722, 0, 722, -364, 702, -390, 674, -390, 654, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 688, y = -356 },
		} },
		{ name = "rack n2 sill 3", shape = { 722, -9, 966, -9, 966, 9, 722, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 line 3", shape = { 839, -370, 849, -370, 849, -30, 839, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 744, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 944, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 744, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 944, y = -40 },
		} },
		{ name = "rack n2 tooth 4", shape = { 966, 0, 1034, 0, 1034, -364, 1014, -390, 986, -390, 966, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 1000, y = -356 },
		} },
		{ name = "rack n2 sill 4", shape = { 1034, -9, 1278, -9, 1278, 9, 1034, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 line 4", shape = { 1151, -370, 1161, -370, 1161, -30, 1151, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1056, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1256, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1056, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1256, y = -40 },
		} },
		{ name = "rack n2 tooth 5", shape = { 1278, 0, 1346, 0, 1346, -364, 1326, -390, 1298, -390, 1278, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 1312, y = -356 },
		} },
		{ name = "rack n2 sill 5", shape = { 1346, -9, 1590, -9, 1590, 9, 1346, 9 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack n2 line 5", shape = { 1463, -370, 1473, -370, 1473, -30, 1463, -30 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1368, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1568, y = -360 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1368, y = -40 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1568, y = -40 },
		} },
		{ name = "rack n2 tooth 6", shape = { 1590, 0, 1628, 0, 1628, -364, 1616.6, -390, 1601.4, -390, 1590, -364 }, shade = 0.95, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1609, y = -356 },
		} },
		{ name = "solid n3", shape = { 1628, 0, 1628, -390, 1900, -390, 2030, -260, 2030, 0 }, shade = 0.92, color = { 0.5, 0.6, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 1760, y = -356 },
		} },
		{ name = "rack s1 floor", shape = { -1990, 230, -1358, 230, -1358, 620, -1990, 620 }, shade = 0.55, color = { 0.2, 0.21, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s1 tooth 1", shape = { -1990, 230, -1952, 230, -1952, 594, -1963.4, 620, -1978.6, 620, -1990, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1971, y = 586 },
		} },
		{ name = "rack s1 sill 1", shape = { -1952, 221, -1708, 221, -1708, 239, -1952, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s1 line 1", shape = { -1835, 260, -1825, 260, -1825, 600, -1835, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1930, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1730, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1930, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1730, y = 270 },
		} },
		{ name = "rack s1 tooth 2", shape = { -1708, 230, -1640, 230, -1640, 594, -1660, 620, -1688, 620, -1708, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1674, y = 586 },
		} },
		{ name = "rack s1 sill 2", shape = { -1640, 221, -1396, 221, -1396, 239, -1640, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s1 line 2", shape = { -1523, 260, -1513, 260, -1513, 600, -1523, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1618, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1418, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1618, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1418, y = 270 },
		} },
		{ name = "rack s1 tooth 3", shape = { -1396, 230, -1358, 230, -1358, 594, -1369.4, 620, -1384.6, 620, -1396, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = -1377, y = 586 },
		} },
		{ name = "solid s1", shape = { -1358, 230, -1120, 230, -1120, 620, -1146, 646, -1332, 646, -1358, 620 }, shade = 0.92, color = { 0.46, 0.56, 0.64 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = -1239, y = 612 },
		} },
		{ name = "rack s2 floor", shape = { -1120, 230, 448, 230, 448, 620, -1120, 620 }, shade = 0.55, color = { 0.2, 0.21, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 tooth 1", shape = { -1120, 230, -1082, 230, -1082, 594, -1093.4, 620, -1108.6, 620, -1120, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -1101, y = 586 },
		} },
		{ name = "rack s2 sill 1", shape = { -1082, 221, -838, 221, -838, 239, -1082, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 line 1", shape = { -965, 260, -955, 260, -955, 600, -965, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1060, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -860, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -1060, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -860, y = 270 },
		} },
		{ name = "rack s2 tooth 2", shape = { -838, 230, -770, 230, -770, 594, -790, 620, -818, 620, -838, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -804, y = 586 },
		} },
		{ name = "rack s2 sill 2", shape = { -770, 221, -526, 221, -526, 239, -770, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 line 2", shape = { -653, 260, -643, 260, -643, 600, -653, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -748, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -548, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -748, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -548, y = 270 },
		} },
		{ name = "rack s2 tooth 3", shape = { -526, 230, -458, 230, -458, 594, -478, 620, -506, 620, -526, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = -492, y = 586 },
		} },
		{ name = "rack s2 sill 3", shape = { -458, 221, -214, 221, -214, 239, -458, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 line 3", shape = { -341, 260, -331, 260, -331, 600, -341, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -436, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -236, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -436, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -236, y = 270 },
		} },
		{ name = "rack s2 tooth 4", shape = { -214, 230, -146, 230, -146, 594, -166, 620, -194, 620, -214, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = -180, y = 586 },
		} },
		{ name = "rack s2 sill 4", shape = { -146, 221, 98, 221, 98, 239, -146, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 line 4", shape = { -29, 260, -19, 260, -19, 600, -29, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -124, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 76, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = -124, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 76, y = 270 },
		} },
		{ name = "rack s2 tooth 5", shape = { 98, 230, 166, 230, 166, 594, 146, 620, 118, 620, 98, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 132, y = 586 },
		} },
		{ name = "rack s2 sill 5", shape = { 166, 221, 410, 221, 410, 239, 166, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s2 line 5", shape = { 283, 260, 293, 260, 293, 600, 283, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 188, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 388, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 188, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 388, y = 270 },
		} },
		{ name = "rack s2 tooth 6", shape = { 410, 230, 448, 230, 448, 594, 436.6, 620, 421.4, 620, 410, 594 }, shade = 0.95, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 429, y = 586 },
		} },
		{ name = "solid s2", shape = { 448, 230, 1080, 230, 1080, 650, 970, 760, 520, 760, 448, 688 }, shade = 0.92, color = { 0.62, 0.63, 0.58 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 600, y = 724 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 860, y = 724 },
		} },
		{ name = "rack s3 floor", shape = { 1080, 230, 2024, 230, 2024, 620, 1080, 620 }, shade = 0.55, color = { 0.2, 0.21, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s3 tooth 1", shape = { 1080, 230, 1118, 230, 1118, 594, 1106.6, 620, 1091.4, 620, 1080, 594 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 1099, y = 586 },
		} },
		{ name = "rack s3 sill 1", shape = { 1118, 221, 1362, 221, 1362, 239, 1118, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s3 line 1", shape = { 1235, 260, 1245, 260, 1245, 600, 1235, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1140, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1340, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1140, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1340, y = 270 },
		} },
		{ name = "rack s3 tooth 2", shape = { 1362, 230, 1430, 230, 1430, 594, 1410, 620, 1382, 620, 1362, 594 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 1396, y = 586 },
		} },
		{ name = "rack s3 sill 2", shape = { 1430, 221, 1674, 221, 1674, 239, 1430, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s3 line 2", shape = { 1547, 260, 1557, 260, 1557, 600, 1547, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1452, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1652, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1452, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1652, y = 270 },
		} },
		{ name = "rack s3 tooth 3", shape = { 1674, 230, 1742, 230, 1742, 594, 1722, 620, 1694, 620, 1674, 594 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1708, y = 586 },
		} },
		{ name = "rack s3 sill 3", shape = { 1742, 221, 1986, 221, 1986, 239, 1742, 239 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "rack s3 line 3", shape = { 1859, 260, 1869, 260, 1869, 600, 1859, 600 }, shade = 0.7, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false, lights = {
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1764, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1964, y = 590 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1764, y = 270 },
			{ color = { 0.95, 0.7, 0.22 }, kind = "window", size = 10, x = 1964, y = 270 },
		} },
		{ name = "rack s3 tooth 4", shape = { 1986, 230, 2024, 230, 2024, 594, 2012.6, 620, 1997.4, 620, 1986, 594 }, shade = 0.95, color = { 0.52, 0.54, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 13, x = 2005, y = 586 },
		} },
		{ name = "bridge", shape = { 1530, 14, 1870, 14, 1910, 54, 1910, 110, 1870, 150, 1530, 150, 1490, 110, 1490, 54 }, shade = 1.05, color = { 0.56, 0.66, 0.76 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1540, y = 44 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1602, y = 44 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1664, y = 44 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1726, y = 44 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1788, y = 44 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 13, x = 1850, y = 44 },
		} },
		{ name = "hangar walls", shape = { 2106, -80, 2944, -80, 2970, -54, 2970, 474, 2944, 500, 2106, 500, 2080, 474, 2080, -54 }, shade = 0.95, color = { 0.74, 0.62, 0.36 } },
		{ name = "hangar roof", shape = { 2130, -30, 2940, -30, 2940, 450, 2130, 450 }, color = { 0.17, 0.18, 0.2 }, layer = "detail", collide = false },
		{ name = "hangar rib 0", shape = { 2128, -30, 2152, -30, 2152, 450, 2128, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2140, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2140, y = -6 },
		} },
		{ name = "hangar rib 1", shape = { 2284, -30, 2308, -30, 2308, 450, 2284, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2296, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2296, y = -6 },
		} },
		{ name = "hangar rib 2", shape = { 2440, -30, 2464, -30, 2464, 450, 2440, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2452, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2452, y = -6 },
		} },
		{ name = "hangar rib 3", shape = { 2596, -30, 2620, -30, 2620, 450, 2596, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2608, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2608, y = -6 },
		} },
		{ name = "hangar rib 4", shape = { 2752, -30, 2776, -30, 2776, 450, 2752, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2764, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2764, y = -6 },
		} },
		{ name = "hangar rib 5", shape = { 2908, -30, 2932, -30, 2932, 450, 2908, 450 }, color = { 0.56, 0.5, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2920, y = 426 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2920, y = -6 },
		} },
		{ name = "hangar centre line", shape = { 2170, 204, 2910, 204, 2910, 216, 2170, 216 }, color = { 0.95, 0.7, 0.22 }, layer = "detail", collide = false },
		{ name = "hangar door", shape = { 2944, 30, 3106, 30, 3120, 44, 3120, 376, 3106, 390, 2944, 390, 2930, 376, 2930, 44 }, shade = 0.8, color = { 0.74, 0.62, 0.36 }, dock = true, dockHeading = 0, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 12, x = 3106, y = 48 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 12, x = 3106, y = 372 },
		} },
		{ name = "braking pod a", shape = { 2010, -230, 2160, -230, 2160, -90, 2010, -90 }, color = { 0.72, 0.44, 0.33 }, lights = {
			{ kind = "nav", size = 24, x = 2050, y = -216 },
		} },
		{ name = "braking bell a", shape = { 2260, -202, 2160, -180, 2160, -140, 2260, -118 }, color = { 0.46, 0.48, 0.52 }, role = "retro" },
		{ name = "braking pod b", shape = { 2330, 490, 2470, 490, 2470, 600, 2330, 600 }, color = { 0.46, 0.56, 0.64 }, lights = {
			{ kind = "nav", size = 24, x = 2370, y = 590 },
		} },
		{ name = "braking bell b", shape = { 2570, 503, 2470, 525, 2470, 565, 2570, 587 }, color = { 0.46, 0.48, 0.52 }, role = "retro" },
		{ name = "long engine room", shape = { -2340, 30, -2070, 30, -1990, 110, -1990, 580, -2070, 660, -2340, 660, -2420, 580, -2420, 110 }, shade = 0.88, color = { 0.74, 0.62, 0.36 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -2340, y = 90 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -2275, y = 90 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -2210, y = 90 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -2145, y = 90 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -2080, y = 90 },
		} },
		{ name = "short engine room", shape = { -2020, -690, -1880, -690, -1810, -620, -1810, -80, -1880, -10, -2020, -10, -2090, -80, -2090, -620 }, shade = 0.88, color = { 0.72, 0.44, 0.33 }, lights = {
			{ kind = "nav", size = 24, x = -1950, y = -672 },
		} },
		{ name = "big bell collar", shape = { -2544.8, 130, -2390, 130, -2390, 370, -2544.8, 370 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "big bell", shape = { -2830, 50, -2690.5, 90, -2520, 160, -2520, 340, -2690.5, 410, -2830, 450 }, color = { 0.46, 0.48, 0.52 }, role = "engine" },
		{ name = "patched bell collar", shape = { -2515.2, 485, -2370, 485, -2370, 605, -2515.2, 605 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "patched bell", shape = { -2690, 445, -2604.5, 465, -2500, 500, -2500, 590, -2604.5, 625, -2690, 645 }, color = { 0.62, 0.54, 0.4 }, role = "engine" },
		{ name = "short bell a collar", shape = { -2186, -273, -2040, -273, -2040, -147, -2186, -147 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "short bell a", shape = { -2370, -315, -2280, -294, -2170, -257.3, -2170, -162.8, -2280, -126, -2370, -105 }, color = { 0.46, 0.48, 0.52 }, role = "engine" },
		{ name = "short bell b collar", shape = { -2186, -563, -2040, -563, -2040, -437, -2186, -437 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "short bell b", shape = { -2370, -605, -2280, -584, -2170, -547.3, -2170, -452.8, -2280, -416, -2370, -395 }, color = { 0.46, 0.48, 0.52 }, role = "engine" },
	},
}
