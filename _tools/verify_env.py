#!/usr/bin/env python3
"""Normalize and compare environment snapshots with current command output.

Used by verify.sh. Standard library only; no package installation or environment changes.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path


@dataclass
class Result:
    status: str
    missing: list[str]
    extra: list[str]
    mismatch: list[str]
    manual: list[str]

    @property
    def failed(self) -> bool:
        return bool(self.missing or self.mismatch)


def compare(kind: str, snapshot: str, current: str) -> Result:
    missing = sorted(set(snapshot) - set(current))
    extra = sorted(set(current) - set(snapshot))
    mismatch = []
    if kind == "versioned":
        old, new = dict(snapshot), dict(current)
        mismatch = [f"{name}: {old[name]} -> {new[name]}" for name in sorted(old.keys() & new.keys()) if old[name] != new[name]]
    return Result("fail" if missing or mismatch else ("extra" if extra else "match"), missing, extra, mismatch, [])


def parse_pairs(text: str, separator: str = r"\s+") -> dict[str, str]:
    pairs = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        fields = re.split(separator, line, maxsplit=1)
        if len(fields) == 2 and fields[1]:
            pairs[fields[0]] = fields[1].strip()
    return pairs


def parse_npm_paths(text: str) -> dict[str, str]:
    pairs = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or "node_modules/" not in line:
            continue
        package = line.split("node_modules/", 1)[1].strip("/")
        if package.startswith("@"):
            parts = package.split("/")
            package = "/".join(parts[:2])
        else:
            package = package.split("/", 1)[0]
        pairs[package] = "path-only"
    return pairs


def parse_bun(text: str) -> dict[str, str]:
    pairs = {}
    for line in text.splitlines():
        match = re.search(r"[├└]──\s+(.+?)\s*$", line)
        if not match:
            continue
        package = match.group(1).strip()
        version = "unknown"
        if "@" in package[1:]:
            package, version = package.rsplit("@", 1)
        pairs[package] = version
    return pairs


def parse_conda_live(text: str) -> set[str]:
    names = set()
    for line in text.splitlines():
        fields = line.split()
        if not fields or fields[0].startswith("#") or fields[0].startswith("Error"):
            continue
        if len(fields) == 1 and fields[0].startswith("/"):
            names.add(fields[0].rstrip("/").rsplit("/", 1)[-1])
        elif len(fields) == 1:
            names.add(fields[0])
        elif len(fields) >= 2 and (fields[0] == "base" or fields[1] != "envs"):
            names.add(fields[0])
    return names


def parse_uv_tool(text: str) -> dict[str, str]:
    return {name: version for name, version in parse_pairs(text).items() if not name.startswith("-")}


def parse_uv_python(text: str) -> dict[str, str]:
    pairs = {}
    for line in text.splitlines():
        match = re.match(r"(cpython-[^\s]+)", line)
        if match:
            pairs[match.group(1)] = "installed"
    return pairs


def parse_env_names(text: str) -> tuple[set[str], list[str]]:
    names, notes = set(), []
    seen = set()
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "/" in line:
            name = line.rstrip("/").rsplit("/", 1)[-1]
            notes.append(f"path entry normalized: {line} -> {name}")
        else:
            name = line
        if name in seen:
            notes.append(f"duplicate entry: {name}")
        seen.add(name)
        names.add(name)
    return names, notes


def parse_standalone(text: str) -> set[str]:
    return {line.strip() for line in text.splitlines() if line.strip() and not line.startswith("#")}


NORMALIZERS = {
    "plain": parse_standalone,
    "versioned": parse_standalone,
    "pairs": lambda text: set(parse_pairs(text).items()),
    "pipx": lambda text: set(parse_pairs(text).items()),
    "npm": lambda text: set(parse_npm_paths(text).items()),
    "pnpm": lambda text: set(parse_pairs(text).items()),
    "bun": lambda text: set(parse_bun(text).items()),
    "uv-tool": lambda text: set(parse_uv_tool(text).items()),
    "uv-python": lambda text: set(parse_uv_python(text).items()),
    "conda": lambda text: parse_env_names(text)[0],
}

# kind, snapshot path, live command, comparison mode
CHECKS = [
    ("apt", "apt-manual.txt", ["apt-mark", "showmanual"], "plain"),
    ("brew formula", "brew-formula.txt", ["brew", "list", "--formula"], "plain"),
    ("pip", "pip-freeze.txt", [sys.executable, "-m", "pip", "freeze"], "versioned"),
    ("pipx", "pipx.txt", ["pipx", "list", "--short"], "pairs"),
    ("npm", "npm-global.txt", ["npm", "list", "-g", "--depth=0", "--parseable"], "npm"),
    ("pnpm", "pnpm.txt", ["pnpm", "list", "-g", "--depth=0", "--parseable"], "pnpm"),
    ("bun", "bun.txt", ["bun", "pm", "ls", "-g"], "bun"),
    ("cargo", "cargo.txt", ["cargo", "install", "--list"], "cargo"),
    ("gem", "gem.txt", ["gem", "list", "--local"], "gem"),
    ("mise", "mise.txt", ["mise", "list"], "pairs"),
    ("snap", "snap.txt", ["snap", "list"], "snap"),
    ("uv-tool", "uv-tool.txt", ["uv", "tool", "list"], "uv-tool"),
    ("uv-python", "uv-python.txt", ["uv", "python", "list", "--only-installed"], "uv-python"),
    ("conda envs", "conda-envs.txt", ["conda", "env", "list"], "conda"),
    ("mamba envs", "mamba-envs.txt", ["mamba", "env", "list"], "conda"),
    ("go", "go.txt", ["go", "env", "GOPATH"], "go"),
    ("duckdb", "duckdb.txt", ["duckdb", "--version"], "duckdb"),
    ("nvm", "nvm-versions.txt", ["nvm", "ls"], "nvm"),
    ("standalone", "standalone-bin.txt", [], "standalone"),
]


def special_current(label: str, argv: list[str], timeout: int) -> tuple[str, str | None]:
    import os
    if label == "go":
        output, error = run_command(argv, timeout)
        if error:
            return "", error
        gopath = output.strip().splitlines()[0] if output.strip() else str(Path.home() / "go")
        directory = Path(gopath) / "bin"
        return "\n".join(sorted(path.name for path in directory.iterdir())) if directory.is_dir() else "", None
    if label == "duckdb":
        directory = Path.home() / ".duckdb" / "cli"
        return "\n".join(sorted(path.name for path in directory.iterdir())) if directory.is_dir() else "", None
    if label == "mamba envs":
        directory = Path.home() / ".local" / "share" / "mamba" / "envs"
        if not directory.is_dir():
            directory = Path(os.environ.get("MAMBA_ENVS", str(directory)))
        names = {path.name for path in directory.iterdir()} if directory.is_dir() else set()
        return "\n".join(sorted(names)), None
    if label == "nvm":
        directory = Path(os.environ.get("NVM_DIR", str(Path.home() / ".nvm"))) / "versions" / "node"
        return "\n".join(sorted(path.name for path in directory.iterdir())) if directory.is_dir() else "", None
    if label == "standalone":
        bins, error1 = run_command(["pipx", "list", "--short"], timeout)
        tools, error2 = run_command(["uv", "tool", "list"], timeout)
        managed = set(parse_pairs(bins)) | set(parse_uv_tool(tools))
        # pipx/uv executable names may differ from package names; exclude names shown after '-'.
        managed |= {line.strip()[2:] for text in (bins, tools) for line in text.splitlines() if line.strip().startswith("- ")}
        directory = Path(os.environ.get("LOCAL_BIN", str(Path.home() / ".local" / "bin")))
        if str(directory).startswith(str(Path.home())) and directory.is_symlink():
            directory = directory.resolve()
        names = {path.name for path in directory.iterdir() if not path.name.startswith(".")} if directory.is_dir() else set()
        error = error1 or error2
        return "\n".join(sorted(names - managed)), error
    return run_command(argv, timeout)


def normalize(kind: str, text: str) -> tuple[set[str] | set[tuple[str, str]] | dict[str, str], list[str], list[str]]:
    notes, manual = [], []
    if kind == "conda":
        names, notes = parse_env_names(text)
        if any("/" in line.strip() for line in text.splitlines() if line.strip() and not line.startswith("#")):
            manual.append("snapshot mixes names and paths; regenerate before comparing")
        return names, notes, manual
    if kind == "pip":
        records = {}
        for line in text.splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("-e ") or " @ " in line:
                manual.append(line)
                continue
            match = re.match(r"([A-Za-z0-9_.-]+)==([^\s]+)$", line)
            if match:
                records[match.group(1)] = match.group(2)
            else:
                manual.append(line)
        return records, notes, manual
    if kind in ("npm", "pnpm"):
        # pnpm --parseable emits installation paths, unlike its checked-in name-only snapshot.
        if "node_modules/" in text:
            values = parse_npm_paths(text)
        else:
            values = parse_pairs(text)
        return values, notes, manual
    if kind == "bun":
        return parse_bun(text), notes, manual
    if kind == "cargo":
        return parse_standalone("\n".join(re.findall(r"^[A-Za-z][^\s]*", text, re.M))), notes, manual
    if kind == "snap":
        return {line.split()[0] for line in text.splitlines() if line.strip() and not line.startswith("Name") and not line.startswith("#")}, notes, manual
    if kind == "gem":
        return {line.split()[0] for line in text.splitlines() if line.strip() and not line.startswith("#")}, notes, manual
    if kind == "conda-live":
        return parse_conda_live(text), notes, manual
    if kind in ("uv-tool", "uv-python", "conda"):
        normalizer = NORMALIZERS[kind]
        value = normalizer(text)
        if kind == "conda":
            names, env_notes = parse_env_names(text)
            return names, env_notes, manual
        return value, notes, manual
    if kind == "pairs":
        return set(parse_pairs(text).items()), notes, manual
    return parse_standalone(text), notes, manual


def run_command(argv: list[str], timeout: int = 60) -> tuple[str, str | None]:
    try:
        proc = subprocess.run(argv, text=True, capture_output=True, timeout=timeout, check=False)
    except FileNotFoundError:
        return "", f"command not found: {argv[0]}"
    except subprocess.TimeoutExpired:
        return "", f"timeout after {timeout}s: {' '.join(argv)}"
    output = proc.stdout
    if proc.returncode != 0:
        detail = (proc.stderr or "").strip().splitlines()
        return output, f"exit {proc.returncode}: {' '.join(argv)}" + (f" ({detail[-1]})" if detail else "")
    return output, None


def check_one(label: str, snapshot_path: Path, argv: list[str], mode: str, timeout: int = 60) -> tuple[Result, list[str]]:
    if not snapshot_path.is_file():
        return Result("manual", [], [], [], ["snapshot missing"]), [f"{label}: snapshot missing"]
    expected, expected_notes, expected_manual = normalize(mode, snapshot_path.read_text(errors="replace"))
    current, error = special_current(label, argv, timeout)
    if error:
        return Result("manual", [], [], [], [error]), [f"{label}: {error}"]
    if expected and not current.strip():
        return Result("manual", [], [], [], ["live command returned empty output; cannot verify"]), expected_notes
    actual, _, _ = normalize("conda-live" if mode == "conda" else mode, current)
    if mode == "conda":
        if expected_manual:
            return Result("manual", [], [], [], expected_manual), expected_notes
        expected = {Path(path).name for path in expected}
    if mode == "pip":
        missing = sorted(set(expected) - set(actual))
        extra = sorted(set(actual) - set(expected))
        mismatch = [f"{name}: {expected[name]} -> {actual[name]}" for name in sorted(set(expected) & set(actual)) if expected[name] != actual[name]]
        status = "fail" if missing or mismatch else ("extra" if extra else ("manual" if expected_manual else "match"))
        return Result(status, missing, extra, mismatch, expected_manual), expected_notes
    if mode == "go":
        # go.txt stores module/package names, while GOPATH/bin stores executable names.
        # Without a reliable mapping, compare neither; surface both for human review.
        manual = [f"snapshot packages: {sample(sorted(expected))}", f"installed binaries: {sample(sorted(actual))}"]
        return Result("manual", [], [], [], manual), expected_notes
    versioned = isinstance(expected, dict) and isinstance(actual, dict)
    if versioned:
        result = compare("versioned", expected, actual)
    else:
        result = compare("plain", set(expected), set(actual))
    result.manual = expected_manual
    return result, expected_notes


def sample(items: list[str], limit: int = 3) -> str:
    shown = "; ".join(items[:limit])
    return shown + (f"; ... (+{len(items) - limit})" if len(items) > limit else "")


def print_result(label: str, result: Result) -> None:
    parts = []
    if result.missing:
        parts.append(f"missing={sample(result.missing)}")
    if result.mismatch:
        parts.append(f"mismatch={sample(result.mismatch)}")
    if result.extra:
        parts.append(f"extra={sample(result.extra)}")
    if result.manual:
        parts.append(f"manual={sample(result.manual)}")
    detail = " | ".join(parts)
    print(f"[{result.status:6}] {label:16} {detail}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshots", type=Path, default=Path(__file__).resolve().parent.parent / "snapshots")
    parser.add_argument("--timeout", type=int, default=60)
    parser.add_argument("--only", action="append", default=[], help="label substring; repeatable")
    parser.add_argument("--list", action="store_true", help="list checks without running commands")
    args = parser.parse_args()
    selected = [check for check in CHECKS if not args.only or any(term.lower() in check[0].lower() for term in args.only)]
    if args.list:
        for label, path, _, _ in selected:
            print(f"{label}\t{path}")
        return 0
    counts = {"match": 0, "fail": 0, "extra": 0, "manual": 0}
    print("━━━ 内容级快照对账 ━━━")
    for label, path, argv, mode in selected:
        result, notes = check_one(label, args.snapshots / path, argv, mode, args.timeout)
        counts[result.status] += 1
        print_result(label, result)
        for note in notes[:5]:
            print(f"        note: {note}")
        if len(notes) > 5:
            print(f"        note: ... (+{len(notes) - 5} more normalization notes)")
    print("\n━━━ 汇总 ━━━")
    print(f"match={counts['match']} fail={counts['fail']} extra={counts['extra']} manual={counts['manual']}")
    print("extra/manual 不改变退出码；缺失或版本不一致返回 1。")
    return 1 if counts["fail"] else 0


if __name__ == "__main__":
    sys.exit(main())
