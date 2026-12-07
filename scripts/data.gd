class_name Data
## Everything the prototype knows that is not code: the map, the neighbours and their lines, items, the home and
## decor catalogue. Positions are in tiles (48 px); an object's position is the bottom centre of its picture.

const TILE := 48
const W := 44
const H := 30

const OBJ := "res://assets/objects/%s.png"
const CHAR := "res://assets/chars/%s_walk.png"

# ---------------------------------------------------------------- ground
## Soon Row on Sonnet, behind the Station's Lemon Gardens (Nero, 7 Dec: "Use Sonnet, for now"; name from the design doc,
## docs/contrary-worlds/gdd.md): the Starchasers Sonnet kit's
## garden grass, gravel lanes, wet cobbles and canal water. Sonnet pictures (names starting "sn_") are drawn at SN_SCALE.
const SN_SCALE := 1.5
enum Ground { GRASS, DIRT, COBBLE, WATER, FLOWERS }
const GROUND_TEX := {
	Ground.GRASS: "res://assets/tiles/sn_stgr_grass_fill.png",
	Ground.DIRT: "res://assets/tiles/sn_garden_gravel_fill.png",
	Ground.COBBLE: "res://assets/tiles/sn_hbgr_wet_cobbles_fill.png",
	Ground.WATER: "res://assets/tiles/sn_canal_fill.png",
	Ground.FLOWERS: "res://assets/tiles/sn_garden_flowerbed_fill.png",
}

## [kind, x, y, w, h] painted in order over grass
const GROUND_RECTS := [
	[Ground.DIRT, 20, 5, 3, 6],     # Nero's lane down to the square
	[Ground.COBBLE, 17, 11, 10, 6], # the square
	[Ground.DIRT, 7, 13, 10, 2],    # west lane to Charlotte
	[Ground.DIRT, 27, 13, 9, 2],    # east lane to Laura
	[Ground.DIRT, 20, 17, 3, 4],    # south lane to your plot
	[Ground.DIRT, 20, 21, 3, 1],    # your doorstep path
	[Ground.DIRT, 10, 15, 2, 7],    # Mara's lane
	[Ground.DIRT, 7, 21, 5, 1],     # Mara's doorstep
	[Ground.WATER, 32, 3, 8, 5],    # the canal basin
	[Ground.WATER, 33, 2, 6, 1],
	[Ground.WATER, 33, 8, 5, 1],
	[Ground.FLOWERS, 17, 5, 2, 1],  # flowerbeds by the houses
	[Ground.FLOWERS, 23, 5, 2, 1],
	[Ground.FLOWERS, 5, 13, 2, 1],
	[Ground.FLOWERS, 37, 13, 2, 1],
]

## Your plot: decor goes on these tiles. The home slot is fixed (left side, door facing the plot).
const PLOT := Rect2i(16, 21, 12, 6)
const HOME_SLOT := Rect2i(16, 21, 4, 3)
const HOME_AT := Vector2(18.0, 24.0)
const HOME_DOOR := Vector2(18.0, 24.4)
const PLOT_SIGN := Vector2(23.6, 20.9)
const START := Vector2(21.5, 19.0)
const PLAYER := "aria"

# ---------------------------------------------------------------- items
const ITEMS := {
	"wood": {"name": "Wood", "icon": "wr_log_fallen"},
	"stone": {"name": "Stone", "icon": "wr_rock_small"},
	"shard": {"name": "Star Shard", "icon": "wr_crystal_single"},
	"berry": {"name": "Moonberries", "icon": "bush"},
	"lilac": {"name": "Lilac", "icon": "wr_bush_lilac_a"},
	# made at the workbench (icons are stand-ins from the props until the Art Office draws item pictures)
	"plank": {"name": "Plank", "icon": "fence"},
	"jam": {"name": "Moonberry Jam", "icon": "barrel"},
	"wreath": {"name": "Lilac Wreath", "icon": "flower_box"},
	"paint": {"name": "Jade Paint", "icon": "crystals"},
	"nozzle": {"name": "Misting Nozzle", "icon": "sn_chst3_water_pump"},
}
const ITEM_ORDER := ["wood", "stone", "shard", "berry", "lilac"]
const MADE_ORDER := ["plank", "jam", "wreath", "paint", "nozzle"]

