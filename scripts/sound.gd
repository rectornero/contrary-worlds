extends Node
## Autoload "Sound": one-shot effects from assets/sfx and the town music (the Dimwick stems from Starchasers).

var _pool: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var music_night: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6
		add_child(p)
		_pool.append(p)
	music = _loop("res://assets/music/dimwick_l0.ogg", -12)
	music_night = _loop("res://assets/music/dimwick_l1.ogg", -40)

func _loop(path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = true
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p

func start_music() -> void:
	if not music.playing:
		music.play()
		music_night.play()

## The second stem fades in after dark.
func set_night(n: float) -> void:
	music_night.volume_db = lerpf(-40.0, -12.0, n)
	music.volume_db = lerpf(-12.0, -18.0, n)

func play(name: String, pitch := 1.0) -> void:
	var path := "res://assets/sfx/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	for p in _pool:
		if not p.playing:
			p.stream = load(path)
			p.pitch_scale = pitch
			p.play()
			return
