class_name SseStream
extends RefCounted
## Server-sent events over HTTPClient: one open connection on which the Realtime Database pushes
## every change of a node, so nobody has to ask again and again. Never blocks: call poll() every
## frame. The owner decides when to open it again after it closes.

signal event(kind: String, data: Variant)   # put, patch, keep-alive, cancel, auth_revoked
signal closed(reason: String)               # lost or refused (not emitted by close())

const CONNECT_S := 20.0   # give up when there is no answer by then
const SILENCE_S := 75.0   # the server sends a keep-alive every 30 s: longer silence = dead line
const MAX_REDIRECTS := 3

var live := false         # the server accepted the stream
var _http: HTTPClient = null
var _path := ""
var _asked := false
var _quiet := 0.0
var _redirects := 0
var _buf := PackedByteArray()
var _kind := ""
var _data := ""


## "https://host[:port]/path?query" -> {host, port, tls, path}
static func split_url(url: String) -> Dictionary:
	var tls := url.begins_with("https://")
	var rest := url.get_slice("://", 1)
	var slash := rest.find("/")
	var host := rest if slash < 0 else rest.left(slash)
	return {"host": host.get_slice(":", 0), "port": int(host.get_slice(":", 1)) if host.contains(":") else (443 if tls else 80),
		"tls": tls, "path": "/" if slash < 0 else rest.substr(slash)}


func is_open() -> bool:
	return _http != null


func open(url: String) -> void:
	_redirects = 0
	_connect(url)


func close() -> void:
	if _http != null:
		_http.close()
	_http = null
	live = false
	_buf.clear()
	_kind = ""
	_data = ""


func _connect(url: String) -> void:
	close()
	_quiet = 0.0
	_asked = false
	var u := split_url(url)
	_path = u.path
	_http = HTTPClient.new()
	if _http.connect_to_host(u.host, u.port, TLSOptions.client() if u.tls else null) != OK:
		_fail("connect")


func _fail(reason: String) -> void:
	close()
	closed.emit(reason)


func poll(delta: float) -> void:
	if _http == null:
		return
	_quiet += delta
	if _quiet > (SILENCE_S if live else CONNECT_S):
		_fail("silence")
		return
	_http.poll()
	match _http.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			pass
		HTTPClient.STATUS_CONNECTED:
			if _asked:   # answered without a body, or the body ended
				if not _answered():
					return
				_fail("ended")
			else:
				_asked = true
				if _http.request(HTTPClient.METHOD_GET, _path, ["Accept: text/event-stream", "X-Android-Package: com.wesleyjso.orclane"]) != OK:
					_fail("request")
		HTTPClient.STATUS_BODY:
			if not live and not _answered():
				return
			live = true
			while _http != null and _http.get_status() == HTTPClient.STATUS_BODY:
				var chunk := _http.read_response_body_chunk()
				if chunk.is_empty():
					break
				_quiet = 0.0
				feed(chunk)
		_:
			_fail("lost")


## False when the answer is not a stream: follows a redirect or gives up.
func _answered() -> bool:
	var code := _http.get_response_code()
	if code == 200:
		return true
	if code in [301, 302, 307, 308] and _redirects < MAX_REDIRECTS:
		for h in _http.get_response_headers():
			if h.to_lower().begins_with("location:"):
				var to := h.substr(9).strip_edges()
				if to.begins_with("http"):
					_redirects += 1
					_connect(to)
					return false
	_fail("http %d" % code)
	return false


## Takes raw bytes in pieces of any size and emits each complete event.
func feed(bytes: PackedByteArray) -> void:
	_buf.append_array(bytes)
	var from := 0
	var lines: Array[String] = []
	while true:
		var nl := _buf.find(10, from)
		if nl < 0:
			break
		lines.append(_buf.slice(from, nl).get_string_from_utf8().trim_suffix("\r"))
		from = nl + 1
	_buf = _buf.slice(from)
	for l in lines:
		if l.begins_with("event:"):
			_kind = l.substr(6).strip_edges()
		elif l.begins_with("data:"):
			_data += l.substr(5).strip_edges()
		elif l == "" and _kind != "":
			var k := _kind
			var d := _data
			_kind = ""
			_data = ""
			event.emit(k, JSON.parse_string(d) if d != "" else null)
