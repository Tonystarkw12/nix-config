#!/usr/bin/env python3
"""Back up the approved environment-variable allowlist into age ciphertext."""
from __future__ import annotations

import argparse
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from env_common import (
    DEFAULT_ALLOWLIST,
    DEFAULT_KEY,
    DEFAULT_RECIPIENT,
    DEFAULT_SNAPSHOT,
    EnvError,
    UnavailableError,
    build_payload,
    collect_variables,
    decrypt_payload,
    ensure_key,
    encrypt_payload,
    read_allowlist,
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--allowlist", type=Path, default=DEFAULT_ALLOWLIST)
    parser.add_argument("--snapshot", type=Path, default=DEFAULT_SNAPSHOT)
    parser.add_argument("--recipient", type=Path, default=DEFAULT_RECIPIENT)
    parser.add_argument("--key", type=Path, default=DEFAULT_KEY, help="private key path (outside the repository)")
    parser.add_argument("--age", help="path to the age executable")
    parser.add_argument("--allow-missing", action="store_true", help="record missing names instead of failing")
    parser.add_argument("--no-create-key", action="store_true", help="fail if the private key does not exist")
    parser.add_argument("--verify", action="store_true", help="decrypt and compare every value before writing")
    args = parser.parse_args()

    try:
        names = read_allowlist(args.allowlist)
        recipient = ensure_key(args.key, args.recipient, age_path=args.age, create=not args.no_create_key)
        variables, missing, notes = collect_variables(names)
        if missing and not args.allow_missing:
            raise EnvError(f"refusing incomplete snapshot; missing: {', '.join(missing)}")
        payload = build_payload(variables, missing)
        if args.verify:
            fd, temporary = tempfile.mkstemp(prefix=".verify-", suffix=".age")
            os.close(fd)
            temporary_path = Path(temporary)
            try:
                encrypt_payload(payload, recipient, temporary_path, age_path=args.age)
                restored = decrypt_payload(temporary_path, args.key, age_path=args.age)
                if restored["variables"] != payload["variables"]:
                    raise EnvError("age round-trip verification failed")
            finally:
                temporary_path.unlink(missing_ok=True)
        encrypt_payload(payload, recipient, args.snapshot, age_path=args.age)
        for note in notes:
            print(f"note: {note}")
        if missing:
            print(f"missing recorded: {', '.join(missing)}")
        print(f"encrypted {len(variables)} variables -> {args.snapshot}")
        print("plaintext was not written to disk")
        return 0
    except (EnvError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return exc.exit_code if isinstance(exc, EnvError) else 1


if __name__ == "__main__":
    sys.exit(main())
