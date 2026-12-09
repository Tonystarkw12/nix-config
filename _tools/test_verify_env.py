#!/usr/bin/env python3
"""Offline regression tests for verify_env.py. Run with python3 -I _tools/test_verify_env.py."""
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

MODULE_PATH = Path(__file__).with_name("verify_env.py")
spec = importlib.util.spec_from_file_location("verify_env", MODULE_PATH)
verify = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = verify
spec.loader.exec_module(verify)


class NormalizeTests(unittest.TestCase):
    def test_plain_dedupes_and_ignores_comments(self):
        self.assertEqual(verify.normalize("plain", "b\na\nb\n#x\n")[0], {"a", "b"})

    def test_pip_versions_and_editable_manual(self):
        value, _, manual = verify.normalize("pip", "a==1.2\n-e /src/a\nb @ https://example/b.whl\n")
        self.assertEqual(value, {"a": "1.2"})
        self.assertEqual(len(manual), 2)

    def test_npm_paths_and_scopes(self):
        value = verify.normalize("npm", "/prefix/node_modules/@scope/pkg\n/prefix/node_modules/foo\n")[0]
        self.assertEqual(value, {"@scope/pkg": "path-only", "foo": "path-only"})

    def test_bun_scoped_versions(self):
        value = verify.normalize("bun", "├── @scope/pkg@1.2.3\n└── foo@2.0\n")[0]
        self.assertEqual(value, {"@scope/pkg": "1.2.3", "foo": "2.0"})

    def test_uv_tool_ignores_executable_rows(self):
        value = verify.normalize("uv-tool", "foo v1.0\n- foo\n")[0]
        self.assertEqual(value, {("foo", "v1.0")})

    def test_conda_paths_duplicates_and_warning(self):
        value, notes, _ = verify.normalize("conda", "base\n/a/envs/foo\nbase\n")
        self.assertEqual(value, {"base", "foo"})
        self.assertTrue(any("duplicate" in note for note in notes))
        self.assertEqual(verify.normalize("conda-live", "# conda environments:\nbase * /a\nfoo /b\nplain\n                         /mnt/d1/envs/bar\nError loading x\n")[0], {"base", "foo", "bar", "plain"})

    def test_uv_python_unique_keys(self):
        value = verify.normalize("uv-python", "cpython-3.12.3-linux-x86_64-gnu /a\ncpython-3.12.3-linux-x86_64-gnu /b\n")[0]
        self.assertEqual(value, {("cpython-3.12.3-linux-x86_64-gnu", "installed")})

    def test_cargo_extracts_only_names(self):
        self.assertEqual(verify.normalize("cargo", "foo v1.0\n    ~/.cargo/bin/foo\nbar v2\n")[0], {"foo", "bar"})


class CompareTests(unittest.TestCase):
    def test_version_mismatch(self):
        result = verify.compare("versioned", {"a": "1"}, {"a": "2"})
        self.assertTrue(result.failed)
        self.assertEqual(result.mismatch, ["a: 1 -> 2"])

    def test_extra_only_does_not_fail(self):
        result = verify.compare("plain", {"a"}, {"a", "b"})
        self.assertFalse(result.failed)
        self.assertEqual(result.status, "extra")

    def test_missing_fails(self):
        result = verify.compare("plain", {"a"}, set())
        self.assertTrue(result.failed)

    def test_check_one_uses_mock_command(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "pip-freeze.txt").write_text("a==1\n")
            with patch.object(verify, "run_command", return_value=("a==1\n", None)):
                result, _ = verify.check_one("pip", root / "pip-freeze.txt", ["pip", "freeze"], "pip")
            self.assertEqual(result.status, "match")

    def test_pip_uses_current_interpreter_module(self):
        pip_check = next(check for check in verify.CHECKS if check[0] == "pip")
        self.assertEqual(pip_check[2], [sys.executable, "-m", "pip", "freeze"])

    def test_pip_missing_is_not_editable_manual(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "pip-freeze.txt").write_text("a==1\n")
            with patch.object(verify, "run_command", return_value=("b==2\n", None)):
                result, _ = verify.check_one("pip", root / "pip-freeze.txt", ["pip", "freeze"], "pip")
            self.assertEqual(result.missing, ["a"])
            self.assertEqual(result.extra, ["b"])

    def test_pip_editable_is_manual_not_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "pip-freeze.txt").write_text("a==1\n-e /src/a\n")
            with patch.object(verify, "run_command", return_value=("a==1\n", None)):
                result, _ = verify.check_one("pip", root / "pip-freeze.txt", ["pip", "freeze"], "pip")
            self.assertEqual(result.status, "manual")
            self.assertFalse(result.failed)

    def test_conda_mixed_snapshot_is_manual(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "mamba-envs.txt").write_text("base\n/a/envs/foo\n")
            with patch.object(verify, "special_current", return_value=("base\nfoo\n", None)):
                result, _ = verify.check_one("mamba envs", root / "mamba-envs.txt", [], "conda")
            self.assertEqual(result.status, "manual")

    def test_check_one_go_is_manual(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "go.txt").write_text("example.com/tool\n")
            with patch.object(verify, "special_current", return_value=("tool\n", None)):
                result, _ = verify.check_one("go", root / "go.txt", [], "go")
            self.assertEqual(result.status, "manual")

    def test_empty_live_output_is_manual(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "pip-freeze.txt").write_text("a==1\n")
            with patch.object(verify, "run_command", return_value=("", None)):
                result, _ = verify.check_one("pip", root / "pip-freeze.txt", ["pip", "freeze"], "pip")
            self.assertEqual(result.status, "manual")
            self.assertFalse(result.failed)

    def test_empty_snapshot_does_not_pass(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "apt-manual.txt").write_text("")
            with patch.object(verify, "run_command", return_value=("curl\n", None)):
                result, _ = verify.check_one("apt", root / "apt-manual.txt", [], "plain")
            self.assertEqual(result.status, "extra")


if __name__ == "__main__":
    unittest.main(verbosity=2)
