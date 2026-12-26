-- The Accord's flat-top: a freight deck with another member's hull welded to its port
-- side. Twelve berths along the straight edge, the rest wherever there was room.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_jove_flattop", name = "Accord flat-top",
	role = "shipyard",
	color = { 0.62, 0.62, 0.58 },
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
		hab = { over = true, spin = 0.06, x = 420, y = 230 },
	},
	hangar = { h = 46, w = 26 },
	berths = {
		{ heading = 90, size = 200, x = -1560, y = 975 },
		{ heading = 90, size = 200, x = -1225, y = 975 },
		{ heading = 90, size = 200, x = -890, y = 975 },
		{ heading = 90, size = 200, x = -555, y = 975 },
		{ heading = 90, size = 200, x = -220, y = 975 },
		{ heading = 90, size = 200, x = 115, y = 975 },
		{ heading = 90, size = 200, x = 450, y = 975 },
		{ heading = 90, size = 200, x = 785, y = 975 },
		{ heading = 90, size = 200, x = 1120, y = 975 },
		{ heading = 90, size = 200, x = 1455, y = 975 },
		{ heading = 90, size = 200, x = 1790, y = 975 },
		{ heading = 90, size = 200, x = 2125, y = 975 },
		{ heading = 270, size = 200, x = -1470, y = -1175 },
		{ heading = 270, size = 200, x = -1135, y = -1175 },
		{ heading = 270, size = 200, x = -800, y = -1175 },
		{ heading = 270, size = 200, x = -465, y = -1175 },
		{ heading = 270, size = 200, x = -130, y = -1175 },
		{ heading = 270, size = 200, x = 205, y = -1175 },
		{ heading = 270, size = 200, x = 960, y = -475 },
		{ heading = 270, size = 200, x = 1272, y = -475 },
		{ heading = 270, size = 200, x = 1584, y = -475 },
		{ heading = 270, size = 200, x = 1896, y = -475 },
		{ heading = 270, size = 200, x = 2208, y = -475 },
		{ heading = 0, size = 200, x = 2615, y = 30 },
	},
	parts = {
		{ name = "freight deck", shape = { -1700, -260, 2260, -260, 2400, -120, 2400, 700, 2330, 760, -1760, 760, -1760, -200 }, shade = 0.72 },
		{ name = "member hull", shape = { -1640, -960, 420, -960, 640, -760, 640, -230, -1640, -230 }, shade = 0.85, color = { 0.56, 0.44, 0.37 } },
		{ name = "slip s0 arm 1", shape = { -1412, 730, -1418, 870, -1432, 888, -1446, 870, -1452, 730 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -1432, y = 872 },
		} },
		{ name = "slip s0 arm 2", shape = { -1668, 730, -1674, 870, -1688, 888, -1702, 870, -1708, 730 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -1688, y = 872 },
		} },
		{ name = "slip s0 pad", shape = { -1482, 658, -1482, 720, -1500, 738, -1620, 738, -1638, 720, -1638, 658, -1620, 640, -1500, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = -1610, y = 720 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = -1510, y = 720 },
		} },
		{ name = "slip s1 arm 1", shape = { -1077, 730, -1083, 870, -1097, 888, -1111, 870, -1117, 730 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1097, y = 872 },
		} },
		{ name = "slip s1 arm 2", shape = { -1333, 730, -1339, 870, -1353, 888, -1367, 870, -1373, 730 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1353, y = 872 },
		} },
		{ name = "slip s1 pad", shape = { -1147, 658, -1147, 720, -1165, 738, -1285, 738, -1303, 720, -1303, 658, -1285, 640, -1165, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1275, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1175, y = 720 },
		} },
		{ name = "slip s2 arm 1", shape = { -742, 730, -748, 870, -762, 888, -776, 870, -782, 730 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -762, y = 872 },
		} },
		{ name = "slip s2 arm 2", shape = { -998, 730, -1004, 870, -1018, 888, -1032, 870, -1038, 730 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1018, y = 872 },
		} },
		{ name = "slip s2 pad", shape = { -812, 658, -812, 720, -830, 738, -950, 738, -968, 720, -968, 658, -950, 640, -830, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -940, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -840, y = 720 },
		} },
		{ name = "slip s3 arm 1", shape = { -407, 730, -413, 870, -427, 888, -441, 870, -447, 730 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -427, y = 872 },
		} },
		{ name = "slip s3 arm 2", shape = { -663, 730, -669, 870, -683, 888, -697, 870, -703, 730 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -683, y = 872 },
		} },
		{ name = "slip s3 pad", shape = { -477, 658, -477, 720, -495, 738, -615, 738, -633, 720, -633, 658, -615, 640, -495, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = -605, y = 720 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = -505, y = 720 },
		} },
		{ name = "slip s4 arm 1", shape = { -72, 730, -78, 870, -92, 888, -106, 870, -112, 730 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -92, y = 872 },
		} },
		{ name = "slip s4 arm 2", shape = { -328, 730, -334, 870, -348, 888, -362, 870, -368, 730 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -348, y = 872 },
		} },
		{ name = "slip s4 pad", shape = { -142, 658, -142, 720, -160, 738, -280, 738, -298, 720, -298, 658, -280, 640, -160, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -270, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -170, y = 720 },
		} },
		{ name = "slip s5 arm 1", shape = { 263, 730, 257, 870, 243, 888, 229, 870, 223, 730 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 243, y = 872 },
		} },
		{ name = "slip s5 arm 2", shape = { 7, 730, 1, 870, -13, 888, -27, 870, -33, 730 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -13, y = 872 },
		} },
		{ name = "slip s5 pad", shape = { 193, 658, 193, 720, 175, 738, 55, 738, 37, 720, 37, 658, 55, 640, 175, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 65, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 165, y = 720 },
		} },
		{ name = "slip s6 arm 1", shape = { 598, 730, 592, 870, 578, 888, 564, 870, 558, 730 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 578, y = 872 },
		} },
		{ name = "slip s6 arm 2", shape = { 342, 730, 336, 870, 322, 888, 308, 870, 302, 730 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 322, y = 872 },
		} },
		{ name = "slip s6 pad", shape = { 528, 658, 528, 720, 510, 738, 390, 738, 372, 720, 372, 658, 390, 640, 510, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 400, y = 720 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 500, y = 720 },
		} },
		{ name = "slip s7 arm 1", shape = { 933, 730, 927, 870, 913, 888, 899, 870, 893, 730 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 913, y = 872 },
		} },
		{ name = "slip s7 arm 2", shape = { 677, 730, 671, 870, 657, 888, 643, 870, 637, 730 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 657, y = 872 },
		} },
		{ name = "slip s7 pad", shape = { 863, 658, 863, 720, 845, 738, 725, 738, 707, 720, 707, 658, 725, 640, 845, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 735, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 835, y = 720 },
		} },
		{ name = "slip s8 arm 1", shape = { 1268, 730, 1262, 870, 1248, 888, 1234, 870, 1228, 730 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1248, y = 872 },
		} },
		{ name = "slip s8 arm 2", shape = { 1012, 730, 1006, 870, 992, 888, 978, 870, 972, 730 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 992, y = 872 },
		} },
		{ name = "slip s8 pad", shape = { 1198, 658, 1198, 720, 1180, 738, 1060, 738, 1042, 720, 1042, 658, 1060, 640, 1180, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 1070, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 1170, y = 720 },
		} },
		{ name = "slip s9 arm 1", shape = { 1603, 730, 1597, 870, 1583, 888, 1569, 870, 1563, 730 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1583, y = 872 },
		} },
		{ name = "slip s9 arm 2", shape = { 1347, 730, 1341, 870, 1327, 888, 1313, 870, 1307, 730 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1327, y = 872 },
		} },
		{ name = "slip s9 pad", shape = { 1533, 658, 1533, 720, 1515, 738, 1395, 738, 1377, 720, 1377, 658, 1395, 640, 1515, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1405, y = 720 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1505, y = 720 },
		} },
		{ name = "slip s10 arm 1", shape = { 1938, 730, 1932, 870, 1918, 888, 1904, 870, 1898, 730 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1918, y = 872 },
		} },
		{ name = "slip s10 arm 2", shape = { 1682, 730, 1676, 870, 1662, 888, 1648, 870, 1642, 730 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1662, y = 872 },
		} },
		{ name = "slip s10 pad", shape = { 1868, 658, 1868, 720, 1850, 738, 1730, 738, 1712, 720, 1712, 658, 1730, 640, 1850, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 1740, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 1840, y = 720 },
		} },
		{ name = "slip s11 arm 1", shape = { 2273, 730, 2267, 870, 2253, 888, 2239, 870, 2233, 730 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2253, y = 872 },
		} },
		{ name = "slip s11 arm 2", shape = { 2017, 730, 2011, 870, 1997, 888, 1983, 870, 1977, 730 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1997, y = 872 },
		} },
		{ name = "slip s11 pad", shape = { 2203, 658, 2203, 720, 2185, 738, 2065, 738, 2047, 720, 2047, 658, 2065, 640, 2185, 640 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 2075, y = 720 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 2175, y = 720 },
		} },
		{ name = "slip p0 arm 1", shape = { -1618, -930, -1612, -1070, -1598, -1088, -1584, -1070, -1578, -930 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1598, y = -1072 },
		} },
		{ name = "slip p0 arm 2", shape = { -1362, -930, -1356, -1070, -1342, -1088, -1328, -1070, -1322, -930 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1342, y = -1072 },
		} },
		{ name = "slip p0 pad", shape = { -1548, -858, -1548, -920, -1530, -938, -1410, -938, -1392, -920, -1392, -858, -1410, -840, -1530, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1420, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1520, y = -920 },
		} },
		{ name = "slip p1 arm 1", shape = { -1283, -930, -1277, -1070, -1263, -1088, -1249, -1070, -1243, -930 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1263, y = -1072 },
		} },
		{ name = "slip p1 arm 2", shape = { -1027, -930, -1021, -1070, -1007, -1088, -993, -1070, -987, -930 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1007, y = -1072 },
		} },
		{ name = "slip p1 pad", shape = { -1213, -858, -1213, -920, -1195, -938, -1075, -938, -1057, -920, -1057, -858, -1075, -840, -1195, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1085, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -1185, y = -920 },
		} },
		{ name = "slip p2 arm 1", shape = { -948, -930, -942, -1070, -928, -1088, -914, -1070, -908, -930 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -928, y = -1072 },
		} },
		{ name = "slip p2 arm 2", shape = { -692, -930, -686, -1070, -672, -1088, -658, -1070, -652, -930 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -672, y = -1072 },
		} },
		{ name = "slip p2 pad", shape = { -878, -858, -878, -920, -860, -938, -740, -938, -722, -920, -722, -858, -740, -840, -860, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -750, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -850, y = -920 },
		} },
		{ name = "slip p3 arm 1", shape = { -613, -930, -607, -1070, -593, -1088, -579, -1070, -573, -930 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -593, y = -1072 },
		} },
		{ name = "slip p3 arm 2", shape = { -357, -930, -351, -1070, -337, -1088, -323, -1070, -317, -930 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -337, y = -1072 },
		} },
		{ name = "slip p3 pad", shape = { -543, -858, -543, -920, -525, -938, -405, -938, -387, -920, -387, -858, -405, -840, -525, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -415, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -515, y = -920 },
		} },
		{ name = "slip p4 arm 1", shape = { -278, -930, -272, -1070, -258, -1088, -244, -1070, -238, -930 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -258, y = -1072 },
		} },
		{ name = "slip p4 arm 2", shape = { -22, -930, -16, -1070, -2, -1088, 12, -1070, 18, -930 }, shade = 0.8, color = { 0.5, 0.55, 0.46 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -2, y = -1072 },
		} },
		{ name = "slip p4 pad", shape = { -208, -858, -208, -920, -190, -938, -70, -938, -52, -920, -52, -858, -70, -840, -190, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -80, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = -180, y = -920 },
		} },
		{ name = "slip p5 arm 1", shape = { 57, -930, 63, -1070, 77, -1088, 91, -1070, 97, -930 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 77, y = -1072 },
		} },
		{ name = "slip p5 arm 2", shape = { 313, -930, 319, -1070, 333, -1088, 347, -1070, 353, -930 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 333, y = -1072 },
		} },
		{ name = "slip p5 pad", shape = { 127, -858, 127, -920, 145, -938, 265, -938, 283, -920, 283, -858, 265, -840, 145, -840 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 255, y = -920 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 155, y = -920 },
		} },
		{ name = "slip q0 arm 1", shape = { 812, -230, 818, -370, 832, -388, 846, -370, 852, -230 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 832, y = -372 },
		} },
		{ name = "slip q0 arm 2", shape = { 1068, -230, 1074, -370, 1088, -388, 1102, -370, 1108, -230 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1088, y = -372 },
		} },
		{ name = "slip q0 pad", shape = { 882, -158, 882, -220, 900, -238, 1020, -238, 1038, -220, 1038, -158, 1020, -140, 900, -140 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1010, y = -220 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 910, y = -220 },
		} },
		{ name = "slip q1 arm 1", shape = { 1124, -230, 1130, -370, 1144, -388, 1158, -370, 1164, -230 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1144, y = -372 },
		} },
		{ name = "slip q1 arm 2", shape = { 1380, -230, 1386, -370, 1400, -388, 1414, -370, 1420, -230 }, shade = 0.8, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1400, y = -372 },
		} },
		{ name = "slip q1 pad", shape = { 1194, -158, 1194, -220, 1212, -238, 1332, -238, 1350, -220, 1350, -158, 1332, -140, 1212, -140 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1322, y = -220 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1222, y = -220 },
		} },
		{ name = "slip q2 arm 1", shape = { 1436, -230, 1442, -370, 1456, -388, 1470, -370, 1476, -230 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1456, y = -372 },
		} },
		{ name = "slip q2 arm 2", shape = { 1692, -230, 1698, -370, 1712, -388, 1726, -370, 1732, -230 }, shade = 0.8, color = { 0.6, 0.59, 0.54 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1712, y = -372 },
		} },
		{ name = "slip q2 pad", shape = { 1506, -158, 1506, -220, 1524, -238, 1644, -238, 1662, -220, 1662, -158, 1644, -140, 1524, -140 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1634, y = -220 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1534, y = -220 },
		} },
		{ name = "slip q3 arm 1", shape = { 1748, -230, 1754, -370, 1768, -388, 1782, -370, 1788, -230 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1768, y = -372 },
		} },
		{ name = "slip q3 arm 2", shape = { 2004, -230, 2010, -370, 2024, -388, 2038, -370, 2044, -230 }, shade = 0.8, color = { 0.4, 0.45, 0.52 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 2024, y = -372 },
		} },
		{ name = "slip q3 pad", shape = { 1818, -158, 1818, -220, 1836, -238, 1956, -238, 1974, -220, 1974, -158, 1956, -140, 1836, -140 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1946, y = -220 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 1846, y = -220 },
		} },
		{ name = "slip q4 arm 1", shape = { 2060, -230, 2066, -370, 2080, -388, 2094, -370, 2100, -230 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 2080, y = -372 },
		} },
		{ name = "slip q4 arm 2", shape = { 2316, -230, 2322, -370, 2336, -388, 2350, -370, 2356, -230 }, shade = 0.8, color = { 0.56, 0.44, 0.37 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 2336, y = -372 },
		} },
		{ name = "slip q4 pad", shape = { 2130, -158, 2130, -220, 2148, -238, 2268, -238, 2286, -220, 2286, -158, 2268, -140, 2148, -140 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 2258, y = -220 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 7, x = 2158, y = -220 },
		} },
		{ name = "slip bow arm 1", shape = { 2370, -118, 2510, -112, 2528, -98, 2510, -84, 2370, -78 }, shade = 0.8, color = { 0.85, 0.62, 0.2 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2512, y = -98 },
		} },
		{ name = "slip bow arm 2", shape = { 2370, 138, 2510, 144, 2528, 158, 2510, 172, 2370, 178 }, shade = 0.8, color = { 0.85, 0.62, 0.2 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2512, y = 158 },
		} },
		{ name = "slip bow pad", shape = { 2298, -48, 2360, -48, 2378, -30, 2378, 90, 2360, 108, 2298, 108, 2280, 90, 2280, -30 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 2360, y = 80 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7, x = 2360, y = -20 },
		} },
		{ name = "deck plate 1", shape = { -1676, -190, -1472, -190, -1458, -176, -1458, 24, -1472, 38, -1676, 38, -1690, 24, -1690, -176 }, shade = 0.89, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck plate 2", shape = { -1676, 110, -1446, 110, -1432, 124, -1432, 342, -1446, 356, -1676, 356, -1690, 342, -1690, 124 }, shade = 0.79, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1630, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1580, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1530, y = 160 },
		} },
		{ name = "deck plate 3", shape = { -1676, 410, -1420, 410, -1406, 424, -1406, 660, -1420, 674, -1676, 674, -1690, 660, -1690, 424 }, shade = 0.94, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck plate 4", shape = { -1376, -176, -1172, -176, -1158, -162, -1158, 92, -1172, 106, -1376, 106, -1390, 92, -1390, -162 }, shade = 0.84, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -1330, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1280, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1230, y = -126 },
		} },
		{ name = "deck plate 5", shape = { -1376, 124, -1146, 124, -1132, 138, -1132, 338, -1146, 352, -1376, 352, -1390, 338, -1390, 138 }, shade = 0.74, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false },
		{ name = "deck plate 6", shape = { -1376, 424, -1120, 424, -1106, 438, -1106, 656, -1120, 670, -1376, 670, -1390, 656, -1390, 438 }, shade = 0.89, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1330, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1280, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -1230, y = 474 },
		} },
		{ name = "deck plate 7", shape = { -1076, -190, -872, -190, -858, -176, -858, 60, -872, 74, -1076, 74, -1090, 60, -1090, -176 }, shade = 0.79, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck plate 8", shape = { -1076, 110, -846, 110, -832, 124, -832, 378, -846, 392, -1076, 392, -1090, 378, -1090, 124 }, shade = 0.94, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -1030, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -980, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -930, y = 160 },
		} },
		{ name = "deck plate 9", shape = { -1076, 410, -820, 410, -806, 424, -806, 624, -820, 638, -1076, 638, -1090, 624, -1090, 424 }, shade = 0.84, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck plate 10", shape = { -776, -176, -572, -176, -558, -162, -558, 56, -572, 70, -776, 70, -790, 56, -790, -162 }, shade = 0.74, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -730, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -680, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -630, y = -126 },
		} },
		{ name = "deck plate 11", shape = { -776, 124, -546, 124, -532, 138, -532, 374, -546, 388, -776, 388, -790, 374, -790, 138 }, shade = 0.89, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false },
		{ name = "deck plate 12", shape = { -776, 424, -520, 424, -506, 438, -506, 692, -520, 706, -776, 706, -790, 692, -790, 438 }, shade = 0.79, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -730, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -680, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -630, y = 474 },
		} },
		{ name = "deck plate 13", shape = { -476, -190, -272, -190, -258, -176, -258, 24, -272, 38, -476, 38, -490, 24, -490, -176 }, shade = 0.94, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck plate 14", shape = { -476, 110, -246, 110, -232, 124, -232, 342, -246, 356, -476, 356, -490, 342, -490, 124 }, shade = 0.84, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -430, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -380, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -330, y = 160 },
		} },
		{ name = "deck plate 15", shape = { -476, 410, -220, 410, -206, 424, -206, 660, -220, 674, -476, 674, -490, 660, -490, 424 }, shade = 0.74, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck plate 16", shape = { -176, -176, 28, -176, 42, -162, 42, 92, 28, 106, -176, 106, -190, 92, -190, -162 }, shade = 0.89, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = -130, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -80, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -30, y = -126 },
		} },
		{ name = "deck plate 17", shape = { -176, 124, 54, 124, 68, 138, 68, 338, 54, 352, -176, 352, -190, 338, -190, 138 }, shade = 0.79, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false },
		{ name = "deck plate 18", shape = { -176, 424, 80, 424, 94, 438, 94, 656, 80, 670, -176, 670, -190, 656, -190, 438 }, shade = 0.94, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -130, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -80, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -30, y = 474 },
		} },
		{ name = "deck plate 19", shape = { 124, -190, 328, -190, 342, -176, 342, 60, 328, 74, 124, 74, 110, 60, 110, -176 }, shade = 0.84, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck plate 20", shape = { 124, 110, 354, 110, 368, 124, 368, 378, 354, 392, 124, 392, 110, 378, 110, 124 }, shade = 0.74, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 170, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 220, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 270, y = 160 },
		} },
		{ name = "deck plate 21", shape = { 124, 410, 380, 410, 394, 424, 394, 624, 380, 638, 124, 638, 110, 624, 110, 424 }, shade = 0.89, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck plate 22", shape = { 424, -176, 628, -176, 642, -162, 642, 56, 628, 70, 424, 70, 410, 56, 410, -162 }, shade = 0.79, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 470, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 520, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 570, y = -126 },
		} },
		{ name = "deck plate 23", shape = { 424, 124, 654, 124, 668, 138, 668, 374, 654, 388, 424, 388, 410, 374, 410, 138 }, shade = 0.94, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false },
		{ name = "deck plate 24", shape = { 424, 424, 680, 424, 694, 438, 694, 692, 680, 706, 424, 706, 410, 692, 410, 438 }, shade = 0.84, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 470, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 520, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 570, y = 474 },
		} },
		{ name = "deck plate 25", shape = { 724, -190, 928, -190, 942, -176, 942, 24, 928, 38, 724, 38, 710, 24, 710, -176 }, shade = 0.74, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck plate 26", shape = { 724, 110, 954, 110, 968, 124, 968, 342, 954, 356, 724, 356, 710, 342, 710, 124 }, shade = 0.89, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 770, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 820, y = 160 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 870, y = 160 },
		} },
		{ name = "deck plate 27", shape = { 724, 410, 980, 410, 994, 424, 994, 660, 980, 674, 724, 674, 710, 660, 710, 424 }, shade = 0.79, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck plate 28", shape = { 1024, -176, 1228, -176, 1242, -162, 1242, 92, 1228, 106, 1024, 106, 1010, 92, 1010, -162 }, shade = 0.94, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 8, x = 1070, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1120, y = -126 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1170, y = -126 },
		} },
		{ name = "deck plate 29", shape = { 1024, 124, 1254, 124, 1268, 138, 1268, 338, 1254, 352, 1024, 352, 1010, 338, 1010, 138 }, shade = 0.84, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false },
		{ name = "deck plate 30", shape = { 1024, 424, 1280, 424, 1294, 438, 1294, 656, 1280, 670, 1024, 670, 1010, 656, 1010, 438 }, shade = 0.74, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1070, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1120, y = 474 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1170, y = 474 },
		} },
		{ name = "member plate 31", shape = { -1580, -920, -1350, -920, -1330, -900, -1330, -660, -1350, -640, -1580, -640, -1600, -660, -1600, -900 }, shade = 0.96, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1540, y = -850 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -1470, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1400, y = -850 },
		} },
		{ name = "member plate 32", shape = { -1580, -585, -1350, -585, -1330, -565, -1330, -355, -1350, -335, -1580, -335, -1600, -355, -1600, -565 }, shade = 0.78, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1540, y = -515 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -1470, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1400, y = -515 },
		} },
		{ name = "member plate 33", shape = { -1285, -920, -1055, -920, -1035, -900, -1035, -630, -1055, -610, -1285, -610, -1305, -630, -1305, -900 }, shade = 0.84, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1245, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1175, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1105, y = -850 },
		} },
		{ name = "member plate 34", shape = { -1285, -585, -1055, -585, -1035, -565, -1035, -325, -1055, -305, -1285, -305, -1305, -325, -1305, -565 }, shade = 0.9, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1245, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1175, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1105, y = -515 },
		} },
		{ name = "member plate 35", shape = { -990, -920, -760, -920, -740, -900, -740, -690, -760, -670, -990, -670, -1010, -690, -1010, -900 }, shade = 0.96, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -950, y = -850 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -880, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -810, y = -850 },
		} },
		{ name = "member plate 36", shape = { -990, -585, -760, -585, -740, -565, -740, -295, -760, -275, -990, -275, -1010, -295, -1010, -565 }, shade = 0.78, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -950, y = -515 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -880, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -810, y = -515 },
		} },
		{ name = "member plate 37", shape = { -695, -920, -465, -920, -445, -900, -445, -660, -465, -640, -695, -640, -715, -660, -715, -900 }, shade = 0.84, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -655, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -585, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -515, y = -850 },
		} },
		{ name = "member plate 38", shape = { -695, -585, -465, -585, -445, -565, -445, -355, -465, -335, -695, -335, -715, -355, -715, -565 }, shade = 0.9, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -655, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -585, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -515, y = -515 },
		} },
		{ name = "member plate 39", shape = { -400, -920, -170, -920, -150, -900, -150, -630, -170, -610, -400, -610, -420, -630, -420, -900 }, shade = 0.96, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -360, y = -850 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -290, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -220, y = -850 },
		} },
		{ name = "member plate 40", shape = { -400, -585, -170, -585, -150, -565, -150, -325, -170, -305, -400, -305, -420, -325, -420, -565 }, shade = 0.78, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -360, y = -515 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = -290, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -220, y = -515 },
		} },
		{ name = "member plate 41", shape = { -105, -920, 125, -920, 145, -900, 145, -690, 125, -670, -105, -670, -125, -690, -125, -900 }, shade = 0.84, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -65, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 5, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 75, y = -850 },
		} },
		{ name = "member plate 42", shape = { -105, -585, 125, -585, 145, -565, 145, -295, 125, -275, -105, -275, -125, -295, -125, -565 }, shade = 0.9, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -65, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 5, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 75, y = -515 },
		} },
		{ name = "member plate 43", shape = { 190, -920, 420, -920, 440, -900, 440, -660, 420, -640, 190, -640, 170, -660, 170, -900 }, shade = 0.96, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 230, y = -850 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 300, y = -850 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 370, y = -850 },
		} },
		{ name = "member plate 44", shape = { 190, -585, 420, -585, 440, -565, 440, -355, 420, -335, 190, -335, 170, -355, 170, -565 }, shade = 0.78, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 230, y = -515 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 300, y = -515 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 370, y = -515 },
		} },
		{ name = "weld", shape = { -1640, -246, 640, -246, 640, -222, -1640, -222 }, shade = 0.7, color = { 0.85, 0.62, 0.2 }, layer = "detail", collide = false },
		{ name = "tank 1", shape = { -1182.3, 446, -1200.1, 495, -1233.6, 534.9, -1278.7, 561, -1330, 570, -1381.3, 561, -1426.4, 534.9, -1459.9, 495, -1477.7, 446, -1477.7, 394, -1459.9, 345, -1426.4, 305.1, -1381.3, 279, -1330, 270, -1278.7, 279, -1233.6, 305.1, -1200.1, 345, -1182.3, 394 }, shade = 1.05, color = { 0.5, 0.55, 0.46 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -1330, y = 420 },
		} },
		{ name = "tank 2", shape = { -891.8, 500.8, -906.1, 540, -932.9, 571.9, -969, 592.8, -1010, 600, -1051, 592.8, -1087.1, 571.9, -1113.9, 540, -1128.2, 500.8, -1128.2, 459.2, -1113.9, 420, -1087.1, 388.1, -1051, 367.2, -1010, 360, -969, 367.2, -932.9, 388.1, -906.1, 420, -891.8, 459.2 }, shade = 1.05, color = { 0.4, 0.45, 0.52 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -1010, y = 480 },
		} },
		{ name = "tank 3", shape = { -1071.7, 149.1, -1084.7, 185, -1109.3, 214.3, -1142.4, 233.4, -1180, 240, -1217.6, 233.4, -1250.7, 214.3, -1275.3, 185, -1288.3, 149.1, -1288.3, 110.9, -1275.3, 75, -1250.7, 45.7, -1217.6, 26.6, -1180, 20, -1142.4, 26.6, -1109.3, 45.7, -1084.7, 75, -1071.7, 110.9 }, shade = 1.05, color = { 0.44, 0.5, 0.55 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 12, x = -1180, y = 130 },
		} },
		{ name = "deck box 0", shape = { -760, 430, -672, 430, -672, 542, -760, 542 }, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck box 1", shape = { -655, 430, -567, 430, -567, 542, -655, 542 }, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck box 2", shape = { -550, 430, -462, 430, -462, 542, -550, 542 }, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck box 3", shape = { -445, 430, -357, 430, -357, 542, -445, 542 }, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck box 4", shape = { -340, 430, -252, 430, -252, 542, -340, 542 }, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck box 5", shape = { -760, 560, -672, 560, -672, 672, -760, 672 }, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck box 6", shape = { -655, 560, -567, 560, -567, 672, -655, 672 }, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "deck box 7", shape = { -550, 560, -462, 560, -462, 672, -550, 672 }, color = { 0.58, 0.52, 0.38 }, layer = "detail", collide = false },
		{ name = "deck box 8", shape = { -445, 560, -357, 560, -357, 672, -445, 672 }, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false },
		{ name = "deck box 9", shape = { -340, 560, -252, 560, -252, 672, -340, 672 }, color = { 0.56, 0.44, 0.37 }, layer = "detail", collide = false },
		{ name = "ring bed", shape = { 917.6, 279, 898.5, 375.1, 861, 465.7, 806.5, 547.2, 737.2, 616.5, 655.7, 671, 565.1, 708.5, 469, 727.6, 371, 727.6, 274.9, 708.5, 184.3, 671, 102.8, 616.5, 33.5, 547.2, -21, 465.7, -58.5, 375.1, -77.6, 279, -77.6, 181, -58.5, 84.9, -21, -5.7, 33.5, -87.2, 102.8, -156.5, 184.3, -211, 274.9, -248.5, 371, -267.6, 469, -267.6, 565.1, -248.5, 655.7, -211, 737.2, -156.5, 806.5, -87.2, 861, -5.7, 898.5, 84.9, 917.6, 181 }, color = { 0.24, 0.25, 0.27 }, layer = "detail", collide = false },
		{ name = "hab spoke 1", shape = { 468.8, 274.6, 620.6, 537.5, 586, 557.5, 434.2, 294.6 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 2", shape = { 357, 250, 53.4, 250, 53.4, 210, 357, 210 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 3", shape = { 434.2, 165.4, 586, -97.5, 620.6, -77.5, 468.8, 185.4 }, shade = 0.82, rotor = "hab" },
		{ name = "hab ring 1", shape = { 872.8, 244.5, 868.8, 291.8, 859.8, 338.4, 846.1, 383.8, 827.7, 427.5, 741.3, 385.7, 755.8, 351.2, 766.6, 315.4, 773.7, 278.7, 776.8, 241.5 }, tint = { -0.1, 0, 0.06 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 846.7, y = 264.4 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 800.7, y = 260.7 },
			{ kind = "window", size = 9, x = 835.6, y = 332.4 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 790.9, y = 321.4 },
			{ kind = "window", size = 9, x = 813.8, y = 397.8 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 771.4, y = 379.7 },
		} },
		{ name = "hab ring 2", shape = { 814.1, 453.3, 788.6, 493.3, 759.1, 530.4, 725.8, 564.2, 689.2, 594.4, 632.1, 517.1, 661, 493.4, 687.2, 466.7, 710.5, 437.5, 730.6, 406 }, tint = { 0.06, 0.02, -0.12 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 781.8, y = 458.8 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 742.8, y = 434.1 },
			{ kind = "window", size = 9, x = 740.4, y = 513.8 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 705.9, y = 483.3 },
			{ kind = "window", size = 9, x = 690.7, y = 561.6 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 661.6, y = 525.9 },
		} },
		{ name = "hab ring 3", shape = { 665.2, 610.9, 624.1, 634.4, 580.6, 653.6, 535.5, 668, 489, 677.7, 474.4, 582.8, 511, 575.2, 546.6, 563.8, 580.8, 548.7, 613.3, 530.2 }, tint = { 0, 0.04, -0.05 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 634, y = 600.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 611, y = 560.8 },
			{ kind = "window", size = 9, x = 571.8, y = 630.2 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 555.4, y = 587.1 },
			{ kind = "window", size = 9, x = 505.6, y = 649.4 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 496.4, y = 604.2 },
		} },
		{ name = "hab ring 4", shape = { 460.1, 681.2, 412.7, 682.9, 365.4, 679.7, 318.7, 671.5, 273, 658.5, 304.2, 567.7, 340.1, 578, 377, 584.4, 414.3, 587, 451.6, 585.6 }, tint = { 0.08, -0.06, -0.1 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 437.2, y = 657.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 435.4, y = 611.7 },
			{ kind = "window", size = 9, x = 368.4, y = 654.9 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 374, y = 609.2 },
			{ kind = "window", size = 9, x = 300.9, y = 641.1 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 313.7, y = 596.9 },
		} },
		{ name = "hab ring 5", shape = { 245.9, 648.2, 203.1, 627.7, 162.7, 602.8, 125.1, 573.9, 90.7, 541.1, 160.5, 475.2, 187.6, 501, 217.2, 523.8, 249, 543.4, 282.8, 559.6 }, tint = { 0, 0, 0 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 236.5, y = 616.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 256.3, y = 575.1 },
			{ kind = "window", size = 9, x = 176.8, y = 582.3 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 203, y = 544.3 },
			{ kind = "window", size = 9, x = 123.5, y = 538.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 155.4, y = 505.5 },
		} },
		{ name = "hab ring 6", shape = { 71.5, 519.4, 43.1, 481.3, 18.9, 440.5, -0.9, 397.4, -16.1, 352.5, 76.3, 326.5, 88.3, 361.9, 103.9, 395.9, 123, 428.1, 145.3, 458 }, tint = { -0.1, 0, 0.06 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 77.8, y = 487.1 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 114.6, y = 459.5 },
			{ kind = "window", size = 9, x = 41, y = 428.9 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 81.8, y = 407.5 },
			{ kind = "window", size = 9, x = 14, y = 365.5 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 57.7, y = 351 },
		} },
		{ name = "hab ring 7", shape = { -23.1, 324.2, -30.5, 277.4, -33, 230, -30.5, 182.6, -23.1, 135.8, 70.8, 155.7, 65, 192.7, 63, 230, 65, 267.3, 70.8, 304.3 }, tint = { 0.06, 0.02, -0.12 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = -2.5, y = 298.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 43, y = 291.3 },
			{ kind = "window", size = 9, x = -8, y = 230 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 38, y = 230 },
			{ kind = "window", size = 9, x = -2.5, y = 161.3 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 43, y = 168.7 },
		} },
		{ name = "hab ring 8", shape = { -16.1, 107.5, -0.9, 62.6, 18.9, 19.5, 43.1, -21.3, 71.5, -59.4, 145.3, 2, 123, 31.9, 103.9, 64.1, 88.3, 98.1, 76.3, 133.5 }, tint = { 0, 0.04, -0.05 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 14, y = 94.5 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 57.7, y = 109 },
			{ kind = "window", size = 9, x = 41, y = 31.1 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 81.8, y = 52.5 },
			{ kind = "window", size = 9, x = 77.8, y = -27.1 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 114.6, y = 0.5 },
		} },
		{ name = "hab ring 9", shape = { 90.7, -81.1, 125.1, -113.9, 162.7, -142.8, 203.1, -167.7, 245.9, -188.2, 282.8, -99.6, 249, -83.4, 217.2, -63.8, 187.6, -41, 160.5, -15.2 }, tint = { 0.08, -0.06, -0.1 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 123.5, y = -78.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 155.4, y = -45.5 },
			{ kind = "window", size = 9, x = 176.8, y = -122.3 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 203, y = -84.3 },
			{ kind = "window", size = 9, x = 236.5, y = -156.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 256.3, y = -115.1 },
		} },
		{ name = "hab ring 10", shape = { 273, -198.5, 318.7, -211.5, 365.4, -219.7, 412.7, -222.9, 460.1, -221.2, 451.6, -125.6, 414.3, -127, 377, -124.4, 340.1, -118, 304.2, -107.7 }, tint = { 0, 0, 0 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 300.9, y = -181.1 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 313.7, y = -136.9 },
			{ kind = "window", size = 9, x = 368.4, y = -194.9 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 374, y = -149.2 },
			{ kind = "window", size = 9, x = 437.2, y = -197.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 435.4, y = -151.7 },
		} },
		{ name = "hab ring 11", shape = { 489, -217.7, 535.5, -208, 580.6, -193.6, 624.1, -174.4, 665.2, -150.9, 613.3, -70.2, 580.8, -88.7, 546.6, -103.8, 511, -115.2, 474.4, -122.8 }, tint = { -0.1, 0, 0.06 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 505.6, y = -189.4 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 496.4, y = -144.2 },
			{ kind = "window", size = 9, x = 571.8, y = -170.2 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 555.4, y = -127.1 },
			{ kind = "window", size = 9, x = 634, y = -140.7 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 611, y = -100.8 },
		} },
		{ name = "hab ring 12", shape = { 689.2, -134.4, 725.8, -104.2, 759.1, -70.4, 788.6, -33.3, 814.1, 6.7, 730.6, 54, 710.5, 22.5, 687.2, -6.7, 661, -33.4, 632.1, -57.1 }, tint = { 0.06, 0.02, -0.12 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 690.7, y = -101.6 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 661.6, y = -65.9 },
			{ kind = "window", size = 9, x = 740.4, y = -53.8 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 705.9, y = -23.3 },
			{ kind = "window", size = 9, x = 781.8, y = 1.2 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 742.8, y = 25.9 },
		} },
		{ name = "hab ring 13", shape = { 827.7, 32.5, 846.1, 76.2, 859.8, 121.6, 868.8, 168.2, 872.8, 215.5, 776.8, 218.5, 773.7, 181.3, 766.6, 144.6, 755.8, 108.8, 741.3, 74.3 }, tint = { 0, 0.04, -0.05 }, rotor = "hab", lights = {
			{ kind = "window", size = 9, x = 813.8, y = 62.2 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 771.4, y = 80.3 },
			{ kind = "window", size = 9, x = 835.6, y = 127.6 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 790.9, y = 138.6 },
			{ kind = "window", size = 9, x = 846.7, y = 195.6 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 9, x = 800.7, y = 199.3 },
		} },
		{ name = "hab hub", shape = { 517, 270.2, 460.2, 327, 379.8, 327, 323, 270.2, 323, 189.8, 379.8, 133, 460.2, 133, 517, 189.8 }, shade = 1.15, rotor = "hab", lights = {
			{ kind = "window", size = 8, x = 420, y = 177.5 },
			{ kind = "window", size = 8, x = 420, y = 282.5 },
		} },
		{ name = "freight hall walls", shape = { 1470, 130, 2400, 130, 2440, 170, 2440, 710, 2400, 750, 1470, 750, 1430, 710, 1430, 170 }, shade = 0.95, color = { 0.58, 0.52, 0.38 } },
		{ name = "freight hall roof", shape = { 1480, 180, 2410, 180, 2410, 700, 1480, 700 }, color = { 0.2, 0.21, 0.23 }, layer = "detail", collide = false },
		{ name = "freight hall rib 0", shape = { 1478, 180, 1502, 180, 1502, 700, 1478, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1490, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1490, y = 204 },
		} },
		{ name = "freight hall rib 1", shape = { 1658, 180, 1682, 180, 1682, 700, 1658, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1670, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1670, y = 204 },
		} },
		{ name = "freight hall rib 2", shape = { 1838, 180, 1862, 180, 1862, 700, 1838, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1850, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1850, y = 204 },
		} },
		{ name = "freight hall rib 3", shape = { 2018, 180, 2042, 180, 2042, 700, 2018, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2030, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2030, y = 204 },
		} },
		{ name = "freight hall rib 4", shape = { 2198, 180, 2222, 180, 2222, 700, 2198, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2210, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2210, y = 204 },
		} },
		{ name = "freight hall rib 5", shape = { 2378, 180, 2402, 180, 2402, 700, 2378, 700 }, color = { 0.5, 0.46, 0.34 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2390, y = 676 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 2390, y = 204 },
		} },
		{ name = "freight hall centre line", shape = { 1520, 434, 2380, 434, 2380, 446, 1520, 446 }, color = { 0.95, 0.75, 0.25 }, layer = "detail", collide = false },
		{ name = "freight hall door", shape = { 2414, 265, 2576, 265, 2590, 279, 2590, 601, 2576, 615, 2414, 615, 2400, 601, 2400, 279 }, shade = 0.8, color = { 0.58, 0.52, 0.38 }, dock = true, dockHeading = 0, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 12, x = 2576, y = 283 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 12, x = 2576, y = 597 },
		} },
		{ name = "control tower", shape = { 1370, -170, 1660, -170, 1700, -130, 1700, 50, 1660, 90, 1370, 90, 1330, 50, 1330, -130 }, shade = 1.1, color = { 0.44, 0.5, 0.55 }, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1390, y = -120 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1440, y = -120 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1490, y = -120 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1540, y = -120 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1590, y = -120 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10, x = 1640, y = -120 },
		} },
		{ name = "control roof", shape = { 1426, -90, 1604, -90, 1630, -64, 1630, 14, 1604, 40, 1426, 40, 1400, 14, 1400, -64 }, shade = 1.1, color = { 0.6, 0.59, 0.54 }, layer = "detail", collide = false, lights = {
			{ kind = "strobe", rate = 0.8, phase = 0, size = 22, x = 1515, y = -25 },
		} },
		{ name = "braking pod a", shape = { 2370, -250, 2440, -250, 2440, -150, 2370, -150 }, color = { 0.56, 0.44, 0.37 } },
		{ name = "braking bell a", shape = { 2520, -240, 2440, -220, 2440, -180, 2520, -160 }, color = { 0.46, 0.48, 0.52 }, role = "retro" },
		{ name = "braking pod b", shape = { 2300, 720, 2400, 720, 2400, 810, 2300, 810 }, color = { 0.4, 0.45, 0.52 }, lights = {
			{ kind = "nav", size = 24, x = 2330, y = 800 },
		} },
		{ name = "braking bell b", shape = { 2490, 725, 2400, 748, 2400, 782, 2490, 805 }, color = { 0.46, 0.48, 0.52 }, role = "retro" },
		{ name = "engine room", shape = { -2000, -180, -1760, -180, -1700, -120, -1700, 640, -1760, 700, -2000, 700, -2060, 640, -2060, -120 }, shade = 0.85, color = { 0.58, 0.52, 0.38 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -2000, y = -130 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1940, y = -130 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1880, y = -130 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1820, y = -130 },
		} },
		{ name = "member engines", shape = { -1840, -900, -1650, -900, -1600, -850, -1600, -340, -1650, -290, -1840, -290, -1890, -340, -1890, -850 }, shade = 0.72, color = { 0.56, 0.44, 0.37 }, lights = {
			{ kind = "nav", size = 24, x = -1780, y = -880 },
		} },
		{ name = "big bell collar", shape = { -2290, -24, -2140, -24, -2140, 204, -2290, 204 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "big bell", shape = { -2520, -100, -2407.5, -62, -2270, 4.5, -2270, 175.5, -2407.5, 242, -2520, 280 }, color = { 0.46, 0.48, 0.52 }, role = "engine" },
		{ name = "second bell collar", shape = { -2255.2, 422, -2110, 422, -2110, 578, -2255.2, 578 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "second bell", shape = { -2430, 370, -2344.5, 396, -2240, 441.5, -2240, 558.5, -2344.5, 604, -2430, 630 }, color = { 0.5, 0.46, 0.42 }, role = "engine" },
		{ name = "member bell a collar", shape = { -2072.8, -803, -1930, -803, -1930, -677, -2072.8, -677 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "member bell a", shape = { -2220, -845, -2148, -824, -2060, -787.3, -2060, -692.8, -2148, -656, -2220, -635 }, color = { 0.42, 0.45, 0.5 }, role = "engine" },
		{ name = "member bell b collar", shape = { -2072.8, -523, -1930, -523, -1930, -397, -2072.8, -397 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "member bell b", shape = { -2220, -565, -2148, -544, -2060, -507.3, -2060, -412.8, -2148, -376, -2220, -355 }, color = { 0.42, 0.45, 0.5 }, role = "engine" },
	},
}
