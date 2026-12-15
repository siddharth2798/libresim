#!/usr/bin/env bash
# Build release packages from the current checkout + generated data.
#   tools/package/make_release.sh [version]        (the version is game/project.godot's config/version; another one stops)
# Runs on macOS and on Linux. Needs mksquashfs for the AppImage (brew install squashfs / apt install squashfs-tools).
# Produces in build/, first installs:
#   libresim-<v>-linux-x86_64.tar.gz      binary + .pck + data/ + licences (any distro)
#   libresim-<v>-x86_64.AppImage          single-file Linux app (also what an AppImage updates from)
#   libresim-<v>-macos-universal.zip      .app with data in Contents/Resources (ad-hoc signed; CODESIGN_ID=<identity> for another)
#   libresim-<v>-source.tar.gz            exact source of this build (GPL corresponding source)
# and what the game's updater downloads (docs/USAGE.md "Updates"):
#   libresim-<v>-linux-x86_64-program.tar.gz, libresim-<v>-macos-program.tar.gz    the same two without data/
#   libresim-scenery-<id>.tar.gz.aa ...   data/ in parts under GitHub's 2 GiB; <id> is a hash of its content, so an
#                                         update with the same id downloads the program only
# Then: tools/package/publish_release.sh. Flatpak: see packaging/flatpak/ (builds from the tar.gz).
# Shader baker (export_presets.cfg shader_baker/enabled): the exports pre-compile the shaders into the .pck so the first
# start does not compile them. Godot can only bake with a GPU, so the exports run windowed (a short editor window opens)
# on the Forward+ renderer, the default the packages start on; on a machine with no display or GPU set HEADLESS=1
# (exports work, nothing is baked). macOS bakes Metal (macOS) and Vulkan (Linux); docs/USAGE.md "Packaging".
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT=$PWD
V=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' game/project.godot)
[ -n "$V" ] || { echo "make_release: no config/version in game/project.godot" >&2; exit 1; }
[ "${1:-$V}" = "$V" ] || { echo "make_release: game/project.godot says $V, not $1: change it there first (and in game/export_presets.cfg, packaging/flatpak/)" >&2; exit 1; }
if [ -n "$(git status --porcelain)" ] && [ -z "${ALLOW_DIRTY:-}" ]; then
	echo "make_release: uncommitted changes: the source archive would not match the build (ALLOW_DIRTY=1 for a trial build)" >&2
	exit 1
fi
command -v mksquashfs >/dev/null || { echo "make_release: mksquashfs is missing: brew install squashfs / sudo apt install squashfs-tools" >&2; exit 1; }
export COPYFILE_DISABLE=1  # no ._ files in archives made on a Mac
GODOT="${GODOT:-$HOME/.local/bin/godot}"
B="$ROOT/build"
DATA="$ROOT/data/processed"
# The loading-screen films are not in git (./run.sh downloads them, tools/loader_films.env): without them a package loads on a dark screen.
[ -f "$ROOT/game/ui/loader/c172_ghats/000.jpg" ] || { echo "make_release: the loader films are missing in game/ui/loader: run ./run.sh first" >&2; exit 1; }
rm -rf "$B" && mkdir -p "$B/linux/libresim" "$B/macos"

# game/override.cfg is this checkout's own renderer choice (Graphics.set_renderer). Godot loads it into the project
# settings (without --rendering-method the editor would run and bake that renderer): keep it aside while exporting.
# The windowed editor also re-saves game/project.godot in its own format (defaults dropped, same meaning): put it back.
OVR="$ROOT/game/override.cfg"
PG="$ROOT/game/project.godot"
[ -f "$OVR" ] && mv "$OVR" "$OVR.release-keep"
cp "$PG" "$PG.release-keep"
trap '[ -f "$OVR.release-keep" ] && mv "$OVR.release-keep" "$OVR"; mv "$PG.release-keep" "$PG"' EXIT
EXPORT=(--audio-driver Dummy --path game --rendering-method forward_plus)
if [ -n "${HEADLESS:-}" ]; then
	EXPORT=(--headless "${EXPORT[@]}")
	echo "make_release: HEADLESS=1, shaders are not baked (Godot needs a GPU to bake)" >&2
fi

