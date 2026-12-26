#!/usr/bin/env bash
# The Fedora package, from the finished Linux folder of a release (make_release.sh calls this).
#   tools/package/make_rpm.sh <libresim folder> <version> <output folder>      writes libresim-<version>-1.x86_64.rpm
# Needs rpmbuild: brew install rpm / sudo apt install rpm / sudo dnf install rpm-build. What goes where: packaging/rpm/libresim.spec.
# It is not signed with a GPG key: dnf installs a file or an address it is given without one.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
[ $# -eq 3 ] || { sed -n 2,5p "$0"; exit 2; }
FOLDER="$(cd "$1" && pwd)" V="$2" OUT="$(cd "$3" && pwd)"
command -v rpmbuild >/dev/null || { echo "make_rpm: rpmbuild is missing: brew install rpm / sudo apt install rpm / sudo dnf install rpm-build" >&2; exit 1; }
[ -x "$FOLDER/libresim.x86_64" ] || { echo "make_rpm: there is no libresim.x86_64 in $FOLDER" >&2; exit 1; }
T=$(mktemp -d "$OUT/rpm.XXXXXX") # beside the output: the build needs room for a copy of the folder
trap 'rm -rf "$T"' EXIT
rpmbuild -bb --quiet --target x86_64-linux --define "_topdir $T" --define "_rpmdir $T/out" --define "_version $V" \
	--define "_folder $FOLDER" --define "_metainfo $ROOT/packaging/flatpak/org.freesim.FreeSim.metainfo.xml" "$ROOT/packaging/rpm/libresim.spec"
mv "$T/out/x86_64/libresim-$V-1.x86_64.rpm" "$OUT/"
