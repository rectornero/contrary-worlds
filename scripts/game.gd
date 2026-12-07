extends Node
## Autoload "Game": the whole save (bag, friendships, the clock, your home and decor) and the rules on it.
## The world (main.gd) only reads and calls this; every number a test checks lives here or in data.gd.

signal changed
signal toast(text: String)
signal day_started(day: int)
signal late_night
signal hearts_up(id: String, hearts: int)
signal order_struck(index: int)
signal learned(recipe: String)

const SAVE_PATH := "user://contrary_worlds.json"
const DAY_START := 6 * 60          # 6:00
const NEW_GAME_START := 8 * 60     # the first morning starts at 8:00
const LATEST := 26 * 60            # the night stops at 2:00 and waits for you to go to bed (no fainting, no penalty)
const MINUTES_PER_SECOND := 2.0    # a full day (6:00 to 2:00) is 10 real minutes
const POINTS_PER_HEART := 100
const MAX_HEARTS := 5
const TALK_POINTS := 10
const GIFT_POINTS := {"love": 40, "like": 20, "meh": 10, "dislike": 2}
const FAVOUR_POINTS := 30

var day := 1
var minute := float(NEW_GAME_START)
var bag := {}
var friends := {}            # id -> points
var talked := {}             # id -> day of the last chat
var gifted := {}             # id -> day of the last gift
var favour_day := {}         # id -> day the favour was done
var picked := {}             # gather key -> day it was picked
var home := ""               # "" = the tent; else a key of Data.HOMES
var decor := []              # [{"id": .., "x": .., "y": ..}] top-left tile of the footprint
var intro_seen := false
var stellars := Data.MORNING_SHARE
var known := ["plank"]       # recipes
var ease := 0.0
var company := {}            # id -> day you last kept them company
var progress := {}           # project index (as string) -> {item: n given}
var struck := {}             # order index (as string) -> day it was struck
var met := {}                # id -> true once you've had a first chat (teaches their recipe)
var flagged_note := ""       # the Warden's morning note about unwatered beds

var clock_running := true
var saving := true           # tests switch it off
var _late_sent := false

func _ready() -> void:
	_actions()
	if OS.get_environment("CW_FRESH") == "":
		load_save()

func _process(delta: float) -> void:
	if not clock_running:
		return
	minute = minf(minute + delta * MINUTES_PER_SECOND, LATEST)   # the clock waits at 2:00 until you go to bed
	if minute >= LATEST and not _late_sent:
		_late_sent = true
		late_night.emit()

# ---------------------------------------------------------------- time
func hour() -> float:
	return fmod(minute / 60.0, 24.0)

func clock_text() -> String:
	var m := int(minute) % (24 * 60)
	var h := m / 60
	var mm := m % 60
	var ap := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ap]

func part_of_day() -> String:
	var h := hour()
	if h >= 5 and h < 11:
		return "Morning"
	if h >= 11 and h < 17:
		return "Afternoon"
	if h >= 17 and h < 21:
		return "Evening"
	return "Night"

## 0 in full daylight, 1 at deep night; dusk and dawn ramp between.
func night() -> float:
	var h := minute / 60.0
	if h < 6.5:
		return clampf((6.5 - h) / 2.0, 0.0, 1.0)
	if h < 17.5:
		return 0.0
	return clampf((h - 17.5) / 3.0, 0.0, 1.0)

## The colour the whole world is multiplied by.
func sky_tint() -> Color:
	var h := minute / 60.0
	var day_c := Color(1, 1, 1)
	var dawn := Color(0.86, 0.8, 0.92)
	var dusk := Color(1.0, 0.8, 0.66)
	var deep := Color(0.34, 0.38, 0.64)
	if h < 6.5:
		return deep.lerp(dawn, clampf((h - 4.5) / 2.0, 0.0, 1.0))
	if h < 8.0:
		return dawn.lerp(day_c, (h - 6.5) / 1.5)
	if h < 17.0:
		return day_c
	if h < 19.0:
		return day_c.lerp(dusk, (h - 17.0) / 2.0)
	return dusk.lerp(deep, clampf((h - 19.0) / 2.0, 0.0, 1.0))

func sleep() -> void:
	var yesterday := day
	day += 1
	minute = DAY_START + 60   # wake at 7:00
	_late_sent = false
	ease = 0.0
	_flag_beds(yesterday)
	morning_share()
	save()
	day_started.emit(day)
	changed.emit()