# ---------------------------------------------------------------- the neighbourhood
## Static scenery. solid = [w, h] px footprint at the bottom of the picture (none = walk-through).
## gather = what you get when you shake / pick / chip it (once a day).
static func scenery() -> Array:
	var a := []
	# houses of the three neighbours (Chestra town houses)
	a.append({"tex": "sn_chestra_house_clock_house", "at": Vector2(21.5, 5.0), "solid": [130, 56], "door": "nero"})
	a.append({"tex": "sn_chestra_house_balcony_flowers", "at": Vector2(8.5, 13.0), "solid": [130, 56], "door": "charlotte"})
	a.append({"tex": "sn_chestra_house_round_attic", "at": Vector2(35.5, 13.0), "solid": [134, 56], "door": "laura"})
	a.append({"tex": "sn_chestra_house_lyre_shop", "at": Vector2(8.5, 21.0), "solid": [140, 56], "door": "mara"})
	# the lane's workbench and the canal stall
	a.append({"tex": "workbench", "at": Vector2(14.8, 12.7), "solid": [86, 22], "kind": "workbench"})
	a.append({"tex": "stall", "at": Vector2(29.6, 12.7), "solid": [100, 26], "kind": "stall"})
	# the square
	a.append({"tex": "sn_chgr_plaza_circle", "at": Vector2(21.5, 16.6)})
	a.append({"tex": "fountain", "at": Vector2(21.5, 15.6), "solid": [140, 56], "kind": "fountain"})
	a.append({"tex": "sn_chestra_bench", "at": Vector2(18.8, 12.4), "solid": [120, 20], "seat": "assigned"})
	a.append({"tex": "sn_chestra_bench", "at": Vector2(24.2, 12.4), "solid": [120, 20], "seat": "assigned"})
	a.append({"tex": "sn_chst3_poster_column", "at": Vector2(26.2, 12.2), "solid": [44, 18], "kind": "notice"})
	a.append({"tex": "sn_chst3_street_organ", "at": Vector2(25.4, 16.4), "solid": [100, 24]})
	a.append({"tex": "sn_chst3_flower_cart", "at": Vector2(17.9, 16.4), "solid": [110, 24]})
	for p in [Vector2(17.3, 11.4), Vector2(26.7, 16.9), Vector2(17.3, 16.9), Vector2(19.4, 5.6), Vector2(10.9, 13.1),
			Vector2(33.0, 13.1), Vector2(19.7, 20.9)]:
		a.append({"tex": "lamp_post", "at": p, "solid": [18, 12], "light": 1.0})
	a.append({"tex": "sn_canal_lantern_pole", "at": Vector2(31.6, 5.4), "light": 0.8})   # in the basin, standing in water
	# around the neighbours' houses
	a.append({"tex": "sn_chst3_bicycle", "at": Vector2(24.6, 5.4), "solid": [100, 18]})
	a.append({"tex": "sn_chst3_mailbox", "at": Vector2(18.6, 5.3), "solid": [30, 14]})
	a.append({"tex": "laundry", "at": Vector2(5.2, 11.6), "solid": [90, 14]})
	a.append({"tex": "sn_chst3_orange_tree", "at": Vector2(11.6, 11.6), "solid": [50, 20]})
	a.append({"tex": "sn_chst3_water_pump", "at": Vector2(13.2, 17.4), "solid": [50, 20]})
	a.append({"tex": "garden", "at": Vector2(38.6, 14.8), "solid": [64, 34]})
	a.append({"tex": "sn_chst3_cat_crate", "at": Vector2(38.4, 12.8), "solid": [60, 20]})
	a.append({"tex": "sn_chst3_music_stand", "at": Vector2(32.4, 11.2), "solid": [20, 12]})
	# the canal basin
	a.append({"tex": "lilypads", "at": Vector2(35.0, 5.4)})
	a.append({"tex": "sn_canal_lantern_raft", "at": Vector2(37.4, 4.6)})
	a.append({"tex": "sn_canal_rowboat", "at": Vector2(34.4, 7.8)})
	a.append({"tex": "sn_crit_cn_note_duck", "at": Vector2(37.8, 7.0)})
	a.append({"tex": "sn_canal_reeds_corner", "at": Vector2(32.2, 3.4)})
	a.append({"tex": "sn_canal_mooring_poles", "at": Vector2(39.6, 9.0), "solid": [40, 14]})
	a.append({"tex": "sn_crit_cn_hedgehog", "at": Vector2(9.2, 22.6)})
	a.append({"tex": "signpost", "at": PLOT_SIGN, "solid": [24, 12], "kind": "plot_sign"})
	a.append({"tex": "wr_boulder_moss", "at": Vector2(40.5, 27.6), "solid": [84, 40]})
	a.append({"tex": "wr_stump", "at": Vector2(3.5, 15.0), "solid": [36, 20]})
	a.append({"tex": "wr_fern_a", "at": Vector2(30.5, 20.0)})
	a.append({"tex": "wr_fern_b", "at": Vector2(9.5, 24.0)})
	a.append({"tex": "fern", "at": Vector2(14.5, 9.0)})
	# your plot's front fence east of the lane (your home closes the west side)
	for x in [24.5, 26.5]:
		a.append({"tex": "fence", "at": Vector2(x, 21.0), "solid": [82, 16]})
	# the tree line around the edge (scenery, not gathered)
	for x in range(1, W, 4):
		a.append({"tex": "tree_teal" if x % 8 == 1 else "tree_green", "at": Vector2(x + 0.5, 1.2), "solid": [40, 20]})
		a.append({"tex": "tree_green" if x % 8 == 1 else "tree_teal", "at": Vector2(x + 1.5, 30.2), "solid": [40, 20]})
	for y in range(5, H - 1, 4):
		a.append({"tex": "tree_green", "at": Vector2(0.4, y + 0.5), "solid": [40, 20]})
		a.append({"tex": "tree_teal", "at": Vector2(43.6, y + 1.5), "solid": [40, 20]})
	# things you can gather, back every morning
	var g := [
		["tree_green", Vector2(4.5, 5.0), "wood", 3], ["tree_green", Vector2(13.5, 7.2), "wood", 3],
		["tree_green", Vector2(28.5, 7.0), "wood", 3], ["tree_green", Vector2(3.0, 22.6), "wood", 3],
		["tree_teal", Vector2(11.5, 26.0), "wood", 3], ["tree_green", Vector2(31.5, 24.5), "wood", 3],
		["tree_teal", Vector2(38.5, 21.0), "wood", 3], ["tree_teal", Vector2(3.5, 19.0), "wood", 3],
		["tree_lilac", Vector2(27.5, 3.6), "lilac", 2], ["tree_lilac", Vector2(13.0, 21.6), "lilac", 2],
		["wr_rock_small", Vector2(12.6, 19.4), "stone", 2], ["wr_rock_small", Vector2(29.5, 18.6), "stone", 2],
		["wr_rock_wide", Vector2(4.5, 26.0), "stone", 3], ["wr_rock_small", Vector2(36.5, 25.0), "stone", 2],
		["wr_rock_wide", Vector2(40.0, 17.0), "stone", 3],
		["crystals", Vector2(30.0, 9.6), "shard", 2], ["crystal_tall", Vector2(41.0, 4.6), "shard", 1],
		["wr_crystal_cluster", Vector2(2.5, 9.5), "shard", 1],
		["bush", Vector2(15.5, 9.8), "berry", 3], ["bush", Vector2(26.5, 8.6), "berry", 3],
		["bush", Vector2(5.5, 17.6), "berry", 3], ["bush", Vector2(39.0, 19.4), "berry", 3],
		["wr_bush_lilac_a", Vector2(24.5, 7.6), "lilac", 2], ["wr_bush_lilac_a", Vector2(13.0, 15.9), "lilac", 2],
	]
	for i in g.size():
		var e: Array = g[i]
		var tree := String(e[0]).begins_with("tree")
		a.append({"tex": e[0], "at": e[1], "gather": e[2], "n": e[3], "key": "g%d" % i,
			"solid": [40, 20] if tree else ([30, 14] if e[2] in ["berry", "lilac"] else [40, 18])})
	return a

