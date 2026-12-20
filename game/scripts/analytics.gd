extends Node
## Autoload "Analytics": one place for every analytics event.
## On Android builds with the Godotx Firebase plugin (fetched by tools/fetch_firebase_plugin.sh in the
## APK build), events go to Firebase Analytics (project orc-lane-defense). Everywhere else they are
## only printed, so tests and the editor need no plugin.
## Firebase rules: event and param names [a-zA-Z0-9_], <= 40 chars; values int, float, bool or String.

var _core: Object = null
var _fa: Object = null
var _ready_fa := false
var _queue: Array = []   # [name, params] logged before Firebase finished starting
## Names Firebase logs itself or refuses; they are only printed.
const RESERVED := ["session_start", "first_open", "app_update", "app_remove", "screen_view", "user_engagement", "error", "ad_click", "ad_impression"]


func _ready() -> void:
	if Engine.has_singleton("GodotxFirebaseCore") and Engine.has_singleton("GodotxFirebaseAnalytics"):
		_core = Engine.get_singleton("GodotxFirebaseCore")
		_fa = Engine.get_singleton("GodotxFirebaseAnalytics")
		_core.core_initialized.connect(_on_core_initialized)
		_fa.analytics_initialized.connect(_on_analytics_initialized)
		_core.initialize()
	event("session_start")


func enabled() -> bool:
	return _fa != null


func event(name: String, params: Dictionary = {}) -> void:
	print("[analytics] ", name, " ", params)
	if _fa == null or name in RESERVED:
		return
	if _ready_fa:
		_fa.log_event(name, _clean(params))
	else:
		_queue.append([name, _clean(params)])


## Firebase drops values of other types (arrays, dictionaries, null): send those as text.
func _clean(params: Dictionary) -> Dictionary:
	var out := {}
	for k in params:
		var v = params[k]
		match typeof(v):
			TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING:
				out[str(k)] = v
			_:
				out[str(k)] = str(v)
	return out


func _on_core_initialized(success: bool) -> void:
	if success:
		_fa.initialize()
	else:
		push_warning("[analytics] Firebase Core failed to start")


func _on_analytics_initialized(success: bool) -> void:
	if not success:
		push_warning("[analytics] Firebase Analytics failed to start")
		return
	_ready_fa = true
	for e in _queue:
		_fa.log_event(e[0], e[1])
	_queue.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		event("session_end")
