class_name Ears
## Free speech recognition on the learner's own computer. Nothing that is said leaves it.
## Until a model is there, `ready_` is false and the microphone is not offered.

static func ready_() -> bool:
	return false


static func hear(_where: Node) -> String:
	return ""
