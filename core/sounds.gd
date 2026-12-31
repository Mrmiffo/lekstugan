extends Node
## Autoload. Plays all sounds and the music. They are made by tools/make_sounds.py.
##   Sounds.play("pop")           a sound effect
##   Sounds.hold("stir", 0.8)     a sound that goes on for as long as this is called again and again
##   Sounds.music("kitchen")      a tune, until another one is asked for

const FOLDER := "res://core/audio/"
const EFFECTS: Array[String] = [
	"tap", "page", "pop", "click", "horn", "meow", "hiss", "drop", "done", "fanfare", "whoosh", "sparkle", "stamp", "undo", "paper", "crumple",
	"egg_tap", "egg_crack", "plop", "rattle", "chop", "tick", "right", "squeeze", "cloth", "flush", "yawn", "quack", "beep", "coin", "register", "oven_tick", "door", "pling", "cut", "bite", "slurp",
]
const LOOPS: Array[String] = ["scribble", "pour", "powder", "stir", "roll", "bubble", "sizzle", "siren", "brush"]
const TUNES: Array[String] = ["meadow", "drawing", "kitchen", "letters", "words", "numbers", "sums",
		"reading", "coloring", "puzzle", "fire", "police", "ambulance", "night", "shop"]

## The music stays far behind the sound effects.
const MUSIC_VOLUME := 0.32
const MUSIC_FADE := 0.8
const VOICES := 10
## The same sound can't start again sooner than this, in milliseconds.
const PAUSE := 40
const PAUSES := {"whoosh": 280, "sparkle": 350}
## These come often, so their pitch varies a little each time.
const VARIED := {"pop": 0.06, "click": 0.05, "chop": 0.08, "bite": 0.1, "egg_tap": 0.08, "plop": 0.08, "slurp": 0.08,
		"whoosh": 0.1, "stamp": 0.06, "cut": 0.08, "rattle": 0.08, "cloth": 0.08, "quack": 0.07, "coin": 0.05}

## Silences everything, also after a restart. How loud it is otherwise is up to the phone.
var muted := false:
	set(value):
		muted = value
		AudioServer.set_bus_mute(0, muted)
		_save()
var save_path := "user://sound.cfg"

var tune := ""
## How many times each sound has been played, for the tests.
var count: Dictionary[String, int] = {}

var _effects: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _last: Dictionary[String, int] = {}
var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _wanted: Dictionary[String, float] = {}
var _until: Dictionary[String, float] = {}
var _time := 0.0
var _music: AudioStreamPlayer
var _fade: Tween


func _ready() -> void:
	_load()
	for sound in EFFECTS:
		_effects[sound] = load(FOLDER + sound + ".wav")
	for i in VOICES:
		_voices.append(_player(null))
	for loop in LOOPS:
		_loops[loop] = _player(_looping("loop_" + loop))
		_wanted[loop] = 0.0
		_until[loop] = 0.0
	_music = _player(null)


func _process(delta: float) -> void:
	_time += delta
	for loop in LOOPS:
		var player := _loops[loop]
		var target := _wanted[loop] if _time < _until[loop] else 0.0
		if target == 0.0 and not player.playing:
			continue
		var volume := move_toward(player.volume_linear, target, delta * (9.0 if target > 0.0 else 6.0))
		player.volume_linear = volume
		if volume <= 0.0:
			player.stop()
		elif not player.playing:
			player.play(randf() * player.stream.get_length())


func _notification(what: int) -> void:
	# Quiet while the phone does something else.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_music.stream_paused = true
		for loop in LOOPS:
			_until[loop] = 0.0
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_music.stream_paused = false


func play(sound: String, pitch := 1.0) -> void:
	if sound == "":
		return
	if not _effects.has(sound):
		push_error("There is no sound called " + sound)
		return
	var now := Time.get_ticks_msec()
	if now - _last.get(sound, -1000) < PAUSES.get(sound, PAUSE):
		return
	_last[sound] = now
	count[sound] = count.get(sound, 0) + 1
	var voice := _free_voice()
	var varied: float = VARIED.get(sound, 0.0)
	voice.stream = _effects[sound]
	voice.pitch_scale = pitch * randf_range(1.0 - varied, 1.0 + varied)
	voice.play()


## Strength is the volume, 0 to 1. Fades out when nobody has asked for it for a moment.
func hold(loop: String, strength := 1.0, seconds := 0.15) -> void:
	if not _loops.has(loop):
		push_error("There is no loop called " + loop)
		return
	count[loop] = count.get(loop, 0) + 1
	_wanted[loop] = clampf(strength, 0.0, 1.0)
	_until[loop] = _time + seconds


func music(new_tune: String) -> void:
	if new_tune == tune:
		return
	tune = new_tune
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_linear", 0.0, MUSIC_FADE)
	_fade.tween_callback(func() -> void:
		_music.stream = _looping("music_" + new_tune)
		_music.volume_linear = 0.0
		_music.play())
	_fade.tween_property(_music, "volume_linear", MUSIC_VOLUME, MUSIC_FADE)


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("sound", "muted", muted)
	var error := file.save(save_path)
	if error != OK:
		push_warning("Could not save the sound setting: " + error_string(error))


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) == OK:
		muted = file.get_value("sound", "muted", false) == true


func _free_voice() -> AudioStreamPlayer:
	var oldest := _voices[0]
	for voice in _voices:
		if not voice.playing:
			return voice
		if voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest


func _looping(file: String) -> AudioStreamOggVorbis:
	var stream: AudioStreamOggVorbis = load(FOLDER + file + ".ogg")
	stream.loop = true
	return stream


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_linear = 0.0 if stream else 1.0
	add_child(player)
	return player
