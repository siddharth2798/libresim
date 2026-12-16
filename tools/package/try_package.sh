#!/usr/bin/env bash
# Does a built package start?   tools/package/try_package.sh <program>
# Starts it without a window or sound in an empty pretend home, as on a new player's computer, for 300 frames. Fails on a
# crash, a script error or when it does not end. It does not fly: a package needs its scenery for that.
set -uo pipefail
PROGRAM="$1"
H=$(mktemp -d)
trap 'rm -rf "$H"' EXIT
env HOME="$H" XDG_DATA_HOME="$H/data" XDG_CONFIG_HOME="$H/config" XDG_CACHE_HOME="$H/cache" \
	"$PROGRAM" --headless --audio-driver Dummy --quit-after 300 > "$H/log.txt" 2>&1 &
P=$!
for _ in $(seq 120); do
	kill -0 "$P" 2>/dev/null || break
	sleep 1
done
if kill -0 "$P" 2>/dev/null; then
	kill -9 "$P"
	echo "try_package: it did not end within two minutes" >&2
	tail -20 "$H/log.txt" >&2
	exit 1
fi
wait "$P"
code=$?
if [ "$code" != 0 ] || grep -qE "SCRIPT ERROR|Parse Error|handle_crash" "$H/log.txt" || ! grep -q "Godot Engine" "$H/log.txt"; then
	echo "try_package: $PROGRAM failed (exit $code)" >&2
	tail -40 "$H/log.txt" >&2
	exit 1
fi
echo "try_package: $(basename "$PROGRAM") starts"
