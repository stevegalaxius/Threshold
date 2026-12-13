--[[
	What NPC captains say when the player hails them (src/npc_chat.lua picks
	the lines, src/dialogs/chat.lua is the conversation). Plain tables, no
	side effects; a mod can require and extend these lists.

	Lines are grouped into pools. A pool is either a flat list, or a table
	keyed by the speaker's line of work (r.workProfile, or 'miner' for a
	mining crew) with `any` for lines everyone may say. Picking merges the
	captain's own work list with `any`.

	Tokens in a line:
	  {name}      the captain's ship        {player}   the player's ship
	  {faction}   the captain's faction     {home}     its home station, with location
	  {place}     a station in this system, with location
	  {wage}      the hourly wage it asks   {fee}      its signing fee
	  {headline}  a recent news headline (rumor pool only)
]]
local C = {}

-- Opening lines, by what the captain thinks of the player (Rep tiers).
C.greeting = {
	hostile = {
		"\"You've got some nerve calling me, {player}.\"",
		"\"Make it quick. I'm not in the mood to talk to the likes of you.\"",
		"\"Keep your guns cold and say what you want.\"",
	},
	wary = {
		"\"{name} here. What do you want?\"",
		"\"I hear you. Don't come any closer.\"",
		"\"Channel's open. Talk.\"",
	},
	neutral = {
		"\"{name}, go ahead.\"",
		"\"This is {name}. Reading you, {player}.\"",
		"\"Yeah, I'm here. What is it?\"",
		"\"{faction} ship {name}. Go ahead.\"",
	},
	friendly = {
		"\"{player}! Good to hear a friendly voice out here.\"",
		"\"Hey, {player}. What can I do for you?\"",
		"\"{name} here. Always time for you.\"",
	},
	trusted = {
		"\"{player}, my favorite trouble. What's on your mind?\"",
		"\"For you? Channel's always open.\"",
	},
}

-- "Who are you?"
C.about = {
	any = {
		"\"Flying out of {home}. Been doing it longer than I'd like.\"",
		"\"Just a captain trying to keep the lights on. Home's {home}.\"",
	},
	freight_regular = {
		"\"I haul. Same run, every week, out of {home}. Pays the fuel.\"",
		"\"Freight. Boxes in, boxes out. Somebody's got to.\"",
	},
	ship_hauler = { "\"I move hulls between yards. Big, slow, careful work.\"" },
	generalist = {
		"\"Bit of everything. Whatever's on the board at {home}.\"",
		"\"Jack of all trades. Freight, salvage, odd jobs.\"",
	},
	industrial = { "\"Industry runs. I keep the factories fed.\"" },
	miner = {
		"\"Rock jockey. I crack them, the smelters eat them.\"",
		"\"Mining. Dust in every seal of this ship.\"",
	},
	scavenger = {
		"\"Salvage. One captain's bad day is my payday.\"",
		"\"I pick through what the fights leave behind.\"",
	},
	bounty_hunter = {
		"\"I hunt bounties. If there's a price on it, I'm interested.\"",
		"\"Contract work. The kind that shoots back.\"",
	},
	local_police = { "\"{faction} patrol. Keeping these lanes honest.\"" },
	sat_tender = { "\"I keep the satellites running. Nobody notices until they stop.\"" },
	raider = { "\"Let's say I'm in redistribution.\"" },
	wildcat = { "\"I work where the licenses don't reach. Don't ask more than that.\"" },
}