# ---------------------------------------------------------------- neighbours
## anchor: where they spend the day; door: where they go in at night. Lines use {me} for what they call you.
const NEIGHBORS := {
	"nero": {
		"name": "Nero", "door": Vector2(21.5, 5.5), "anchor": Vector2(23.0, 8.5),
		"loves": ["berry"], "likes": ["wood"], "dislikes": ["shard"],
		"lines": {
			0: ["Aria! Shore leave. No bridge, no meetings, no Laura with a clipboard. Well. Laura without a clipboard.",
				"I've found the best bench on the square. I'm not napping on it. I'm testing it. For the street.",
				"A tent? Bold. Very captain-of-you. I approve, and I'd also like to never sleep in one again."],
			1: ["I put a hammock behind my house. Don't tell Laura. She'll want to know what it's for.",
				"The street organ man taught me one song. I've played it nine times. Charlotte has started closing her window.",
				"You're good at this, Aria. Making a street feel like everyone's allowed to stop."],
			3: ["I know where everyone is right now. Charlotte's watering, Laura's counting, you're here. Mostly I notice the last one.",
				"Best plan I've had all week: walk to your plot, say hello, walk back slowly. Working perfectly.",
				"The square's too big when you're not on it. That's not a captain thing. That's just a thing."],
		},
		"morning": "Morning, Aria. I'm up. Technically. Spiritually I'm still in the hammock.",
		"evening": "The lanterns on the canal come on one by one. I tried to catch the moment. I napped through it.",
		"gift": {"love": "Moonberries? For me? ...Okay, this is the best thing that's happened all week. Don't tell anyone.",
			"like": "Wood! For the hammock frame. You understand me, Aria. Deeply.",
			"meh": "Thanks! I'll put it somewhere I'll definitely remember.", "dislike": "A star shard. Shiny. Looks like work. I'll keep it far away from me."},
		"favours": [{"item": "wood", "n": 5, "ask": "My hammock frame has a wobble. A captain's wobble. 5 Wood would fix it. Or I could ask Wilhelm. He's not here."},
			{"item": "berry", "n": 4, "ask": "Could you bring me 4 Moonberries? It's for... strategic reasons. Snack reasons."},
			{"item": "lilac", "n": 2, "ask": "2 Lilac? Laura says my house 'lacks warmth'. I think it lacks a nap, but fine."}],
		"thanks": "You did that for me? On shore leave? ...Thanks, Aria. Really. I'm writing this one down. In my head.",
		"unlocks": {1: "organ", 2: "fountain"},
		"teaches": "wreath",
	},
	"charlotte": {
		"name": "Charlotte", "door": Vector2(8.5, 13.5), "anchor": Vector2(11.5, 17.0),
		"loves": ["shard"], "likes": ["lilac"], "dislikes": ["wood"],
		"lines": {
			0: ["Oh! H-hello, Aria. I wasn't hiding. I was... observing the hedge.",
				"I lit my stove with a spark this morning. Just a little one. On purpose. Sonnet's stoves hum when they're happy.",
				"The tent at the end of the lane is yours? It's brave. Tents are very... flammable."],
			1: ["My hat blew into the pond again. The duck has opinions about it now.",
				"You can sit on my step if you want. I-it's a public step. Mostly.",
				"I counted the lanterns on the square. Three. Laura says four. Laura is wrong."],
			3: ["When you walk by, I don't jump anymore. I just... smile. That's new.",
				"I keep a little flame in a jar by the window. So you can find your way home. Not that you'd need it.",
				"Friedrich wrote me again. All formal. I wrote back 'I live on a lovely street on Sonnet now.' That's all."],
		},
		"morning": "M-morning! I'm awake. I've been awake for ages. Mostly.",
		"evening": "Evenings are my favourite. Everything glows a little, so I don't stand out.",
		"gift": {"love": "...Don't look at me right now. I'm happy, that's all.", "like": "I-it's fine. I'll put it somewhere. Somewhere nice.",
			"meh": "Thank you! I'll... think of a use.", "dislike": "Wood? Near me? That's... bold, Aria."},
		"favours": [{"item": "shard", "n": 2, "ask": "Could you find me 2 Star Shards? My jar-flame likes to have something to look at."},
			{"item": "stone", "n": 4, "ask": "I need 4 Stone for a fire ring. A proper, safe one. Very safe."},
			{"item": "lilac", "n": 2, "ask": "2 Lilac, maybe? For... no reason. A completely ordinary reason."}],
		"thanks": "You remembered? I mean, of course you did. I mean, thank you!",
		"unlocks": {1: "spire", 2: "piano"},
		"teaches": "jam",
	},
	"laura": {
		"name": "Laura", "door": Vector2(35.5, 13.5), "anchor": Vector2(31.0, 16.5),
		"loves": ["stone"], "likes": ["wood"], "dislikes": ["berry"],
		"lines": {
			0: ["Welcome to Soon Row, Aria. Forty-four steps wide, thirty deep. I checked.",
				"I brought my ledger on shore leave. Nero says that's the opposite of leave. Nero is right, but I won't say so.",
				"Your plot is twelve tiles by six. Plenty of room. I mean that warmly, not as a measurement."],
			1: ["Four lanterns on the square. Charlotte says three. I'm not going to argue. I'm going to count again.",
				"I fed the duck. One berry. Then four more. I've stopped logging the duck.",
				"You're good at this. Living, I mean. Not keeping score of it."],
			3: ["I left my ledger inside today. On purpose. My hands don't know what to do.",
				"Average visits from you per day: one. I'd like to raise the average. That's all.",
				"The lane feels balanced with you in it. That's the highest thing I can say about anything."],
		},
		"morning": "Good morning. Sunrise was at six-oh-two. You missed it. It was very good.",
		"evening": "Evening tally: one sunset, three lanterns lit so far, one Aria. All accounted for.",
		"gift": {"love": "This doesn't go in the ledger. This goes on my desk.", "like": "Logged with gratitude. Page twelve.",
			"meh": "Noted. Kindly.", "dislike": "Berries. Sticky. Uncountable. ...Thank you, though."},
		"favours": [{"item": "wood", "n": 6, "ask": "I'm building a shelf for the ledgers. I need 6 Wood. Exactly six."},
			{"item": "shard", "n": 1, "ask": "One Star Shard, please. My desk lamp keeps flickering and it's ruining my columns."},
			{"item": "stone", "n": 3, "ask": "3 Stone for my garden edge. The beans keep wandering."}],
		"thanks": "Received in full and on time. You have no idea how much that means. Well. Now you do.",
		"unlocks": {1: "well", 2: "poster"},
		"teaches": "nozzle",
	},
	"mara": {
		"name": "Mara", "door": Vector2(8.5, 21.5), "anchor": Vector2(11.0, 18.5),
		"loves": ["paint", "stone"], "likes": ["wood", "plank"], "dislikes": ["lilac"],
		"lines": {
			0: ["ARIA! Hi! I found a rock shaped exactly like a fist. Sonnet is the BEST.",
				"Nothing here needs hitting. I checked twice. I'm going to paint instead. Everything. Jade.",
				"Nadir would hate this street. Too quiet. I'm writing him about it. Six pages so far."],
			1: ["Laura says I can't paint the canal. I said 'yet'. She wrote 'yet' down. We're friends now.",
				"I fixed Charlotte's gate. Then I fixed it again because I fixed it too hard the first time.",
				"Do you ever just sit? I tried. I lasted a whole song on the organ. That's a record."],
			3: ["If anyone ever bothers you, Aria, you tell me. Not to hit them. Just... so I know. Okay, maybe a little.",
				"Nadir wrote back. One line. 'Glad you have a street.' I read it forty times. Don't tell anyone.",
				"Fixed things are the best kind of things. This street's getting fixed. You're doing that."],
		},
		"morning": "MORNING! Sorry. Morning. I've been up since the bell. Want to race to the fountain?",
		"evening": "The lanterns hum here. Did you know? I hummed back. Now they hum louder. We're winning.",
		"gift": {"love": "BEST. DAY. I'm telling Nadir. He'll be so jealous.", "like": "Ooh! Can I hit things with it? No? Still great!",
			"meh": "Thanks, Aria! I'll find a use. Probably a loud one.", "dislike": "Flowers? For ME? They're... very delicate. I'm scared I'll squish them."},
		"favours": [{"item": "stone", "n": 5, "ask": "I need 5 Stone. For a wall. A small one. Around my other wall."},
			{"item": "plank", "n": 2, "ask": "Bring me 2 Planks? My door and I had a disagreement. The door lost."},
			{"item": "wood", "n": 4, "ask": "4 Wood, please! I'm building a practice dummy. A friendly one. With a hat."}],
		"thanks": "You're the BEST neighbour. I'm putting that on a sign. In jade.",
		"unlocks": {1: "pump", 2: "jade_bench"},
		"teaches": "paint",
	},
	"zephir": {
		"name": "Zephir", "door": Vector2(26.6, 10.4), "anchor": Vector2(23.5, 17.8), "visitor": true,
		"loves": ["nozzle", "jam"], "likes": ["shard"], "dislikes": ["stone"],
		"lines": {
			0: ["Aria. I came over from the Station to look at the water. The misting line runs on a timetable nobody reads.",
				"The Orders say gardens are watered daily or flagged. I've done the maths. Rain doesn't read orders either.",
				"Half-finished is a phase, not a failure. The rain timetable is in that phase. Has been for a while."],
			1: ["I wrote my sister about Soon Row. I didn't finish the letter. That means I liked it.",
				"If the nozzles go on the Station's line, the gardens water themselves. Then nobody gets flagged. Ever.",
				"You're the only one who asks how the calculation's going. It's going. Thank you for asking."],
			3: ["Their light left ages ago. Everything we see is late. I feel less late, here.",
				"I keep a spare hammock rope. In case someone needs one. Nero has asked twice.",
				"I'd stay longer, if someone asked. That was a hint. I'm not good at hints."],
		},
		"morning": "Good morning. The Station bell rang at six exactly. The trains, as usual, are coming soon.",
		"evening": "I should catch the evening train back. It'll come soon. It always says soon.",
		"gift": {"love": "I've been theorising about one of these for weeks. You read my notes?", "like": "Interesting. I'll study it. Eventually.",
			"meh": "Thank you. I'll file it under 'kind'.", "dislike": "A rock. I'll... calculate its purpose."},
		"favours": [{"item": "shard", "n": 2, "ask": "2 Star Shards? They focus the mist. In theory. I'd like to finish the theory."}],
		"thanks": "That closes one variable. Thank you, Aria.",
		"unlocks": {},
	},
}
const NEIGHBOR_ORDER := ["nero", "charlotte", "laura", "mara"]
## Visitors have no house: they come to the square while their project runs (Zephir, project 2).
const VISITORS := ["zephir"]
const PLAZA := Vector2(21.5, 13.0)

