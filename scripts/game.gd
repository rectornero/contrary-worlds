extends Node
## Autoload "Game": the whole save (bag, friendships, the clock, your home and decor) and the rules on it.
## The world (main.gd) only reads and calls this; every number a test checks lives here or in data.gd.

signal changed
signal toast(text: String)
signal day_started(day: int)
signal late_night
signal hearts_up(id: String, hearts: int)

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
	day += 1
	minute = DAY_START + 60   # wake at 7:00
	_late_sent = false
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
	decor.append({"id": id, "x": at.x, "y": at.y})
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

# ---------------------------------------------------------------- save
func to_dict() -> Dictionary:
	return {"v": 1, "day": day, "minute": minute, "bag": bag, "friends": friends, "talked": talked, "gifted": gifted,
		"favour_day": favour_day, "picked": picked, "home": home, "decor": decor, "intro_seen": intro_seen}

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
	for dd in decor:   # JSON brings numbers back as floats
		dd.x = int(dd.x)
		dd.y = int(dd.y)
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
		"pickup": [KEY_X],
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
