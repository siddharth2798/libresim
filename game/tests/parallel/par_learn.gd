extends RefCounted
## What a finished run teaches the next one: timings and memory peaks for the plan (tests/parallel/run_parallel.gd).

const _Cache := preload("res://tests/parallel/par_cache.gd")


## Folds this run's timings and memory peaks into the cache for the next run's plan.
static func fold(cache: Dictionary, done: Array, parted_tests: Dictionary) -> void:
	var parted := {}  # key -> {"ms", "parts": {k: true}, "n", "peak"}
	var overheads := []
	for d in done:
		if d.timed_out or d.parsed.summary == "":
			continue
		var p: Dictionary = d.parsed
		var sum := 0
		for path in p.suite_ms:
			sum += int(p.suite_ms[path])
		overheads.append(d.ms - sum)
		if d.job.get("split", false):
			_Cache.blend(cache.tests, d.job.key, sum)
			if d.peak > 0:
				_Cache.blend_peak(cache.peaks, d.job.key, d.peak)
			continue
		if not d.job.part.is_empty():
			var pk: String = d.job.part.key
			if not parted.has(pk):
				parted[pk] = {"ms": 0, "parts": {}, "n": d.job.part.n, "peak": 0}
			parted[pk].ms += sum
			parted[pk].parts[d.job.part.k] = true
			parted[pk].peak = maxi(parted[pk].peak, d.peak)
			continue
		for path in p.suite_ms:
			var ms := int(p.suite_ms[path])
			for key in p.results:  # one process over everything (TEST_JOBS=1): a parted test ran whole in its suite
				if parted_tests.has(key) and key.begins_with(path + "::"):
					ms -= int(p.results[key].ms)
					_Cache.blend(cache.parted, key, int(p.results[key].ms))
			_Cache.blend(cache.suites, path, maxi(ms, 1))
			if d.peak > 0 and p.suite_ms.size() == 1:
				_Cache.blend_peak(cache.peaks, path, d.peak)
			elif d.peak > 0:  # a batch's peak only bounds each of its suites from above: keep the tightest bound
				cache.peaks[path] = mini(int(cache.peaks.get(path, d.peak)), d.peak)
	for pk in parted:
		if parted[pk].parts.size() == parted[pk].n:
			_Cache.blend(cache.parted, pk, parted[pk].ms)
			if parted[pk].peak > 0:
				_Cache.blend_peak(cache.peaks, pk, parted[pk].peak)
	if not overheads.is_empty():
		overheads.sort()
		_Cache.blend(cache, "startup_ms", maxi(int(overheads[overheads.size() / 2]), 1))
