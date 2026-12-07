extends Node2D
## Soon Row on Sonnet, the neighbourhood: builds the world from data.gd, runs walking, talking, gathering, building and the
## day/night look. The rules themselves live in the Game autoload (game.gd).

const T := Data.TILE
const FLAT := ["lilypads", "wr_stepping_stone_a", "sn_chgr_plaza_circle", "sn_canal_lantern_raft", "sn_canal_rowboat",
	"sn_canal_reeds_corner"]

var ground: GroundLayer
var flat: Node2D
var world: Node2D
var player: Walker
var npcs := {}
var cam: Camera2D
var sky: CanvasModulate
var hud: Hud
var grid: PlotGrid
var ghost: Sprite2D

var lights := []            # [[PointLight2D, power]]
var gatherables := {}       # key -> {"node": Node2D, "o": Dictionary}
var spots := []             # fixed things to use: {"pos", "kind", "r", ...}
var home_nodes := []
var decor_nodes := []
var mode := "walk"          # walk | build
var build_sel := ""         # decor id, "pickup" or ""
var build_tile := Vector2i(21, 24)
var current := {}
var decor_spots := []       # seats and beds you placed: {"pos", "kind", "r", "i"}
var seat_nodes := []        # scenery benches (turn jade when order 1 is struck)
var wardens := []
var sitting := {}           # {} when standing; else {"seat": bool, "with": id or ""}
var _lights_out_day := -1
var _margins := {}
var _light_tex: GradientTexture2D
var _step_t := 0.0

func _ready() -> void:
	_light_tex = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_light_tex.gradient = g
	_light_tex.fill = GradientTexture2D.FILL_RADIAL
	_light_tex.fill_from = Vector2(0.5, 0.5)
	_light_tex.fill_to = Vector2(1.0, 0.5)
	_light_tex.width = 256
	_light_tex.height = 256

	ground = GroundLayer.new()
	add_child(ground)
	flat = Node2D.new()
	add_child(flat)
	grid = PlotGrid.new()
	grid.visible = false
	add_child(grid)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	sky = CanvasModulate.new()
	add_child(sky)
	_walls()
	for o in Data.scenery():
		_scenery(o)
	for id in Data.NEIGHBOR_ORDER + Data.VISITORS:
		var n := Npc.new()
		world.add_child(n)
		n.init(id)
		npcs[id] = n
	for i in Data.WARDENS.size():
		_warden(i)
	player = Walker.new()
	world.add_child(player)
	player.setup(Data.CHAR % Data.PLAYER)
	player.global_position = Data.START * T
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = Data.W * T
	cam.limit_bottom = Data.H * T
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	add_child(cam)
	cam.global_position = player.global_position
	ghost = Sprite2D.new()
	ghost.centered = false
	ghost.visible = false
	ghost.z_index = 5
	add_child(ghost)
	hud = Hud.new()
	add_child(hud)
	_rebuild_home()
	_rebuild_decor()
	_refresh_gather()
	Game.day_started.connect(_on_new_day)
	Game.late_night.connect(_on_late)
	Game.hearts_up.connect(_on_hearts)
	Game.order_struck.connect(_on_struck)
	Game.learned.connect(func(r): hud.toast("New recipe: " + Data.ITEMS[r].name + " (at the workbench)"))
	_paint_jade()
	Sound.start_music()
	if not Game.intro_seen:
		_intro.call_deferred()
	else:
		player.global_position = Data.HOME_DOOR * T + Vector2(0, 30)
		cam.reset_smoothing()

# ---------------------------------------------------------------- building the world
func _tex(name: String) -> Texture2D:
	return load(Data.OBJ % name)

## Transparent rows under a picture's feet, so it stands on its tile.
func _margin(name: String, tex: Texture2D) -> int:
	if not _margins.has(name):
		var img := tex.get_image()
		var used := img.get_used_rect() if img else Rect2i(0, 0, tex.get_width(), tex.get_height())
		_margins[name] = tex.get_height() - used.end.y
	return _margins[name]

func _sprite_node(tex_name: String, at_px: Vector2, solid, parent: Node) -> Node2D:
	var n: Node2D
	if solid is Array and solid[0] > 0:
		n = StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(solid[0], solid[1])
		cs.shape = r
		cs.position = Vector2(0, -solid[1] / 2.0)
		n.add_child(cs)
	else:
		n = Node2D.new()
	n.position = at_px
	var s := Sprite2D.new()
	var tex := _tex(tex_name)
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height() + _margin(tex_name, tex))
	s.scale = Vector2.ONE * _scale(tex_name)
	s.name = "Pic"
	n.add_child(s)
	parent.add_child(n)
	return n

func _scale(tex_name: String) -> float:
	return Data.SN_SCALE if tex_name.begins_with("sn_") else 1.0

