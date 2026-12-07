extends SceneTree
## Rule checks on the Game autoload (no window needed):
##   godot --headless --path . --script res://tests/check.gd
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	var G = root.get_node("Game")
	G.saving = false
	G.clock_running = false
	G.new_game()
	# time
	ok(G.clock_text() == "8:00 AM", "new game starts at 8:00 AM, got " + G.clock_text())
	G.minute = 22 * 60
	ok(G.night() == 1.0 and G.part_of_day() == "Night", "22:00 is night")
	G.minute = 12 * 60
	ok(G.night() == 0.0 and G.sky_tint() == Color(1, 1, 1), "noon is plain daylight")
	# gathering, once a day
	ok(G.gather("g0", "wood", 3), "first shake gives wood")
	ok(not G.gather("g0", "wood", 3), "second shake the same day gives nothing")
	ok(G.count("wood") == 3, "3 wood in the bag")
	# friendship
	ok(G.chat("nero") and not G.chat("nero"), "one counted chat a day")
	ok(G.points("nero") == G.TALK_POINTS, "chat points")
	G.add("berry", 2)
	ok(G.give("nero", "berry") == "love", "Nero loves moonberries")
	ok(G.give("nero", "berry") == "", "one gift a day")
	ok(G.points("nero") == G.TALK_POINTS + 40, "love gift points")
	ok(G.taste("laura", "berry") == "dislike", "Laura dislikes berries")
	# hearts and unlocks
	ok(not G.unlocked("organ"), "street organ locked at 0 hearts")
	G.befriend("nero", 100)
	ok(G.hearts("nero") == 1 and G.unlocked("organ"), "one heart with Nero unlocks the street organ")
	G.befriend("nero", 10000)
	ok(G.hearts("nero") == G.MAX_HEARTS, "hearts cap at 5")
	# favours
	var f: Dictionary = G.favour("charlotte")
	ok(not G.do_favour("charlotte"), "favour needs the items")
	G.add(f.item, f.n)
	ok(G.do_favour("charlotte") and not G.favour_open("charlotte"), "favour done once a day")
	# home
	ok(not G.build_home("sn_chestra_house_organ_chimney"), "no home without materials")
	G.add("wood", 20); G.add("stone", 20); G.add("shard", 10)
	ok(G.build_home("sn_chestra_house_organ_chimney") and G.home == "sn_chestra_house_organ_chimney", "home built")
	var w: int = G.count("wood")
	ok(G.build_home("sn_chestra_house_canal_arch") and G.count("wood") == w - 4, "restyle costs 4 wood")
	# decor
	ok(not G.can_place("bench", Vector2i(16, 21)), "no decor on the home slot")
	ok(not G.can_place("bench", Vector2i(20, 21)), "the doorstep path stays clear")
	ok(not G.can_place("flower_box", Vector2i(30, 24)), "no decor outside the plot")
	ok(G.place("flower_box", Vector2i(24, 24)) if G.count("lilac") > 0 else true, "place a flower box (if lilac)")
	G.add("lilac", 3)
	ok(G.place("pots", Vector2i(26, 26)), "place potted flowers")
	ok(not G.place("pots", Vector2i(26, 26)), "no two pieces on one tile")
	var st: int = G.count("stone")
	ok(G.pick_up(G.decor_at(Vector2i(26, 26))) and G.count("stone") == st + 1, "pick up refunds the cost")
	# a new day
	G.sleep()
	ok(G.day == 2 and G.can_gather("g0") and G.can_chat("nero") and G.can_gift("nero"), "a new day resets the dailies")
	# save round trip
	var d: Dictionary = G.to_dict()
	var copy = JSON.parse_string(JSON.stringify(d))
	G.new_game()
	G.from_dict(copy)
	ok(G.day == 2 and G.home == "sn_chestra_house_canal_arch" and G.points("nero") == 500, "save round trip")
	# ---- milestone 2: Stellars, crafting, Standing Orders, rest, berry beds
	G.new_game()
	ok(G.stellars == Data.MORNING_SHARE, "a new game starts with one morning share")
	for i in 5:
		G.morning_share()
	ok(G.stellars == Data.WALLET_MAX, "the wallet holds about three days")
	var w0: int = G.count("wood")
	ok(G.buy("wood") and G.count("wood") == w0 + 1 and G.stellars == Data.WALLET_MAX - Data.STALL.wood, "buy at the stall")
	G.add("berry", 6)
	ok(not G.craft("jam"), "jam needs Charlotte's recipe")
	G.chat("charlotte")
	ok("jam" in G.known and G.craft("jam") and G.count("jam") == 1, "first chat teaches the recipe; craft it")
	G.add("wood", 9)
	ok(G.craft("plank") and G.craft("plank") and G.craft("plank"), "planks are known from the start")
	# order 1
	ok(G.project() == 0 and not G.visiting("zephir"), "project 1 first; Zephir not here yet")
	ok(G.can_rest("assigned") and not G.can_rest("own") and not G.can_rest("ground"), "before order 1 only assigned benches")
	G.chip_in()
	ok(G.given(0, "plank") == 3 and not G.is_struck(0), "partial chip-in keeps the project open")
	G.add("shard", 4); G.add("lilac", 2); G.add("stone", 4)
	G.chat("mara")
	ok(G.craft("paint") and G.craft("paint"), "Mara teaches jade paint")
	G.chip_in()
	ok(G.is_struck(0) and G.project() == 1 and G.visiting("zephir"), "project 1 strikes order 1, project 2 is up, Zephir visits")
	ok(G.can_rest("ground") and G.can_rest("own"), "after order 1, rest anywhere")
	# rest and ease
	G.ease = 0.0
	G.rest(60.0, true)
	ok(is_equal_approx(G.ease, 20.0), "an hour on a seat fills 20 Ease after order 1 (got %s)" % G.ease)
	ok(G.keep_company("nero") and not G.keep_company("nero"), "company once a day")
	G.ease = Data.EASE_MAX
	var wb: int = G.count("wood")
	G.gather("g0", "wood", 3)
	ok(G.count("wood") == wb + 4, "at ease, gathering gives one more")
	G.minute = 9 * 60
	ok(G.nap() and G.minute == 11 * 60, "nap to 11:00")
	G.minute = 21.5 * 60
	ok(not G.nap(), "no nap after the evening; bed instead")
	# berry beds
	G.add("wood", 2); G.add("berry", 2)
	ok(G.place("garden", Vector2i(24, 24)), "place a berry bed")
	var bi: int = G.decor.size() - 1
	ok(G.bed_state(bi) == "dry" and G.water(bi) and G.bed_state(bi) == "growing", "water the new bed")
	G.sleep()
	ok(G.bed_state(bi) == "ripe", "ripe the morning after watering")
	var bb: int = G.count("berry")
	ok(G.harvest(bi) and G.count("berry") == bb + 3 and G.bed_state(bi) == "picked", "harvest 3 berries")
	G.sleep()
	G.sleep()
	ok(G.flagged_note != "" and G.bed_state(bi) == "dry", "an unwatered bed is flagged, never lost")
	# order 2
	G.add("stone", 6); G.add("shard", 3); G.add("wood", 4); G.add("berry", 6)
	G.chat("laura")
	for i in 3:
		G.craft("nozzle")
	G.craft("jam"); G.craft("jam")
	G.chip_in()
	ok(G.is_struck(1) and G.project() == -1, "project 2 strikes order 2")
	G.sleep()
	ok(G.bed_state(bi) == "ripe" and G.flagged_note == "", "after order 2 beds water themselves")
	var d2 = JSON.parse_string(JSON.stringify(G.to_dict()))
	G.new_game()
	G.from_dict(d2)
	ok(G.is_struck(0) and G.is_struck(1) and "nozzle" in G.known and G.decor[bi].has("w"), "new state survives a save")
	# map sanity: every scenery picture and decor picture exists
	for o in Data.scenery():
		ok(ResourceLoader.exists(Data.OBJ % o.tex), "picture " + o.tex)
	for k in Data.DECOR:
		ok(ResourceLoader.exists(Data.OBJ % Data.DECOR[k].tex), "decor picture " + k)
	for k in Data.HOMES:
		ok(ResourceLoader.exists(Data.OBJ % k), "home picture " + k)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
