#!/usr/bin/env python3
"""Do the GitHub releases hold every file they must, complete?
  check_draft.py <update.json> <version> <assets.json> <folder>     the update list against the version's release and every
                                                                    scenery release (<folder>/scenery-<region>-<id>.json)
  check_draft.py --scenery <need.json> <folder> <tag>               one scenery release alone
  check_draft.py --tags <need.json>                                 the scenery releases' tags, with their region's name
(an assets file: gh release view <tag> --json assets; called by publish_release.sh)."""
import json
import sys
from pathlib import Path

REGIONS = Path(__file__).resolve().parents[2] / "game/core/scenery/regions.json"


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


def tag(p: dict) -> str:
    return f"scenery-{p['region']}-{p['id']}"


def problems(update: dict, version: str, assets: dict, scenery: dict) -> list:
    """`scenery`: {tag: its assets}."""
    d = json.loads(update["payload"])
    out = [] if d["version"] == version else [f"the list is for {d['version']}, not {version}"]
    out += missing(list(d["packages"].values()), assets)
    for p in d["scenery"]["packs"]:
        out += missing(p["files"], scenery.get(tag(p), {"assets": []}))
    return out


def load(path) -> dict:
    with open(path) as f:
        return json.load(f)


def main(argv) -> int:
    if len(argv) == 2 and argv[0] == "--tags":
        names = {r["id"]: r["label"] for r in load(REGIONS)["regions"]}
        for p in load(argv[1])["packs"]:
            print(tag(p), names[p["region"]])
        return 0
    if len(argv) != 4:
        print(__doc__)
        return 2
    if argv[0] == "--scenery":
        pack = next(p for p in load(argv[1])["packs"] if tag(p) == argv[3])
        bad = missing(pack["files"], load(Path(argv[2]) / f"{argv[3]}.json"))
    else:
        bad = problems(load(argv[0]), argv[1], load(argv[2]), {p.stem: load(p) for p in Path(argv[3]).glob("scenery-*.json")})
    print("\n".join(bad) if bad else "every file is on GitHub, complete")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