## Where a picture's lamp sits: near its top.
func _lamp_y(tex_name: String) -> float:
	var tex := _tex(tex_name)
	return -(tex.get_height() - _margin(tex_name, tex)) * _scale(tex_name) * 0.85

func _add_light(n: Node2D, at: Vector2, power: float, col := Color(1.0, 0.76, 0.42)) -> void:
	var l := PointLight2D.new()
	l.texture = _light_tex
	l.texture_scale = 1.15 * power
	l.color = col
	l.energy = 0.0
	l.position = at
	n.add_child(l)
	lights.append([l, power])

func _scenery(o: Dictionary) -> void:
	var parent: Node = flat if String(o.tex) in FLAT else world
	var n := _sprite_node(o.tex, o.at * T, o.get("solid", null), parent)
	if o.has("light"):
		_add_light(n, Vector2(0, _lamp_y(o.tex)), o.light)
	if o.has("gather"):
		gatherables[o.key] = {"node": n, "o": o}
		spots.append({"pos": o.at * T, "kind": "gather", "key": o.key, "r": 62.0 if String(o.tex).begins_with("tree") else 48.0})
	if o.has("door"):
		_add_light(n, Vector2(0, -90), 1.0, Color(1.0, 0.7, 0.4))
		spots.append({"pos": Data.NEIGHBORS[o.door].door * T, "kind": "door", "id": o.door, "r": 40.0})
	if o.has("seat"):
		seat_nodes.append(n)
		spots.append({"pos": o.at * T + Vector2(0, 6), "kind": "seat", "seat": o.seat, "r": 60.0, "node": n})
	match o.get("kind", ""):
		"workbench": spots.append({"pos": o.at * T, "kind": "workbench", "r": 56.0})
		"stall": spots.append({"pos": o.at * T, "kind": "stall", "r": 60.0})
		"plot_sign": spots.append({"pos": o.at * T, "kind": "plot_sign", "r": 48.0})
		"notice": spots.append({"pos": o.at * T, "kind": "notice", "r": 50.0})
		"fountain": spots.append({"pos": o.at * T + Vector2(0, 8), "kind": "fountain", "r": 70.0})

func _walls() -> void:
	var b := StaticBody2D.new()
	add_child(b)
	var w := Data.W * T
	var h := Data.H * T
	for r in [Rect2(-40, -40, w + 80, 40 + T * 1.6), Rect2(-40, h - 20, w + 80, 60), Rect2(-40, 0, 40 + 20, h), Rect2(w - 20, 0, 60, h)]:
		_rect_shape(b, r)
	# water, one shape per run of water tiles in a row
	for y in Data.H:
		var x := 0
		while x < Data.W:
			if ground.at(x, y) == Data.Ground.WATER:
				var x0 := x
				while x < Data.W and ground.at(x, y) == Data.Ground.WATER:
					x += 1
				_rect_shape(b, Rect2(x0 * T, y * T, (x - x0) * T, T))
			x += 1

func _rect_shape(b: StaticBody2D, r: Rect2) -> void:
	var cs := CollisionShape2D.new()
	var s := RectangleShape2D.new()
	s.size = r.size
	cs.shape = s
	cs.position = r.position + r.size / 2.0
	b.add_child(cs)

func _rebuild_home() -> void:
	for n in home_nodes:
		_drop_light(n)
		n.queue_free()
	home_nodes.clear()
	var at := Data.HOME_AT * T
	if Game.home == "":
		home_nodes.append(_sprite_node("wr_camp_tent", at, [120, 44], world))
	else:
		var n := _sprite_node(Game.home, at, [130, 56], world)
		_add_light(n, Vector2(0, -90), 1.0, Color(1.0, 0.7, 0.4))
		home_nodes.append(n)
	grid.queue_redraw()

func _rebuild_decor() -> void:
	for n in decor_nodes:
		_drop_light(n)
		n.queue_free()
	decor_nodes.clear()
	decor_spots.clear()
	for i in Game.decor.size():
		var d: Dictionary = Game.decor[i]
		var def: Dictionary = Data.DECOR[d.id]
		var sz: Vector2i = def.size
		var at := Vector2((d.x + sz.x / 2.0) * T, (d.y + sz.y) * T)
		var solid = [sz.x * T - 14, mini(sz.y * T, 40) - 8] if def.solid else null
		var n := _sprite_node(def.tex, at, solid, flat if def.get("flat", false) else world)
		if def.has("light"):
			_add_light(n, Vector2(0, _lamp_y(def.tex)), def.light)
		if def.get("jade", false):
			n.get_node("Pic").modulate = Data.JADE
		if def.get("seat", false):
			decor_spots.append({"pos": at + Vector2(0, 6), "kind": "seat", "seat": "own", "r": 60.0, "node": n, "i": i})
		if def.get("bed", false):
			decor_spots.append({"pos": at, "kind": "bed", "r": 54.0, "i": i})
		decor_nodes.append(n)
	grid.queue_redraw()

