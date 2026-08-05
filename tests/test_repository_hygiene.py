#!/usr/bin/env python3
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class RepositoryHygieneTest(unittest.TestCase):
    def test_generated_and_large_artifacts_are_ignored(self):
        ignore_file = ROOT / ".gitignore"
        self.assertTrue(ignore_file.is_file(), str(ignore_file))
        patterns = {
            line.strip()
            for line in ignore_file.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.lstrip().startswith("#")
        }
        required = {
            "/.superpowers/",
            "/exported_map/",
            "/project/",
            "/firmware/",
            "/tmp/",
            "/logs/",
            "/RUN_LOG/",
            "/output/",
            "/odin_diagnostics/",
            "/odin_ws_0.13.1/build/",
            "/odin_ws_0.13.1/devel/",
            "/odin_ws_0.13.1/install/",
            "/odin_ws_0.13.1/log/",
            "/odin_ws_0.13.1/logs/",
            "/odin_ws_0.13.1/maps/",
            "/odin_ws_0.13.1/runtime/",
            "/odin_ws_0.13.1/diagnostics/",
            "/odin_ws_0.13.1/tools/",
            "/odin_ws_0.13.1/src/odin_ros_driver/",
            "*.bag",
            "*.bag.active",
            "*.bin",
            "*.ply",
            "*.pcd",
            "__pycache__/",
            "*.pyc",
        }
        self.assertEqual(required - patterns, set())


if __name__ == "__main__":
    unittest.main(verbosity=2)
