#!/usr/bin/env bash
# Put a release that was built on this computer on GitHub, step by step so nothing goes public by accident. The usual way
# needs none of this: the Release button on GitHub, then "Publish release" (docs/USAGE.md "Making a release").
#   tools/package/publish_release.sh scenery <version>   upload the scenery this version needs: one PUBLIC release per region,
#                                                        scenery-<region>-<id> (never "Latest": no game offers it). A region
#                                                        that is there already is skipped: versions share what did not change
#   tools/package/publish_release.sh draft <version>     sign the update list, upload the packages as a DRAFT (only you see it)
#   tools/package/publish_release.sh publish <version>   check it all, then make the version public and "Latest": from then on
#                                                        every installed game offers it
# Before: tools/package/make_release.sh, release notes in docs/releases/<version>.md (the "- " lines are shown in the game),
# and for draft the tag v<version> pushed on the commit that was built. Needs the GitHub CLI (gh), signed in.
set -euo pipefail
cd "$(dirname "$0")/../.."
STEP="${1:-}" V="${2:-}"
TAG="v$V" B=build NOTES="docs/releases/$V.md"
die() { echo "publish_release: $1" >&2; exit 1; }
[[ "$STEP" =~ ^(scenery|draft|publish)$ && -n "$V" ]] || { sed -n 2,12p "$0"; exit 2; }
command -v gh >/dev/null || die "the GitHub CLI (gh) is not installed"
[ "$(cat "$B/version.txt" 2>/dev/null)" = "$V" ] || die "build/ does not hold version $V: run tools/package/make_release.sh $V"
NEED="$B/scenery-need.json"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 tools/package/check_draft.py --tags "$NEED" > "$T/tags"  # lines: scenery-<region>-<id> <name>

scenery_is_up() { # $1 = tag: that release is public and holds exactly the files built here
	[ "$(gh release view "$1" --json isDraft --jq .isDraft 2>/dev/null)" = false ] || { echo "$1 is not on GitHub" >&2; return 1; }
	gh release view "$1" --json assets > "$T/$1.json"
	python3 tools/package/check_draft.py --scenery "$NEED" "$T" "$1"
}

all_scenery_is_up() {
	local tag name
	while read -r tag name; do
		scenery_is_up "$tag" || return 1
	done < "$T/tags"
}

if [ "$STEP" = scenery ]; then
	while read -r tag name <&3; do
		if gh release view "$tag" >/dev/null 2>&1; then
			scenery_is_up "$tag" || die "$tag exists but is not what this build needs (above). Built with another Python or zlib? Delete that release only if no published version uses it."
			echo "$tag is on GitHub already."
			continue
		fi
		gh release create "$tag" --latest=false --target "$(cat "$B/commit.txt")" --title "Scenery: $name (${tag##*-})" \
			--notes "One region of libresim's scenery: terrain, satellite imagery, buildings and airports. The game downloads it when you ask for it; to install it by hand, choose \"I have the file\" there. Licences: docs/LICENSING.md (imagery: Sentinel-2 cloudless 2024 by EOX IT Services GmbH, CC BY-NC-SA 4.0; map data © OpenStreetMap contributors, ODbL)." \
			"$B/libresim-$tag".tar.gz*
		scenery_is_up "$tag" || die "the upload of $tag is not complete"
	done 3< "$T/tags"
	if ! cmp -s "$NEED" packaging/scenery.json; then  # the Release button builds with this list
		cp "$NEED" packaging/scenery.json
		echo "packaging/scenery.json now names this scenery: commit it."
	fi
	exit 0
fi

if [ "$STEP" = draft ]; then
	[ -f "$NOTES" ] || die "write the release notes first: $NOTES"
	HERE=$(git rev-parse "$TAG^{commit}" 2>/dev/null) || die "there is no tag $TAG: git tag $TAG && git push origin $TAG"
	[ "$(cat "$B/commit.txt")" = "$HERE" ] || die "build/ was made from another commit than $TAG"
	all_scenery_is_up || die "upload the scenery first: tools/package/publish_release.sh scenery $V"
	python3 tools/package/make_manifest.py "$B" "$V" --notes "$NOTES"
	FILES=("$B/update.json")
	for f in "$B/libresim-$V"-*; do
		[ -f "$f" ] && FILES+=("$f")
	done
	gh release create "$TAG" --draft --verify-tag --title "libresim $V" --notes-file "$NOTES" "${FILES[@]}"
	echo "The draft is on GitHub. Try its packages, then: tools/package/publish_release.sh publish $V"
	exit 0
fi

# publish: all releases must hold exactly the files the signed list names, and the list must be one the game accepts
[ "$(gh release view "$TAG" --json isDraft --jq .isDraft)" = true ] || die "$TAG is not a draft"
all_scenery_is_up || die "the scenery is not on GitHub"
gh release download "$TAG" --pattern update.json --dir "$T"
python3 tools/package/make_manifest.py --check "$T/update.json"
gh release view "$TAG" --json assets > "$T/assets.json"
python3 tools/package/check_draft.py "$T/update.json" "$V" "$T/assets.json" "$T"
gh release edit "$TAG" --draft=false --latest
echo "libresim $V is public. Installed games offer it within a day."