func _drop_light(n: Node) -> void:
	for i in range(lights.size() - 1, -1, -1):
		if not is_instance_valid(lights[i][0]) or lights[i][0].get_parent() == n:
			lights.remove_at(i)

func _refresh_gather() -> void:
	for k in gatherables:
		var g: Dictionary = gatherables[k]
		var pic: Sprite2D = g.node.get_node("Pic")
		var ready := Game.can_gather(k)
		if String(g.o.tex).begins_with("tree"):
			pic.modulate = Color(1, 1, 1) if ready else Color(0.82, 0.84, 0.8)
		else:
			pic.modulate = Color(1, 1, 1, 1) if ready else Color(0.75, 0.75, 0.78, 0.35)

# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	# the clock runs while you walk and work, and waits in talks, menus and decorating (design doc, section 5)
	Game.clock_running = mode == "walk" and not hud.busy()
	if not sitting.is_empty() and Game.clock_running:
		var before := Game.minute
		Game.minute = minf(Game.minute + delta * Game.MINUTES_PER_SECOND * 7.0, Game.LATEST)   # time slips by faster
		Game.rest(Game.minute - before, sitting.seat)
	var nt := Game.night()
	sky.color = Game.sky_tint()
	var dim := 1.0
	if Game.minute >= 22 * 60 and not Game.is_struck(4):   # Standing Order 5: lights out at 22:00
		dim = 0.45
		if _lights_out_day != Game.day:
			_lights_out_day = Game.day
			hud.toast("Warden: " + Data.WARDEN_LINES[4])
	for l in lights:
		l[0].energy = nt * 0.75 * l[1] * dim
	Sound.set_night(nt)
	if mode == "build":
		cam.global_position = cam.global_position.lerp(Vector2(Data.PLOT.get_center()) * T, minf(1.0, delta * 5.0))
		_update_ghost()
	else:
		cam.global_position = player.global_position + Vector2(0, -30)
		_find_current()

func _physics_process(delta: float) -> void:
	if mode != "walk" or hud.busy():
		player.step(Vector2.ZERO)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not sitting.is_empty():
		if dir.length() > 0.3:
			stand_up()
		return
	player.step(dir)
	if dir.length() > 0.1:
		_step_t -= delta
		if _step_t <= 0:
			_step_t = 0.34
			Sound.play("step_soft", randf_range(0.9, 1.1))

func _find_current() -> void:
	current = {}
	if hud.busy():
		hud.prompt("")
		return
	var probe := player.global_position + player.facing_vec() * 26 + Vector2(0, -8)
	var best := 1e9
	for id in npcs:
		var n: Npc = npcs[id]
		if n.inside:
			continue
		var d := probe.distance_to(n.global_position)
		if d < 58 and d < best:
			best = d
			current = {"kind": "npc", "id": id}
	if not sitting.is_empty():
		hud.prompt("E   Stand up" + ("" if not Game.at_ease() else "   ·   at ease"))
		current = {"kind": "stand"}
		return
	for s in spots + decor_spots + wardens:
		var d := probe.distance_to(s.pos)
		if d < s.r and d < best:
			if s.kind == "gather" and not Game.can_gather(s.key):
				continue
			if s.kind == "door" and not npcs[s.id].inside:
				continue
			if s.kind == "bed" and Game.bed_state(s.i) in ["picked", "growing"]:
				continue
			best = d
			current = s
	var d2 := probe.distance_to(Data.HOME_DOOR * T)
	if d2 < 52 and d2 < best:
		current = {"kind": "home"}
	hud.prompt(_prompt_for(current))

func _prompt_for(c: Dictionary) -> String:
	match c.get("kind", ""):
		"npc": return "E   Talk to " + Data.NEIGHBORS[c.id].name
		"gather":
			var item: String = gatherables[c.key].o.gather
			var tex: String = gatherables[c.key].o.tex
			if tex.begins_with("tree"):
				return "E   Shake the tree"
			return {"stone": "E   Chip the rock", "shard": "E   Pick star shards", "berry": "E   Pick moonberries", "lilac": "E   Pick lilac"}[item]
		"door": return "E   Knock"
		"home": return "E   Sleep" if Game.home == "" else "E   Go in and sleep"
		"plot_sign": return "E   Build & decorate"
		"seat": return "E   Sit down"
		"workbench": return "E   Use the workbench"
		"stall": return "E   Canal stall"
		"warden": return "E   Talk to the " + Data.WARDENS[c.i].name
		"bed": return "E   Pick berries" if Game.bed_state(c.i) == "ripe" else "E   Water the berry bed"
		"notice": return "E   Standing Orders board"
		"fountain": return "E   Toss a pebble"
	return ""

