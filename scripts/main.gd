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
	for id in Data.NEIGHBOR_ORDER:
		var n := Npc.new()
		world.add_child(n)
		n.init(id)
		npcs[id] = n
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
	match o.get("kind", ""):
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
	for d in Game.decor:
		var def: Dictionary = Data.DECOR[d.id]
		var sz: Vector2i = def.size
		var at := Vector2((d.x + sz.x / 2.0) * T, (d.y + sz.y) * T)
		var solid = [sz.x * T - 14, mini(sz.y * T, 40) - 8] if def.solid else null
		var n := _sprite_node(def.tex, at, solid, flat if def.get("flat", false) else world)
		if def.has("light"):
			_add_light(n, Vector2(0, _lamp_y(def.tex)), def.light)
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
	var nt := Game.night()
	sky.color = Game.sky_tint()
	for l in lights:
		l[0].energy = nt * 0.75 * l[1]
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
	for s in spots:
		var d := probe.distance_to(s.pos)
		if d < s.r and d < best:
			if s.kind == "gather" and not Game.can_gather(s.key):
				continue
			if s.kind == "door" and not npcs[s.id].inside:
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
		"notice": return "E   Read the notice board"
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
		"notice": hud.show_notes(Data.TIPS[0], Data.TIPS.slice(1))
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
	var q := "Crawl into the tent and sleep until morning?" if Game.home == "" else "Go in and sleep until morning?"
	hud.say("", q, ["Sleep (saves the game)", "Not yet"], func(i):
		if i == 0:
			sleep_now())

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
