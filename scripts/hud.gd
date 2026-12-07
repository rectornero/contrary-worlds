class_name Hud
extends CanvasLayer
## Everything on screen that is not the world: clock, bag, prompt, toasts, the talk box with choices, the
## bag & friends page, the build panel and the sleep fade. Cream and plum, like the Starchasers Gear Bench.

const CREAM := Color(0.99, 0.95, 0.87)
const CREAM_2 := Color(0.95, 0.88, 0.76)
const PLUM := Color(0.33, 0.2, 0.33)
const PLUM_SOFT := Color(0.55, 0.4, 0.52)
const ROSE := Color(0.88, 0.38, 0.5)

var font: Font
var font_num: Font
var font_hand: Font
var clock_label: Label
var day_label: Label
var wallet_label: Label
var ease_bar: ProgressBar
var bag_row: HBoxContainer
var prompt_label: Label
var toasts: VBoxContainer
var talk: PanelContainer
var talk_name: Label
var talk_text: RichTextLabel
var talk_hearts: HeartRow
var talk_choices: VBoxContainer
var page: PanelContainer
var page_body: VBoxContainer
var build: PanelContainer
var build_list: VBoxContainer
var build_hint: Label
var fade_rect: ColorRect

var _talk_cb: Callable
var _talk_choices := []
var _typing := 0.0
var _open_guard := 0.0
var _voice := ""
var _voice_player: AudioStreamPlayer

func _ready() -> void:
	layer = 10
	font = load("res://assets/fonts/Nunito[wght].ttf")
	font_num = load("res://assets/fonts/Oxanium[wght].ttf")
	font_hand = load("res://assets/fonts/Caveat[wght].ttf")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.volume_db = -8
	add_child(_voice_player)

	# clock, top left
	var cp := _panel()
	cp.position = Vector2(16, 14)
	root.add_child(cp)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", -4)
	cp.add_child(cv)
	day_label = _label("", 18, PLUM_SOFT, font)
	clock_label = _label("", 30, PLUM, font_num)
	cv.add_child(day_label)
	cv.add_child(clock_label)
	wallet_label = _label("", 17, PLUM_SOFT, font)
	cv.add_child(wallet_label)
	ease_bar = ProgressBar.new()
	ease_bar.show_percentage = false
	ease_bar.custom_minimum_size = Vector2(150, 8)
	ease_bar.max_value = Data.EASE_MAX
	var eb := StyleBoxFlat.new()
	eb.bg_color = CREAM_2
	eb.set_corner_radius_all(4)
	var ef := StyleBoxFlat.new()
	ef.bg_color = Color(0.45, 0.78, 0.66)
	ef.set_corner_radius_all(4)
	ease_bar.add_theme_stylebox_override("background", eb)
	ease_bar.add_theme_stylebox_override("fill", ef)
	ease_bar.tooltip_text = "Ease: fills when you rest and keep company"
	cv.add_child(ease_bar)

	# bag, top right
	var bp := _panel()
	bp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bp.position = Vector2(-16, 14)
	root.add_child(bp)
	bag_row = HBoxContainer.new()
	bag_row.add_theme_constant_override("separation", 14)
	bp.add_child(bag_row)

	# toasts under the bag
	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toasts.position = Vector2(-16, 96)
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

	# interaction prompt, bottom centre
	prompt_label = _label("", 22, CREAM, font)
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_label.position = Vector2(0, -64)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_color_override("font_outline_color", PLUM)
	prompt_label.add_theme_constant_override("outline_size", 8)
	root.add_child(prompt_label)

	# the talk box
	talk = _panel(22)
	talk.anchor_left = 0.5
	talk.anchor_right = 0.5
	talk.anchor_top = 1.0
	talk.anchor_bottom = 1.0
	talk.offset_left = -440
	talk.offset_right = 440
	talk.offset_top = -120
	talk.offset_bottom = -18
	talk.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	talk.visible = false
	root.add_child(talk)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	talk.add_child(tv)
	var head := HBoxContainer.new()
	tv.add_child(head)
	talk_name = _label("", 26, ROSE, font_num)
	head.add_child(talk_name)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	talk_hearts = HeartRow.new()
	head.add_child(talk_hearts)
	talk_text = RichTextLabel.new()
	talk_text.fit_content = true
	talk_text.bbcode_enabled = true
	talk_text.scroll_active = false
	talk_text.custom_minimum_size = Vector2(800, 60)
	talk_text.add_theme_font_override("normal_font", font)
	talk_text.add_theme_font_size_override("normal_font_size", 23)
	talk_text.add_theme_color_override("default_color", PLUM)
	tv.add_child(talk_text)
	talk_choices = VBoxContainer.new()
	talk_choices.add_theme_constant_override("separation", 4)
	tv.add_child(talk_choices)

	# a page in the middle (bag and friends, notice board)
	page = _panel(24)
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.custom_minimum_size = Vector2(620, 0)
	page.visible = false
	root.add_child(page)
	page_body = VBoxContainer.new()
	page_body.add_theme_constant_override("separation", 6)
	page.add_child(page_body)

	# the build panel, left side
	build = _panel(16)
	build.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	build.position = Vector2(16, 110)
	build.size = Vector2(330, 560)
	build.anchor_bottom = 0.0
	build.visible = false
	root.add_child(build)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	build.add_child(bv)
	bv.add_child(_label("Build & decorate", 24, ROSE, font_num))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bv.add_child(scroll)
	build_list = VBoxContainer.new()
	build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_list.add_theme_constant_override("separation", 4)
	scroll.add_child(build_list)
	build_hint = _label("", 16, PLUM_SOFT, font)
	build_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_hint.custom_minimum_size = Vector2(300, 0)
	bv.add_child(build_hint)

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.08, 0.06, 0.14, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	Game.changed.connect(refresh)
	Game.toast.connect(toast)
	refresh()