func _unhandled_input(e: InputEvent) -> void:
	if mode == "build":
		_build_input(e)
		return
	if hud.busy():
		return
	if e.is_action_pressed("interact"):
		interact()
	elif e.is_action_pressed("rest") and sitting.is_empty():
		sit({}, "ground")
	elif e.is_action_pressed("bag"):
		hud.show_bag()
	elif e.is_action_pressed("build"):
		enter_build()

# ---------------------------------------------------------------- using things
func interact() -> void:
	match current.get("kind", ""):
		"npc": talk(current.id)
		"gather": _gather(current.key)
		"door":
			hud.say("", "%s has turned in for the night. A lamp glows behind the curtain." % Data.NEIGHBORS[current.id].name, [])
		"home": _ask_sleep()
		"plot_sign": enter_build()
		"notice": show_orders()
		"stand": stand_up()
		"seat":
			sit(current, current.seat)
		"workbench": show_workbench()
		"stall": show_stall()
		"warden": _warden_talk()
		"bed":
			if Game.bed_state(current.i) == "ripe":
				Game.harvest(current.i)
				Sound.play("pop")
			elif Game.water(current.i):
				Sound.play("bubble")
				hud.toast("Watered. Berries by tomorrow morning.")
		"fountain":
			Sound.play("bubble")
			hud.toast("Plink. Somewhere far off, someone's wish comes true.")

func _gather(key: String) -> void:
	var g: Dictionary = gatherables[key]
	if not Game.gather(key, g.o.gather, g.o.n):
		return
	Sound.play("pop" if g.o.gather != "shard" else "claim")
	var pic: Sprite2D = g.node.get_node("Pic")
	var tw := create_tween()
	var x := pic.position.x
	for i in 3:
		tw.tween_property(pic, "position:x", x + 3, 0.05)
		tw.tween_property(pic, "position:x", x - 3, 0.05)
	tw.tween_property(pic, "position:x", x, 0.05)
	tw.tween_callback(_refresh_gather)

func _ask_sleep() -> void:
	var q := "Crawl into the tent?" if Game.home == "" else "Go inside?"
	var choices := ["Sleep until morning (saves the game)"]
	var t := Game.nap_target()
	if t >= 0:
		choices.append("Nap until %d:00" % int(t / 60.0))
	choices.append("Not yet")
	hud.say("", q, choices, func(i):
		if i == 0:
			sleep_now()
		elif i == 1 and t >= 0:
			Sound.play("settle")
			hud.fade(func():
				Game.nap()
				for id in npcs:
					npcs[id].settle()))

func sleep_now() -> void:
	Sound.play("settle")
	hud.fade(func(): Game.sleep())

func _on_new_day(_d: int) -> void:
	_refresh_gather()
	for id in npcs:
		npcs[id].talking = false
		npcs[id].settle()
	player.global_position = Data.HOME_DOOR * T + Vector2(0, 30)
	player.facing = "down"
	cam.reset_smoothing()
	hud.toast("Day %d. Everything outside has grown back." % Game.day)
	if Game.flagged_note != "":
		hud.toast(Game.flagged_note)
	_rebuild_decor()

func _on_late() -> void:
	hud.toast("It's very late. The lane is asleep; your bed is waiting whenever you are.")

func _on_hearts(id: String, h: int) -> void:
	Sound.play("levelup")
	var name: String = Data.NEIGHBORS[id].name
	hud.toast("%s: %d heart%s!" % [name, h, "" if h == 1 else "s"])
	var u: Dictionary = Data.NEIGHBORS[id].unlocks
	if u.has(h):
		hud.toast("New to build: " + Data.DECOR[u[h]].name)

# ---------------------------------------------------------------- talking
func talk(id: String) -> void:
	var n: Npc = npcs[id]
	n.talking = true
	n.face(player.global_position)
	player.face(n.global_position)
	var text := n.line()
	if Game.chat(id):
		hud.toast("%s  +%d friendship" % [Data.NEIGHBORS[id].name, Game.TALK_POINTS])
	_talk_menu(id, text)

func _voice(id: String) -> String:
	return "res://assets/sfx/kv_%s_0.wav" % id

