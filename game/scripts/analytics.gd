extends Node
## Autoload "Analytics": stub that prints events. A real backend plugs in at launch.

func event(name: String, params: Dictionary = {}) -> void:
	print("[analytics] ", name, " ", params)


func _ready() -> void:
	event("session_start")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		event("session_end")
