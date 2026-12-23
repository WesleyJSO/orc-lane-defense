class_name KeptHttp
extends RefCounted
## Small writes over one connection that stays open between them. HTTPRequest opens a new secure
## connection each time, and that costs far more traffic than the few bytes of a score.

const TIMEOUT_S := 15.0

var _http: HTTPClient = null
var _host := ""


func close() -> void:
	if _http != null:
		_http.close()
	_http = null


## PUT `body` and wait for the answer; returns the http code (0 = no connection). A kept connection
## that the server closed meanwhile is opened again once.
func put(tree: SceneTree, url: String, body: String) -> int:
	var kept := _http != null
	var code := await _put_once(tree, url, body)
	if code == 0 and kept:
		code = await _put_once(tree, url, body)
	return code


func _put_once(tree: SceneTree, url: String, body: String) -> int:
	var u := SseStream.split_url(url)
	var until := Time.get_ticks_msec() + int(TIMEOUT_S * 1000.0)
	var host := "%s:%d" % [u.host, u.port]
	if _http == null or host != _host:
		close()
		_host = host
		_http = HTTPClient.new()
		if _http.connect_to_host(u.host, u.port, TLSOptions.client() if u.tls else null) != OK:
			close()
			return 0
	if not await _wait(tree, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], until):
		return 0
	if _http.get_status() != HTTPClient.STATUS_CONNECTED \
			or _http.request(HTTPClient.METHOD_PUT, u.path, ["Content-Type: application/json", "X-Android-Package: com.wesleyjso.orclane"], body) != OK:
		close()
		return 0
	if not await _wait(tree, [HTTPClient.STATUS_REQUESTING], until):
		return 0
	var code := _http.get_response_code() if _http.has_response() else 0
	while _http != null and _http.get_status() == HTTPClient.STATUS_BODY:   # empty the line for the next write
		_http.read_response_body_chunk()
		if Time.get_ticks_msec() > until:
			close()
			break
		await tree.process_frame
		if _http != null:
			_http.poll()
	if _http != null and _http.get_status() != HTTPClient.STATUS_CONNECTED:
		close()
	return code


## Polls while the connection is in one of `states`. False = timed out or closed meanwhile.
func _wait(tree: SceneTree, states: Array, until: int) -> bool:
	while true:
		if _http == null:
			return false
		_http.poll()
		if not states.has(_http.get_status()):
			return true
		if Time.get_ticks_msec() > until:
			close()
			return false
		await tree.process_frame
	return false