func _talk_menu(id: String, text: String) -> void:
	var info: Dictionary = Data.NEIGHBORS[id]
	var choices := []
	var acts := []
	if Game.can_gift(id):
		choices.append("Give a gift")
		acts.append("gift")
	if Game.favour_open(id):
		var f := Game.favour(id)
		if Game.count(f.item) >= int(f.n):
			choices.append("Here: %d %s" % [f.n, Data.ITEMS[f.item].name])
			acts.append("favour_give")
		else:
			choices.append("Need a hand with anything?")
			acts.append("favour_ask")
	if Game.can_keep_company(id):
		choices.append("Sit together for a while")
		acts.append("company")
	choices.append("See you later")
	acts.append("bye")
	hud.say(info.name, text, choices, func(i): _talk_act(id, acts[i] if i >= 0 else "bye"), Game.hearts(id), _voice(id))

func _talk_act(id: String, act: String) -> void:
	var info: Dictionary = Data.NEIGHBORS[id]
	match act:
		"gift":
			var items := []
			var labels := []
			for k in Data.ITEM_ORDER:
				if Game.count(k) > 0:
					items.append(k)
					labels.append("%s  (×%d)" % [Data.ITEMS[k].name, Game.count(k)])
			if items.is_empty():
				_talk_menu(id, "Your bag's empty, Aria. Don't worry, the company counts.")
				return
			labels.append("Never mind")
			hud.say(info.name, "Oh? For me?", labels, func(i):
				if i < 0 or i >= items.size():
					_talk_menu(id, "Ha. Keep your secrets.")
					return
				var t := Game.give(id, items[i])
				Sound.play("claim" if t in ["love", "like"] else "pop")
				hud.toast("%s  +%d friendship" % [info.name, Game.GIFT_POINTS[t]])
				_talk_menu(id, String(info.gift[t]).replace("{me}", "Aria")), Game.hearts(id), _voice(id))
		"favour_ask":
			_talk_menu(id, Game.favour(id).ask)
		"company":
			Sound.play("settle")
			hud.fade(func():
				Game.minute = minf(Game.minute + 40.0, Game.LATEST)
				Game.keep_company(id)
				hud.toast("%s  +%d friendship" % [info.name, Data.COMPANY_POINTS])
				_talk_menu(id, Data.COMPANY_LINES[id]))
		"favour_give":
			if Game.do_favour(id):
				Sound.play("claim")
				hud.toast("%s  +%d friendship" % [info.name, Game.FAVOUR_POINTS])
			_talk_menu(id, String(info.thanks).replace("{me}", "Aria"))
		_:
			npcs[id].talking = false

func _intro() -> void:
	await get_tree().create_timer(0.6).timeout
	var lines := [
		"Aria! You made it. Welcome to Soon Row, behind the Station's Lemon Gardens. One square, one canal basin, three very nosy neighbours.",
		"Four, counting you. Your plot's at the end of the south lane, the one with the tent. Laura already counted the fence posts.",
		"Wood, stone and a few star shards will get you a proper roof. Build at the sign by your plot. I'll be... supervising. From a bench.",
	]
	for t in lines:
		var done := [false]
		hud.say("Nero", t, [], func(_i): done[0] = true, -1, _voice("nero"))
		while not done[0]:
			await get_tree().process_frame
	Game.intro_seen = true
	Game.save()
	hud.toast("WASD to walk · E to use · B to build · I for your bag")

# ---------------------------------------------------------------- building
func enter_build() -> void:
	mode = "build"
	build_sel = ""
	grid.visible = true
	hud.prompt("")
	Sound.play("ui_open")
	_build_panel()

func exit_build() -> void:
	mode = "walk"
	build_sel = ""
	grid.visible = false
	ghost.visible = false
	hud.hide_build()
	Sound.play("ui_back")

func _build_panel() -> void:
	var e := []
	for style in Data.HOME_ORDER:
		var hs: Dictionary = Data.HOMES[style]
		if Game.home == "":
			e.append({"label": "Build: " + hs.name, "sub": Data.cost_text(hs.cost), "icon": style,
				"ok": Game.can_pay(hs.cost), "cb": _pick_home.bind(style)})
		elif style != Game.home:
			e.append({"label": "Restyle: " + hs.name, "sub": Data.cost_text(Data.RESTYLE_COST), "icon": style,
				"ok": Game.can_pay(Data.RESTYLE_COST), "cb": _pick_home.bind(style)})
	for id in Data.DECOR_ORDER:
		var d: Dictionary = Data.DECOR[id]
		if Game.unlocked(id):
			e.append({"label": d.name, "sub": Data.cost_text(d.cost), "icon": d.tex, "ok": Game.can_pay(d.cost),
				"cb": _pick_decor.bind(id)})
		else:
			var u: PackedStringArray = String(d.unlock).split(":")
			e.append({"label": d.name + "  (locked)", "sub": "%s at %s heart%s" % [Data.NEIGHBORS[u[0]].name, u[1], "" if u[1] == "1" else "s"],
				"icon": d.tex, "ok": false, "cb": func(): pass})
	e.append({"label": "Pick up a piece", "sub": "Gives back everything it cost", "icon": "crates", "ok": not Game.decor.is_empty(),
		"cb": _pick_decor.bind("pickup")})
	e.append({"label": "Done", "sub": "Back to walking (Esc)", "icon": "signpost", "ok": true, "cb": exit_build})
	var hint := "Pick something, then click a tile on your plot. Right-click to put it back. WASD moves the cursor, E places."
	if build_sel == "pickup":
		hint = "Click a piece on your plot to pick it up."
	elif build_sel != "":
		hint = "Placing: %s (%s). Right-click or Esc to stop." % [Data.DECOR[build_sel].name, Data.cost_text(Data.DECOR[build_sel].cost)]
	hud.show_build(e, hint)

