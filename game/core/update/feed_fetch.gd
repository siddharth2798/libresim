class_name FeedFetch
extends RefCounted
## One small GET for the update check, answered in memory: redirects are followed (github.com sends the check on to its file
## server), and every address of a server is tried (HostConnect), so one dead address no longer fails the check. Blocking:
## Updates.check runs it on a thread. It answers {result, code, body} where `result` is HTTPRequest's (RESULT_SUCCESS,
## RESULT_CANT_RESOLVE, ...), so UpdateFeed.check_failure words a failure as before.

var _thread: Thread
var _stop := false


## The check on a thread of its own; `then` is called on the main thread with the answer.
func start(url: String, then: Callable) -> void:
	_thread = Thread.new()
	_thread.start(func(): then.call_deferred(get_text(url, UpdateFeed.CHECK_S, UpdateFeed.MAX_BYTES, func(): return _stop)))


## Ends the check within a few ms (the game is closing) or joins it once it has answered.
func stop() -> void:
	_stop = true
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


static func get_text(url: String, limit_s: float, max_bytes: int, stop := Callable()) -> Dictionary:
	var end := Time.get_ticks_msec() + int(1000.0 * limit_s)
	var cur := url
	for _hop in DownloadStream.HOPS:
		var at := DownloadStream.split(cur)
		var why := {}
		var http := HostConnect.get_reply(at, ["User-Agent: libresim"], stop, _left(end), _left(end), why)
		if http == null:
			return _fail(_connect_result(int(why.status), end))
		var code := http.get_response_code()
		if code in [301, 302, 303, 307, 308]:
			cur = DownloadStream.follow(cur, DownloadStream.location(http))
			if cur == "":
				return _fail(HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED)
			continue
		return _body(http, code, max_bytes, end, stop)
	return _fail(HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED)


static func _body(http: HTTPClient, code: int, max_bytes: int, end: int, stop: Callable) -> Dictionary:
	var body := PackedByteArray()
	var want := http.get_response_body_length()  # -1 = the server did not say
	while http.get_status() == HTTPClient.STATUS_BODY:
		if (stop.is_valid() and stop.call()) or Time.get_ticks_msec() > end:
			return _fail(HTTPRequest.RESULT_TIMEOUT)
		http.poll()
		var b := http.read_response_body_chunk()
		if b.is_empty():
			OS.delay_msec(HostConnect.NAP_MS)
			continue
		body.append_array(b)
		if body.size() > max_bytes:
			return _fail(HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED)
	if http.get_status() in [HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR] or (want >= 0 and body.size() < want):
		return _fail(HTTPRequest.RESULT_NO_RESPONSE)  # the answer broke off
	return {"result": HTTPRequest.RESULT_SUCCESS, "code": code, "body": body.get_string_from_utf8()}


## HTTPRequest's result for an address list that did not answer: what the last address said.
static func _connect_result(status: int, end: int) -> int:
	if Time.get_ticks_msec() > end:
		return HTTPRequest.RESULT_TIMEOUT
	match status:
		HTTPClient.STATUS_CANT_RESOLVE: return HTTPRequest.RESULT_CANT_RESOLVE
		HTTPClient.STATUS_TLS_HANDSHAKE_ERROR: return HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR
		HTTPClient.STATUS_CONNECTION_ERROR: return HTTPRequest.RESULT_NO_RESPONSE  # connected, but no reply came
	return HTTPRequest.RESULT_CANT_CONNECT


static func _fail(result: int) -> Dictionary:
	return {"result": result, "code": 0, "body": ""}


static func _left(end: int) -> float:
	return maxf(0.0, (end - Time.get_ticks_msec()) / 1000.0)
