#!/usr/bin/env python3
"""Do the GitHub releases hold every file they must, complete?
  check_draft.py <update.json> <version> <assets.json> <scenery assets.json>     the update list against both releases
  check_draft.py --scenery <need.json> <scenery assets.json>                     the scenery release alone
(an assets.json: gh release view <tag> --json assets; called by publish_release.sh)."""
import json
import sys


def missing(files: list, assets: dict) -> list:
    have = {a["name"]: a for a in assets["assets"]}
    out = []
    for f in files:
        a = have.get(f["name"])
        if a is None:
            out.append(f"{f['name']} is not uploaded")
        elif a["size"] != f["size"] or a.get("state", "uploaded") != "uploaded":
            out.append(f"{f['name']} is not complete")
        elif a.get("digest") and a["digest"] != "sha256:" + f["sha256"]:
            out.append(f"{f['name']} on GitHub is another file than the one built here")
    return out


def problems(update: dict, version: str, assets: dict, scenery_assets: dict) -> list:
    d = json.loads(update["payload"])
    out = [] if d["version"] == version else [f"the list is for {d['version']}, not {version}"]
    return out + missing(list(d["packages"].values()), assets) + missing(d["scenery"]["files"], scenery_assets)


def load(path: str) -> dict:
    with open(path) as f:
        return json.load(f)


if __name__ == "__main__":
    if sys.argv[1] == "--scenery":
        bad = missing(load(sys.argv[2])["files"], load(sys.argv[3]))
    else:
        bad = problems(load(sys.argv[1]), sys.argv[2], load(sys.argv[3]), load(sys.argv[4]))
    print("\n".join(bad) if bad else "every file is on GitHub, complete")
    sys.exit(1 if bad else 0)
