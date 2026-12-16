#!/usr/bin/env bash
# Sign the draft release that the Release button made, and make it public. Double-click "Publish release.command" (macOS),
# or right-click it and choose Run as a Program (Linux); it asks for the passphrase of your release key.
#   tools/package/sign_release.sh [version]      (default: the newest draft, else the latest release if it is not signed)
# The key never leaves this computer: GitHub builds without it, and installed games refuse an update that is not signed with
# it. What is signed is the size and SHA-256 of each package as GitHub holds it, so try the draft's packages first.
# Needs the GitHub CLI (gh), signed in, and ~/.config/libresim/update_key.pem.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"  # a double-click may start with a short PATH
die() { echo "Stopped: $1" >&2; exit 1; }
yes() { local a; read -r -p "$1 [y/N] " a; [[ "$a" =~ ^[Yy] ]]; }
KEY="${UPDATE_KEY:-$HOME/.config/libresim/update_key.pem}"
command -v gh >/dev/null || die "the GitHub CLI is not installed (https://cli.github.com)"
gh auth status >/dev/null 2>&1 || die "the GitHub CLI is not signed in: run 'gh auth login' once"
[ -f "$KEY" ] || die "your release key is not on this computer ($KEY)"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

V="${1:-}"
if [ -z "$V" ]; then
	V=$(gh release list --limit 30 --json tagName,isDraft --jq '[.[] | select(.isDraft and (.tagName | test("^v[0-9]")))][0].tagName // ""')
	# none: perhaps it was published on GitHub without a signature, and installed games do not hear of it yet
	[ -n "$V" ] || V=$(gh api "repos/{owner}/{repo}/releases/latest" --jq 'if any(.assets[]; .name == "update.json") then "" else .tag_name end')
	V="${V#v}"
	[ -n "$V" ] || die "there is no draft release. Start one with the Release button: GitHub, Actions, Release, Run workflow"
fi
TAG="v$V"
gh release view "$TAG" --json assets > "$T/assets.json" || die "there is no release $TAG"
gh release view "$TAG" --json body --jq .body > "$T/notes.md"
COMMIT=$(gh api "repos/{owner}/{repo}/commits/$TAG" --jq .sha) || die "$TAG has no tag on GitHub"
gh api -H "Accept: application/vnd.github.raw" "repos/{owner}/{repo}/contents/packaging/scenery.json?ref=$TAG" > "$T/scenery-need.json" 2>/dev/null \
	|| die "$TAG was not made with the Release button (it has no packaging/scenery.json)"

echo "libresim $V, built from commit ${COMMIT:0:7}:"
gh release view "$TAG" --json assets --jq '.assets[] | "  \(.name)  \(.size / 1000000 | round) MB"'
echo "Checking the scenery it uses..."
python3 tools/package/check_draft.py --tags "$T/scenery-need.json" > "$T/tags"
while read -r tag _ <&3; do
	gh release view "$tag" --json assets > "$T/$tag.json" 2>/dev/null || die "$tag is not on GitHub"
	python3 tools/package/check_draft.py --scenery "$T/scenery-need.json" "$T" "$tag" >/dev/null || die "$tag is not complete on GitHub"
done 3< "$T/tags"
yes "Have you tried these packages, and do you want to sign them?" || { echo "Nothing changed."; exit 0; }

python3 tools/package/make_manifest.py "$T" "$V" --notes "$T/notes.md" --key "$KEY" --assets "$T/assets.json"
gh release upload "$TAG" "$T/update.json" --clobber
gh release view "$TAG" --json assets > "$T/assets.json"
python3 tools/package/check_draft.py "$T/update.json" "$V" "$T/assets.json" "$T"
echo "Signed."
if yes "Make libresim $V public now? Installed games offer it within a day."; then
	gh release edit "$TAG" --draft=false --latest
	echo "libresim $V is public."
else
	echo "It is still a draft. Open this again when you are ready, or press Publish release on GitHub."
fi
