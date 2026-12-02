"""dup-signals.py: find existing Python functions with the same body as a function the diff adds.

Usage: python3 -I dup-signals.py <repo-dir> <base-ref | base...HEAD scope>

For each function or method that the diff adds or changes, the script normalizes the body:
it drops the docstring, renames the parameters to their positions, and ignores the function
name. Then it looks for a function with the same normalized body anywhere else in the
repository. A match is a likely duplicate, such as a new permission predicate that repeats an
existing one. The output is a signal for the reviewers, not a gate. The script always exits 0.
"""

import ast
import hashlib
import subprocess
import sys
from pathlib import Path

SKIP_DIRS = {
    ".git",
    "node_modules",
    ".venv",
    "venv",
    "__pycache__",
    "migrations",
    ".tox",
    "build",
    "dist",
}
MIN_STATEMENTS = 1


def run(args, cwd):
    return subprocess.run(
        args, cwd=cwd, capture_output=True, text=True, check=False
    ).stdout


def added_lines(repo, base):
    """Map each changed .py file to the set of line numbers that the diff adds."""
    out = run(["git", "diff", "--unified=0", f"{base}...HEAD", "--", "*.py"], repo)
    result, current = {}, None
    for line in out.splitlines():
        if line.startswith("+++ b/"):
            current = line[6:]
            result.setdefault(current, set())
        elif line.startswith("@@") and current:
            new = line.split("+", 1)[1].split(" ", 1)[0]
            start, _, count = new.partition(",")
            count = int(count) if count else 1
            result[current].update(range(int(start), int(start) + count))
    return result


class Rename(ast.NodeTransformer):
    def __init__(self, names):
        self.names = names

    def visit_Name(self, node):
        if node.id in self.names:
            return ast.copy_location(
                ast.Name(id=self.names[node.id], ctx=node.ctx), node
            )
        return node


def fingerprint(fn):
    body = list(fn.body)
    if (
        body
        and isinstance(body[0], ast.Expr)
        and isinstance(getattr(body[0], "value", None), ast.Constant)
        and isinstance(body[0].value.value, str)
    ):
        body = body[1:]
    if len(body) < MIN_STATEMENTS:
        return None
    args = [a.arg for a in fn.args.posonlyargs + fn.args.args + fn.args.kwonlyargs]
    names = {name: f"_arg{i}" for i, name in enumerate(args)}
    module = ast.Module(
        body=[Rename(names).visit(ast.parse(ast.unparse(s)).body[0]) for s in body],
        type_ignores=[],
    )
    text = ast.dump(module, annotate_fields=False, include_attributes=False)
    if text.count("(") < 4:  # a bare `pass` or `return x` matches everything
        return None
    return hashlib.sha1(text.encode()).hexdigest()


def functions(path):
    try:
        tree = ast.parse(path.read_text(encoding="utf-8", errors="replace"))
    except (SyntaxError, ValueError):
        return []
    return [
        n
        for n in ast.walk(tree)
        if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))
    ]


def main():
    repo = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    base = sys.argv[2] if len(sys.argv) > 2 else "origin/HEAD"
    if base.startswith("PR-"):  # the files on disk are not the pull request
        return
    base = base.split("...")[0].split("..")[0] or "origin/HEAD"
    changed = added_lines(repo, base)
    if not changed:
        return
    new = {}
    for rel, lines in changed.items():
        path = repo / rel
        if not path.is_file():
            continue
        for fn in functions(path):
            if lines & set(range(fn.lineno, (fn.end_lineno or fn.lineno) + 1)):
                key = fingerprint(fn)
                if key:
                    new.setdefault(key, []).append(f"{rel}:{fn.lineno} {fn.name}")
    if not new:
        return
    hits = {}
    for path in repo.rglob("*.py"):
        if SKIP_DIRS & set(path.relative_to(repo).parts):
            continue
        rel = str(path.relative_to(repo))
        for fn in functions(path):
            key = fingerprint(fn)
            if key in new:
                where = f"{rel}:{fn.lineno} {fn.name}"
                if where not in new[key]:
                    hits.setdefault(key, []).append(where)
    if not hits:
        return
    print("## Duplicate signals (same normalized body)\n")
    for key, existing in hits.items():
        for added in new[key]:
            print(f"- NEW {added} has the same body as: {', '.join(existing[:5])}")
    print(
        "\nEach row is a likely duplicate. Reuse the existing function, or say why the copy must stay.\n"
    )


if __name__ == "__main__":
    main()
