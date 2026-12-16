"""core-signals.py: find domain files that the diff puts in the core of a package.

Usage: python3 -I core-signals.py <repo-dir> <base-ref | base...HEAD scope>

A package with an extension folder (blocks, plugins, handlers, providers, adapters, steps,
actions, connectors, strategies, commands) has a core: the files beside that folder. The core
must stay agnostic: each extension holds its own domain logic and registers itself. The script
lists a file that the diff adds to the core when a word of its name also appears in the name of
a file the diff adds or changes inside an extension folder of the same package. Example:
`engine/invoice_readers.py` beside `engine/plugins/billing/charge.py`.
The output is a signal for the reviewers, not a gate. The script always exits 0.
"""
import re
import subprocess
import sys
from pathlib import Path

EXTENSION_DIRS = {"blocks", "plugins", "handlers", "providers", "adapters", "steps", "actions",
                  "connectors", "strategies", "commands", "extensions", "drivers"}
GENERIC = {"service", "services", "context", "runner", "facts", "mcp", "registry", "base", "types",
           "utils", "util", "models", "model", "schemas", "schema", "errors", "error", "config",
           "repository", "repositories", "api", "init", "readme", "test", "tests", "helpers",
           "common", "constants", "select", "read", "get", "set", "create", "update", "delete",
           "list", "run", "build", "make", "from", "with", "data", "item", "items", "core",
           "engine", "node", "nodes", "graph", "port", "ports"}


def run(cmd, repo):
    return subprocess.run(cmd, cwd=repo, capture_output=True, text=True).stdout


def words(path: Path):
    out = set()
    for w in re.split(r"[_\W]+", path.stem.lower()):
        w = w[:-1] if w.endswith("s") and len(w) > 4 else w
        if len(w) > 3 and w not in GENERIC:
            out.add(w)
    return out


def main():
    repo = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    base = sys.argv[2] if len(sys.argv) > 2 else "origin/HEAD"
    mb = run(["git", "merge-base", base.split("...")[0], "HEAD"], repo).strip() or base
    added = set(run(["git", "diff", "--name-only", "--diff-filter=A", mb], repo).split())
    added |= set(run(["git", "ls-files", "--others", "--exclude-standard"], repo).split())
    changed = set(run(["git", "diff", "--name-only", mb], repo).split()) | added
    rows = []
    for core in sorted(f for f in added if f.endswith((".py", ".ts", ".tsx", ".go"))):
        cp = Path(core)
        pkg = cp.parent
        if not any((repo / pkg / d).is_dir() for d in EXTENSION_DIRS) or "test" in core:
            continue
        cw = words(cp)
        for ext in sorted(changed):
            ep = Path(ext)
            try:
                rel = ep.relative_to(pkg)
            except ValueError:
                continue
            if rel.parts[0] not in EXTENSION_DIRS or "test" in ext:
                continue
            shared = cw & words(Path(*rel.parts[1:]) if len(rel.parts) > 1 else ep) | cw & {
                w for p in rel.parts[1:-1] for w in words(Path(p))}
            if shared:
                rows.append(f"- `{core}` sits in the core of `{pkg}/` and shares the word "
                            f"`{sorted(shared)[0]}` with `{ext}`. Domain logic of an extension in the core.")
                break
    if rows:
        print("\n## Core signals\n")
        print("A file the diff adds to the core of a package carries the name of a domain that an "
              "extension of the same package owns. Judge each: move it into the extension, or "
              "state why the core must know the domain.\n")
        print("\n".join(rows))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass
