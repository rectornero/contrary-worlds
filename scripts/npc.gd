class_name Npc
extends Walker
## A neighbour with a simple day: out by 7:00, around their house in the morning and afternoon, on the square at
## lunch and in the early evening, home and indoors from 21:00. They stop and face you while you talk.

var id := ""
var info: Dictionary
var inside := false
var talking := false
var target := Vector2.ZERO
var _wait := 0.0
var _stuck := 0.0
var _last := Vector2.ZERO
var _rng := RandomNumberGenerator.new()

func init(nid: String) -> void:
	id = nid
	info = Data.NEIGHBORS[nid]
	setup(Data.CHAR % nid)
	speed = 90.0
	_rng.seed = hash(nid)
	settle()

## Put them where the clock says they should be, at once (new game, after sleeping, in tests).
func settle() -> void:
	inside = _wants_inside()
	visible = not inside
	_collide(not inside)
	global_position = _anchor() * Data.TILE + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-20, 20))
	target = global_position
	_wait = _rng.randf_range(0.5, 2.5)

func _wants_inside() -> bool:
	var h := Game.minute / 60.0
	if info.get("visitor", false):   # visitors come over from the Station by day while their project is on
		return h < 9.0 or h >= 18.0 or not Game.visiting(id)
	return h < 7.0 or h >= 21.0

func _anchor() -> Vector2:
	var h := Game.hour()
	if info.get("visitor", false):
		return info.anchor
	if (h >= 12.0 and h < 14.0) or (h >= 17.5 and h < 20.5):
		return Data.PLAZA + Vector2((Data.NEIGHBOR_ORDER.find(id) - 1) * 2.6, 0.0)
	return info.anchor

func _physics_process(delta: float) -> void:
	if spr == null:
		return
	if talking:
		velocity = Vector2.ZERO
		return
	var want_in := _wants_inside()
	if want_in and not inside:
		_walk_to(info.door * Data.TILE, delta)
		if global_position.distance_to(info.door * Data.TILE) < 10:
			inside = true
			visible = false
			_collide(false)
		return
	if not want_in and inside:
		inside = false
		visible = true
		_collide(true)
		global_position = info.door * Data.TILE + Vector2(0, 12)
		target = global_position
	if inside:
		return
	if global_position.distance_to(target) < 6:
		step(Vector2.ZERO)
		_wait -= delta
		if _wait <= 0:
			var a: Vector2 = _anchor() * Data.TILE
			target = a + Vector2(_rng.randf_range(-110, 110), _rng.randf_range(-60, 60))
			_wait = _rng.randf_range(1.5, 4.5)
		return
	_walk_to(target, delta)

func _walk_to(p: Vector2, delta: float) -> void:
	step(p - global_position)
	_stuck = _stuck + delta if global_position.distance_to(_last) < 0.5 else 0.0
	_last = global_position
	if _stuck > 0.8:   # blocked by something: give up on this spot
		_stuck = 0.0
		target = global_position
		if _wants_inside():   # never get stuck outside at night: slip home
			global_position = info.door * Data.TILE

func _collide(on: bool) -> void:
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", not on)

func line() -> String:
	var h := Game.hour()
	var hearts := Game.hearts(id)
	var band := 3 if hearts >= 3 else (1 if hearts >= 1 else 0)
	var pool: Array = info.lines[band]
	var me := "Aria"
	if Game.can_chat(id):   # the first hello of the day speaks to the time
		if h < 10.0:
			return String(info.morning).replace("{me}", me)
		if h >= 18.0:
			return String(info.evening).replace("{me}", me)
	return String(pool[(Game.day + int(Game.minute / 30.0)) % pool.size()]).replace("{me}", me)
