#!/usr/bin/env bash
# Put a built release on GitHub, in two steps so nothing goes public by accident.
#   tools/package/publish_release.sh draft <version>     sign the update list, upload everything as a DRAFT (only you see it)
#   tools/package/publish_release.sh publish <version>   check the draft, then make it public and "Latest": from then on
#                                                        every installed game offers it
# Before: tools/package/make_release.sh <version>, release notes in docs/releases/<version>.md (the "- " lines are shown in
# the game), and the tag v<version> pushed on the commit that was built. Needs the GitHub CLI (gh), signed in.
set -euo pipefail
cd "$(dirname "$0")/../.."
STEP="${1:-}" V="${2:-}"
TAG="v$V" B=build NOTES="docs/releases/$V.md"
die() { echo "publish_release: $1" >&2; exit 1; }
[[ "$STEP" =~ ^(draft|publish)$ && -n "$V" ]] || { sed -n 2,9p "$0"; exit 2; }
command -v gh >/dev/null || die "the GitHub CLI (gh) is not installed"

if [ "$STEP" = draft ]; then
	[ -f "$NOTES" ] || die "write the release notes first: $NOTES"
	[ "$(cat "$B/version.txt" 2>/dev/null)" = "$V" ] || die "build/ does not hold version $V: run tools/package/make_release.sh $V"
	HERE=$(git rev-parse "$TAG^{commit}" 2>/dev/null) || die "there is no tag $TAG: git tag $TAG && git push origin $TAG"
	[ "$(cat "$B/commit.txt")" = "$HERE" ] || die "build/ was made from another commit than $TAG"
	python3 tools/package/make_manifest.py "$B" "$V" --notes "$NOTES"
	FILES=("$B/update.json")
	for f in "$B"/libresim-*; do
		[ -f "$f" ] && FILES+=("$f")
	done
	gh release create "$TAG" --draft --verify-tag --title "libresim $V" --notes-file "$NOTES" "${FILES[@]}"
	echo "The draft is on GitHub. Look at it, then: tools/package/publish_release.sh publish $V"
	exit 0
fi

# publish: the draft must hold exactly the files the signed list names, and the list must be one the game accepts
[ "$(gh release view "$TAG" --json isDraft --jq .isDraft)" = true ] || die "$TAG is not a draft"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
gh release download "$TAG" --pattern update.json --dir "$T"
python3 tools/package/make_manifest.py --check "$T/update.json"
gh release view "$TAG" --json assets > "$T/assets.json"
python3 tools/package/check_draft.py "$T/update.json" "$T/assets.json" "$V"
gh release edit "$TAG" --draft=false --latest
echo "libresim $V is public. Installed games offer it within a day."
