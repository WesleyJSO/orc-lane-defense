extends Node
## Autoload "RemoteConfig": downloads balance changes from Firebase Remote Config (project
## orc-lane-defense, parameter "balance" = JSON with the same shape as data/balance.json, only the
## values to change). They are saved to Game.REMOTE_BALANCE_PATH and used from the NEXT start, so
## numbers never change in the middle of a session. Android only; uses the Firebase REST API
## (installations + fetch), so no extra plugin. The API key is the app's public Firebase key.

const API_KEY := "AIzaSyBM1H9x-tN55F2t3Wz0R-uGNoXYtLp8MlA"
const PROJECT := "orc-lane-defense"
const PROJECT_NUMBER := "901556800402"
const APP_ID := "1:901556800402:android:803d3ec7125df20c6bcf4b"
const IDS_PATH := "user://remote_ids.json"
const PARAM := "balance"
const START_DELAY := 4.0

var _ids: Dictionary = {}   # fid, refresh, token, token_exp


func _ready() -> void:
	if OS.get_name() != "Android":
		return
	var f := FileAccess.open(IDS_PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			_ids = d
	await get_tree().create_timer(START_DELAY).timeout
	_run()


func _run() -> void:
	if not await _ensure_token():
		return
	var body := {"appInstanceId": _ids.fid, "appInstanceIdToken": _ids.token, "appId": APP_ID,
		"appVersion": str(ProjectSettings.get_setting("application/config/version")),
		"packageName": "com.wesleyjso.orclane", "languageCode": OS.get_locale_language(),
		"platformVersion": OS.get_version()}
	var r := await _post("https://firebaseremoteconfig.googleapis.com/v1/projects/%s/namespaces/firebase:fetch" % PROJECT_NUMBER,
		body, ["X-Goog-Firebase-Installations-Auth: " + str(_ids.token)])
	if r.is_empty():
		return
	var entries: Dictionary = r.get("entries", {})
	var state := str(r.get("state", ""))
	if state == "NO_TEMPLATE" or state == "EMPTY_CONFIG" or not entries.has(PARAM):
		_save_balance("{}")
	elif state == "UPDATE":
		var o = JSON.parse_string(str(entries[PARAM]))
		if typeof(o) == TYPE_DICTIONARY:
			_save_balance(JSON.stringify(o))
			Analytics.event("remote_config", {"keys": o.size()})
		else:
			push_warning("[remote] 'balance' is not a JSON object, ignored")


func _save_balance(txt: String) -> void:
	var f := FileAccess.open(Game.REMOTE_BALANCE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(txt)


## A Firebase installation ID and a fresh auth token (registers this install the first time).
func _ensure_token() -> bool:
	var now := Time.get_unix_time_from_system()
	if _ids.has("token") and float(_ids.get("token_exp", 0)) > now + 3600.0:
		return true
	var r: Dictionary
	if _ids.has("refresh"):
		r = await _post("https://firebaseinstallations.googleapis.com/v1/projects/%s/installations/%s/authTokens:generate" % [PROJECT, _ids.fid],
			{"installation": {"sdkVersion": "a:17.0.0"}}, ["Authorization: FIS_v2 " + str(_ids.refresh)])
		if not r.is_empty():
			_ids.token = r.token
			_ids.token_exp = now + float(str(r.get("expiresIn", "3600s")).trim_suffix("s"))
	if r.is_empty():
		r = await _post("https://firebaseinstallations.googleapis.com/v1/projects/%s/installations" % PROJECT,
			{"fid": _new_fid(), "appId": APP_ID, "authVersion": "FIS_v2", "sdkVersion": "a:17.0.0"}, [])
		if r.is_empty():
			return false
		_ids = {"fid": r.fid, "refresh": r.refreshToken, "token": r.authToken.token,
			"token_exp": now + float(str(r.authToken.get("expiresIn", "3600s")).trim_suffix("s"))}
	var f := FileAccess.open(IDS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_ids))
	return true


## Firebase installation ID: 17 random bytes, first 4 bits 0111, base64url, 22 chars.
static func _new_fid() -> String:
	var b := PackedByteArray()
	for i in 17:
		b.append(randi() % 256)
	b[0] = 0x70 | (b[0] & 0x0f)
	return Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").substr(0, 22)


func _post(url: String, body: Dictionary, extra: Array) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var headers := ["Content-Type: application/json", "X-Goog-Api-Key: " + API_KEY,
		"X-Android-Package: com.wesleyjso.orclane"] + extra
	if req.request(url, PackedStringArray(headers), HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		req.queue_free()
		return {}
	var res: Array = await req.request_completed
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		push_warning("[remote] %s -> %s %s" % [url.get_slice("/", 2), res[0], res[1]])
		return {}
	var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return d if typeof(d) == TYPE_DICTIONARY else {}
