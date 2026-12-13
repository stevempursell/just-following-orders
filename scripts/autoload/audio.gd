extends Node
## Sound effects and music. All audio is synthesized offline into
## res://assets/audio (see tools/make_audio.py) and loaded here.

var players: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var streams: Dictionary = {}
var current_music := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	add_child(music)
	for n in ["click", "tap", "mail", "case", "cash", "error", "alert", "page", "type", "chime", "stamp", "news", "thud", "day_end", "music_office", "music_tense", "music_eval", "music_title"]:
		var path := "res://assets/audio/%s.ogg" % n
		if not ResourceLoader.exists(path):
			path = "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			streams[n] = load(path)

func play(name: String, pitch: float = 1.0) -> void:
	if not streams.has(name):
		return
	var vol: float = G.settings.get("sfx", 0.8)
	if vol <= 0.01:
		return
	for p in players:
		if not p.playing:
			p.stream = streams[name]
			p.pitch_scale = pitch
			p.volume_db = linear_to_db(vol)
			p.play()
			return

func play_music(name: String) -> void:
	if name == current_music and music.playing:
		return
	current_music = name
	if not streams.has(name):
		music.stop()
		return
	var s = streams[name]
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	music.stream = s
	update_volume()
	music.play()

func stop_music() -> void:
	current_music = ""
	music.stop()

func update_volume() -> void:
	var v: float = G.settings.get("music", 0.6)
	music.volume_db = linear_to_db(maxf(v, 0.0001)) - 6.0
	music.stream_paused = v <= 0.01
