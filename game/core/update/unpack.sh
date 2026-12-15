#!/bin/sh
# unpack.sh <list file, or ""> <folder> <archive, or its parts in order ...>: unpacks a .tar.gz (GitHub takes at most 2 GiB
# a file, so a big one may come in parts) or a Mac app's .zip into <folder>. The list file gets a line per unpacked file:
# the progress bar counts them. Run by core/update/update_stage.gd and core/scenery/scenery_store.gd, after every file
# passed its SHA-256.
set -eu
list=$1
dest=$2
shift 2
mkdir -p "$dest"
case $1 in
	*.zip)
		if command -v ditto >/dev/null; then
			ditto -x -k "$1" "$dest" # keeps what the signature of a .app covers
		else
			unzip -q "$1" -d "$dest"
		fi
		;;
	*)
		if [ -n "$list" ]; then
			cat "$@" | tar -xzvf - -C "$dest" >"$list" 2>&1 # macOS writes the names to stderr, Linux to stdout
		else
			cat "$@" | tar -xzf - -C "$dest"
		fi
		;;
esac
