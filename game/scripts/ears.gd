class_name Ears
## Free speech recognition on the learner's own computer. Nothing that is said leaves it, and
## nothing is recorded. Where it cannot work, the microphone is not offered at all.

const MODEL := "ggml-small-q5_1.bin"
const BUS := "Ear"

static var instead: AudioStream # a recording in place of the microphone, for tests
static var _core: Hearing
static var _able := -1


static func ready_() -> bool:
	if _able < 0:
		_core = Hearing.new()
		_able = 0
		for folder in [OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://bin")]:
			if _core.open(folder.path_join(MODEL)):
				_able = 1
				break
	return _able == 1


## Listens for one sentence and returns it as text; empty when nothing was understood.
## `meter` is told how loud it is, `still` says whether anybody is still waiting.
static func hear(where: Node, meter: Callable, still: Callable) -> String:
	if not ready_():
		return ""
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_mute(bus, true) # it is heard by the recogniser, not by the learner
		var keep := AudioEffectCapture.new()
		keep.buffer_length = 2.0 # a slow picture must not cost a syllable
		AudioServer.add_bus_effect(bus, keep)
	var capture: AudioEffectCapture = AudioServer.get_bus_effect(bus, 0)
	var ear := AudioStreamPlayer.new()
	ear.stream = instead if instead else AudioStreamMicrophone.new()
	ear.bus = BUS
	where.add_child(ear)
	capture.clear_buffer()
	ear.play()
	_core.start(int(AudioServer.get_mix_rate()))
	var moment := "waiting"
	while moment in ["waiting", "speaking"] and still.call():
		await where.get_tree().process_frame
		var frames := capture.get_frames_available()
		if frames > 0:
			moment = _core.push(capture.get_buffer(frames))
			meter.call(_core.level())
	ear.stop() # the microphone is off before anything else happens
	ear.queue_free()
	meter.call(-1.0)
	if moment != "done":
		return ""
	_core.think(App.LANGUAGE)
	var said = _core.text()
	while said == null and still.call():
		await where.get_tree().process_frame
		said = _core.text()
	return said if said != null else ""
