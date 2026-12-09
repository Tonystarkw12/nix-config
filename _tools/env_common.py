#!/usr/bin/env python3
"""Shared helpers for encrypted environment-variable snapshots.

Values stay in memory or inside age ciphertext. Logs and generated shell files
never include snapshot values unless explicitly writing the protected restore output.
"""
from __future__ import annotations

import json
import os
import re
import shlex
import shutil
import stat
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ALLOWLIST = ROOT / "secrets" / "environment.allowlist"
DEFAULT_SNAPSHOT = ROOT / "secrets" / "environment.json.age"
DEFAULT_RECIPIENT = ROOT / "secrets" / "age-recipient.txt"
DEFAULT_KEY = Path.home() / ".config" / "age" / "key.txt"
SCHEMA_VERSION = 1
NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
ASSIGN_RE = re.compile(r"^(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*)$")
MANAGED_START = "# >>> nix-config environment >>>"
MANAGED_END = "# <<< nix-config environment <<<"


class EnvError(Exception):
    exit_code = 1


class UnavailableError(EnvError):
    exit_code = 2


def read_allowlist(path: Path) -> list[str]:
    if not path.is_file():
        raise UnavailableError(f"allowlist not found: {path}")
    names = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if not NAME_RE.fullmatch(line):
            raise EnvError(f"invalid allowlist name at {path}:{number}")
        names.append(line)
    if not names:
        raise EnvError(f"allowlist is empty: {path}")
    if len(names) != len(set(names)):
        raise EnvError(f"allowlist contains duplicates: {path}")
    return names


def parse_static_assignment(line: str) -> tuple[str, str] | None:
    """Parse one literal or simple $VAR alias without executing the line."""
    stripped = line.strip()
    if not stripped or stripped.startswith("#"):
        return None
    match = ASSIGN_RE.match(stripped)
    if not match:
        return None
    name, raw_value = match.groups()
    raw_value = raw_value.strip()
    if not raw_value:
        return name, ""
    # Command substitution and shell operators are never evaluated.
    if "$(" in raw_value or "`" in raw_value:
        return None
    if "$" in raw_value:
        if not re.fullmatch(r"\$(?:\{)?[A-Za-z_][A-Za-z0-9_]*(?:\})?", raw_value):
            return None
    try:
        tokens = shlex.split(raw_value, comments=True, posix=True)
    except ValueError:
        return None
    if len(tokens) != 1:
        return None
    return name, tokens[0]


def resolve_static_aliases(files: list[Path], initial: dict[str, str]) -> tuple[dict[str, str], list[str]]:
    """Resolve direct aliases from a private values map; never run shell code."""
    values = {}
    pending = []
    expansions = []
    variable_ref = re.compile(r"\$(?:\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*))")
    for path in files:
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            match = ASSIGN_RE.match(stripped)
            if not match:
                continue
            name, raw_value = match.groups()
            raw_value = raw_value.strip()
            if "$(" in raw_value or "`" in raw_value:
                continue
            alias = re.fullmatch(r"\$(?:\{)?([A-Za-z_][A-Za-z0-9_]*)(?:\})?", raw_value.strip("\"'"))
            if alias:
                pending.append((name, alias.group(1)))
                continue
            parsed = parse_static_assignment(line)
            if parsed:
                values[parsed[0]] = parsed[1]
                continue
            if "$" in raw_value and not raw_value.startswith("'"):
                try:
                    tokens = shlex.split(raw_value, comments=True, posix=True)
                except ValueError:
                    continue
                if len(tokens) == 1:
                    expansions.append((name, tokens[0]))
    values.update(initial)
    unresolved = []
    for _ in range(len(pending) + 1):
        progress = False
        for name, reference in pending:
            if name in values:
                continue
            if reference in values:
                values[name] = values[reference]
                progress = True
        if not progress:
            break
    for _ in range(len(expansions) + 1):
        progress = False
        for name, template in expansions:
            if name in values:
                continue
            refs = [match.group(1) or match.group(2) for match in variable_ref.finditer(template)]
            if not refs or any(reference not in values for reference in refs):
                continue
            expanded = variable_ref.sub(lambda match: values[match.group(1) or match.group(2)], template)
            if "$" in expanded:
                continue
            values[name] = expanded
            progress = True
        if not progress:
            break
    for name, _ in pending:
        if name not in values:
            unresolved.append(name)
    for name, _ in expansions:
        if name not in values:
            unresolved.append(name)
    if unresolved:
        for name in unresolved:
            values.pop(name, None)
    return values, sorted(set(unresolved))


