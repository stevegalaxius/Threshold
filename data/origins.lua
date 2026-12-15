--[[
	Where captains come from (src/origins.lua). Origin is not affiliation:
	it's fixed for life, and a captain can work for anyone. It leans their
	choices a little; it never decides them.

	Four powers make up most of the population, two odd minorities the
	rest. `share` is the split across the whole population; a captain is
	likelier to come from the power its home system belongs to (`areas`,
	the Rep.AREAS faction ids that pull toward it), but the overall split
	holds.

	Each origin has sub-origins, each with its own given-name pool (and
	family names where they differ). Names are a first draft to edit:
	add, cut or rename freely. Callsigns go by line of work, so they say
	something about the captain and not where it was born.
]]
local O = {}

O.origins = {
	{
		id = "estates", name = "Estates", share = 20, areas = { estates = true },
		subs = {
			{ id = "earth", name = "Earth-born",
				given = { "Alistair", "Beatrix", "Cecily", "Edmund", "Eleanor", "Felix", "Harriet", "Hugo", "Imogen", "Jasper",
					"Lavinia", "Lionel", "Margot", "Octavia", "Percival", "Rosalind", "Rupert", "Sebastian", "Theodora", "Wilhelmina" },
				family = { "Ashcombe", "Blackwood", "Carrow", "Delacourt", "Fairfax", "Grantham", "Hale", "Holloway", "Kensington",
					"Lisle", "Marchbank", "Pembroke", "Ravensworth", "Stanhope", "Thorne", "Vane", "Westmoreland", "Whitlock" } },
			{ id = "venus", name = "Venus-born",
				given = { "Ambrose", "Aster", "Briar", "Clement", "Dahlia", "Fennel", "Hazel", "Ivo", "Juniper", "Laurel",
					"Linden", "Marigold", "Oriel", "Rowan", "Sorrel", "Tamsin", "Verity", "Willow", "Yarrow", "Zinnia" },
				family = { "Arbour", "Bellflower", "Calloway", "Dunmore", "Elsworth", "Garland", "Greaves", "Hawthorne", "Larkin",
					"Mayhew", "Orchard", "Penrose", "Quill", "Rosewarne", "Selwood", "Trelawny", "Wren" } },
		},
	},
	{
		id = "zhuhai", name = "Zhuhai", share = 20, areas = { zhuhai = true },
		subs = {
			{ id = "heavener", name = "Heavener",
				given = { "Jianguo", "Mingyu", "Ruolan", "Tianyi", "Xiuying", "Yuchen", "Zhiwei", "Wenjing", "Haoran", "Shuang",
					"Yiran", "Junhui", "Lihua", "Kaixin", "Zihan" },
				family = { "Wang", "Zhou", "Qian", "Shen", "Lu", "Gao", "Xu", "Song", "Tang", "Han", "Cao", "Jiang" } },
			{ id = "commoner", name = "Commoner",
				given = { "Dawei", "Guiying", "Jun", "Lei", "Li", "Ming", "Ping", "Qiang", "Tao", "Wei",
					"Xia", "Yan", "Yong", "Hui", "Bo", "Fang", "Gang", "Hong" },
				family = { "Chen", "Li", "Zhang", "Liu", "Huang", "Zhao", "Wu", "Sun", "Ma", "Hu", "Guo", "He", "Lin", "Luo", "Zheng" } },
		},
	},
	{
		id = "jove", name = "Jove", share = 20, areas = { jove = true },
		subs = {
			{ id = "ganymedean", name = "Ganymedean",
				given = { "Ana", "Bento", "Caio", "Dalva", "Elisa", "Fabio", "Iara", "Joaquim", "Lucia", "Mateus",
					"Nadia", "Otavio", "Rafaela", "Tiago", "Valeria" },
				family = { "Almeida", "Barros", "Cardoso", "Duarte", "Ferraz", "Lacerda", "Monteiro", "Nogueira", "Pacheco",
					"Queiroz", "Rezende", "Siqueira", "Teixeira", "Vasconcelos" } },
			{ id = "olympian", name = "Olympian",
				given = { "Alexios", "Calliope", "Damon", "Eleni", "Galen", "Ione", "Kyros", "Leda", "Myron", "Nikandros",
					"Phaedra", "Stavros", "Thalia", "Xanthe", "Zenon" },
				family = { "Andreou", "Christakis", "Demetriou", "Karalis", "Konstantinou", "Laskaris", "Mavros", "Nikolaidis",
					"Papadakis", "Sarantis", "Theodorou", "Vlahos" } },
			{ id = "callistan", name = "Callistan",
				given = { "Anneli", "Bjorn", "Dagny", "Einar", "Freya", "Gunnar", "Hedda", "Ingrid", "Jarl", "Kaija",
					"Leif", "Maren", "Oskar", "Sigrid", "Torvald" },
				family = { "Aaland", "Berg", "Dahl", "Eklund", "Haugen", "Holm", "Lund", "Moen", "Nyberg", "Solberg",
					"Strand", "Vik" } },
			{ id = "europan", name = "Europan",
				given = { "Akosua", "Chidi", "Efua", "Ifeoma", "Kwame", "Lamin", "Nana", "Obi", "Sade", "Tunde",
					"Yaa", "Zainab", "Kofi", "Adaeze", "Femi" },
				family = { "Adeyemi", "Asante", "Bello", "Darko", "Eze", "Mensah", "Nwosu", "Okafor", "Okonkwo", "Osei",
					"Owusu", "Quaye" } },
		},
	},
	{
		id = "diwan", name = "Diwan", share = 20, areas = { diwan = true },
		subs = {
			{ id = "diwani", name = "Diwani",
				given = { "Amira", "Badr", "Dalia", "Faris", "Hala", "Idris", "Jamila", "Karim", "Layla", "Malik",
					"Nadia", "Omar", "Rania", "Samir", "Tariq", "Yasmin", "Zayd", "Huda", "Rashid", "Salma" },
				family = { "al-Amin", "al-Bakri", "al-Hashimi", "al-Jabiri", "al-Khatib", "al-Mansour", "al-Nuri", "al-Qasimi",
					"al-Rashid", "al-Sayegh", "al-Tamimi", "al-Zahir", "bin Hadi", "bin Saqr" } },
		},
	},
	{
		id = "bowman", name = "Bowman", share = 10, areas = { bowman = true },
		subs = {
			-- plain names from the company's housing rolls; ones who left keep them
			{ id = "bowman", name = "Bowman-raised",
				given = { "Abram", "Amos", "Esther", "Ezra", "Hannah", "Isaac", "Jacob", "Lydia", "Martha", "Mose",
					"Naomi", "Reuben", "Ruth", "Samuel", "Sarah", "Silas", "Eli", "Miriam" },
				family = { "Beiler", "Brenneman", "Eicher", "Graber", "Hershberger", "Hochstetler", "Kauffman", "Lantz",
					"Miller", "Mast", "Schrock", "Troyer", "Weaver", "Yoder" } },
		},
	},
	{
		id = "providence", name = "Providence", share = 10, areas = { providence = true },
		subs = {
			-- the neutral port's own: every embassy's grandchildren
			{ id = "providence", name = "Providence-born",
				given = { "Ari", "Bea", "Dov", "Esme", "Gideon", "Ilse", "Jonah", "Leah", "Marco", "Mira",
					"Nico", "Rafi", "Sol", "Tova", "Yuri", "Zara", "Simone", "Max" },
				family = { "Abramowitz", "Adler", "Benveniste", "Castellano", "Dreyfus", "Feldman", "Goldberg", "Kaplan",
					"Levkov", "Moreau", "Novak", "Rosen", "Salazar", "Weiss", "Zilberman" } },
		},
	},
}

-- Callsigns by line of work (r.workProfile; 'miner' for mining crews).
O.callsigns = {
	any = { "Ace", "Bishop", "Cinder", "Dusty", "Echo", "Flint", "Ghost", "Jinx", "Lucky", "Moth", "Nails", "Patch",
		"Quill", "Rook", "Sparrow", "Tinker", "Vesper", "Wick" },
	freight_regular = { "Mule", "Ledger", "Clock", "Haul", "Tally", "Crate", "Tonnage" },
	ship_hauler = { "Tug", "Ferry", "Longline" },
	miner = { "Grit", "Pick", "Slag", "Ore", "Drill", "Seam" },
	scavenger = { "Magpie", "Scrap", "Rat", "Crow", "Salvo" },
	bounty_hunter = { "Hound", "Warrant", "Tally", "Hatchet", "Marshal" },
	industrial = { "Gauge", "Torque", "Rivet" },
	sat_tender = { "Relay", "Static", "Beacon" },
	raider = { "Knife", "Jackal", "Viper", "Hook" },
	wildcat = { "Stray", "Outlaw", "Feral" },
	local_police = { "Badge", "Sentry", "Lawman" },
}

return O