# ---------------------------------------------------------------- home and decor
## size = footprint in tiles; solid = blocks walking; light = glows at night; unlock = "<neighbour>:<hearts>"
const HOMES := {
	"sn_chestra_house_organ_chimney": {"name": "Organ-Pipe House", "cost": {"wood": 12, "stone": 8, "shard": 3}},
	"sn_chestra_house_canal_arch": {"name": "Wisteria Arch House", "cost": {"wood": 12, "stone": 8, "shard": 3}},
}
const HOME_ORDER := ["sn_chestra_house_organ_chimney", "sn_chestra_house_canal_arch"]
const RESTYLE_COST := {"wood": 4}

const DECOR := {
	"flower_box": {"name": "Flower box", "tex": "flower_box", "size": Vector2i(1, 1), "solid": true, "cost": {"wood": 2, "lilac": 1}},
	"pots": {"name": "Potted flowers", "tex": "pots", "size": Vector2i(1, 1), "solid": true, "cost": {"stone": 1, "lilac": 1}},
	"bench": {"name": "Chestra bench", "tex": "sn_chestra_bench", "size": Vector2i(3, 1), "solid": true, "cost": {"wood": 4}, "seat": true},
	"lamp": {"name": "Street lamp", "tex": "lamp_post", "size": Vector2i(1, 1), "solid": true, "cost": {"stone": 2, "shard": 1}, "light": 1.0},
	"cafe": {"name": "Café table", "tex": "sn_cafe_table", "size": Vector2i(3, 1), "solid": true, "cost": {"wood": 3, "stone": 1}, "seat": true},
	"stand": {"name": "Music stand", "tex": "sn_chst3_music_stand", "size": Vector2i(1, 1), "solid": true, "cost": {"wood": 2}},
	"orange": {"name": "Orange tree tub", "tex": "sn_chst3_orange_tree", "size": Vector2i(2, 1), "solid": true, "cost": {"wood": 3, "berry": 2}},
	"garden": {"name": "Berry bed", "tex": "garden", "size": Vector2i(2, 1), "solid": true, "cost": {"wood": 2, "berry": 2}, "bed": true},
	"stones": {"name": "Stepping stone", "tex": "wr_stepping_stone_a", "size": Vector2i(1, 1), "solid": false, "cost": {"stone": 1}, "flat": true},
	"mailbox": {"name": "Mailbox", "tex": "sn_chst3_mailbox", "size": Vector2i(1, 1), "solid": true, "cost": {"stone": 2}},
	"bicycle": {"name": "Bicycle", "tex": "sn_chst3_bicycle", "size": Vector2i(3, 1), "solid": true, "cost": {"stone": 2, "wood": 1}},
	"pump": {"name": "Water pump", "tex": "sn_chst3_water_pump", "size": Vector2i(2, 1), "solid": true, "cost": {"stone": 4}, "unlock": "mara:1"},
	"jade_bench": {"name": "Jade bench", "tex": "sn_chestra_bench", "size": Vector2i(3, 1), "solid": true, "cost": {"plank": 2, "paint": 1}, "seat": true, "jade": true, "unlock": "mara:2"},
	"cart": {"name": "Flower cart", "tex": "sn_chst3_flower_cart", "size": Vector2i(3, 1), "solid": true, "cost": {"wood": 4, "lilac": 2}},
	"organ": {"name": "Street organ", "tex": "sn_chst3_street_organ", "size": Vector2i(3, 1), "solid": true, "cost": {"wood": 6, "shard": 2}, "unlock": "nero:1"},
	"spire": {"name": "Shard spire", "tex": "crystal_tall", "size": Vector2i(1, 1), "solid": true, "cost": {"shard": 3}, "light": 0.5, "unlock": "charlotte:1"},
	"piano": {"name": "Garden piano", "tex": "sn_chst3_piano", "size": Vector2i(3, 1), "solid": true, "cost": {"wood": 8, "shard": 2}, "unlock": "charlotte:2"},
	"well": {"name": "Well", "tex": "well", "size": Vector2i(2, 1), "solid": true, "cost": {"stone": 6, "wood": 2}, "unlock": "laura:1"},
	"poster": {"name": "Poster column", "tex": "sn_chst3_poster_column", "size": Vector2i(1, 1), "solid": true, "cost": {"stone": 3, "wood": 1}, "unlock": "laura:2"},
	"fountain": {"name": "Little fountain", "tex": "fountain", "size": Vector2i(3, 2), "solid": true, "cost": {"stone": 10, "shard": 4}, "unlock": "nero:2"},
}
const DECOR_ORDER := ["flower_box", "pots", "bench", "lamp", "cafe", "stand", "orange", "garden", "stones", "mailbox",
	"bicycle", "cart", "pump", "jade_bench", "organ", "spire", "piano", "well", "poster", "fountain"]