def parse_environment_file(path: Path) -> dict[str, str]:
    values = {}
    if not path.is_file():
        return values
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parsed = parse_static_assignment(line)
        if parsed:
            name, value = parsed
            values[name] = value
    return values


def parse_systemd_environment(text: str) -> dict[str, str]:
    values = {}
    for line in text.replace("\\\n", " ").splitlines():
        match = re.match(r"\s*Environment=(.*)$", line)
        if not match:
            continue
        try:
            tokens = shlex.split(match.group(1), comments=True, posix=True)
        except ValueError:
            continue
        for token in tokens:
            if "=" not in token:
                continue
            name, value = token.split("=", 1)
            if NAME_RE.fullmatch(name):
                values[name] = value
    return values


def _run(argv: list[str], *, input_data: bytes | None = None, timeout: int = 120) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(argv, input=input_data, capture_output=True, timeout=timeout, check=False)
    except FileNotFoundError as exc:
        raise UnavailableError(f"command not found: {argv[0]}") from exc
    except subprocess.TimeoutExpired as exc:
        raise UnavailableError(f"command timed out: {argv[0]}") from exc


def _tool_command(tool: str, age_path: str | None) -> list[str]:
    if age_path:
        candidate = Path(age_path)
        if tool == "age-keygen":
            candidate = candidate.with_name("age-keygen")
        if not candidate.is_file():
            raise UnavailableError(f"age executable not found: {candidate}")
        return [str(candidate)]
    found = shutil.which(tool)
    if found:
        return [found]
    nix = shutil.which("nix")
    if nix:
        return [nix, "shell", "nixpkgs#age", "--command", tool]
    raise UnavailableError(f"{tool} not found; install age or provide --age")


def run_age(tool: str, args: list[str], *, age_path: str | None = None, input_data: bytes | None = None) -> bytes:
    if tool not in {"age", "age-keygen"}:
        raise EnvError(f"unsupported age tool: {tool}")
    proc = _run(_tool_command(tool, age_path) + args, input_data=input_data)
    if proc.returncode != 0:
        raise EnvError(f"{tool} failed with exit code {proc.returncode}")
    return proc.stdout


def ensure_key(key_path: Path, recipient_path: Path, *, age_path: str | None = None, create: bool = True) -> str:
    key_path = key_path.expanduser()
    recipient_path = recipient_path.expanduser()
    if not key_path.is_file():
        if recipient_path.exists():
            raise UnavailableError("age recipient exists but private key is missing; restore the private key first")
        if not create:
            raise UnavailableError(f"age private key not found: {key_path}")
        key_path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        os.chmod(key_path.parent, 0o700)
        run_age("age-keygen", ["-o", str(key_path)], age_path=age_path)
    if not key_path.is_file():
        raise EnvError("age-keygen did not create a private key")
    os.chmod(key_path, 0o600)
    public_key = run_age("age-keygen", ["-y", str(key_path)], age_path=age_path).decode().strip()
    if not re.fullmatch(r"age1[0-9a-z]+", public_key):
        raise EnvError("age-keygen returned an invalid public key")
    if recipient_path.exists():
        existing = recipient_path.read_text(encoding="utf-8").strip()
        if existing != public_key:
            raise EnvError("stored age recipient does not match the private key")
    else:
        recipient_path.parent.mkdir(parents=True, exist_ok=True)
        write_atomic(recipient_path, (public_key + "\n").encode(), 0o644)
    return public_key


