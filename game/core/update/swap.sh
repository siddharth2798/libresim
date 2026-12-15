#!/bin/sh
# Puts a downloaded version in the place of the installed one, on macOS and Linux. The game (core/update/update_stage.gd)
# copies this file to user://updates/ and starts it just before it quits; nothing here runs while the game is open.
#   swap.sh swap <game pid> <kind> <installed> <new> <keep|new scenery> <state file> <version> <open|leave>
#     kind       macos: the .app | tar: the libresim/ folder | appimage: the file
#     scenery    keep: move the installed data/ folder across (the new copy came without one) | new: it has its own
#     open       start the new version and put the old one back if it does not report in; leave: swap only (on quit)
#   swap.sh clean <installed>     delete the old copy a "leave" swap kept, once the new version has started
# The state file tells the game what happened: "swapped V" (leave) or "trying V", then "started V" (written by the new version itself,
# core/update/updates.gd) or "failed V <why>". Player files kept inside the install (recordings, override.cfg) move across.
# Tested by tools/package/test_update_swap.py. SWAP_TRIES (seconds to wait) and SWAP_OPEN (launcher) are for that test.
set -u
cd / || exit 1

say() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1"; }

if [ "${1:-}" = clean ]; then
	[ -n "${2:-}" ] && [ -e "$2.libresim-old" ] && rm -rf "$2.libresim-old"
	exit 0
fi
[ "${1:-}" = swap ] && [ $# -eq 9 ] || { say "usage: see the top of swap.sh"; exit 2; }
pid=$2 kind=$3 target=$4 new=$5 scenery=$6 state=$7 version=$8 after=$9
old="$target.libresim-old"
next="$target.libresim-new"
tries=${SWAP_TRIES:-120}

# Its own log, and nothing of the game's: a held output pipe would keep whatever started the game waiting for it.
exec </dev/null >>"$(dirname "$state")/swap.log" 2>&1

running() { # a process that has ended but was not collected by its parent yet (Z) is over
	kill -0 "$1" 2>/dev/null || return 1
	case $(ps -o stat= -p "$1" 2>/dev/null) in Z*) return 1 ;; esac
	return 0 # also where there is no ps: never swap under a running game
}

put() { printf '%s\n' "$1" > "$state.tmp" && mv -f "$state.tmp" "$state"; }

# An AppImage exports the paths of its own mount; the next version must not look for its scenery there.
unset FREESIM_DATA APPDIR APPIMAGE ARGV0 OWD

start() { # starts what is at $target, leaves its process in $child
	case $kind in
		macos) ${SWAP_OPEN:-open -n -W} "$target" >/dev/null 2>&1 & ;; # Launch Services: Info.plist's joystick variables apply
		tar) "$target/libresim.sh" >/dev/null 2>&1 & ;;
		*) "$target" >/dev/null 2>&1 & ;;
	esac
	child=$!
}

give_up() { # the installed version is in place again
	say "failed: $1"
	put "failed $version $1"
	[ "$after" = open ] && start
	exit 1
}

case $kind in
	macos) data=Contents/Resources/data keep="Contents/Resources/recordings Contents/MacOS/override.cfg" ;;
	tar) data=data keep="recordings override.cfg" ;;
	appimage) data="" keep="" ;;
	*) say "unknown kind $kind"; exit 2 ;;
esac
[ "$scenery" = keep ] && [ -n "$data" ] && keep="$data $keep"

carry() { # <from> <to>: move the kept paths that exist in <from> and not in <to>
	for p in $keep; do
		if [ -e "$1/$p" ] && [ ! -e "$2/$p" ]; then
			mv "$1/$p" "$2/$p" || return 1
		fi
	done
	return 0
}

n=0
while running "$pid"; do
	n=$((n + 1))
	[ $n -gt $((tries * 5)) ] && { say "the game is still running"; put "failed $version The game did not close."; exit 1; }
	sleep 0.2
done
[ -e "$target" ] && [ -e "$new" ] || give_up "A file is missing."

say "update to $version: $kind at $target"
rm -rf "$old" "$next"
mv "$new" "$next" || { rm -rf "$next"; give_up "The new version could not be copied."; } # may cross to another disk: before anything is touched
mv "$target" "$old" || { rm -rf "$next"; give_up "The installed version could not be moved."; }
if ! mv "$next" "$target"; then
	mv "$old" "$target"
	give_up "The new version could not be moved."
fi

back() { # put the old version back, with everything that was moved out of it
	carry "$target" "$old"
	mv "$target" "$next" && mv "$old" "$target"
	rm -rf "$next"
}

if [ "$kind" != appimage ] && ! carry "$old" "$target"; then
	back
	give_up "The scenery could not be moved."
fi
if [ "$after" = leave ]; then
	put "swapped $version"
	say "swapped; the old copy stays until $version has started"
	exit 0
fi

put "trying $version"
start
n=0
while [ $n -lt "$tries" ]; do
	if [ "$(cat "$state" 2>/dev/null)" = "started $version" ]; then
		rm -rf "$old"
		say "done: $version started"
		exit 0
	fi
	if ! running "$child"; then
		[ "$(cat "$state" 2>/dev/null)" = "started $version" ] && continue
		back
		give_up "It did not start."
	fi
	n=$((n + 1))
	sleep 1
done
say "$version runs but has not reported in; the old copy stays at $old"
