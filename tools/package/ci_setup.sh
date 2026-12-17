#!/usr/bin/env bash
# What a clean Linux computer needs to build the packages (.github/workflows/release.yml): Godot and its export templates,
# the loading-screen films and rcodesign, each checked against a checksum. Not for players and not part of run.sh.
#   tools/package/ci_setup.sh <Godot version, such as 4.7.2>
set -euo pipefail
cd "$(dirname "$0")/../.."
V="$1"
BASE="https://github.com/godotengine/godot/releases/download/${V}-stable"
RCS_URL="https://github.com/indygreg/apple-platform-rs/releases/download/apple-codesign%2F0.29.0/apple-codesign-0.29.0-x86_64-unknown-linux-musl.tar.gz"
RCS_SHA=dbe85cedd8ee4217b64e9a0e4c2aef92ab8bcaaa41f20bde99781ff02e600002
G="$HOME/.local/share/godot"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
get() { curl -fsSL --retry 3 --retry-delay 5 -o "$2" "$1"; }

mkdir -p "$G/export_templates" "$HOME/.local/bin" data/raw/tools
get "$BASE/SHA512-SUMS.txt" "$T/SHA512-SUMS.txt"
editor="Godot_v${V}-stable_linux.x86_64"
templates="Godot_v${V}-stable_export_templates.tpz"
for f in "$editor.zip" "$templates"; do
	get "$BASE/$f" "$T/$f"
	(cd "$T" && grep " $f\$" SHA512-SUMS.txt | sha512sum -c -)
done
unzip -oq "$T/$editor.zip" -d "$G"
ln -sf "$G/$editor" "$HOME/.local/bin/godot"
unzip -oq "$T/$templates" -d "$T/tpl"
rm -rf "$G/export_templates/$V.stable"
mv "$T/tpl/templates" "$G/export_templates/$V.stable"

# shellcheck source=/dev/null
source tools/loader_films.env
get "$LOADER_FILMS_URL" "$T/films.zip"
echo "$LOADER_FILMS_SHA256  $T/films.zip" | sha256sum -c -
unzip -oq "$T/films.zip" -d game
for f in game/ui/loader/*/*.jpg; do  # as tools/run_raw.sh films_install: packed as they are, not imported
	printf '[remap]\n\nimporter="keep"\n' > "$f.import"
done

get "$RCS_URL" "$T/rcs.tgz"
echo "$RCS_SHA  $T/rcs.tgz" | sha256sum -c -
tar -xzf "$T/rcs.tgz" -C data/raw/tools --strip-components=1 --wildcards '*/rcodesign'
"$HOME/.local/bin/godot" --version