func _process(delta: float) -> void:
	clock_label.text = Game.clock_text()
	day_label.text = "Day %d  ·  %s" % [Game.day, Game.part_of_day()]
	wallet_label.text = "%d Stellars  ·  Ease" % Game.stellars
	ease_bar.value = Game.ease
	_open_guard = maxf(0.0, _open_guard - delta)
	if talk.visible and talk_text.visible_ratio < 1.0:
		_typing += delta
		var n := talk_text.get_total_character_count()
		talk_text.visible_characters = int(_typing * 55.0)
		if n > 0 and talk_text.visible_characters % 6 == 1 and _voice != "" and not _voice_player.playing:
			_voice_player.stream = load(_voice)
			_voice_player.pitch_scale = randf_range(0.95, 1.08)
			_voice_player.play()
		if talk_text.visible_characters >= n:
			talk_text.visible_ratio = 1.0
			_show_choices()

# ---------------------------------------------------------------- bag strip
func refresh() -> void:
	for c in bag_row.get_children():
		c.queue_free()
	for k in Data.ITEM_ORDER:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(_icon(Data.ITEMS[k].icon, 34))
		h.add_child(_label(str(Game.count(k)), 22, PLUM, font_num))
		h.tooltip_text = Data.ITEMS[k].name
		bag_row.add_child(h)

func _icon(tex: String, s: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(Data.OBJ % tex)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(s, s)
	return t

# ---------------------------------------------------------------- prompt and toasts
func prompt(text: String) -> void:
	prompt_label.text = text

func toast(text: String) -> void:
	var p := _panel(8)
	var l := _label(text, 19, PLUM, font)
	p.add_child(l)
	toasts.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)
	while toasts.get_child_count() > 5:
		toasts.get_child(0).free()

# ---------------------------------------------------------------- talk
func busy() -> bool:
	return talk.visible or page.visible