# ---------------------------------------------------------------- bag
func count(item: String) -> int:
	return int(bag.get(item, 0))

func add(item: String, n: int) -> void:
	bag[item] = count(item) + n
	changed.emit()

func can_pay(cost: Dictionary) -> bool:
	for k in cost:
		if count(k) < int(cost[k]):
			return false
	return true

func pay(cost: Dictionary) -> bool:
	if not can_pay(cost):
		return false
	for k in cost:
		bag[k] = count(k) - int(cost[k])
	changed.emit()
	return true

func refund(cost: Dictionary) -> void:
	for k in cost:
		bag[k] = count(k) + int(cost[k])
	changed.emit()

# ---------------------------------------------------------------- gathering
func can_gather(key: String) -> bool:
	return int(picked.get(key, -1)) != day

func gather(key: String, item: String, n: int) -> bool:
	if not can_gather(key):
		return false
	picked[key] = day
	if at_ease():
		n += 1
	add(item, n)
	toast.emit("+%d %s" % [n, Data.ITEMS[item].name])
	return true

# ---------------------------------------------------------------- friendship
func points(id: String) -> int:
	return int(friends.get(id, 0))

func hearts(id: String) -> int:
	return mini(MAX_HEARTS, points(id) / POINTS_PER_HEART)

func befriend(id: String, n: int) -> void:
	var before := hearts(id)
	friends[id] = mini(points(id) + n, MAX_HEARTS * POINTS_PER_HEART)
	var after := hearts(id)
	changed.emit()
	if after > before:
		hearts_up.emit(id, after)

func can_chat(id: String) -> bool:
	return int(talked.get(id, -1)) != day

## The first chat of the day counts; later ones just talk.
func chat(id: String) -> bool:
	if not can_chat(id):
		return false
	talked[id] = day
	befriend(id, TALK_POINTS)
	if not met.has(id):
		met[id] = true
		var r: String = Data.NEIGHBORS[id].get("teaches", "")
		if r != "" and not r in known:
			known.append(r)
			learned.emit(r)
	return true

func can_gift(id: String) -> bool:
	return int(gifted.get(id, -1)) != day

func taste(id: String, item: String) -> String:
	var n: Dictionary = Data.NEIGHBORS[id]
	if item in n.loves:
		return "love"
	if item in n.likes:
		return "like"
	if item in n.dislikes:
		return "dislike"
	return "meh"

## Returns the reaction ("love", "like", "meh", "dislike") or "" if it could not be given.
func give(id: String, item: String) -> String:
	if not can_gift(id) or count(item) < 1:
		return ""
	bag[item] = count(item) - 1
	gifted[id] = day
	var t := taste(id, item)
	befriend(id, GIFT_POINTS[t])
	return t

func favour(id: String) -> Dictionary:
	var list: Array = Data.NEIGHBORS[id].favours
	return list[(day - 1 + Data.NEIGHBOR_ORDER.find(id)) % list.size()]

func favour_open(id: String) -> bool:
	return int(favour_day.get(id, -1)) != day

func do_favour(id: String) -> bool:
	var f := favour(id)
	if not favour_open(id) or count(f.item) < int(f.n):
		return false
	bag[f.item] = count(f.item) - int(f.n)
	favour_day[id] = day
	befriend(id, FAVOUR_POINTS)
	return true

## Is a decor piece unlocked? ("aria:1" = Aria at one heart)
func unlocked(decor_id: String) -> bool:
	var u: String = Data.DECOR[decor_id].get("unlock", "")
	if u == "":
		return true
	var p := u.split(":")
	return hearts(p[0]) >= int(p[1])

# ---------------------------------------------------------------- home and decor
func build_home(style: String) -> bool:
	var cost: Dictionary = Data.HOMES[style].cost if home == "" else Data.RESTYLE_COST
	if style == home or not pay(cost):
		return false
	home = style
	save()
	changed.emit()
	return true

func footprint(id: String, at: Vector2i) -> Rect2i:
	return Rect2i(at, Data.DECOR[id].size)

func occupied(r: Rect2i, ignore := -1) -> bool:
	if r.intersects(Data.HOME_SLOT):
		return true
	for i in decor.size():
		if i == ignore:
			continue
		var d: Dictionary = decor[i]
		if r.intersects(footprint(d.id, Vector2i(d.x, d.y))):
			return true
	return false

