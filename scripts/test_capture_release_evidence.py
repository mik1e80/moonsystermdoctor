"""Synthetic tests for the release gate; no toolchain or network required."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import capture_release_evidence as release


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        self.tmp = TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.binary = root / "doctor.exe"
        self.evidence = root / "release-evidence.txt"
        self.tools = {name: root / name for name in ("git", "moon", "moonc", "readelf")}
        for name, file in self.tools.items():
            file.write_bytes(name.encode())
        for mock in (
            patch.object(release, "BINARY", self.binary),
            patch.object(release, "EVIDENCE", self.evidence),
            patch.object(release, "executable", side_effect=self.tools.__getitem__),
            patch.object(release.platform, "system", return_value="Linux"),
            patch.object(release.subprocess, "check_output", return_value=b""),
            patch.dict(os.environ, {"SOURCE_SHA": "abc"}),
        ):
            mock.start()
            self.addCleanup(mock.stop)

    def capture(self, args):
        command = [str(a) for a in args]
        if "rev-parse" in command:
            return "abc"
        if "-v" in command:
            return release.PIN + "test"
        if "version" in command:
            return "version report"
        if "--dry-run" in command:
            return "plan"
        if "--verbose" in command:
            self.binary.write_bytes(b"fake binary")
            return "actual build log"
        if "-d" in command:
            return "dependency report"
        self.fail(f"Unexpected command: {command}")

    def test_source_and_binary_digest_bound(self):
        with patch.object(release, "capture", side_effect=self.capture):
            release.main()
        text = self.evidence.read_text()
        self.assertIn("source=abc\n", text)
        self.assertIn("binary_sha256=" + release.sha256(self.binary), text)
        self.assertIn("[Dry-run plan (not execution)]\nplan", text)
        self.assertIn("[Actual verbose build log]\nactual build log", text)
        self.assertIn("dependency report", text)

    def test_reject_wrong_source_and_discard_stale_evidence(self):
        self.evidence.write_text("stale")
        with patch.dict(os.environ, {"SOURCE_SHA": "wrong"}):
            with patch.object(release, "capture", side_effect=self.capture):
                with self.assertRaisesRegex(RuntimeError, "Source SHA"):
                    release.main()
        self.assertFalse(self.evidence.exists())
        self.assertFalse(self.binary.exists())

    def test_reject_wrong_compiler(self):
        def wrong(args):
            return "wrong" if "-v" in args else self.capture(args)
        with patch.object(release, "capture", side_effect=wrong):
            with self.assertRaisesRegex(RuntimeError, "Pinned compiler"):
                release.main()
        self.assertFalse(self.binary.exists())

    def test_reject_stale_binary(self):
        self.binary.write_bytes(b"stale")
        with patch.object(release, "capture", side_effect=self.capture):
            with self.assertRaisesRegex(RuntimeError, "clean checkout"):
                release.main()
        self.assertFalse(self.evidence.exists())


if __name__ == "__main__":
    unittest.main()