# 1. runtime data subset (no intermediate OSM files the game doesn't read)
stage_data() {  # $1 = destination data dir
	mkdir -p "$1"
	cp -r "$DATA/terrain" "$DATA/buildings" "$1/"
	cp "$DATA/airports.json" "$DATA/navaids.json" "$DATA/runways.json" "$DATA/airport_ops.json" "$DATA/ils.json" "$1/"
	[ -f "$DATA/airways.json" ] && cp "$DATA/airways.json" "$1/"
	[ -f "$DATA/procedures.json" ] && cp "$DATA/procedures.json" "$1/"  # SIDs and STARs (step 31; optional: the game runs without them)
	mkdir -p "$1/terminals"  # landmark terminal models (not the OSM extracts)
	cp "$DATA"/terminals/*.glb "$DATA"/terminals/*_model.json "$1/terminals/" 2>/dev/null || true
	cp "$ROOT/packaging/DATA-LICENSES.txt" "$1/"
	find "$1" -name .DS_Store -delete
	python3 "$ROOT/tools/package/scenery_id.py" "$1" > "$B/scenery-id.txt"  # also writes data/scenery.json: the updater compares the id
}
stage_docs() {  # $1 = destination folder
	cp "$ROOT/LICENSE" "$ROOT/CREDITS.md" "$ROOT/README.md" "$1/"
	mkdir -p "$1/docs" "$1/licenses"
	cp "$ROOT/docs/USAGE.md" "$ROOT/docs/LICENSING.md" "$1/docs/"
	cp -r "$ROOT/docs/site" "$1/docs/"
	cp -r "$ROOT/third_party" "$1/"
	cp "$ROOT/packaging/licenses/"* "$1/licenses/"  # godot-*.txt, fira-sans-OFL.txt and dejavu-symbols-LICENSE.txt (the UI font and its symbol fallback are shipped; their licence texts must travel with them)
}

# 2. Linux
"$GODOT" "${EXPORT[@]}" --export-release "Linux" "$B/linux/libresim/libresim.x86_64"
stage_data "$B/linux/libresim/data"
stage_docs "$B/linux/libresim"
cp packaging/linux/libresim.sh packaging/linux/libresim.desktop packaging/linux/libresim.png "$B/linux/libresim/"
chmod +x "$B/linux/libresim/libresim.sh"
tar -C "$B/linux" -czf "$B/libresim-$V-linux-x86_64.tar.gz" libresim
tar --exclude 'libresim/data' -C "$B/linux" -czf "$B/libresim-$V-linux-x86_64-program.tar.gz" libresim
SCENERY=$(cat "$B/scenery-id.txt")
tar -C "$B/linux/libresim" -czf - data | split -b 1900m - "$B/libresim-scenery-$SCENERY.tar.gz."

# 3. AppImage: the AppImage runtime followed by a squashfs of the folder (what appimagetool does; that tool runs on Linux only)
RT="$ROOT/data/raw/tools/appimage-runtime-x86_64"
if [ ! -s "$RT" ]; then
	mkdir -p "$(dirname "$RT")"
	curl -sSfL -o "$RT" https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64
fi
APPDIR="$B/linux/libresim.AppDir"
mv "$B/linux/libresim" "$APPDIR"  # its archives are made: no second copy of the data
cp packaging/linux/AppRun "$APPDIR/AppRun" && chmod +x "$APPDIR/AppRun"
mksquashfs "$APPDIR" "$B/linux/app.squashfs" -root-owned -noappend -comp zstd -quiet -no-progress
cat "$RT" "$B/linux/app.squashfs" > "$B/libresim-$V-x86_64.AppImage"
chmod +x "$B/libresim-$V-x86_64.AppImage"
rm -f "$B/linux/app.squashfs"

# 4. macOS (universal .app; data + docs inside Contents/Resources)
"$GODOT" "${EXPORT[@]}" --export-release "macOS" "$B/macos/libresim.zip"
(cd "$B/macos" && unzip -q libresim.zip && rm libresim.zip)
APP=$(ls -d "$B/macos/"*.app | head -1)
stage_data "$APP/Contents/Resources/data"
stage_docs "$APP/Contents/Resources"
# joysticks on macOS 27 need SDL_JOYSTICK_MFI=0 (+ background events) in the process environment: a double-clicked
# app gets no shell exports, Launch Services applies Info.plist's LSEnvironment
python3 "$ROOT/tools/package/patch_macos_env.py" "$APP"
# adding files invalidates Godot's signature: re-sign, ad-hoc unless CODESIGN_ID names an identity (codesign on a Mac,
# rcodesign on Linux). Without a Developer ID and notarising, macOS makes the player allow the app once in System Settings.
if [ "$(uname)" = Darwin ]; then
	codesign --force --deep --preserve-metadata=entitlements --sign "${CODESIGN_ID:--}" "$APP"
	codesign --verify --strict "$APP"
else
	RCS="$ROOT/data/raw/tools/rcodesign"
	if [ ! -x "$RCS" ]; then
		mkdir -p "$(dirname "$RCS")"
		curl -sSfL https://github.com/indygreg/apple-platform-rs/releases/download/apple-codesign%2F0.29.0/apple-codesign-0.29.0-x86_64-unknown-linux-musl.tar.gz \
			| tar -xz -C "$(dirname "$RCS")" --strip-components=1 --wildcards '*/rcodesign'
	fi
	"$RCS" sign "$APP" >/dev/null
fi
(cd "$B/macos" && zip -qry "$B/libresim-$V-macos-universal.zip" "$(basename "$APP")")
# the signature covers data/ too: it holds again once the updater has moved the same data in (same scenery id)
tar --exclude "$(basename "$APP")/Contents/Resources/data" -C "$B/macos" -czf "$B/libresim-$V-macos-program.tar.gz" "$(basename "$APP")"

# 5. corresponding source
git archive --format=tar.gz --prefix="libresim-$V/" -o "$B/libresim-$V-source.tar.gz" HEAD

printf '%s\n' "$V" > "$B/version.txt"
git rev-parse HEAD > "$B/commit.txt"  # publish_release.sh: the tag must be this commit

ls -lh "$B"/libresim-*
BIG=$(find "$B" -maxdepth 1 -name 'libresim-*' -size +2097151k)
[ -z "$BIG" ] || { echo "make_release: over GitHub's 2 GiB a file, these cannot be uploaded:" >&2; echo "$BIG" >&2; exit 1; }