func can_place(id: String, at: Vector2i) -> bool:
	var r := footprint(id, at)
	if not Data.PLOT.encloses(r):
		return false
	if r.intersects(Rect2i(20, 21, 3, 1)):   # keep the doorstep path from the gate clear
		return false
	return not occupied(r)

func place(id: String, at: Vector2i) -> bool:
	if not unlocked(id) or not can_place(id, at) or not pay(Data.DECOR[id].cost):
		return false
	decor.append({"id": id, "x": at.x, "y": at.y, "d": day})
	changed.emit()
	return true

func decor_at(tile: Vector2i) -> int:
	for i in range(decor.size() - 1, -1, -1):
		var d: Dictionary = decor[i]
		if footprint(d.id, Vector2i(d.x, d.y)).has_point(tile):
			return i
	return -1

## Picking a piece back up returns everything it cost.
func pick_up(i: int) -> bool:
	if i < 0 or i >= decor.size():
		return false
	var d: Dictionary = decor[i]
	decor.remove_at(i)
	refund(Data.DECOR[d.id].cost)
	return true

# ---------------------------------------------------------------- Stellars and the stall
func morning_share() -> void:
	var before := stellars
	stellars = mini(Data.WALLET_MAX, stellars + Data.MORNING_SHARE)
	if stellars > before:
		toast.emit("Morning share: +%d Stellars" % (stellars - before))
	changed.emit()

func buy(item: String) -> bool:
	var price: int = Data.STALL.get(item, 0)
	if price <= 0 or stellars < price:
		return false
	stellars -= price
	add(item, 1)
	return true

# ---------------------------------------------------------------- the workbench
func can_craft(r: String) -> bool:
	return r in known and can_pay(Data.RECIPES[r].needs)

func craft(r: String) -> bool:
	if not can_craft(r):
		return false
	pay(Data.RECIPES[r].needs)
	add(r, 1)
	return true

# ---------------------------------------------------------------- the Standing Orders
func is_struck(order: int) -> bool:
	return struck.has(str(order))

## The project on the board now: the first whose order still stands (-1 when all prototype projects are done).
func project() -> int:
	for i in Data.PROJECTS.size():
		if not is_struck(Data.PROJECTS[i].order):
			return i
	return -1

func given(p: int, item: String) -> int:
	return int(progress.get(str(p), {}).get(item, 0))

func project_done(p: int) -> bool:
	for k in Data.PROJECTS[p].needs:
		if given(p, k) < int(Data.PROJECTS[p].needs[k]):
			return false
	return true

## Give what you have towards the current project. Returns how many things went in; strikes the order when complete.
func chip_in() -> int:
	var p := project()
	if p < 0:
		return 0
	var pr: Dictionary = progress.get(str(p), {})
	var n := 0
	for k in Data.PROJECTS[p].needs:
		var want: int = int(Data.PROJECTS[p].needs[k]) - int(pr.get(k, 0))
		var put := mini(want, count(k))
		if put > 0:
			bag[k] = count(k) - put
			pr[k] = int(pr.get(k, 0)) + put
			n += put
	progress[str(p)] = pr
	if project_done(p):
		var o: int = Data.PROJECTS[p].order
		struck[str(o)] = day
		befriend(Data.PROJECTS[p].lead, 50)
		save()
		order_struck.emit(o)
	changed.emit()
	return n

## Visitors come once the project they lead is on the board (or done).
func visiting(id: String) -> bool:
	for i in Data.PROJECTS.size():
		if Data.PROJECTS[i].lead == id:
			return i <= project() or project() < 0
	return true

# ---------------------------------------------------------------- rest
## "assigned" seats (the square's benches) always work; your own seats and the ground only once order 1 is struck.
func can_rest(kind: String) -> bool:
	return kind == "assigned" or is_struck(0)

## Sitting for some game minutes fills Ease; seats pay double once order 1 is struck ("every seat pays").
func rest(game_minutes: float, seat: bool) -> void:
	var was := at_ease()
	var rate := 1.0 / 6.0
	if seat and is_struck(0):
		rate *= 2.0
	ease = minf(Data.EASE_MAX, ease + game_minutes * rate)
	if at_ease() and not was:
		toast.emit("You're at ease: gathering gives +1 for the rest of the day.")
	changed.emit()

func at_ease() -> bool:
	return ease >= Data.EASE_MAX

