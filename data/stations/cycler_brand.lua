-- The Brand's one cycler: an old hull kept going. Two segments of the ring
-- are gone, the patches don't match, and one of its engines hasn't lit in years.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_brand", name = "The Pluto run",
	role = "shipyard",
	color = { 0.5, 0.45, 0.4 },
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
		ring = { over = true, spin = 0.045, x = 1480, y = 0 },
		stub = { over = true, spin = 0.045, x = 1480, y = 0 },
	},
	berths = {
		{ heading = 270, size = 200, x = 940, y = -290 },
		{ heading = 90, size = 200, x = 940, y = 290 },
		{ heading = 270, size = 200, x = 560, y = -290 },
		{ heading = 90, size = 200, x = 560, y = 290 },
		{ heading = 270, size = 200, x = 180, y = -290 },
		{ heading = 90, size = 200, x = 180, y = 290 },
		{ heading = 90, size = 200, x = -200, y = 290 },
		{ heading = 90, size = 200, x = -580, y = 290 },
	},
	parts = {
		{ name = "spine", shape = { -1700, -70, 1900, -70, 1900, 70, -1700, 70 }, shade = 0.72, tint = { 0.04, 0, -0.03 } },
		{ name = "spine patch", shape = { -420, -76, -130, -76, -130, 40, -420, 40 }, shade = 0.85, color = { 0.34, 0.42, 0.44 }, layer = "detail", collide = false },
		{ name = "spine patch b", shape = { 560, -30, 760, -30, 760, 76, 560, 76 }, shade = 0.9, tint = { 0.16, 0, -0.08 }, layer = "detail", collide = false },
		{ name = "rack a", shape = { -322, -210, -128, -210, -120, -202, -120, -76, -128, -68, -322, -68, -330, -76, -330, -202 }, shade = 0.8, color = { 0.5, 0.32, 0.24 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -300, y = -140 },
		} },
		{ name = "rack b", shape = { -532, -250, -353, -250, -345, -242, -345, -76, -353, -68, -532, -68, -540, -76, -540, -242 }, shade = 0.8, color = { 0.36, 0.42, 0.36 } },
		{ name = "rack c", shape = { -752, -190, -563, -190, -555, -182, -555, -76, -563, -68, -752, -68, -760, -76, -760, -182 }, shade = 0.8, color = { 0.55, 0.46, 0.28 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -600, y = -130 },
		} },
		{ name = "rack d", shape = { -462, -370, -338, -370, -330, -362, -330, -260, -338, -252, -462, -252, -470, -260, -470, -362 }, shade = 0.8, color = { 0.42, 0.3, 0.36 } },
		{ name = "rack e", shape = { 698, -140, 802, -140, 810, -132, 810, -76, 802, -68, 698, -68, 690, -76, 690, -132 }, shade = 0.8, color = { 0.36, 0.42, 0.36 } },
		{ name = "rack f", shape = { 318, 68, 422, 68, 430, 76, 430, 132, 422, 140, 318, 140, 310, 132, 310, 76 }, shade = 0.8, color = { 0.55, 0.46, 0.28 } },
		{ name = "dock patch", shape = { -1230, 60, -900, 60, -900, 110, -1230, 110 }, shade = 0.8, color = { 0.34, 0.42, 0.44 } },
		{ name = "dock", shape = { -1181, 100, -949, 100, -935, 114, -935, 316, -949, 330, -1181, 330, -1195, 316, -1195, 114 }, shade = 0.9, tint = { 0.16, 0, -0.08 }, dock = true, dockHeading = 90, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = -1177, y = 316 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = -953, y = 316 },
		} },
		{ name = "still house", shape = { -1170, -260, -980, -260, -950, -230, -950, -98, -980, -68, -1170, -68, -1200, -98, -1200, -230 }, shade = 0.9, tint = { 0.16, 0, -0.08 }, lights = {
			{ color = { 1, 0.3, 0.6 }, kind = "window", size = 9, x = -1140, y = -170 },
			{ color = { 1, 0.3, 0.6 }, kind = "window", size = 9, x = -1090, y = -170 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1000, y = -170 },
		} },
		{ name = "still stack", shape = { -1010, -380, -975, -380, -975, -258, -1010, -258 }, shade = 0.6, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.45, 0.15 }, kind = "window", size = 12, x = -992, y = -374 },
		} },
		{ name = "ring spoke 1", shape = { 1541.5, 22.5, 1812.9, 219.6, 1791.7, 248.7, 1520.4, 51.6 }, shade = 0.82, rotor = "ring" },
		{ name = "ring spoke 2", shape = { 1477.7, 65.5, 1374, 384.5, 1339.8, 373.3, 1443.4, 54.4 }, shade = 0.82, rotor = "ring" },
		{ name = "ring spoke 3", shape = { 1417, 18, 1081.6, 18, 1081.6, -18, 1417, -18 }, shade = 0.82, rotor = "ring" },
		{ name = "ring spoke 4", shape = { 1443.4, -54.4, 1339.8, -373.3, 1374, -384.5, 1477.7, -65.5 }, shade = 0.82, rotor = "ring" },
		{ name = "ring spoke 5", shape = { 1520.4, -51.6, 1791.7, -248.7, 1812.9, -219.6, 1541.5, -22.5 }, shade = 0.82, rotor = "ring" },
		{ name = "ring ring 1", shape = { 1972, 0, 1966.5, 73.3, 1950.1, 145, 1923.3, 213.5, 1829.6, 168.3, 1850.8, 114.4, 1863.7, 57.8, 1868, 0 }, tint = { 0, 0, 0 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1943.7, y = 34.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1933.3, y = 103.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1912.8, y = 169.9 },
		} },
		{ name = "ring ring 2", shape = { 1923.3, 213.5, 1886.5, 277.2, 1840.7, 334.6, 1786.8, 384.7, 1721.9, 303.4, 1764.4, 263.9, 1800.6, 218.6, 1829.6, 168.3 }, shade = 0.85, tint = { 0.16, 0, -0.08 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1882.7, y = 232.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1843.5, y = 289.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1796.3, y = 340.8 },
		} },
		{ name = "ring ring 3", shape = { 1786.8, 384.7, 1726, 426.1, 1659.7, 458, 1589.5, 479.7, 1566.3, 378.3, 1621.8, 361.2, 1674, 336, 1721.9, 303.4 }, tint = { -0.08, 0.02, 0.06 }, rotor = "ring" },
		{ name = "ring ring 6", shape = { 1173.2, 384.7, 1119.3, 334.6, 1073.5, 277.2, 1036.7, 213.5, 1130.4, 168.3, 1159.4, 218.6, 1195.6, 263.9, 1238.1, 303.4 }, shade = 0.85, tint = { 0, 0, 0 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1163.7, y = 340.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1116.5, y = 289.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1077.3, y = 232.5 },
		} },
		{ name = "ring ring 7", shape = { 1036.7, 213.5, 1009.9, 145, 993.5, 73.3, 988, 0, 1092, 0, 1096.3, 57.8, 1109.2, 114.4, 1130.4, 168.3 }, tint = { 0.16, 0, -0.08 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1047.2, y = 169.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1026.7, y = 103.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1016.3, y = 34.7 },
		} },
		{ name = "ring ring 8", shape = { 988, 0, 993.5, -73.3, 1009.9, -145, 1036.7, -213.5, 1130.4, -168.3, 1109.2, -114.4, 1096.3, -57.8, 1092, 0 }, shade = 0.92, tint = { -0.08, 0.02, 0.06 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1016.3, y = -34.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1026.7, y = -103.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1047.2, y = -169.9 },
		} },
		{ name = "ring ring 9", shape = { 1036.7, -213.5, 1073.5, -277.2, 1119.3, -334.6, 1173.2, -384.7, 1238.1, -303.4, 1195.6, -263.9, 1159.4, -218.6, 1130.4, -168.3 }, tint = { 0.04, 0.04, -0.02 }, rotor = "ring" },
		{ name = "ring ring 10", shape = { 1173.2, -384.7, 1234, -426.1, 1300.3, -458, 1370.5, -479.7, 1393.7, -378.3, 1338.2, -361.2, 1286, -336, 1238.1, -303.4 }, shade = 0.85, tint = { 0, 0, 0 }, rotor = "ring" },
		{ name = "ring ring 11", shape = { 1370.5, -479.7, 1443.2, -490.6, 1516.8, -490.6, 1589.5, -479.7, 1566.3, -378.3, 1509, -386.9, 1451, -386.9, 1393.7, -378.3 }, tint = { 0, 0, 0 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1410.7, y = -459.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1480, y = -465 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1549.3, y = -459.8 },
		} },
		{ name = "ring ring 12", shape = { 1589.5, -479.7, 1659.7, -458, 1726, -426.1, 1786.8, -384.7, 1721.9, -303.4, 1674, -336, 1621.8, -361.2, 1566.3, -378.3 }, shade = 0.92, tint = { 0.16, 0, -0.08 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1617, y = -444.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1681.7, y = -418.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1741.9, y = -384.2 },
		} },
		{ name = "ring ring 13", shape = { 1786.8, -384.7, 1840.7, -334.6, 1886.5, -277.2, 1923.3, -213.5, 1829.6, -168.3, 1800.6, -218.6, 1764.4, -263.9, 1721.9, -303.4 }, tint = { -0.08, 0.02, 0.06 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1796.3, y = -340.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1843.5, y = -289.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1882.7, y = -232.5 },
		} },
		{ name = "ring ring 14", shape = { 1923.3, -213.5, 1950.1, -145, 1966.5, -73.3, 1972, 0, 1868, 0, 1863.7, -57.8, 1850.8, -114.4, 1829.6, -168.3 }, shade = 0.85, tint = { 0.04, 0.04, -0.02 }, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1912.8, y = -169.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1933.3, y = -103.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1943.7, y = -34.7 },
		} },
		{ name = "ring hub", shape = { 1581.4, 27.2, 1554.2, 74.2, 1507.2, 101.4, 1452.8, 101.4, 1405.8, 74.2, 1378.6, 27.2, 1378.6, -27.2, 1405.8, -74.2, 1452.8, -101.4, 1507.2, -101.4, 1554.2, -74.2, 1581.4, -27.2 }, shade = 1.15, rotor = "ring", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1480, y = -52.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1480, y = 52.5 },
		} },
		{ name = "ring rib 1", shape = { 1574.1, 429.8, 1530.7, 437.1, 1486.8, 439.9, 1442.8, 438.4, 1444.1, 423.5, 1486.6, 424.9, 1528.9, 422.2, 1570.8, 415.2 }, shade = 0.6, layer = "detail", rotor = "stub", collide = false },
		{ name = "ring rib 2", shape = { 1323.3, 411.1, 1283, 393.4, 1244.7, 371.8, 1208.8, 346.5, 1218, 334.6, 1252.7, 359.1, 1289.7, 380, 1328.6, 397.1 }, shade = 0.6, layer = "detail", rotor = "stub", collide = false },
		{ name = "bow lock", shape = { 1880, -110, 2060, -110, 2060, 120, 1880, 120 }, shade = 0.9, tint = { 0.16, 0, -0.08 } },
		{ name = "bow", shape = { 2040, -190, 2230, -170, 2340, -70, 2340, 40, 2200, 150, 2040, 160 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 2290, y = -50 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 2290, y = -20 },
			{ color = { 1, 0.3, 0.6 }, kind = "window", size = 9, x = 2230, y = -110 },
			{ kind = "strobe", rate = 0.4, size = 18, x = 2320, y = -15 },
		} },
		{ name = "bow patch", shape = { 2090, -120, 2200, -100, 2190, 40, 2080, 60 }, shade = 0.9, color = { 0.34, 0.42, 0.44 }, layer = "detail", collide = false },
		{ name = "braking pod", shape = { 2030, -270, 2170, -270, 2170, -188, 2030, -188 }, shade = 0.85, tint = { 0.16, 0, -0.08 }, mirror = true, lights = {
			{ kind = "nav", size = 24, x = 2060, y = -262 },
		} },
		{ name = "braking bell", shape = { 2230, -266, 2172.4, -248, 2172.4, -212, 2230, -194 }, color = { 0.46, 0.48, 0.52 }, role = "retro", mirror = true },
		{ name = "stern block", shape = { -1640, -230, -1720, -380, -2050, -380, -2050, 400, -1760, 400, -1640, 250 }, shade = 0.85, lights = {
			{ kind = "nav", size = 24, x = -1800, y = -370 },
		} },
		{ name = "stern patch", shape = { -2010, -330, -1800, -330, -1800, -110, -2010, -110 }, shade = 0.8, color = { 0.34, 0.42, 0.44 }, layer = "detail", collide = false },
		{ name = "stern scorch", shape = { -2040, 130, -1860, 130, -1860, 370, -2040, 370 }, color = { 0.2, 0.17, 0.15 }, layer = "detail", collide = false },
		{ name = "strap-on tank", shape = { -1950, 390, -1750, 390, -1700, 440, -1700, 480, -1750, 530, -1950, 530, -2000, 480, -2000, 440 }, shade = 0.75, color = { 0.62, 0.6, 0.5 }, lights = {
			{ kind = "nav", size = 24, x = -1850, y = 522 },
		} },
		{ name = "main bell collar", shape = { -2183.3, -75, -2038.8, -75, -2038.8, 75, -2183.3, 75 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "main bell", shape = { -2350, -125, -2268.4, -100, -2168.8, -56.3, -2168.8, 56.3, -2268.4, 100, -2350, 125 }, color = { 0.46, 0.38, 0.32 }, role = "engine" },
		{ name = "north bell collar", shape = { -2189.9, -323, -2047.8, -323, -2047.8, -197, -2189.9, -197 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "north bell", shape = { -2330, -365, -2261.5, -344, -2177.8, -307.3, -2177.8, -212.8, -2261.5, -176, -2330, -155 }, color = { 0.4, 0.42, 0.44 }, role = "engine" },
		{ name = "dead bell collar", shape = { -2178, 200, -2040, 200, -2040, 320, -2178, 320 }, color = { 0.3, 0.31, 0.34 } },
		{ name = "dead bell", shape = { -2270, 160, -2225, 180, -2170, 215, -2170, 305, -2225, 340, -2270, 360 }, color = { 0.2, 0.18, 0.17 } },
	},
}
