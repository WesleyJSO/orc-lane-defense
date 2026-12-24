extends Node
## Autoload "Alerts": the phone's notification when an event starts (Wesley, 2026-12-24).
## The phone keeps the alarms itself (tools/android/EventAlerts.java, added to the APK build by
## tools/install_event_alerts.py), so it works with the game closed and without a server.
## The plan is made again whenever the game starts or leaves the screen, always from EventSchedule.
## Numbers: balance.events.alerts. Elsewhere than Android nothing happens.

signal changed(on: bool)   # the player's answer to Android's question, or a change in the phone's settings

const PATH := "user://alerts.json"
const PERMISSION := "android.permission.POST_NOTIFICATIONS"
const CLASS := "com.wesleyjso.orclane.EventAlerts"

var wanted := true     # the switch in Settings
var offered := false   # the game explained the alerts once (main._alerts_popup)
var asked := false     # Android's permission question was shown once
var test_at := 0.0     # development: also notify at this time (Game.now)
var _java: Object = null
var _activity: Object = null


func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if typeof(d) == TYPE_DICTIONARY:
		wanted = bool(d.get("wanted", true))
		offered = bool(d.get("offered", false))
		asked = bool(d.get("asked", false))
	if not Engine.has_singleton("AndroidRuntime"):
		return
	_activity = Engine.get_singleton("AndroidRuntime").getActivity()
	_java = JavaClassWrapper.wrap(CLASS)
	if _java == null:
		push_warning("[alerts] EventAlerts is not in this build")
		return
	get_tree().on_request_permissions_result.connect(_on_answer)
	_java.setInFront(_activity, true)
	replan()


## The next alerts: [{type, at, until}], unix times. One that falls in the quiet hours of the
## player's night (utc_offset in seconds) waits for the morning; the event is still on by then.
static func upcoming(c: Dictionary, t: float, utc_offset: float) -> Array:
	var a: Dictionary = c.alerts
	var out: Array = []
	var from := t
	while out.size() < int(a.ahead):
		var i := EventSchedule.info_at(c, from)
		if i.is_empty():
			break
		from = float(i.end) + 1.0
		var at := _after_quiet(float(i.start), utc_offset, float(a.quiet_from), float(a.quiet_to))
		if at > t and at < float(i.play_end):
			out.append({"type": i.type, "at": at, "until": i.play_end})
	return out


## t, or the end of the quiet hours (local time, past midnight) if t is inside them.
static func _after_quiet(t: float, utc_offset: float, quiet_from: float, quiet_to: float) -> float:
	var hour := fposmod(t + utc_offset, 86400.0) / 3600.0
	if hour >= quiet_from or hour < quiet_to:
		return t + fposmod(quiet_to - hour, 24.0) * 3600.0
	return t


## Hands the phone the alerts of the next events (none if the switch is off).
func replan() -> void:
	if _java == null:
		return
	var list: Array = []
	if wanted:
		list = upcoming(Events.cfg(), Events.now(), float(Time.get_time_zone_from_system().bias) * 60.0)
		if test_at > Events.now():
			list.push_front({"type": Events.info().type, "at": test_at, "until": test_at + 3600.0})
	var to_phone := Time.get_unix_time_from_system() - Events.now()   # the alarms follow the phone's clock
	var plan: Array = []
	for e in list:
		plan.append({"at": int((float(e.at) + to_phone) * 1000.0), "until": int((float(e.until) + to_phone) * 1000.0),
			"title": tr("%s has started!") % Events.type_name(e.type), "text": tr("Come in and climb the ranking before time runs out.")})
	_java.plan(_activity, JSON.stringify(plan), tr("Events"))


## Whether alerts will show: the switch is on and the phone allows them.
func active() -> bool:
	return wanted and (_java == null or _java.allowed(_activity))


## True the first time the player goes to the events, where the phone still needs a yes (Android 13+).
func should_offer() -> bool:
	return _java != null and wanted and not offered and not _java.allowed(_activity) and _java.canAsk(_activity, asked)


## The answer to the game's own card: a yes brings Android's question.
func answer_offer(yes: bool) -> void:
	offered = true
	_save()
	if yes:
		_ask()


## The switch in Settings.
func set_wanted(on: bool) -> void:
	wanted = on
	_save()
	replan()
	if on and _java != null and not _java.allowed(_activity):
		if _java.canAsk(_activity, asked):
			_ask()
		else:
			_java.openSettings(_activity)   # refused before: only the phone's settings can allow it now


func _ask() -> void:
	asked = true
	_save()
	OS.request_permission(PERMISSION)


func _on_answer(permission: String, _granted: bool) -> void:
	if permission == PERMISSION:
		changed.emit(active())


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"wanted": wanted, "offered": offered, "asked": asked}))


func _notification(what: int) -> void:
	if _java == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		replan()   # clock, language and schedule may have changed since the start
		_java.setInFront(_activity, false)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_java.setInFront(_activity, true)
		changed.emit(active())   # the phone's settings may have changed