func _pick_home(style: String) -> void:
	var first := Game.home == ""
	if Game.build_home(style):
		Sound.play("levelup" if first else "settle")
		hud.toast(("Your %s is built!" if first else "Restyled: %s") % Data.HOMES[style].name)
		_rebuild_home()
	_build_panel()

func _pick_decor(id: String) -> void:
	build_sel = id
	Sound.play("ui_click")
	if id != "pickup":
		ghost.texture = _tex(Data.DECOR[id].tex)
		ghost.offset = Vector2(-ghost.texture.get_width() / 2.0, -ghost.texture.get_height() + _margin(Data.DECOR[id].tex, ghost.texture))
		ghost.scale = Vector2.ONE * _scale(Data.DECOR[id].tex)
	_build_panel()

func _ghost_at() -> Vector2i:
	if build_sel == "" or build_sel == "pickup":
		return build_tile
	var sz: Vector2i = Data.DECOR[build_sel].size
	return build_tile - Vector2i(sz.x / 2, sz.y - 1)

func _update_ghost() -> void:
	grid.cursor = build_tile
	grid.queue_redraw()
	if build_sel == "" or build_sel == "pickup":
		ghost.visible = false
		return
	var sz: Vector2i = Data.DECOR[build_sel].size
	var at := _ghost_at()
	ghost.visible = true
	ghost.global_position = Vector2((at.x + sz.x / 2.0) * T, (at.y + sz.y) * T)
	var ok := Game.can_place(build_sel, at) and Game.can_pay(Data.DECOR[build_sel].cost)
	ghost.modulate = Color(0.8, 1.0, 0.8, 0.75) if ok else Color(1.0, 0.5, 0.5, 0.6)

func _build_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var p := get_global_mouse_position()
		build_tile = Vector2i(floori(p.x / T), floori(p.y / T))
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			var p := get_global_mouse_position()
			build_tile = Vector2i(floori(p.x / T), floori(p.y / T))
			build_click()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_stop_or_exit()
	elif e.is_action_pressed("cancel") or e.is_action_pressed("build"):
		_stop_or_exit()
	elif e.is_action_pressed("interact"):
		build_click()
	elif e.is_action_pressed("pickup"):
		_pick_decor("pickup")
	else:
		for a in [["move_left", Vector2i.LEFT], ["move_right", Vector2i.RIGHT], ["move_up", Vector2i.UP], ["move_down", Vector2i.DOWN]]:
			if e.is_action_pressed(a[0]):
				build_tile += a[1]

func _stop_or_exit() -> void:
	if build_sel != "":
		build_sel = ""
		ghost.visible = false
		_build_panel()
	else:
		exit_build()

func build_click() -> void:
	if build_sel == "pickup":
		var i := Game.decor_at(build_tile)
		if Game.pick_up(i):
			Sound.play("pop")
			_rebuild_decor()
			_build_panel()
		return
	if build_sel == "":
		return
	if Game.place(build_sel, _ghost_at()):
		Sound.play("settle")
		_rebuild_decor()
		_unstick_player()
		if not Game.can_pay(Data.DECOR[build_sel].cost):
			build_sel = ""
			ghost.visible = false
		_build_panel()
	else:
		Sound.play("chime_wrong")

func _unstick_player() -> void:
	var t := Vector2i(floori(player.global_position.x / T), floori(player.global_position.y / T))
	if Game.decor_at(t) >= 0:
		player.global_position = Vector2(21.5, 20.6) * T


