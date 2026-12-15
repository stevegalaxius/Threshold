--[[
	How NPC captains word what they know when the player hails them
	(src/npc_chat.lua finds the facts, src/dialogs/chat.lua is the menu).
	Plain tables, no side effects.

	There is no small talk. Every answer is a fact from the simulation (the
	captain's own job, a wildcat crew in this system, what's said about
	you, now and then a story from the papers), worded through one of a
	few templates for its kind. A captain with nothing to tell says one
	short line, and the question drops off the menu.

	Templates are picked at random from a kind's list; `wary` lists (when
	present) are used by captains who don't think much of you. Tokens are
	filled from the fact: {item}, {from}, {to}, {place}, {amount}, {buy},
	{sell}, {faction}, {headline}, plus {name} (the captain's ship) and
	{player} (yours). Places come with their location.
]]
local C = {}

C.greeting = {
	hostile = { "\"Say what you want and get off my channel.\"" },
	wary = { "\"{name}. What is it?\"" },
	neutral = { "\"{name}, go ahead.\"" },
	friendly = { "\"{player}. Go ahead.\"" },
	trusted = { "\"{player}! Channel's always open for you.\"" },
	hired = { "\"{name} on your wing. Orders?\"" },
}

-- Facts, by kind.
C.fact = {
	haul = {
		"\"Hauling {amount} {item} from {from} to {to}. It's {buy} a unit there, {sell} where I'm going.\"",
		"\"{item} run, {from} to {to}. Going for {buy} at one end, {sell} at the other.\"",
	},
	haul_plain = {
		"\"Hauling {item} from {from} to {to}.\"",
	},
	mine = {
		"\"Cutting {item} out of the drill site off {from}. They take all we bring.\"",
		"\"Mining {item} for {from}. The site's still producing.\"",
	},
	wildcats = {
		"\"Wildcat crew's working out of {place}. {from} put a bounty on them.\"",
		"\"Stay clear of {place}, there's a wildcat nest. Or go collect {from}'s bounty.\"",
	},
	wildcats_hidden = {
		"\"Nobody's found it yet, but there's a wildcat crew somewhere off {place}. Ships keep going quiet out there.\"",
	},
	heat = {
		"\"Patrols around {place} are asking about you. I'd keep my hold clean.\"",
		"\"Your name came up at {place}. Police, not friends.\"",
	},
	disliked = {
		"\"{faction} doesn't like you much. You'll pay more at their docks.\"",
	},
	news = {
		"\"Saw the papers: {headline}. For what that's worth.\"",
		"\"You read the feed? {headline}. Matches what I've seen.\"",
		"\"Feed says {headline}. Don't believe all of it.\"",
	},
}
-- A captain that won't talk to you at all (hostile), before it cuts the channel.
C.refuseCall = {
	"\"Not talking to you. Channel closed.\"",
	"\"You've got a nerve. Get off my frequency.\"",
	"\"No.\"",
}

-- A captain too busy to stop (src/npc_chat.lua, Chat.busy).
C.busy = {
	fighting = { "\"Kind of busy getting shot at here!\"", "\"Not now! Weapons hot!\"" },
	docking = { "\"On approach, can't talk. Find me inside.\"", "\"Docking. Call me at the station.\"" },
	occupied = { "\"Can't stop right now. Call me later.\"" },
}
C.nothing = {
	"\"Nothing you can use.\"",
	"\"That's all I know.\"",
}
C.refuseInfo = { "\"Why would I tell you anything?\"" }
C.marked = { "\"Sending you the coordinates.\"", "\"Marked it for you.\"" }
C.notHere = { "\"That's not in this system. You'll have to find your own way.\"" }

-- Business: signing on.
C.recruitOffer = {
	"\"Flying with you? {wage} cr an hour, and {fee} up front.\"",
	"\"{fee} cr to sign, {wage} an hour after. Paid on time, or I walk.\"",
}
C.recruitAccept = { "\"Deal. Forming up on you, {player}.\"", "\"Signed. Lead the way.\"" }
C.recruitDecline = { "\"Your call.\"" }
C.recruitRefuse = {
	mood = { "\"Fly with you? Earn some trust first.\"" },
	["not for hire"] = { "\"I've got my own orders.\"" },
	["leads its own crew"] = { "\"I run my own crew. I don't sign on with anyone.\"" },
	["squad full"] = { "\"You've already got a full wing.\"" },
	broke = { "\"Come back when you can cover the fee.\"" },
	any = { "\"Not today.\"" },
}
C.dismiss = { "\"Understood. Call if you need me.\"" }

-- Orders to a hire (src/hires.lua): what it says when it takes one, and
-- when it can't.
C.ordered = {
	follow = { "\"Forming up on you.\"", "\"On your wing.\"" },
	hold = { "\"Holding here.\"", "\"I'll sit tight till you call.\"" },
	attack = { "\"Going in.\"", "\"Engaging your target.\"" },
	dock = { "\"Docking. I'll wait for you there.\"" },
	home = { "\"Heading home. Call me when you need me.\"" },
}
C.cantOrder = {
	["no target"] = { "\"Lock something first.\"" },
	["not here"] = { "\"I'm not out there with you.\"" },
	["no station here"] = { "\"Nowhere to dock around here.\"" },
	["no home"] = { "\"I don't have a home to go to.\"" },
	["own side"] = { "\"Those are my own people. Find someone else to do that.\"" },
	any = { "\"Can't do that.\"" },
}
C.goodbye = { "\"{name} out.\"", "\"Safe flying.\"" }

-- The player's lines, numbered in the window (1-9 to pick).
C.labels = {
	seen = "What have you seen out here?",
	mark = "Mark it for me.",
	business = "Business.",
	orders = "Orders.",
	follow = "Form up on me.",
	hold = "Hold here.",
	attack = "Take my target.",
	dock = "Dock and wait for me.",
	home = "Go home and wait.",
	recruit = "Fly with me. What's your price?",
	accept = "Deal. ({fee} cr now, {wage} cr/h)",
	decline = "Too rich for me.",
	dismiss = "You're released from the squad.",
	back = "Something else.",
	bye = "That's all. {player} out.",
}

return C
