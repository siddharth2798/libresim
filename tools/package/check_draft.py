#!/usr/bin/env python3
"""Does a GitHub draft hold every file its update list names, complete? check_draft.py <update.json> <assets.json> <version>
(assets.json: gh release view --json assets; called by publish_release.sh)."""
import json
import sys


def problems(update: dict, assets: dict, version: str) -> list:
    d = json.loads(update["payload"])
    out = [] if d["version"] == version else [f"the list is for {d['version']}, not {version}"]
    have = {a["name"]: a for a in assets["assets"]}
    for f in [*d["packages"].values(), *d["scenery"]["files"]]:
        a = have.get(f["name"])
        if a is None:
            out.append(f"{f['name']} is not uploaded")
        elif a["size"] != f["size"] or a.get("state", "uploaded") != "uploaded":
            out.append(f"{f['name']} is not complete")
        elif a.get("digest") and a["digest"] != "sha256:" + f["sha256"]:
            out.append(f"{f['name']} is not the file that was signed")
    return out


if __name__ == "__main__":
    bad = problems(json.load(open(sys.argv[1])), json.load(open(sys.argv[2])), sys.argv[3])
    print("\n".join(bad) if bad else "every file of the update is on GitHub")
    sys.exit(1 if bad else 0)
