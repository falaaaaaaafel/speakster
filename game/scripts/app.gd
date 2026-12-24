extends Node
## Everything that lives as long as the game: the learner, the lesson, settings, sounds and saving.

const LANGUAGE := "french"
const SAVE := "user://progress.jsonl"
const SETTINGS := "user://settings.json"
const KEYS := {
	forward = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN], left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT],
	run = [KEY_SHIFT], stroll = [KEY_CTRL], use = [KEY_E, KEY_ENTER], bell = [KEY_SPACE], bag = [KEY_B, KEY_TAB],
	map = [KEY_M], learn = [KEY_L], close = [KEY_ESCAPE],
	say_1 = [KEY_1, KEY_KP_1], say_2 = [KEY_2, KEY_KP_2], say_3 = [KEY_3, KEY_KP_3], say_4 = [KEY_4, KEY_KP_4], again = [KEY_R], help = [KEY_H],
}
const PADS := {run = JOY_BUTTON_LEFT_STICK, use = JOY_BUTTON_A, bell = JOY_BUTTON_X, bag = JOY_BUTTON_Y, map = JOY_BUTTON_BACK, learn = JOY_BUTTON_DPAD_UP, close = JOY_BUTTON_B}
const STICKS := {left = [JOY_AXIS_LEFT_X, -1.0], right = [JOY_AXIS_LEFT_X, 1.0], forward = [JOY_AXIS_LEFT_Y, -1.0], back = [JOY_AXIS_LEFT_Y, 1.0], look_left = [JOY_AXIS_RIGHT_X, -1.0], look_right = [JOY_AXIS_RIGHT_X, 1.0], look_up = [JOY_AXIS_RIGHT_Y, -1.0], look_down = [JOY_AXIS_RIGHT_Y, 1.0]}

signal progressed
signal voiced(line: String, long: float, lips: Array) # a recorded line begins

var core: Progress
var unit: Dictionary
var pack: Dictionary
var keys: Dictionary
var settings := {look = {}, begun = false, quality = "", volume = 0.9, music = 0.5, still = false, mouse = 1.0, hand = [], meaning = false, big = false}
var test := false # nothing is saved while a test runs
var hasty := false # a test that does not wait for long pictures
var clock := -1.0 # a fixed day for tests
var _voice: AudioStreamPlayer
var _music: AudioStreamPlayer
var _effects: Array[AudioStreamPlayer] = []
var _loops := {}
var _duck: Tween
var _lips := {} # when the mouth forms which sound, for every recording


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in KEYS:
		_action(a)
		for k in KEYS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a in PADS:
		var e := InputEventJoypadButton.new()
		e.button_index = PADS[a]
		InputMap.action_add_event(a, e)
	for a in STICKS:
		_action(a)
		var e := InputEventJoypadMotion.new()
		e.axis = STICKS[a][0]
		e.axis_value = STICKS[a][1]
		InputMap.action_add_event(a, e)
	for bus in ["Voice", "Music", "Effects", "City"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_voice = _speaker("Voice")
	_music = _speaker("Music")
	for k in 6:
		_effects.append(_speaker("Effects"))
	if FileAccess.file_exists("res://content/lips.json"):
		_lips = JSON.parse_string(FileAccess.get_file_as_string("res://content/lips.json"))
	_read_settings()
	open(FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else "")


func _action(name_: String) -> void:
	if not InputMap.has_action(name_):
		InputMap.add_action(name_, 0.2)


func _speaker(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Starts the learner from a saved log. The learning rules themselves live in Rust.
func open(log_: String) -> void:
	core = Progress.new()
	var trouble := core.open(log_, PackedStringArray([FileAccess.get_file_as_string("res://content/french.toml")]), _audible())
	if trouble != "":
		push_error(trouble)
		if log_ != "": # never overwrite a log that cannot be read
			DirAccess.copy_absolute(SAVE, SAVE + ".broken-%d" % int(Time.get_unix_time_from_system()))
			open("")
			return
	var course: Dictionary = JSON.parse_string(core.units(LANGUAGE))[0]
	unit = course.unit
	pack = course.pack
	keys = course.get("keys", {})


## Sentences that have a recording. The learner is never asked to listen to silence.
func _audible() -> PackedStringArray:
	var out := PackedStringArray()
	for file in ResourceLoader.list_directory("res://content/audio"):
		if file.ends_with(".mp3") and not file.ends_with("-asli.mp3"):
			out.append("fr-a1-01/" + file.trim_suffix(".mp3"))
	return out


## Days since 1970, with the local midnight at .0, as the learning rules want it.
func now() -> float:
	if clock >= 0:
		return clock
	return (Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0) / 86400.0


func uid() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


func save() -> void:
	progressed.emit()
	if test:
		return
	# First next to the old file, so that a crash cannot leave half a log.
	var f := FileAccess.open(SAVE + ".new", FileAccess.WRITE)
	if f == null:
		push_error("cannot save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(core.export())
	f.close()
	DirAccess.rename_absolute(SAVE + ".new", SAVE)


func keep_settings() -> void:
	_apply()
	if test:
		return
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings, "\t"))


func _read_settings() -> void:
	if FileAccess.file_exists(SETTINGS):
		var old = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if old is Dictionary:
			for k in settings:
				if old.has(k) and typeof(old[k]) == typeof(settings[k]):
					settings[k] = old[k]
	var look: Dictionary = Cast.DEFAULT.duplicate()
	for k in look:
		if settings.look.has(k):
			look[k] = int(settings.look[k]) if look[k] is int else settings.look[k]
	if not settings.look.is_empty() and not settings.look.has("person"):
		look.person = "" # from before people could be chosen
	Cast.complete(look)
	settings.look = look
	_apply()


func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings.volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(settings.music * 0.55, 0.0001)))