## Show a line. choices: Array of strings; cb(index) runs when one is picked (-1 = no choices, the line was closed).
func say(speaker: String, text: String, choices := [], cb := Callable(), hearts := -1, voice := "") -> void:
	talk.visible = true
	talk_name.text = speaker
	talk_name.visible = speaker != ""
	talk_hearts.visible = hearts >= 0
	talk_hearts.hearts = maxi(hearts, 0)
	talk_hearts.queue_redraw()
	talk_text.text = text
	talk_text.visible_characters = 0
	_typing = 0.0
	_voice = voice
	_talk_cb = cb
	_talk_choices = choices
	_open_guard = 0.18
	for c in talk_choices.get_children():
		c.queue_free()

func _show_choices() -> void:
	if talk_choices.get_child_count() > 0 or _talk_choices.is_empty():
		if _talk_choices.is_empty() and talk_choices.get_child_count() == 0:
			var more := _label("E  ▸", 18, PLUM_SOFT, font)
			more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			talk_choices.add_child(more)
		return
	for i in _talk_choices.size():
		var b := Button.new()
		b.text = "  " + String(_talk_choices[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_pick.bind(i))
		talk_choices.add_child(b)
	(talk_choices.get_child(0) as Button).grab_focus.call_deferred()

func _pick(i: int) -> void:
	if _open_guard > 0.0:
		return
	Sound.play("ui_click")
	talk.visible = false
	var cb := _talk_cb
	_talk_cb = Callable()
	if cb.is_valid():
		cb.call(i)

func close_talk() -> void:
	talk.visible = false
	_talk_cb = Callable()

func _unhandled_input(e: InputEvent) -> void:
	if talk.visible and _open_guard <= 0.0 and (e.is_action_pressed("interact") or e.is_action_pressed("ui_accept")
			or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)):
		get_viewport().set_input_as_handled()
		if talk_text.visible_ratio < 1.0:
			talk_text.visible_ratio = 1.0
			_show_choices()
		elif _talk_choices.is_empty():
			_pick(-1)
	elif page.visible and (e.is_action_pressed("cancel") or e.is_action_pressed("bag") or e.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close_page()

# ---------------------------------------------------------------- pages
func open_page(title: String) -> VBoxContainer:
	for c in page_body.get_children():
		c.queue_free()
	page_body.add_child(_label(title, 28, ROSE, font_num))
	page.visible = true
	Sound.play("ui_open")
	return page_body

func close_page() -> void:
	page.visible = false
	Sound.play("ui_back")

func show_bag() -> void:
	var b := open_page("Bag & friends")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	b.add_child(grid)
	for k in Data.ITEM_ORDER:
		var h := HBoxContainer.new()
		h.add_child(_icon(Data.ITEMS[k].icon, 40))
		h.add_child(_label("%s  ×%d" % [Data.ITEMS[k].name, Game.count(k)], 21, PLUM, font))
		grid.add_child(h)
	var made := []
	for k in Data.MADE_ORDER:
		if Game.count(k) > 0:
			made.append("%s ×%d" % [Data.ITEMS[k].name, Game.count(k)])
	b.add_child(_label("Made: " + (", ".join(made) if made else "nothing yet (the workbench is on the west lane)"), 18, PLUM_SOFT, font))
	b.add_child(_label("%d Stellars   ·   Ease %d / %d" % [Game.stellars, int(Game.ease), Data.EASE_MAX], 18, PLUM_SOFT, font))
	b.add_child(HSeparator.new())
	for id in Data.NEIGHBOR_ORDER:
		var h := HBoxContainer.new()
		var n := _label(Data.NEIGHBORS[id].name, 22, PLUM, font_num)
		n.custom_minimum_size = Vector2(140, 0)
		h.add_child(n)
		var hr := HeartRow.new()
		hr.hearts = Game.hearts(id)
		h.add_child(hr)
		var pts := Game.points(id) % Game.POINTS_PER_HEART if Game.hearts(id) < Game.MAX_HEARTS else Game.POINTS_PER_HEART
		h.add_child(_label("   %d / %d to the next heart" % [pts, Game.POINTS_PER_HEART], 17, PLUM_SOFT, font))
		b.add_child(h)
	b.add_child(_label("I / Tab / Esc to close", 16, PLUM_SOFT, font))

## A wrapped rich-text line for pages (bbcode on).
func rich(t: String, s: int, c: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(600, 0)
	r.add_theme_font_override("normal_font", font)
	r.add_theme_font_override("bold_font", font_num)
	r.add_theme_font_size_override("normal_font_size", s)
	r.add_theme_font_size_override("bold_font_size", s)
	r.add_theme_color_override("default_color", c)
	r.text = t
	return r

## A crew note in handwriting (Caveat), as beside a struck term in Starchasers' contract.
func hand(t: String) -> Label:
	var l := _label("      " + t, 24, ROSE, font_hand)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(600, 0)
	return l

func show_notes(title: String, lines: Array) -> void:
	var b := open_page(title)
	for t in lines:
		var l := _label("• " + String(t), 20, PLUM, font)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(580, 0)
		b.add_child(l)
	b.add_child(_label("E / Esc to close", 16, PLUM_SOFT, font))

# ---------------------------------------------------------------- build panel
## entries: [{"label", "sub", "icon", "ok", "cb"}]
func show_build(entries: Array, hint: String) -> void:
	build.visible = true
	build_hint.text = hint
	for c in build_list.get_children():
		c.queue_free()
	for e in entries:
		var b := Button.new()
		b.custom_minimum_size = Vector2(290, 52)
		b.disabled = not e.ok
		b.icon = load(Data.OBJ % e.icon)
		b.expand_icon = true
		b.text = "%s\n%s" % [e.label, e.sub]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_constant_override("icon_max_width", 40)
		b.pressed.connect(e.cb)
		b.focus_mode = Control.FOCUS_NONE
		build_list.add_child(b)

func hide_build() -> void:
	build.visible = false

# ---------------------------------------------------------------- fade
func fade(mid: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.6)
	tw.tween_callback(mid)
	tw.tween_interval(0.5)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.8)

# ---------------------------------------------------------------- look
func _panel(pad := 12) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = PLUM
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0.1, 0.05, 0.12, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p

func _label(t: String, s: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 20
	var n := StyleBoxFlat.new()
	n.bg_color = CREAM_2
	n.set_corner_radius_all(10)
	n.set_content_margin_all(8)
	var h := n.duplicate()
	h.bg_color = Color(0.98, 0.82, 0.78)
	var f := n.duplicate()
	f.bg_color = Color(0.98, 0.82, 0.78)
	f.border_color = ROSE
	f.set_border_width_all(2)
	var d := n.duplicate()
	d.bg_color = Color(0.9, 0.86, 0.82)
	for s in [["normal", n], ["hover", h], ["pressed", f], ["focus", f], ["disabled", d]]:
		t.set_stylebox(s[0], "Button", s[1])
	t.set_color("font_color", "Button", PLUM)
	t.set_color("font_hover_color", "Button", PLUM)
	t.set_color("font_pressed_color", "Button", PLUM)
	t.set_color("font_focus_color", "Button", PLUM)
	t.set_color("font_disabled_color", "Button", Color(0.62, 0.55, 0.6))
	t.set_color("font_color", "Label", PLUM)
	return t


## Five hearts, filled up to `hearts` (an icon, drawn).
class HeartRow extends Control:
	var hearts := 0

	func _init() -> void:
		custom_minimum_size = Vector2(5 * 26, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 5:
			_heart(Vector2(13 + i * 26, 12), 10.0, Color(0.88, 0.38, 0.5) if i < hearts else Color(0.86, 0.78, 0.74))

	func _heart(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c + Vector2(-r * 0.48, -r * 0.2), r * 0.55, col)
		draw_circle(c + Vector2(r * 0.48, -r * 0.2), r * 0.55, col)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.0, -r * 0.05), c + Vector2(r * 1.0, -r * 0.05),
			c + Vector2(0, r * 0.95)]), col)
