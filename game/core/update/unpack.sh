#!/bin/sh
# unpack.sh <folder> <archive or its parts in order ...>: unpacks one .tar.gz (the scenery may come in parts, GitHub
# takes at most 2 GiB a file) into <folder>. Run by core/update/update_stage.gd after every file passed its SHA-256.
set -eu
dest=$1
shift
mkdir -p "$dest"
cat "$@" | tar -xzf - -C "$dest"