## The ground: painted once from Data.GROUND_RECTS with the Sonnet fills (seamless squares).
class GroundLayer extends Node2D:
	var tiles := PackedByteArray()
	var tex := {}

	func _init() -> void:
		z_index = -10
		tiles.resize(Data.W * Data.H)
		tiles.fill(Data.Ground.GRASS)
		for r in Data.GROUND_RECTS:
			for y in range(r[2], r[2] + r[4]):
				for x in range(r[1], r[1] + r[3]):
					tiles[y * Data.W + x] = r[0]
		for k in Data.GROUND_TEX:
			tex[k] = load(Data.GROUND_TEX[k])

	func at(x: int, y: int) -> int:
		if x < 0 or y < 0 or x >= Data.W or y >= Data.H:
			return Data.Ground.GRASS
		return tiles[y * Data.W + x]

	func _draw() -> void:
		var t := Data.TILE
		for y in Data.H:
			for x in Data.W:
				var k := at(x, y)
				var tw: int = tex[k].get_width()
				var src := Rect2((x * t) % tw, (y * t) % tw, t, t)
				draw_texture_rect_region(tex[k], Rect2(x * t, y * t, t, t), src)
		# soft edges where paths, square and pond meet the grass
		for y in Data.H:
			for x in Data.W:
				var k := at(x, y)
				if k == Data.Ground.GRASS or k == Data.Ground.FLOWERS:
					continue
				var edge := Color(0.12, 0.2, 0.1, 0.35) if k != Data.Ground.WATER else Color(0.3, 0.5, 0.35, 0.7)
				if at(x, y - 1) == Data.Ground.GRASS:
					draw_rect(Rect2(x * t, y * t, t, 4), edge)
				if at(x, y + 1) == Data.Ground.GRASS:
					draw_rect(Rect2(x * t, y * t + t - 4, t, 4), edge)
				if at(x - 1, y) == Data.Ground.GRASS:
					draw_rect(Rect2(x * t, y * t, 4, t), edge)
				if at(x + 1, y) == Data.Ground.GRASS:
					draw_rect(Rect2(x * t + t - 4, y * t, 4, t), edge)


## Build mode's overlay: the plot's tiles, what is taken, and the cursor.
class PlotGrid extends Node2D:
	var cursor := Vector2i(-1, -1)

	func _init() -> void:
		z_index = -5

	func _draw() -> void:
		var t := Data.TILE
		var p := Data.PLOT
		for y in range(p.position.y, p.end.y):
			for x in range(p.position.x, p.end.x):
				var r := Rect2(x * t + 1, y * t + 1, t - 2, t - 2)
				var taken := Game.occupied(Rect2i(x, y, 1, 1)) or Rect2i(20, 21, 3, 1).has_point(Vector2i(x, y))
				draw_rect(r, Color(1, 0.6, 0.6, 0.18) if taken else Color(1, 1, 0.9, 0.14))
				draw_rect(r, Color(1, 1, 0.95, 0.35), false, 1.0)
		if p.has_point(cursor):
			draw_rect(Rect2(cursor.x * t, cursor.y * t, t, t), Color(1, 0.95, 0.7, 0.9), false, 3.0)


# ---------------------------------------------------------------- the Punctuality Wardens
func _warden(i: int) -> void:
	var w: Dictionary = Data.WARDENS[i]
	var b := StaticBody2D.new()
	b.position = w.at * T
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 16
	cs.shape = c
	cs.position = Vector2(0, -8)
	b.add_child(cs)
	var tex: Texture2D = load(w.tex)
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", 3.0)
	var fw := tex.get_width() / 4
	for f in 4:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(f * fw, 0, fw, tex.get_height())
		sf.add_frame("default", a)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.scale = Vector2(0.72, 0.72)
	spr.offset = Vector2(0, -tex.get_height() / 2.0 + 4)
	spr.play()
	spr.frame = i
	b.add_child(spr)
	_add_light(b, Vector2(0, -60), 0.35, Color(0.4, 0.9, 1.0))
	world.add_child(b)
	wardens.append({"pos": w.at * T, "kind": "warden", "i": i, "r": 56.0})

func _warden_talk() -> void:
	var w: Dictionary = Data.WARDENS[current.i]
	var order: int = current.i   # Warden of Benches speaks for order 1, Warden of Gardens for order 2
	var line: String = Data.WARDEN_LINES["done"] if Game.is_struck(order) else Data.WARDEN_LINES[order]
	Sound.play("station_chime")
	hud.say(w.name, line, [])

func _warn(order: int) -> void:
	Sound.play("station_chime")
	hud.say(Data.WARDENS[0].name, Data.WARDEN_LINES[order], [])

# ---------------------------------------------------------------- rest
func sit(spot: Dictionary, kind: String) -> void:
	if not Game.can_rest(kind):
		_warn(0)
		return
	sitting = {"seat": kind != "ground", "with": ""}
	if spot.has("pos"):
		player.global_position = spot.pos + Vector2(0, -4)
	player.facing = "down"
	player.step(Vector2.ZERO)
	player.spr.position.y = 6 if kind != "ground" else 10
	Sound.play("settle")
	# a neighbour close by keeps you company (once a day each)
	for id in npcs:
		var n: Npc = npcs[id]
		if n.visible and not n.inside and n.global_position.distance_to(player.global_position) < 4 * T and Game.can_keep_company(id):
			Game.keep_company(id)
			sitting.with = id
			n.talking = true
			n.face(player.global_position)
			hud.say(Data.NEIGHBORS[id].name, Data.COMPANY_LINES[id], [], func(_i): n.talking = false, Game.hearts(id), _voice(id))
			hud.toast("%s  +%d friendship" % [Data.NEIGHBORS[id].name, Data.COMPANY_POINTS])
			break

