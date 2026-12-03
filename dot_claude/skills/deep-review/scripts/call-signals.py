"""call-signals.py: list the lines a diff adds that hide a value or the meaning of an argument.

Usage: python3 -I call-signals.py <repo-dir> <base-ref | base...HEAD scope>

Agents often write a literal None for an input that the caller has, so a business choice is
dropped without an error. They also pass long lists of positional arguments that a reader
cannot name. The script reports these added lines:

- Python: a call that passes a literal `None` to a keyword argument;
- Python: a new parameter with a `None` default, which lets an old caller omit the value;
- Python: an `x or None` fallback;
- Python: a call with more than 3 positional arguments, or a function with more than 3
  positional parameters besides `self` and `cls`;
- TypeScript: a `?? null`, a `|| null` or a `key: null` value.

A line with a `none:` comment (`# none: <reason>` or `// none: <reason>`) is a decision
that the author explained, and the script skips it. Test files and migrations are skipped.
The output is a signal for the reviewers and the implementers, not a gate. Exit code 0.
"""

import ast
import importlib.util
import re
import sys
from pathlib import Path

MAX_POSITIONAL = 3
SKIP = re.compile(
    r"(^|/)(tests?|__tests__|migrations)/|(^|/)test_[^/]*\.py$|\.(test|spec)\.tsx?$"
)
TS_NULL = re.compile(r"\?\?\s*null\b|\|\|\s*null\b|\b\w+\s*:\s*null\s*[,}]")
REASON = re.compile(r"(#|//)\s*none:")

_spec = importlib.util.spec_from_file_location(
    "dup_signals", Path(__file__).with_name("dup-signals.py")
)
_dup = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_dup)


def added_lines(repo, base, pattern):
    """Map each changed file that matches the pathspec to the line numbers the diff adds.

    The diff runs from the merge base to the working tree, and new untracked files count in
    full, so an implementer that has not committed yet sees its own lines."""
    merge_base = _dup.run(["git", "merge-base", base, "HEAD"], repo).strip() or base
    out = _dup.run(["git", "diff", "--unified=0", merge_base, "--", pattern], repo)
    untracked = _dup.run(
        ["git", "ls-files", "--others", "--exclude-standard", "--", pattern], repo
    )
    result = {
        rel: set(range(1, len((repo / rel).read_bytes().splitlines()) + 1))
        for rel in untracked.splitlines()
    }
    current = None
    for line in out.splitlines():
        if line.startswith("+++ b/"):
            current = line[6:]
            result.setdefault(current, set())
        elif line.startswith("@@") and current:
            start, _, count = line.split("+", 1)[1].split(" ", 1)[0].partition(",")
            result[current].update(
                range(int(start), int(start) + (int(count) if count else 1))
            )
    return result


def is_none(node):
    return isinstance(node, ast.Constant) and node.value is None


def python_hits(tree, lines):
    for node in ast.walk(tree):
        if not hasattr(node, "lineno"):
            continue
        # A call or a signature counts as changed when the diff adds any of its lines.
        is_def = isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
        end = node.body[0].lineno - 1 if is_def else node.end_lineno
        if not lines & set(range(node.lineno, max(end or 0, node.lineno) + 1)):
            continue
        if isinstance(node, ast.Call):
            for kw in node.keywords:
                # `default=None` declares an optional field (Django, Pydantic).
                if (
                    kw.arg not in (None, "default")
                    and is_none(kw.value)
                    and kw.value.lineno in lines
                ):
                    yield (
                        kw.value.lineno,
                        f"passes `{kw.arg}=None`. Pass the caller's value, or explain with `# none:`",
                    )
            positional = [a for a in node.args if not isinstance(a, ast.Starred)]
            if len(positional) > MAX_POSITIONAL:
                yield (
                    node.lineno,
                    f"call with {len(positional)} positional arguments. Use keywords or one input object",
                )
        elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            args = node.args
            params = [
                a.arg
                for a in args.posonlyargs + args.args
                if a.arg not in ("self", "cls")
            ]
            if len(params) > MAX_POSITIONAL:
                yield (
                    node.lineno,
                    f"`{node.name}` takes {len(params)} positional parameters. Add `*` or one input object",
                )
            positional = args.posonlyargs + args.args
            pairs = list(
                zip(positional[len(positional) - len(args.defaults) :], args.defaults)
            )
            pairs += [
                (a, d)
                for a, d in zip(args.kwonlyargs, args.kw_defaults)
                if d is not None
            ]
            for arg, default in pairs:
                if is_none(default) and arg.lineno in lines:
                    yield (
                        arg.lineno,
                        f"new parameter `{arg.arg}` defaults to None. Make it required and update each caller",
                    )
        elif (
            isinstance(node, ast.BoolOp)
            and isinstance(node.op, ast.Or)
            and is_none(node.values[-1])
            and node.lineno in lines
        ):
            yield (
                node.lineno,
                "`or None` fallback hides an empty value. Say what None means here",
            )


def main():
    repo = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    base = sys.argv[2] if len(sys.argv) > 2 else "origin/HEAD"
    if base.startswith("PR-"):  # the files on disk are not the pull request
        return
    base = base.split("...")[0].split("..")[0] or "origin/HEAD"
    rows = []
    for pattern in ("*.py", "*.ts", "*.tsx"):
        for rel, lines in added_lines(repo, base, pattern).items():
            path = repo / rel
            if SKIP.search(rel) or not path.is_file():
                continue
            text = path.read_text(encoding="utf-8", errors="replace").splitlines()
            lines = {
                n for n in lines if n <= len(text) and not REASON.search(text[n - 1])
            }
            if rel.endswith(".py"):
                try:
                    tree = ast.parse("\n".join(text))
                except SyntaxError:
                    continue
                rows += [(rel, n, msg) for n, msg in python_hits(tree, lines)]
            else:
                rows += [
                    (
                        rel,
                        n,
                        "null fallback or null value. Pass the real value, or explain with `// none:`",
                    )
                    for n in sorted(lines)
                    if TS_NULL.search(text[n - 1])
                ]
    if not rows:
        return
    print("## Call signals (None values and positional arguments)\n")
    for rel, n, msg in sorted(set(rows)):
        print(f"- {rel}:{n} {msg}")
    print(
        "\nJudge each row. A business input that the caller has must reach the callee.\n"
    )


if __name__ == "__main__":
    main()
