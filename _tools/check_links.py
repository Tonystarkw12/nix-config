#!/usr/bin/env python3
"""Check relative links and contract input paths in this repository.

Run from the repository root:
    python3 -I _tools/check_links.py

Snapshot contents, tool caches and generated dependency trees are excluded.
This checks references only; it does not validate package data or shell behavior.
"""
import re
import sys
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_PARTS = {"node_modules", ".git", ".mimocode", ".repowise", ".zvec-grep", ".tgrep", ".codegraph"}
LINK = re.compile(r"\[[^\]]*\]\((<[^>]+>|[^)\s]+)\)")
TICK = re.compile(r"`([^`\s]+)`")
HEADING = re.compile(r"^(#{1,6})\s+(.*?)\s*#*\s*$")
IMPORT = re.compile(r"^@(\S+\.md)\s*$")


def outside_fences(text):
    fence = None
    for line in text.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("```") or stripped.startswith("~~~"):
            mark = stripped[:3]
            fence = None if fence == mark else (fence or mark)
            continue
        if fence is None:
            yield line


def looks_like_path(value):
    if any(char in value for char in "{}<>*?|") or re.match(r"^[a-z]+:", value):
        return False
    return "/" in value or bool(re.search(r"\.\w{1,5}$", value))


def main():
    files = sorted(
        path for path in ROOT.rglob("*.md")
        if not any(part.startswith(".") or part in SKIP_PARTS for part in path.relative_to(ROOT).parts[:-1])
    )
    broken = []
    checked = 0
    for path in files:
        rel = path.relative_to(ROOT).as_posix()
        in_inputs = False
        for line in outside_fences(path.read_text(encoding="utf-8-sig", errors="replace")):
            heading = HEADING.match(line)
            if heading:
                in_inputs = heading.group(2).strip().lower() == "inputs"
                continue
            import_match = IMPORT.match(line.strip())
            if import_match:
                target = import_match.group(1)
                checked += 1
                if not (path.parent / target).resolve().exists():
                    broken.append(f"{rel}: @{target}")
            for match in LINK.finditer(line):
                target = match.group(1)
                target = target[1:-1] if target.startswith("<") else target
                if re.match(r"^[a-z]+:", target) or target.startswith("#") or "{" in target:
                    continue
                checked += 1
                resolved = (path.parent / urllib.parse.unquote(target.split("#")[0])).resolve()
                if not resolved.exists():
                    broken.append(f"{rel}: {target}")
            if in_inputs and re.match(r"\s*[-*]\s", line):
                for match in TICK.finditer(line):
                    value = match.group(1)
                    if not looks_like_path(value):
                        continue
                    checked += 1
                    candidates = [(path.parent / value).resolve(), (ROOT / value).resolve()]
                    if not any(candidate.exists() for candidate in candidates):
                        broken.append(f"{rel}: input `{value}`")
    for failure in broken:
        print(failure)
    print(f"{len(files)} files, {checked} links and inputs checked, {len(broken)} broken")
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main())
