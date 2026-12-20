class_name DownloadServer
extends RefCounted
## A file server on this computer for the download tests, on a thread of its own: one file, Range requests, one connection
## after the other. It can be slow, hang up in the middle, say nothing, or send the caller on first, as GitHub does.
##   var s := DownloadServer.new(body)   s.pace_ms = 20   ...   s.end()

const STEP := 64 * 1024  # bytes between two pauses

var body: PackedByteArray
var pace_ms := 0  # pause after every STEP
var cut := 0  # hang up after this many bytes, once
var silent := 0  # say nothing to this many requests
var code := 0  # answer every request with this instead
var reply := ""  # answer the file with this text (200, no Range needed), as the release list is
var asked: Array[String] = []  # the Range of every request for the file
var hosts: Array[String] = []  # the Host header of every request
var port := 0
var _tcp := TCPServer.new()
var _thread := Thread.new()
var _stop := false


func _init(what: PackedByteArray) -> void:
	body = what
	_tcp.listen(0, "127.0.0.1")
	port = _tcp.get_local_port()
	_thread.start(_run)


func end() -> void:
	_stop = true
	_thread.wait_to_finish()
	_tcp.stop()


## The file; `moved`: an address that leads to it.
func url(moved := false) -> String:
	return "http://127.0.0.1:%d/%s" % [port, "moved" if moved else "file"]


func _run() -> void:
	while not _stop:
		if _tcp.is_connection_available():
			_serve(_tcp.take_connection())
		OS.delay_msec(1)


func _serve(c: StreamPeerTCP) -> void:
	var text := ""
	while not text.contains("\r\n\r\n"):
		if not _open(c):
			return
		text += c.get_utf8_string(c.get_available_bytes()) if c.get_available_bytes() > 0 else ""
		OS.delay_msec(1)
	hosts.append(text.get_slice("Host: ", 1).get_slice("\r\n", 0))
	if text.begins_with("GET /moved"):
		_say(c, "HTTP/1.1 302 Found\r\nLocation: /file\r\nContent-Length: 0\r\n\r\n")
		return
	if reply != "":
		_say(c, "HTTP/1.1 %d OK\r\nContent-Length: %d\r\n\r\n%s" % [code if code > 0 else 200, reply.to_utf8_buffer().size(), reply])
		return
	var span := text.get_slice("bytes=", 1).get_slice("\r\n", 0)
	asked.append(span)
	if code > 0:
		_say(c, "HTTP/1.1 %d No\r\nContent-Length: 0\r\n\r\n" % code)
		return
	if silent > 0:
		silent -= 1
		while _open(c):
			OS.delay_msec(1)
		return
	var from := int(span.get_slice("-", 0))
	var to := int(span.get_slice("-", 1)) + 1
	c.put_data(("HTTP/1.1 206 Partial Content\r\nContent-Length: %d\r\n\r\n" % (to - from)).to_utf8_buffer())
	var stop_at := to
	if cut > 0:
		stop_at = mini(to, from + cut)
		cut = 0
	while from < stop_at and _open(c):
		c.put_data(body.slice(from, mini(from + STEP, stop_at)))
		from += STEP
		OS.delay_msec(pace_ms)
	_bye(c)


func _open(c: StreamPeerTCP) -> bool:
	c.poll()
	return not _stop and c.get_status() == StreamPeerTCP.STATUS_CONNECTED


func _say(c: StreamPeerTCP, text: String) -> void:
	c.put_data(text.to_utf8_buffer())
	_bye(c)


func _bye(c: StreamPeerTCP) -> void:  # what was sent arrives before the end of the connection
	OS.delay_msec(20)
	c.disconnect_from_host()
