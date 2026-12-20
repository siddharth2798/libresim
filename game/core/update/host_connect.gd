class_name HostConnect
extends RefCounted
## Asks a server for a file by trying each of its addresses in turn. A name can lead to several addresses (GitHub's file
## server has four) and one of them may not answer from some networks (185.199.109.133 did not from Mumbai on 2026-12-20).
## Godot connects to the first address only and asks the system again for the same list on a retry, so a player whose first
## address is dead never got through. Here an address that fails to connect, to take the request or to start its reply hands
## over to the next one (EACH_S for the connection), the address that worked is tried first the next time, and the TLS name
## and the Host header stay the server's name, so the certificate is checked as before. Blocking: for a thread, never the
## main thread.

const EACH_S := 5.0  # s for one address to connect, TLS handshake included
const NAP_MS := 2

static var resolver := Callable()  # tests give the addresses of a name: func(host) -> Array
static var _good := {}  # host -> the address that last answered
static var _lock := Mutex.new()


## Forget which address answered (tests).
static func forget() -> void:
	_lock.lock()
	_good.clear()
	_lock.unlock()


## The addresses to try, the one that answered last time first; `listed` is what the system gave for the name, in its order.
static func order(listed: Array, good: String) -> Array:
	if good == "" or not good in listed:
		return listed.duplicate()
	var out := [good]
	out.append_array(listed.filter(func(a): return a != good))
	return out


## "Host:" line for a request over a connection made here (the address is not the server's name).
static func host_header(at: Dictionary) -> String:
	var default_port: int = 443 if at.tls else 80
	return "Host: %s" % at.host if int(at.port) == default_port else "Host: %s:%d" % [at.host, at.port]


## A client whose GET has been answered (status line and headers are in; the body is still to be read), or null when no
## address of the server did that within `connect_s` for the connections and `reply_s` for the replies together, or `stop`
## said so. `at`: DownloadStream.split's. `why` gets "status": the HTTPClient status where the last address failed.
static func get_reply(at: Dictionary, headers: Array, stop: Callable, connect_s: float, reply_s: float, why := {}) -> HTTPClient:
	var host := str(at.host)
	var end := Time.get_ticks_msec() + int(1000.0 * connect_s)
	var listed: Array = [host] if host.is_valid_ip_address() else (resolver.call(host) if resolver.is_valid() else IP.resolve_hostname_addresses(host))
	why.status = HTTPClient.STATUS_CANT_RESOLVE if listed.is_empty() else HTTPClient.STATUS_CANT_CONNECT
	_lock.lock()
	var good := str(_good.get(host, ""))
	_lock.unlock()
	var http := get_reply_at(order(listed, good), at, headers, stop, connect_s, reply_s, why)
	var left := (end - Time.get_ticks_msec()) / 1000.0
	if http == null and listed != [host] and left > 0.0 and not _stopped(stop):  # as it was done before: the engine tries the name
		http = get_reply_at([host], at, headers, stop, left, reply_s, why, true)
	return http


## The same with the addresses given (tests give their own). `named`: `addresses` is the server's name, not an address.
static func get_reply_at(addresses: Array, at: Dictionary, headers: Array, stop: Callable, connect_s: float, reply_s: float, why := {}, named := false) -> HTTPClient:
	var host := str(at.host)
	var end := Time.get_ticks_msec() + int(1000.0 * connect_s)
	var reply_end := -1  # set when the first connection is made: the time for the replies is not eaten by the connections
	for a in addresses:
		var http := _connect(str(a), at, stop, mini(end, Time.get_ticks_msec() + int(1000.0 * EACH_S)), named)
		if http.get_status() == HTTPClient.STATUS_CONNECTED:
			if reply_end < 0:
				reply_end = Time.get_ticks_msec() + int(1000.0 * reply_s)
			if http.request(HTTPClient.METHOD_GET, at.path, headers + [host_header(at)]) == OK and _answered(http, reply_end, stop):
				_lock.lock()
				_good[host] = str(a)
				_lock.unlock()
				return http
			why.status = HTTPClient.STATUS_CONNECTION_ERROR
		else:
			why.status = http.get_status()
		http.close()
		if Time.get_ticks_msec() > end or _stopped(stop) or (reply_end >= 0 and Time.get_ticks_msec() > reply_end):
			break
	return null


## A client connecting to `address` until it is connected, has failed, or `give_up` (ticks) has come.
static func _connect(address: String, at: Dictionary, stop: Callable, give_up: int, named: bool) -> HTTPClient:
	var http := HTTPClient.new()
	var tls = null
	if at.tls:
		tls = TLSOptions.client() if named else TLSOptions.client(null, str(at.host))  # an address: check and send the name
	if http.connect_to_host(address, int(at.port), tls) != OK:
		return http
	while http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		if _stopped(stop) or Time.get_ticks_msec() > give_up:
			break
		http.poll()
		OS.delay_msec(NAP_MS)
	return http


static func _answered(http: HTTPClient, end: int, stop: Callable) -> bool:
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		if _stopped(stop) or Time.get_ticks_msec() > end:
			return false
		http.poll()
		OS.delay_msec(NAP_MS)
	return http.has_response()


static func _stopped(stop: Callable) -> bool:
	return stop.is_valid() and bool(stop.call())