const TIPS := [
	"SOON ROW NOTICE COLUMN",
	"Shake trees for wood, chip rocks for stone, pick shards, berries and lilac. Everything grows back by morning.",
	"Build your home at the sign by your plot, then decorate it. New pieces unlock as friendships grow.",
	"Say hello to your neighbours once a day. They like gifts, and each has a small favour to ask.",
	"Go to bed in your tent or home to start a new day, whenever you like. The game saves when you sleep.",
]

static func cost_text(cost: Dictionary) -> String:
	var parts := []
	for k in ITEM_ORDER + MADE_ORDER:
		if cost.has(k):
			parts.append("%d %s" % [cost[k], ITEMS[k].name])
	return ", ".join(parts)

# ---------------------------------------------------------------- the workbench
## Recipes come from neighbours (the first chat with each teaches one); the plank is known from the start.
const RECIPES := {
	"plank": {"needs": {"wood": 3}, "from": ""},
	"wreath": {"needs": {"lilac": 3}, "from": "nero"},
	"jam": {"needs": {"berry": 3}, "from": "charlotte"},
	"nozzle": {"needs": {"stone": 2, "shard": 1}, "from": "laura"},
	"paint": {"needs": {"shard": 2, "lilac": 1}, "from": "mara"},
}
const RECIPE_ORDER := ["plank", "wreath", "jam", "nozzle", "paint"]

