class_name Walker
extends CharacterBody2D
## Someone who walks: the Starchasers walk sheets (3 columns, rows down / left / right / up) on a small round body
## at the feet, with a soft shadow. The player and the neighbours are both Walkers.

var spr: AnimatedSprite2D
var facing := "down"
var speed := 170.0

func setup(sheet_path: String) -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var tex: Texture2D = load(sheet_path)
	var fw := tex.get_width() / 3
	var fh := tex.get_height() / 4
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var dirs := ["down", "left", "right", "up"]
	for r in dirs.size():
		var idle: String = "idle_" + dirs[r]
		var walk: String = "walk_" + dirs[r]
		sf.add_animation(idle)
		sf.add_animation(walk)
		sf.set_animation_speed(walk, 7.0)
		sf.add_frame(idle, _cut(tex, 1, r, fw, fh))
		for c in [0, 1, 2, 1]:
			sf.add_frame(walk, _cut(tex, c, r, fw, fh))
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.offset = Vector2(0, -fh / 2.0 + 2)
	add_child(spr)
	spr.play("idle_down")
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 12
	shape.shape = c
	shape.position = Vector2(0, -6)
	add_child(shape)
	queue_redraw()

func _cut(tex: Texture2D, col: int, row: int, fw: int, fh: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(col * fw, row * fh, fw, fh)
	return a

func _draw() -> void:
	draw_set_transform(Vector2(0, -2), 0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 20, Color(0.05, 0.03, 0.1, 0.28))

## One physics step towards dir (zero = stand still).
func step(dir: Vector2) -> void:
	if dir.length() < 0.05:
		velocity = Vector2.ZERO
		spr.play("idle_" + facing)
		return
	velocity = dir.normalized() * speed
	if absf(dir.x) > absf(dir.y) * 1.1:
		facing = "right" if dir.x > 0 else "left"
	else:
		facing = "down" if dir.y > 0 else "up"
	spr.play("walk_" + facing)
	move_and_slide()

func face(toward: Vector2) -> void:
	var d := toward - global_position
	if absf(d.x) > absf(d.y):
		facing = "right" if d.x > 0 else "left"
	else:
		facing = "down" if d.y > 0 else "up"
	spr.play("idle_" + facing)

func facing_vec() -> Vector2:
	match facing:
		"left": return Vector2.LEFT
		"right": return Vector2.RIGHT
		"up": return Vector2.UP
	return Vector2.DOWN