func can_keep_company(id: String) -> bool:
	return int(company.get(id, -1)) != day

func keep_company(id: String) -> bool:
	if not can_keep_company(id):
		return false
	company[id] = day
	befriend(id, Data.COMPANY_POINTS)
	ease = minf(Data.EASE_MAX, ease + 20.0)
	return true

## A nap moves time to the next part of the day (11:00, 17:00, 21:00) and never past the evening.
func nap_target() -> float:
	for h in [11.0, 17.0, 21.0]:
		if minute < h * 60.0 - 1.0:
			return h * 60.0
	return -1.0

func nap() -> bool:
	var t := nap_target()
	if t < 0:
		return false
	minute = t
	ease = minf(Data.EASE_MAX, ease + 15.0)
	changed.emit()
	return true

# ---------------------------------------------------------------- berry beds
## A bed grows overnight after a watering (or always, once order 2 is struck). Plants never die.
func bed_state(i: int) -> String:
	var d: Dictionary = decor[i]
	if int(d.get("p", -1)) == day:
		return "picked"
	var planted := int(d.get("d", 0))
	if planted < day and (is_struck(1) or int(d.get("w", -9)) == day - 1):
		return "ripe"
	if not is_struck(1) and int(d.get("w", -9)) != day:
		return "dry"
	return "growing"

func water(i: int) -> bool:
	if bed_state(i) != "dry":
		return false
	decor[i]["w"] = day
	changed.emit()
	return true

func harvest(i: int) -> bool:
	if bed_state(i) != "ripe":
		return false
	decor[i]["p"] = day
	add("berry", 3)
	toast.emit("+3 Moonberries")
	return true

func _flag_beds(yesterday: int) -> void:
	flagged_note = ""
	if is_struck(1):
		return
	var n := 0
	for d in decor:
		if Data.DECOR[d.id].get("bed", false) and int(d.get("w", -9)) != yesterday and int(d.get("d", 0)) < yesterday + 1:
			n += 1
	if n > 0:
		flagged_note = "Warden of Gardens: %d bed%s unwatered yesterday, flagged per Standing Order 2. Nothing is lost. Please water anyway." % [n, "" if n == 1 else "s"]

# ---------------------------------------------------------------- save
func to_dict() -> Dictionary:
	return {"v": 1, "day": day, "minute": minute, "bag": bag, "friends": friends, "talked": talked, "gifted": gifted,
		"favour_day": favour_day, "picked": picked, "home": home, "decor": decor, "intro_seen": intro_seen,
		"stellars": stellars, "known": known, "ease": ease, "company": company, "progress": progress, "struck": struck,
		"met": met}

func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", 1))
	minute = float(d.get("minute", NEW_GAME_START))
	bag = d.get("bag", {})
	friends = d.get("friends", {})
	talked = d.get("talked", {})
	gifted = d.get("gifted", {})
	favour_day = d.get("favour_day", {})
	picked = d.get("picked", {})
	home = String(d.get("home", ""))
	decor = d.get("decor", [])
	intro_seen = bool(d.get("intro_seen", false))
	stellars = int(d.get("stellars", Data.MORNING_SHARE))
	known = d.get("known", ["plank"])
	ease = float(d.get("ease", 0.0))
	company = d.get("company", {})
	progress = d.get("progress", {})
	struck = d.get("struck", {})
	met = d.get("met", {})
	for dd in decor:   # JSON brings numbers back as floats
		for k in ["x", "y", "d", "w", "p"]:
			if dd.has(k):
				dd[k] = int(dd[k])
	changed.emit()

func save() -> void:
	if not saving:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict()))

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var t := FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(t)
	if d is Dictionary:
		from_dict(d)

func new_game() -> void:
	from_dict({})
	_late_sent = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()

# ---------------------------------------------------------------- input
func _actions() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER], "build": [KEY_B], "bag": [KEY_I, KEY_TAB], "cancel": [KEY_ESCAPE],
		"pickup": [KEY_X], "rest": [KEY_R], "ui_accept": [KEY_E],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	var pads := {"interact": JOY_BUTTON_A, "cancel": JOY_BUTTON_B, "build": JOY_BUTTON_Y, "bag": JOY_BUTTON_X}
	for a in pads:
		var j := InputEventJoypadButton.new()
		j.button_index = pads[a]
		InputMap.action_add_event(a, j)