def collect_variables(
    allowlist: list[str],
    *,
    home: Path | None = None,
    environ: dict[str, str] | None = None,
    include_systemd: bool = True,
) -> tuple[dict[str, dict[str, str]], list[str], list[str]]:
    home = home or Path.home()
    environ = os.environ if environ is None else environ
    allowed = set(allowlist)
    variables: dict[str, dict[str, str]] = {}
    notes: list[str] = []

    def add(name: str, value: str, source: str) -> None:
        if name in allowed and name not in variables:
            variables[name] = {"value": value, "source": source}

    for name in allowlist:
        if name in environ:
            add(name, environ[name], "process")

    static_files = [
        home / ".env",
        home / ".zshenv",
        home / ".zshrc",
        home / ".profile",
        home / ".bashrc",
        home / ".bash_profile",
    ]
    static_values, unresolved_aliases = resolve_static_aliases(static_files, dict(environ))
    for name in allowlist:
        if name in static_values:
            add(name, static_values[name], "static-file")

    environment_dir = home / ".config" / "environment.d"
    if environment_dir.is_dir():
        environment_files = sorted(environment_dir.glob("*.conf"))
        static_files.extend(environment_files)
        for path in environment_files:
            for name, value in parse_environment_file(path).items():
                # environment.d may reference earlier variables; systemctl's
                # resolved environment is preferred over storing a raw $VAR.
                if "$" in value:
                    continue
                add(name, value, str(path.relative_to(home)) if path.is_relative_to(home) else str(path))

    if include_systemd and shutil.which("systemctl"):
        proc = _run(["systemctl", "--user", "show-environment"], timeout=20)
        if proc.returncode == 0:
            for line in proc.stdout.decode(errors="replace").splitlines():
                name, separator, value = line.partition("=")
                if separator:
                    add(name, value, "systemd-user")
        else:
            notes.append("systemd user environment unavailable")

    unit_dir = home / ".config" / "systemd" / "user"
    if unit_dir.is_dir():
        for path in sorted(unit_dir.glob("*.service")):
            for name, value in parse_systemd_environment(path.read_text(encoding="utf-8", errors="replace")).items():
                add(name, value, f"systemd-unit:{path.name}")

    missing = sorted(allowed - set(variables))
    return variables, missing, notes


def build_payload(variables: dict[str, dict[str, str]], missing: list[str]) -> dict:
    return {
        "schema_version": SCHEMA_VERSION,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "variables": {name: variables[name] for name in sorted(variables)},
        "missing": sorted(missing),
    }


def encrypt_payload(payload: dict, recipient: str, output: Path, *, age_path: str | None = None) -> None:
    if not re.fullmatch(r"age1[0-9a-z]+", recipient):
        raise EnvError("invalid age recipient")
    output.parent.mkdir(parents=True, exist_ok=True)
    plaintext = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")
    fd, temporary = tempfile.mkstemp(prefix=f".{output.name}.", dir=output.parent)
    os.close(fd)
    temporary_path = Path(temporary)
    try:
        run_age("age", ["-r", recipient, "-o", str(temporary_path)], age_path=age_path, input_data=plaintext)
        if not temporary_path.is_file() or temporary_path.stat().st_size == 0:
            raise EnvError("age produced an empty snapshot")
        os.chmod(temporary_path, 0o600)
        os.replace(temporary_path, output)
    finally:
        temporary_path.unlink(missing_ok=True)


def _reject_duplicate_keys(pairs: list[tuple[str, object]]) -> dict:
    result = {}
    for key, value in pairs:
        if key in result:
            raise EnvError("snapshot JSON contains duplicate keys")
        result[key] = value
    return result


def decrypt_payload(snapshot: Path, key_path: Path, *, age_path: str | None = None) -> dict:
    if not snapshot.is_file():
        raise UnavailableError(f"encrypted snapshot not found: {snapshot}")
    if not key_path.is_file():
        raise UnavailableError(f"age private key not found: {key_path}")
    raw = run_age("age", ["-d", "-i", str(key_path), str(snapshot)], age_path=age_path)
    try:
        payload = json.loads(raw.decode("utf-8"), object_pairs_hook=_reject_duplicate_keys)
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise EnvError("decrypted snapshot is not valid JSON") from exc
    validate_payload(payload)
    return payload


def validate_payload(payload: object, allowlist: list[str] | None = None) -> dict[str, dict[str, str]]:
    if not isinstance(payload, dict) or payload.get("schema_version") != SCHEMA_VERSION:
        raise EnvError("unsupported snapshot schema")
    variables = payload.get("variables")
    missing = payload.get("missing", [])
    if not isinstance(variables, dict) or not isinstance(missing, list):
        raise EnvError("snapshot variables/missing have invalid types")
    allowed = set(allowlist or [])
    for name, record in variables.items():
        if not isinstance(name, str) or not NAME_RE.fullmatch(name):
            raise EnvError("snapshot contains an invalid variable name")
        if allowed and name not in allowed:
            raise EnvError(f"snapshot variable is not in the allowlist: {name}")
        if not isinstance(record, dict) or not isinstance(record.get("value"), str) or not isinstance(record.get("source"), str):
            raise EnvError(f"snapshot record is invalid: {name}")
        if "\x00" in record["value"]:
            raise EnvError(f"snapshot value contains NUL: {name}")
    if any(not isinstance(name, str) or not NAME_RE.fullmatch(name) for name in missing):
        raise EnvError("snapshot missing list contains an invalid name")
    if len(missing) != len(set(missing)):
        raise EnvError("snapshot missing list contains duplicates")
    if set(variables) & set(missing):
        raise EnvError("snapshot variable is both present and missing")
    if allowed and any(name not in allowed for name in missing):
        raise EnvError("snapshot missing list contains a name outside the allowlist")
    if allowed:
        covered = set(variables) | set(missing)
        if covered != allowed:
            drift = sorted(allowed - covered)
            extra = sorted(covered - allowed)
            detail = []
            if drift:
                detail.append(f"missing from snapshot: {', '.join(drift)}")
            if extra:
                detail.append(f"unexpected in snapshot: {', '.join(extra)}")
            raise EnvError("allowlist/snapshot drift: " + "; ".join(detail))
    return variables


