extends Node
## Autoload "Analytics": analytics events and crash reports, behind the player's consent.
## On Android builds with the Godotx Firebase plugin (fetched by tools/fetch_firebase_plugin.sh in the
## APK build), events go to Firebase Analytics and crashes to Crashlytics (project orc-lane-defense).
## Both start OFF (privacy-safe defaults in the export) and turn on only after the player says yes
## (Game.consent, asked on first launch, changeable in Settings). Elsewhere events are only printed.
## Firebase rules: event and param names [a-zA-Z0-9_], <= 40 chars; values int, float, bool or String.

const PRIVACY_URL := "https://wesleyjso.github.io/kettleborn/orc-lane/privacy.html"
## Names Firebase logs itself or refuses; they are only printed.
const RESERVED := ["session_start", "first_open", "app_update", "app_remove", "screen_view", "user_engagement", "error", "ad_click", "ad_impression"]
const MAX_QUEUE := 100

var _core: Object = null
var _fa: Object = null
var _crash: Object = null
var _ready_fa := false
var _queue: Array = []   # [name, params] logged before Firebase started or before the player answered
var _start_ms := 0


func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	if Engine.has_singleton("GodotxFirebaseCore") and Engine.has_singleton("GodotxFirebaseAnalytics"):
		_core = Engine.get_singleton("GodotxFirebaseCore")
		_fa = Engine.get_singleton("GodotxFirebaseAnalytics")
		if Engine.has_singleton("GodotxFirebaseCrashlytics"):
			_crash = Engine.get_singleton("GodotxFirebaseCrashlytics")
		_core.core_initialized.connect(_on_core_initialized)
		_fa.analytics_initialized.connect(_on_analytics_initialized)
		_core.initialize()
	event("session_start")


func enabled() -> bool:
	return _fa != null


func _consent() -> int:
	var g := get_node_or_null("/root/Game")
	return int(g.consent) if g else -1


func event(name: String, params: Dictionary = {}) -> void:
	print("[analytics] ", name, " ", params)
	if _fa == null or name in RESERVED or _consent() == 0:
		return
	if _ready_fa and _consent() == 1:
		_fa.log_event(name, _clean(params))
	elif _queue.size() < MAX_QUEUE:
		_queue.append([name, _clean(params)])


## The player's answer (first-launch prompt or Settings). Applies to analytics and crash reports.
func set_consent(granted: bool) -> void:
	Game.consent = 1 if granted else 0
	Game.save_game()
	_apply_consent()
	event("consent", {"granted": granted})


func _apply_consent() -> void:
	if _consent() < 0:
		return
	var granted := _consent() == 1
	if _fa and _ready_fa:
		var state := "granted" if granted else "denied"
		# no ad SDK yet: ad signals stay denied until AdMob and its own consent form arrive
		_fa.set_consent({"analytics_storage": state, "ad_storage": "denied", "ad_user_data": "denied", "ad_personalization": "denied"})
		_fa.set_analytics_collection_enabled(granted)
		if granted:
			for e in _queue:
				_fa.log_event(e[0], e[1])
		_queue.clear()
	if _crash:
		_crash.set_crashlytics_collection_enabled(granted)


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


## Short note kept with the next crash report (what the player was doing).
func crash_log(msg: String) -> void:
	if _crash and _consent() == 1:
		_crash.log_message(msg)


func _on_core_initialized(success: bool) -> void:
	if not success:
		push_warning("[analytics] Firebase Core failed to start")
		return
	_fa.initialize()
	if _crash:
		_crash.crashlytics_initialized.connect(_on_crash_initialized)
		_crash.initialize()


func _on_analytics_initialized(success: bool) -> void:
	if not success:
		push_warning("[analytics] Firebase Analytics failed to start")
		return
	_ready_fa = true
	_apply_consent()


func _on_crash_initialized(success: bool) -> void:
	if success and _consent() == 1:
		_crash.set_custom_value_string("version", str(ProjectSettings.get_setting("application/config/version")))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		# where players stop: map, tab and how long this session was
		event("session_end", {"map": Game.map, "seconds": int((Time.get_ticks_msec() - _start_ms) / 1000), "tab": Game.ui_tab})
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_start_ms = Time.get_ticks_msec()
