#!/usr/bin/env python3
"""Decrypt the age environment snapshot and generate shell/systemd loaders."""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from env_common import (
    DEFAULT_ALLOWLIST,
    DEFAULT_KEY,
    DEFAULT_SNAPSHOT,
    EnvError,
    decrypt_payload,
    install_to_home,
    read_allowlist,
    render_environment_d,
    render_shell,
    validate_payload,
    write_restore_outputs,
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", type=Path, default=DEFAULT_SNAPSHOT)
    parser.add_argument("--allowlist", type=Path, default=DEFAULT_ALLOWLIST)
    parser.add_argument("--key", type=Path, default=DEFAULT_KEY)
    parser.add_argument("--age", help="path to the age executable")
    parser.add_argument("--output-dir", type=Path, help="write loaders under a test directory without touching HOME")
    parser.add_argument("--install", action="store_true", help="write protected loaders and the managed .zshenv block")
    parser.add_argument("--check", action="store_true", help="decrypt and validate without writing or printing values")
    parser.add_argument("--print-values", action="store_true", help="write decrypted values to stdout (unsafe; explicit opt-in)")
    args = parser.parse_args()
    if sum((bool(args.output_dir), bool(args.install), bool(args.check), bool(args.print_values))) != 1:
        parser.error("choose exactly one of --output-dir, --install, --check, or --print-values")

    try:
        allowlist = read_allowlist(args.allowlist)
        payload = decrypt_payload(args.snapshot, args.key, age_path=args.age)
        variables = validate_payload(payload, allowlist)
        missing = payload.get("missing", [])
        if missing:
            print(f"not present in snapshot: {', '.join(sorted(missing))}")
        if args.check:
            render_shell(variables)
            render_environment_d(variables)
            print(f"snapshot valid: {len(variables)} variables present, {len(missing)} missing; no values printed")
            return 0
        if args.print_values:
            for name in sorted(variables):
                print(f"{name}={variables[name]['value']}")
            return 0
        if args.output_dir:
            shell_path, systemd_path = write_restore_outputs(variables, args.output_dir)
            print(f"wrote protected shell loader: {shell_path}")
            print(f"wrote protected systemd loader: {systemd_path}")
        else:
            shell_path, systemd_path, zshenv = install_to_home(variables)
            print(f"installed shell loader: {shell_path}")
            print(f"installed systemd loader: {systemd_path}")
            print(f"managed shell block: {zshenv}")
            print("restart systemd user services that need the new environment")
        print(f"restored {len(variables)} variables; no values logged")
        return 0
    except (EnvError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return exc.exit_code if isinstance(exc, EnvError) else 1


if __name__ == "__main__":
    sys.exit(main())
