extends RefCounted
## A tiny stand-in for the Realtime Database on localhost: one room, written with PUT and read as a
## server-sent events stream (same headers and event texts as the real one, captured 2026-12-23).

var port := 0
var rows := {}
var conns := 0        # connections accepted
var puts := 0
var last_put := ""    # path of the last write
var refuse := false   # answer streams with 503, like a full free plan
var _srv := TCPServer.new()
var _all: Array = []  # [{peer, buf, stream}]


func start() -> bool:
	for p in range(18080, 18120):
		if _srv.listen(p, "127.0.0.1") == OK:
			port = p
			return true
	return false


func stop() -> void:
	drop_streams()
	_all.clear()
	_srv.stop()


func streams() -> int:
	return _all.filter(func(c): return c.stream).size()


func drop_streams() -> void:
	for c in _all:
		if c.stream:
			c.peer.disconnect_from_host()
	_all = _all.filter(func(c): return not c.stream)


func push(kind: String, data: String) -> void:
	for c in _all:
		if c.stream:
			c.peer.put_data(("event: %s\ndata: %s\n\n" % [kind, data]).to_utf8_buffer())


## Another player's score.
func set_row(uid: String, n: String, s: int) -> void:
	rows[uid] = {"g": "casual", "n": n, "s": s, "t": 1}
	push("put", JSON.stringify({"path": "/" + uid, "data": rows[uid]}))


func poll() -> void:
	while _srv.is_connection_available():
		conns += 1
		_all.append({"peer": _srv.take_connection(), "buf": "", "stream": false})
	for c in _all.duplicate():
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_all.erase(c)
			continue
		var n := peer.get_available_bytes()
		if n > 0:
			c.buf += peer.get_utf8_string(n)
		_answer(c)


func _answer(c: Dictionary) -> void:
	var cut: int = c.buf.find("\r\n\r\n")
	if cut < 0:
		return
	var head: String = c.buf.left(cut)
	var size := 0
	for l in head.split("\r\n"):
		if l.to_lower().begins_with("content-length:"):
			size = int(l.substr(15))
	if c.buf.length() < cut + 4 + size:
		return
	var body: String = c.buf.substr(cut + 4, size)
	c.buf = c.buf.substr(cut + 4 + size)
	var uid: String = head.get_slice(" ", 1).get_slice("?", 0).get_file().trim_suffix(".json")
	var out := ""
	if head.begins_with("PUT"):
		puts += 1
		last_put = head.get_slice(" ", 1).get_slice("?", 0)
		if head.contains("print=silent"):
			out = "HTTP/1.1 204 No Content\r\nConnection: keep-alive\r\n\r\n"
		else:
			out = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}"
		var d: Dictionary = JSON.parse_string(body)
		c.peer.put_data(out.to_utf8_buffer())
		set_row(uid, d.n, int(d.s))
		return
	if head.contains("text/event-stream") and refuse:
		out = "HTTP/1.1 503 Service Unavailable\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}"
	elif head.contains("text/event-stream"):
		c.stream = true
		out = "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream; charset=utf-8\r\nConnection: close\r\n\r\nevent: put\ndata: %s\n\n" % JSON.stringify({"path": "/", "data": rows})
	else:
		var j := JSON.stringify(rows)
		out = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [j.to_utf8_buffer().size(), j]
	c.peer.put_data(out.to_utf8_buffer())