# ---------------------------------------------------------------- Stellars
## Sonnet's money is never scarce: a free share every morning, a wallet that holds about three days.
const MORNING_SHARE := 30
const WALLET_MAX := 90
## The canal stall on the east lane: flat prices, shown plainly.
const STALL := {"wood": 5, "stone": 6, "berry": 4, "lilac": 4, "shard": 15}

# ---------------------------------------------------------------- the Standing Orders (design doc section 4)
## Every order is a mild cozy-game chore. A finished neighbourhood project strikes one out. The prototype has the
## first two projects; the rest show on the board as "later".
const ORDERS := [
	{"text": "Residents rest only at assigned benches.", "note": "Mara: sit anywhere. Every seat on this lane is jade now. Jade means yes."},
	{"text": "Gardens are watered daily or flagged.", "note": "Zephir: the rain keeps its own timetable now. Nobody gets flagged."},
	{"text": "Shops keep MainQuest hours.", "note": ""},
	{"text": "Storage: one regulation crate per crew member.", "note": ""},
	{"text": "Lights out at 22:00.", "note": ""},
	{"text": "Requests are due today.", "note": ""},
	{"text": "Absent crew are reported.", "note": ""},
]
const PROJECTS := [
	{"order": 0, "lead": "mara", "name": "Jade benches", "needs": {"plank": 3, "paint": 2, "stone": 4},
		"pitch": "Mara wants to paint the lane's benches jade, one for every house. Then nobody can say which bench is assigned.",
		"done": ["DONE! Jade benches, all of them. Look at them. LOOK at them, Aria.", "Sit wherever you want now. The Wardens can't tell which one's assigned. Neither can I. That's the point."]},
	{"order": 1, "lead": "zephir", "name": "Rain timetable", "needs": {"nozzle": 3, "wood": 4, "jam": 2},
		"pitch": "Zephir wants to put misting nozzles on the Station's line, so the gardens water themselves. The jam is for the line crew.",
		"done": ["The nozzles are on the line. The rain has a timetable now, and the timetable is 'when it's needed'.", "Your berry bed waters itself. Mine too, if I had one. I might get one. I might stay."]},
]