def render_shell(variables: dict[str, dict[str, str]]) -> str:
    lines = [
        "# Generated by nix-config. Do not edit; values are restored from age ciphertext.",
        "# Source this file from a shell that should receive the migrated environment.",
    ]
    for name in sorted(variables):
        lines.append(f"export {name}={shlex.quote(variables[name]['value'])}")
    return "\n".join(lines) + "\n"


def _systemd_quote(value: str) -> str:
    if "\x00" in value:
        raise EnvError("environment values cannot contain NUL bytes")
    if value == "":
        raise EnvError("environment.d cannot represent an empty value")
    # environment.d expands $VAR; $$ passes a literal dollar sign. Percent
    # specifiers are a unit-file feature and are not expanded in environment.d.
    escaped = value.replace("$", "$$")
    if any(char in value for char in "\n\r"):
        raise EnvError("environment.d values cannot contain newline characters")
    escaped = escaped.replace("\\", "\\\\").replace('"', '\\"')
    escaped = escaped.replace("\t", "\\t")
    return f'"{escaped}"'


def render_environment_d(variables: dict[str, dict[str, str]]) -> str:
    lines = [
        "# Generated by nix-config. Do not edit; values are restored from age ciphertext.",
        "# Loaded by the systemd user manager from ~/.config/environment.d/.",
    ]
    for name in sorted(variables):
        lines.append(f"{name}={_systemd_quote(variables[name]['value'])}")
    return "\n".join(lines) + "\n"


def write_atomic(path: Path, data: bytes, mode: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def write_restore_outputs(variables: dict[str, dict[str, str]], output_dir: Path) -> tuple[Path, Path]:
    shell_path = output_dir / "environment.env"
    systemd_path = output_dir / "environment.d" / "90-nix-config.conf"
    write_atomic(shell_path, render_shell(variables).encode(), 0o600)
    write_atomic(systemd_path, render_environment_d(variables).encode(), 0o600)
    return shell_path, systemd_path


def update_zshenv(path: Path, backup_path: Path) -> None:
    existing = path.read_text(encoding="utf-8") if path.is_file() else ""
    start_count = existing.count(MANAGED_START)
    end_count = existing.count(MANAGED_END)
    if start_count != end_count or start_count > 1:
        raise EnvError("managed environment markers in .zshenv are unbalanced")
    block = "\n".join([
        MANAGED_START,
        "# Managed by nix-config; do not edit this block.",
        'if [ -f "$HOME/.config/nix-config/environment.env" ]; then',
        '  . "$HOME/.config/nix-config/environment.env"',
        "fi",
        MANAGED_END,
    ])
    if start_count:
        start = existing.index(MANAGED_START)
        end = existing.index(MANAGED_END) + len(MANAGED_END)
        updated = existing[:start] + block + existing[end:]
    else:
        if existing and not backup_path.exists():
            backup_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, backup_path)
            os.chmod(backup_path, 0o600)
        separator = "" if not existing or existing.endswith("\n") else "\n"
        updated = existing + separator + block + "\n"
    mode = stat.S_IMODE(path.stat().st_mode) if path.is_file() else 0o600
    write_atomic(path, updated.encode("utf-8"), mode)


def install_to_home(variables: dict[str, dict[str, str]], home: Path | None = None) -> tuple[Path, Path, Path]:
    home = home or Path.home()
    config_dir = home / ".config" / "nix-config"
    shell_path = config_dir / "environment.env"
    write_atomic(shell_path, render_shell(variables).encode(), 0o600)
    environment_d = home / ".config" / "environment.d" / "90-nix-config.conf"
    write_atomic(environment_d, render_environment_d(variables).encode(), 0o600)
    zshenv = home / ".zshenv"
    update_zshenv(zshenv, config_dir / "zshenv.before-env")
    return shell_path, environment_d, zshenv