func traveller_name() -> String:
	return settings.look.name if settings.look.name != "" else "Pelancong"


## The state of every quest: closed, open or done.
func chapter() -> Dictionary:
	var out := {}
	for pair in JSON.parse_string(core.chapter(unit.id)):
		out[pair[0]] = pair[1]
	return out


## The quest to do now, or an empty dictionary when the chapter is over. Optional ones come last.
func quest() -> Dictionary:
	var state := chapter()
	for optional in [false, true]:
		for q in unit.quests:
			if state[q.id] == "open" and q.optional == optional:
				return q
	return {}


func find(list: Array, id: String) -> Dictionary:
	for x in list:
		if x.id == id:
			return x
	return {}


func hero() -> Dictionary:
	return JSON.parse_string(core.hero(LANGUAGE))


func ease() -> String:
	return core.ease(LANGUAGE)


func due() -> int:
	return int(JSON.parse_string(core.today(LANGUAGE, now())).due)


## Cards in the hand: the chosen ones that are really earned, filled up with others.
func hand() -> PackedStringArray:
	var earned := core.cards(unit.id)
	var out := PackedStringArray()
	for c in settings.hand:
		if c in earned and out.size() < 4:
			out.append(c)
	for c in earned:
		if c not in out and out.size() < 4:
			out.append(c)
	return out


# Sound

## Lines that the traveller says: answers in talks and duels, and sentences of the study friend.
func mine(line: String) -> bool:
	var tail := line.get_slice("-", line.get_slice_count("-") - 1)
	return tail == "reply" or tail.is_valid_int() or find(unit.items, line).get("speaker") == "companion"


func has_voice(line: String) -> bool:
	return ResourceLoader.exists("res://content/audio/%s.mp3" % line)


## Says a recorded line. `slow` is the version for beginners, otherwise the speaker's own speed.
## Returns how long it takes, or 0 when the line has no recording yet.
func say(line: String, slow := true) -> float:
	var file := "res://content/audio/%s%s.mp3" % [line, "" if slow else "-asli"]
	if not ResourceLoader.exists(file):
		file = "res://content/audio/%s.mp3" % line
		if not ResourceLoader.exists(file):
			return 0.0
	_voice.stream = load(file)
	_voice.play()
	var long := _voice.stream.get_length()
	voiced.emit(line, long, _lips.get(file.get_file().get_basename(), []))
	_quiet(long)
	return long


func hush() -> void:
	_voice.stop()


func speaking() -> bool:
	return _voice.playing


## How far the voice is, as it is heard: a loudspeaker is always a little behind.
func voice_time() -> float:
	return _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


## Music and city step back while somebody speaks.
func _quiet(long: float) -> void:
	if _duck:
		_duck.kill()
	_duck = create_tween()
	for bus in ["Music", "City"]:
		var i := AudioServer.get_bus_index(bus)
		var full: float = linear_to_db(maxf(settings.music * 0.55, 0.0001)) if bus == "Music" else 0.0
		_duck.parallel().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), full - 11.0, 0.25)
	_duck.tween_interval(long)
	for bus in ["Music", "City"]:
		var i := AudioServer.get_bus_index(bus)
		var full: float = linear_to_db(maxf(settings.music * 0.55, 0.0001)) if bus == "Music" else 0.0
		_duck.parallel().tween_method(func(v): AudioServer.set_bus_volume_db(i, v), full - 11.0, full, 0.8)


func sound(name_: String, loud := 0.0, pitch := 1.0) -> void:
	var file := "res://assets/sounds/%s.ogg" % name_
	for p in _effects:
		if not p.playing:
			p.stream = load(file)
			p.volume_db = loud
			p.pitch_scale = pitch
			p.play()
			return


func music(on: bool, long := 3.0) -> void:
	if on and not _music.playing:
		var file := "res://content/audio/french.mp3"
		if ResourceLoader.exists(file):
			var s: AudioStreamMP3 = load(file)
			s.loop = true
			_music.stream = s
			_music.volume_db = -40
			_music.play()
	create_tween().tween_property(_music, "volume_db", 0.0 if on else -50.0, long)


## A sound that goes on, such as the river. `loud` from 0 to 1.
func loop(name_: String, loud: float) -> void:
	if not _loops.has(name_):
		if loud < 0.01:
			return
		var p := _speaker("City")
		var s: AudioStreamOggVorbis = load("res://assets/sounds/%s.ogg" % name_)
		s.loop = true
		p.stream = s
		p.volume_db = -60
		p.play()
		_loops[name_] = p
	var player: AudioStreamPlayer = _loops[name_]
	player.volume_db = lerpf(player.volume_db, linear_to_db(maxf(loud, 0.001)), 0.06)