## The Punctuality Wardens: two cyan lights under clock faces stuck at 06:00. They only ever remind.
const WARDENS := [
	{"tex": "res://assets/wardens/warden_a.png", "at": Vector2(27.5, 13.3), "name": "Warden of Benches"},
	{"tex": "res://assets/wardens/warden_b.png", "at": Vector2(24.9, 19.5), "name": "Warden of Gardens"},
]
const WARDEN_LINES := {
	0: "Standing Order 1: residents rest only at assigned benches. The assigned benches are on the square. Thank you for your compliance.",
	1: "Standing Order 2: gardens are watered daily or flagged. Flagging is administrative. Nothing is lost. Please water anyway.",
	4: "Standing Order 5: lights out at 22:00. Kindly consider your pillow.",
	"done": "My clock still says 06:00. It has said 06:00 for a long time. Today it feels... less important. Good day, resident.",
}

## Rest pays bond and Ease. Ease is a soft daily bar; full, it makes the day's gathering a little kinder.
const EASE_MAX := 100
const COMPANY_POINTS := 15
const COMPANY_LINES := {
	"nero": "Best seat on the lane. I'm not napping. I'm watching the clouds with my eyes closed.",
	"charlotte": "If I sit very still, the evening glows and I don't stand out at all. It's nice. With you, I mean.",
	"laura": "I counted the clouds. Then I stopped. You make it easy to stop.",
	"mara": "All that sky and not one thing to hammer. Huh. It's nice, actually.",
	"zephir": "Everything we see up there is late. Feels less lonely, being late, with you.",
}
const JADE := Color(0.55, 1.0, 0.78)
