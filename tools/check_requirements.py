"""Check that every third-party module the data pipeline imports is in tools/requirements.txt.

The pipeline scripts are the .py inputs of the steps in run.sh (IN[..] lines). Local modules in
tools/ are followed, so a helper's imports count too. Every import is checked, also the ones inside
functions. Standard library modules and SYSTEM (GDAL's osgeo, from the OS package) are skipped.

    python3 tools/check_requirements.py        exit 0 when complete, 1 and a list otherwise
"""
import ast
import re
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
SYSTEM = {"osgeo"}  # installed by run.sh preflight through the system package manager


def required_imports(req: Path) -> set[str]:
    names = set()
    for line in req.read_text().splitlines():
        body, _, comment = line.partition("#")
        pkg = body.strip()
        if not pkg:
            continue
        m = re.search(r"import\s+([A-Za-z0-9_]+)", comment)
        names.add(m.group(1) if m else re.split(r"[^A-Za-z0-9_]", pkg)[0])
    return names


def in_entries(run_sh: Path) -> dict[str, list[str]]:
    """step -> the tools/ entries (files and globs) of its IN[..] line in run.sh."""
    out = {}
    for line in run_sh.read_text().splitlines():
        m = re.match(r'IN\[(\w+)\]="([^"]*)"', line)
        if m:
            out[m.group(1)] = [e for e in m.group(2).split() if e.startswith("tools/")]
    return out


def expand_entry(entry: str) -> list[Path]:
    """The .py files an IN entry stands for (a file, or a glob like tools/building/*.py)."""
    rel = entry[len("tools/"):]
    return sorted(p for p in TOOLS.glob(rel) if p.suffix == ".py" and p.is_file())


def pipeline_scripts(run_sh: Path) -> list[Path]:
    return sorted({p for entries in in_entries(run_sh).values() for e in entries for p in expand_entry(e)})


def local_file(dotted: str) -> Path | None:
    """tools/ file of a dotted module name (module, or package __init__), None when it is not local."""
    base = TOOLS.joinpath(*dotted.split("."))
    if base.with_suffix(".py").is_file():
        return base.with_suffix(".py")
    if (base / "__init__.py").is_file():
        return base / "__init__.py"
    return None


def is_local(top: str) -> bool:
    return local_file(top) is not None


def import_names(path: Path) -> list[tuple[str, list[str]]]:
    """(top-level name, dotted candidates) per import of the file, also inside functions."""
    tree = ast.parse(path.read_text(), str(path))
    out = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for a in node.names:
                out.append((a.name.split(".")[0], [a.name]))
        elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
            out.append((node.module.split(".")[0], [node.module] + [f"{node.module}.{a.name}" for a in node.names]))
    return out


def local_imports(path: Path) -> tuple[set[Path], set[str]]:
    """(tools/ files the file imports, local-looking imports that resolve to no file)."""
    files, broken = set(), set()
    for top, cands in import_names(path):
        if not is_local(top):
            continue
        found = [f for f in (local_file(c) for c in cands) if f]
        if found:
            files.update(found)
        else:
            broken.add(cands[0])
    return files, broken


def imports_of(path: Path) -> set[str]:
    return {top for top, _ in import_names(path)}


def missing(scripts: list[Path], have: set[str]) -> dict[str, set[str]]:
    seen, todo, need = set(), list(scripts), {}
    while todo:
        p = todo.pop()
        if p in seen:
            continue
        seen.add(p)
        for mod in imports_of(p):
            if is_local(mod):
                todo.extend(local_imports(p)[0])
            elif mod in sys.stdlib_module_names or mod in SYSTEM or mod in have:
                continue
            else:
                need.setdefault(mod, set()).add(p.name)
    return need


def main() -> int:
    have = required_imports(TOOLS / "requirements.txt")
    scripts = pipeline_scripts(TOOLS.parent / "run.sh")
    if not scripts:
        print("no pipeline scripts found in run.sh")
        return 1
    need = missing(scripts, have)
    for mod, users in sorted(need.items()):
        print(f"missing from tools/requirements.txt: {mod} (imported by {', '.join(sorted(users))})")
    if not need:
        print(f"requirements complete for {len(scripts)} pipeline scripts")
    return 1 if need else 0


if __name__ == "__main__":
    sys.exit(main())