-- "How's it going?" Small talk, by line of work.
C.banter = {
	any = {
		"\"Long shift. Coffee in the dispenser tastes like coolant again.\"",
		"\"Quiet out here today. I don't trust quiet.\"",
		"\"Fuel's up again. Everything's up again.\"",
		"\"My reactor's been making a noise. Not the bad noise yet.\"",
		"\"Docking queues at {place} are murder this week.\"",
		"\"Ever notice nobody looks at the stars anymore? Just the nav overlay.\"",
		"\"Got a cousin on a cycler. Says the food's better than mine.\"",
	},
	freight_regular = {
		"\"Board's thin today. Somebody undercut my usual run.\"",
		"\"Half my cargo never makes it to the shelf before the price moves.\"",
	},
	miner = {
		"\"Pulled a good seam yesterday. Smelter paid half what it's worth.\"",
		"\"Drill heads don't last like they used to.\"",
	},
	scavenger = { "\"Found a whole engine block last week. Still warm.\"" },
	bounty_hunter = {
		"\"Wildcats are getting bolder. Good for business.\"",
		"\"Last mark I chased hid in a debris field for six hours.\"",
	},
	local_police = { "\"Can't talk long. Got a sweep to finish.\"" },
	raider = { "\"Plenty of fat haulers out today.\"" },
}

-- "Heard anything?" A captain tells a few, then runs dry. A rumor may be
-- a recent headline from the papers ({headline}).
C.rumor = {
	"\"Word is {headline}. Make of that what you will.\"",
	"\"Heard on the docks: {headline}.\"",
	"\"Somebody at {place} was saying {headline}.\"",
	"\"They say there's an old wreck out past the buoys nobody's stripped yet.\"",
	"\"Cartel's been moving product through quiet stations. Watch who you sell to.\"",
	"\"Patrols at {place} have been scanning everything that moves.\"",
	"\"A wildcat crew's been hitting haulers on the far side of the system.\"",
	"\"I hear the yards are short on parts. Prices will jump.\"",
}
C.rumorDry = {
	"\"That's all I've got. Ask around at {place}.\"",
	"\"I've told you everything I know.\"",
	"\"Nothing new since we last talked.\"",
}

-- "Fly with me." Terms, and the answers.
C.recruitOffer = {
	"\"Flying with you? I'd want {wage} cr an hour, and {fee} up front.\"",
	"\"Could do. {wage} an hour, {fee} cr to sign. Paid on time, or I walk.\"",
	"\"I'm listening. {fee} cr now and {wage} an hour after.\"",
}
C.recruitAccept = {
	"\"Deal. Forming up on you, {player}.\"",
	"\"Alright, boss. Lead the way.\"",
	"\"Signed. Don't get me killed.\"",
}
C.recruitDecline = {
	"\"Your loss.\"",
	"\"Offer stands, for now.\"",
}
-- Refusals, by S.canHire's reason or the speaker's mood.
C.recruitRefuse = {
	mood = {
		"\"Fly with you? I don't even like you.\"",
		"\"Not a chance. Earn some trust first.\"",
	},
	["not for hire"] = { "\"I've got my own orders. Not for sale.\"" },
	["leads its own crew"] = { "\"I run my own crew. I don't sign on with anyone.\"" },
	["squad full"] = { "\"You've already got a full wing. Come back when there's room.\"" },
	["not available"] = { "\"Can't right now.\"" },
	broke = { "\"Come back when you can cover the fee.\"" },
	any = { "\"No. Not today.\"" },
}

-- For a ship already in the player's squad.
C.hiredGreeting = {
	"\"On your wing, boss.\"",
	"\"Right behind you. What's the call?\"",
	"\"{name} standing by.\"",
}
C.dismiss = {
	"\"Understood. Good flying with you.\"",
	"\"Fair enough. Call me if you need me.\"",
}
C.goodbye = {
	"\"Safe flying.\"",
	"\"{name} out.\"",
	"\"Watch your six.\"",
}

-- Option labels, numbered in the window (1-9 to pick).
C.labels = {
	about = "Who are you?",
	banter = "How's it going?",
	rumor = "Heard anything interesting?",
	work = "Got any work?",
	recruit = "I could use another gun. Fly with me?",
	accept = "Deal. ({fee} cr now, {wage} cr/h)",
	decline = "Too rich for me.",
	dismiss = "You're released from the squad.",
	bye = "That's all. {player} out.",
	back = "Something else.",
}
C.work = {
	"\"Nothing I can hand off. Check the job board at {place}.\"",
	"\"Not yet. Ask me again another day.\"",
}

return C
