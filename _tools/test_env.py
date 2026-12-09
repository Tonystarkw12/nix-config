#!/usr/bin/env python3
"""Offline tests for encrypted environment backup and restore helpers."""
import importlib.util
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

MODULE_PATH = Path(__file__).with_name("env_common.py")
spec = importlib.util.spec_from_file_location("env_common", MODULE_PATH)
env = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = env
spec.loader.exec_module(env)


class EnvTests(unittest.TestCase):
    def test_allowlist_rejects_invalid_and_duplicates(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "allowlist"
            path.write_text("GOOD_NAME\nBAD-NAME\n")
            with self.assertRaises(env.EnvError):
                env.read_allowlist(path)
            path.write_text("GOOD_NAME\nGOOD_NAME\n")
            with self.assertRaises(env.EnvError):
                env.read_allowlist(path)

    def test_static_parser_does_not_execute_expansions(self):
        self.assertEqual(env.parse_static_assignment("export A='hello world'"), ("A", "hello world"))
        self.assertIsNone(env.parse_static_assignment("A=$(touch /tmp/nope)"))
        self.assertIsNone(env.parse_static_assignment("A=$HOME/x"))

    def test_systemd_environment_parser(self):
        text = 'Environment="A=hello world" B=two\nEnvironment=C=three\n'
        self.assertEqual(env.parse_systemd_environment(text), {"A": "hello world", "B": "two", "C": "three"})

    def test_static_alias_resolution_without_shell_execution(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            script = root / ".zshrc"
            script.write_text("A=base\nB=\"$A\"\nC=$(touch should-not-exist)\nD={\n")
            values, unresolved = env.resolve_static_aliases([script], {})
            self.assertEqual(values["B"], "base")
            self.assertNotIn("C", values)
            self.assertFalse((root / "should-not-exist").exists())

    def test_collect_only_allowlist_and_report_missing(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            (home / ".env").write_text("A=one\nB=two\n")
            variables, missing, _ = env.collect_variables(["A", "C"], home=home, environ={}, include_systemd=False)
            self.assertEqual(variables["A"]["value"], "one")
            self.assertNotIn("B", variables)
            self.assertEqual(missing, ["C"])

    def test_shell_and_systemd_rendering(self):
        shell_variables = {"A": {"value": "a b\n$HOME\"", "source": "test"}}
        shell = env.render_shell(shell_variables)
        result = subprocess.run(["bash", "-n"], input=shell, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        systemd_variables = {"A": {"value": "a b $HOME\"\\tail", "source": "test"}}
        systemd = env.render_environment_d(systemd_variables)
        self.assertIn('A="a b $$HOME\\"\\\\tail"', systemd)
        percent = env.render_environment_d({"P": {"value": "50%", "source": "test"}})
        self.assertIn('P="50%"', percent)

    def test_systemd_rendering_rejects_unrepresentable_values(self):
        for value in ("", "line1\nline2", "line1\rline2", "nul\x00byte"):
            with self.assertRaises(env.EnvError):
                env.render_environment_d({"A": {"value": value, "source": "test"}})

    def test_restore_outputs_are_private_and_idempotent(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            variables = {"A": {"value": "one", "source": "test"}}
            shell, systemd = env.write_restore_outputs(variables, root)
            self.assertEqual(stat.S_IMODE(shell.stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE(systemd.stat().st_mode), 0o600)
            env.update_zshenv(root / ".zshenv", root / "backup")
            first = (root / ".zshenv").read_text()
            env.update_zshenv(root / ".zshenv", root / "backup")
            self.assertEqual(first, (root / ".zshenv").read_text())
            self.assertEqual(first.count(env.MANAGED_START), 1)

    def test_payload_rejects_duplicate_keys(self):
        with self.assertRaises(env.EnvError):
            env._reject_duplicate_keys([("A", 1), ("A", 2)])

    def test_payload_rejects_allowlist_drift(self):
        payload = {"schema_version": 1, "variables": {"A": {"value": "x", "source": "test"}}, "missing": []}
        with self.assertRaises(env.EnvError):
            env.validate_payload(payload, ["A", "B"])

    def test_install_to_home_is_private_and_idempotent(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            (home / ".zshenv").write_text("# existing shell config\n")
            variables = {"A": {"value": "one", "source": "test"}}
            shell, systemd, zshenv = env.install_to_home(variables, home)
            self.assertEqual(stat.S_IMODE(shell.stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE(systemd.stat().st_mode), 0o600)
            self.assertTrue((home / ".config/nix-config/zshenv.before-env").is_file())
            before = zshenv.read_text()
            env.install_to_home(variables, home)
            self.assertEqual(before, zshenv.read_text())

    def test_payload_rejects_variables_outside_allowlist(self):
        payload = {"schema_version": 1, "variables": {"A": {"value": "x", "source": "test"}}, "missing": []}
        with self.assertRaises(env.EnvError):
            env.validate_payload(payload, ["B"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
