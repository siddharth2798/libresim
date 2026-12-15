#!/usr/bin/env bash
# Put a built release on GitHub, step by step so nothing goes public by accident.
#   tools/package/publish_release.sh scenery <version>   upload the scenery this version needs, as its own PUBLIC release
#                                                        scenery-<id> (never "Latest": no game offers it). Skipped when it is
#                                                        there already: versions with the same scenery share it
#   tools/package/publish_release.sh draft <version>     sign the update list, upload the packages as a DRAFT (only you see it)
#   tools/package/publish_release.sh publish <version>   check both, then make the version public and "Latest": from then on
#                                                        every installed game offers it
# Before: tools/package/make_release.sh, release notes in docs/releases/<version>.md (the "- " lines are shown in the game),
# and for draft the tag v<version> pushed on the commit that was built. Needs the GitHub CLI (gh), signed in.
set -euo pipefail
cd "$(dirname "$0")/../.."
STEP="${1:-}" V="${2:-}"
TAG="v$V" B=build NOTES="docs/releases/$V.md"
die() { echo "publish_release: $1" >&2; exit 1; }
[[ "$STEP" =~ ^(scenery|draft|publish)$ && -n "$V" ]] || { sed -n 2,11p "$0"; exit 2; }
command -v gh >/dev/null || die "the GitHub CLI (gh) is not installed"
[ "$(cat "$B/version.txt" 2>/dev/null)" = "$V" ] || die "build/ does not hold version $V: run tools/package/make_release.sh $V"
NEED="$B/scenery-need.json"
SCENERY="scenery-$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["id"])' "$NEED")"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

scenery_is_up() { # the scenery release is public and holds exactly the files built here
	[ "$(gh release view "$SCENERY" --json isDraft --jq .isDraft 2>/dev/null)" = false ] || return 1
	gh release view "$SCENERY" --json assets > "$T/scenery.json"
	python3 tools/package/check_draft.py --scenery "$NEED" "$T/scenery.json"
}

if [ "$STEP" = scenery ]; then
	if gh release view "$SCENERY" >/dev/null 2>&1; then
		scenery_is_up || die "$SCENERY exists but is not what this build needs (above). Built with another Python or zlib? Delete that release only if no published version uses it."
		echo "$SCENERY is on GitHub already."
		exit 0
	fi
	gh release create "$SCENERY" --latest=false --target "$(cat "$B/commit.txt")" --title "Scenery ${SCENERY#scenery-}" \
		--notes "The scenery of libresim: terrain, satellite imagery, buildings and airports from Mumbai to Kochi. The game downloads it on its first start; to install it by hand, choose \"I have the file\" there. Licences: data/DATA-LICENSES.txt inside (imagery: Sentinel-2 cloudless 2024 by EOX IT Services GmbH, CC BY-NC-SA 4.0; map data © OpenStreetMap contributors, ODbL)." \
		"$B/libresim-$SCENERY".tar.gz*
	scenery_is_up || die "the upload is not complete"
	exit 0
fi

if [ "$STEP" = draft ]; then
	[ -f "$NOTES" ] || die "write the release notes first: $NOTES"
	HERE=$(git rev-parse "$TAG^{commit}" 2>/dev/null) || die "there is no tag $TAG: git tag $TAG && git push origin $TAG"
	[ "$(cat "$B/commit.txt")" = "$HERE" ] || die "build/ was made from another commit than $TAG"
	scenery_is_up || die "upload the scenery first: tools/package/publish_release.sh scenery $V"
	python3 tools/package/make_manifest.py "$B" "$V" --notes "$NOTES"
	FILES=("$B/update.json")
	for f in "$B/libresim-$V"-*; do
		[ -f "$f" ] && FILES+=("$f")
	done
	gh release create "$TAG" --draft --verify-tag --title "libresim $V" --notes-file "$NOTES" "${FILES[@]}"
	echo "The draft is on GitHub. Try its packages, then: tools/package/publish_release.sh publish $V"
	exit 0
fi

# publish: both releases must hold exactly the files the signed list names, and the list must be one the game accepts
[ "$(gh release view "$TAG" --json isDraft --jq .isDraft)" = true ] || die "$TAG is not a draft"
scenery_is_up || die "the scenery is not on GitHub"
gh release download "$TAG" --pattern update.json --dir "$T"
python3 tools/package/make_manifest.py --check "$T/update.json"
gh release view "$TAG" --json assets > "$T/assets.json"
python3 tools/package/check_draft.py "$T/update.json" "$V" "$T/assets.json" "$T/scenery.json"
gh release edit "$TAG" --draft=false --latest
echo "libresim $V is public. Installed games offer it within a day."