func stand_up() -> void:
	if sitting.is_empty():
		return
	sitting = {}
	player.spr.position.y = 0

# ---------------------------------------------------------------- the board, the workbench and the stall
func show_orders() -> void:
	var b := hud.open_page("Standing Orders")
	for i in Data.ORDERS.size():
		var o: Dictionary = Data.ORDERS[i]
		var done := Game.is_struck(i)
		var t := "%d.  %s" % [i + 1, o.text]
		b.add_child(hud.rich(("[s]%s[/s]" % t) if done else t, 18, Hud.PLUM_SOFT if done else Hud.PLUM))
		if done and o.note != "":
			b.add_child(hud.hand(o.note))
	var p := Game.project()
	b.add_child(HSeparator.new())
	if p < 0:
		b.add_child(hud.rich("No project on the board for now. Orders 3 to 7 come with later projects.", 18, Hud.PLUM_SOFT))
		return
	var pj: Dictionary = Data.PROJECTS[p]
	b.add_child(hud.rich("[b]This week: %s[/b], led by %s" % [pj.name, Data.NEIGHBORS[pj.lead].name], 21, Hud.ROSE))
	b.add_child(hud.rich(pj.pitch, 18, Hud.PLUM))
	var parts := []
	for k in pj.needs:
		parts.append("%s %d/%d (you have %d)" % [Data.ITEMS[k].name, Game.given(p, k), pj.needs[k], Game.count(k)])
	b.add_child(hud.rich("  ·  ".join(parts), 17, Hud.PLUM_SOFT))
	var btn := Button.new()
	btn.text = "Chip in what I have"
	btn.pressed.connect(func():
		var n := Game.chip_in()
		Sound.play("claim" if n > 0 else "chime_wrong")
		if Game.is_struck(pj.order):
			hud.close_page()
		else:
			show_orders())
	b.add_child(btn)
	btn.grab_focus.call_deferred()

func _on_struck(o: int) -> void:
	var pj: Dictionary
	for x in Data.PROJECTS:
		if x.order == o:
			pj = x
	Sound.play("levelup")
	hud.toast("Standing Order %d is struck out!" % (o + 1))
	_paint_jade()
	_say_lines(pj.lead, pj.done.duplicate())

func _say_lines(id: String, lines: Array) -> void:
	if lines.is_empty():
		return
	var t: String = lines.pop_front()
	hud.say(Data.NEIGHBORS[id].name, t, [], func(_i): _say_lines.call_deferred(id, lines), Game.hearts(id), _voice(id))

func _paint_jade() -> void:
	if Game.is_struck(0):
		for n in seat_nodes:
			n.get_node("Pic").modulate = Data.JADE

func show_workbench() -> void:
	var b := hud.open_page("Workbench")
	b.add_child(hud.rich("Recipes come from your neighbours: a first chat with each teaches one.", 17, Hud.PLUM_SOFT))
	for r in Data.RECIPE_ORDER:
		var rec: Dictionary = Data.RECIPES[r]
		var h := HBoxContainer.new()
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(240, 0)
		if r in Game.known:
			btn.text = "Make %s  (have %d)" % [Data.ITEMS[r].name, Game.count(r)]
			btn.disabled = not Game.can_craft(r)
			btn.pressed.connect(func():
				if Game.craft(r):
					Sound.play("settle")
				show_workbench())
		else:
			btn.text = "???"
			btn.disabled = true
		h.add_child(btn)
		var sub := Data.cost_text(rec.needs) if r in Game.known else "Ask %s" % Data.NEIGHBORS[rec.from].name
		h.add_child(hud.rich("   " + sub, 18, Hud.PLUM))
		b.add_child(h)

func show_stall() -> void:
	var b := hud.open_page("Canal stall")
	b.add_child(hud.rich("Flat prices, shown plainly. You have [b]%d Stellars[/b] (a fresh share every morning)." % Game.stellars, 18, Hud.PLUM))
	for k in Data.ITEM_ORDER:
		var btn := Button.new()
		btn.text = "%s  ·  %d Stellars  (have %d)" % [Data.ITEMS[k].name, Data.STALL[k], Game.count(k)]
		btn.disabled = Game.stellars < Data.STALL[k]
		btn.pressed.connect(func():
			if Game.buy(k):
				Sound.play("claim")
			show_stall())
		b.add_child(btn)
