class_name Meter
extends Control
## Five bars that dance with the learner's own voice, so everybody sees the microphone works.

var _loud := 0.0
var _shown := [0.0, 0.0, 0.0, 0.0, 0.0]
var _time := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(56, 34)
	size_flags_vertical = SIZE_SHRINK_CENTER


func hear(loud: float) -> void:
	_loud = loud


func _process(delta: float) -> void:
	_time += delta
	for k in 5:
		var wave := 0.55 + 0.45 * sin(_time * (9.0 + k * 1.7) + k * 1.3)
		var wish := clampf(_loud, 0.0, 1.0) * wave * (1.0 - absf(k - 2) * 0.18)
		if _loud < 0.0: # listening is over, now it is thinking
			wish = 0.22 + 0.22 * sin(_time * 6.0 - k * 0.9)
		_shown[k] = lerpf(_shown[k], wish, 1.0 - exp(-18.0 * delta))
	queue_redraw()


func _draw() -> void:
	for k in 5:
		var tall: float = maxf(5.0, _shown[k] * size.y)
		draw_style_box(Ui.box(Ui.RED, Color.TRANSPARENT, 0, 3, Vector2.ZERO), Rect2(k * 11.0, (size.y - tall) / 2, 7, tall))
