class_name DownloadStream
extends RefCounted
## One file of a download, from the byte it stopped at to its end, then its SHA-256, on a thread of its own. It is one
## request over one connection that stays open: a server address that does not answer (project setting
## network/limits/tcp/connect_timeout_seconds) is then waited for once, not again for every few megabytes. What arrives is
## written to <path>.part at once, so stopping loses nothing. UpdateDownload owns it and looks at `done` and `checking`
## while it runs (written by the thread, only read outside it); it never makes a second one before this one has ended.

const LOST := "lost"  # no or a wrong answer, or the connection broke: worth another try
const GONE := "gone"  # 404
const STOPPED := "stopped"
const DAMAGED := "The download was damaged."
const NOT_SAVED := "The download could not be saved."
const FULL := "The disk is full."

const HOPS := 6  # GitHub sends a download on to its file server
const CONNECT_S := 60.0  # s for all addresses of a server and the TLS handshake
const CHUNK := 256 * 1024
const NAP_MS := 2

var done := 0  # bytes of the file on disk
var checking := false  # complete; its SHA-256 is being read (seconds for a big one)
var _url := ""
var _sha := ""
var _size := 0
var _path := ""
var _stall := 20.0
var _stop := false
var _thread: Thread


## `file`: {url, size, sha256}; `have`: bytes in <path>.part already; `stall`: s without a byte that end the connection.
func _init(file: Dictionary, path: String, have: int, stall: float) -> void:
	_url = str(file.url)
	_sha = str(file.sha256)
	_size = int(file.size)
	_path = path
	_stall = stall
	done = have


func start() -> void:
	_thread = Thread.new()
	_thread.start(_run)


func running() -> bool:
	return _thread != null and _thread.is_alive()


## Once it has ended: "" = the file is there and right, LOST, GONE, or what went wrong in words.
func result() -> String:
	var why := str(_thread.wait_to_finish())
	_thread = null
	return why


## Ends it within a few ms (a SHA-256 is read to its end); what came in stays in the .part file.
func stop() -> void:
	_stop = true
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


## {tls, host, port, path} of an address.
static func split(url: String) -> Dictionary:
	var tls := url.begins_with("https://")
	var rest := url.get_slice("://", 1)
	var host := rest.get_slice("/", 0)
	var port := int(host.get_slice(":", 1)) if host.contains(":") else (443 if tls else 80)
	var path := rest.substr(host.length())
	return {"tls": tls, "host": host.get_slice(":", 0), "port": port, "path": path if path != "" else "/"}


## Where a redirect leads; "" when it must not be followed (from https to anything else).
static func follow(from: String, to: String) -> String:
	if to.begins_with("/") and not to.begins_with("//"):
		return from.get_slice("://", 0) + "://" + from.get_slice("://", 1).get_slice("/", 0) + to
	return to if to.begins_with("https://") or (to.begins_with("http://") and from.begins_with("http://")) else ""


## Is this reply the rest of the file? 206, or 200 when the whole file was asked for; `length` -1 = the server did not say.
static func reply_ok(code: int, length: int, have: int, size: int) -> bool:
	return (code == 206 or (code == 200 and have == 0)) and (length == -1 or length == size - have)


## <path>.part gets its real name when its SHA-256 is right, and is deleted when it is not.
static func verify(path: String, sha: String) -> String:
	if FileAccess.get_sha256(path + ".part") != sha:
		DirAccess.remove_absolute(path + ".part")
		return DAMAGED
	return "" if DirAccess.rename_absolute(path + ".part", path) == OK else NOT_SAVED


# ---- on the thread ----

func _run() -> String:
	var why := _fetch() if done < _size else ""
	if why != "":
		return why
	checking = true
	return verify(_path, _sha)


func _fetch() -> String:
	var url := _url
	for _hop in HOPS:
		var at := split(url)
		var http := HTTPClient.new()
		http.read_chunk_size = CHUNK
		if http.connect_to_host(at.host, at.port, TLSOptions.client() if at.tls else null) != OK \
				or not _wait(http, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], CONNECT_S) \
				or http.get_status() != HTTPClient.STATUS_CONNECTED \
				or http.request(HTTPClient.METHOD_GET, at.path, ["User-Agent: libresim", "Range: bytes=%d-%d" % [done, _size - 1]]) != OK \
				or not _wait(http, [HTTPClient.STATUS_REQUESTING], _stall) or not http.has_response():
			return LOST
		var code := http.get_response_code()
		if code in [301, 302, 303, 307, 308]:
			url = follow(url, _location(http))
			if url == "":
				return LOST
			continue
		if code == 404:
			return GONE
		return _save(http) if reply_ok(code, http.get_response_body_length(), done, _size) else LOST
	return LOST


## Until the client has left these states; false when that takes too long or it was stopped.
func _wait(http: HTTPClient, states: Array, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(1000.0 * limit)
	while http.get_status() in states:
		if _stop or Time.get_ticks_msec() > end:
			return false
		http.poll()
		OS.delay_msec(NAP_MS)
	return true


static func _location(http: HTTPClient) -> String:
	for h in http.get_response_headers():  # read once: Godot forgets them after that
		if h.to_lower().begins_with("location:"):
			return h.substr(9).strip_edges()
	return ""


func _save(http: HTTPClient) -> String:
	var part := _path + ".part"
	var f := FileAccess.open(part, FileAccess.READ_WRITE if done > 0 else FileAccess.WRITE)
	if f == null:
		return NOT_SAVED
	f.seek_end()
	var last := Time.get_ticks_msec()
	while done < _size and http.get_status() == HTTPClient.STATUS_BODY:
		if _stop:
			return STOPPED
		http.poll()
		if http.get_status() != HTTPClient.STATUS_BODY:  # the other side hung up
			break
		var b := http.read_response_body_chunk()
		if b.is_empty():
			if Time.get_ticks_msec() - last > 1000.0 * _stall:
				return LOST
			OS.delay_msec(NAP_MS)
			continue
		last = Time.get_ticks_msec()
		if b.size() > _size - done:
			b.resize(_size - done)
		if not f.store_buffer(b):
			return FULL
		done += b.size()
	f.close()
	if done < _size:
		return LOST
	return "" if UpdateDownload.size_of(part) == _size else FULL
