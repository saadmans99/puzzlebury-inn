extends Node
## Autoload: sound effects and the music loop (all synthesized by tools/gen_audio.gd).
## Every button ticks on its own (buttons with meta "silent" don't); screens call Sfx.play().
## Respects the Sound and Music settings.

const NAMES := ["tap", "pick", "drop", "happy", "sad", "star", "hint", "wrong", "dial", "letter", "unlock", "win", "whoosh"]
const VOLUME := {"tap": -9.0, "dial": -11.0, "letter": -7.0, "whoosh": -14.0, "pick": -6.0, "drop": -5.0,
	"happy": -7.0, "sad": -8.0, "star": -6.0, "hint": -6.0, "wrong": -6.0, "unlock": -3.0, "win": -3.0}
const MUSIC_DB := -17.0

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _last := {}        # name -> msec: the same sound twice within a few ms plays once


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var path := "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)
	if ResourceLoader.exists("res://audio/music.wav"):
		var m: AudioStreamWAV = load("res://audio/music.wav")
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = int(round(m.get_length() * m.mix_rate))
		_music.stream = m
	get_tree().node_added.connect(_on_node_added)
	update_music()


func play(name: String, pitch := 1.0, db := 0.0) -> void:
	if not Game.sound_on() or not _streams.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -1000)) < 40:
		return
	_last[name] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = float(VOLUME.get(name, -6.0)) + db
	p.play()


## The app went to the background (or came back): hold the music where it is.
func set_paused(paused: bool) -> void:
	if _music:
		_music.stream_paused = paused


## Start or stop the music to match the setting.
func update_music() -> void:
	if _music.stream == null:
		return
	if Game.music_on() and not _music.playing:
		_music.play()
	elif not Game.music_on():
		_music.stop()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(func():
			if not n.has_meta("silent"):
				play("tap"))
