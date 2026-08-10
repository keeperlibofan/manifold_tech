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

    def test_public_readme_contract(self):
        readme = ROOT / "README.md"
        self.assertTrue(readme.is_file(), str(readme))
        text = readme.read_text(encoding="utf-8")

        required_text = {
            "Manifold Tech — Odin1 Mapping and Relocalization Workflows",
            "## 中文项目概览",
            "## 核心能力",
            "## 支持的运行拓扑",
            "## 快速开始与文档入口",
            "## 仓库结构",
            "## 外部依赖与未提交的大文件",
            "## 验证",
            "## 安全边界",
            "## License",
            "python3 -m unittest discover -s tests -v",
            "No open-source license has been selected yet.",
        }
        for item in required_text:
            self.assertIn(item, text)

        linked_guides = {
            "docs/ODIN1_GUIDES.md",
            "docs/ODIN1_DIRECT_HOST_GUIDE.md",
            "docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md",
            "docs/GO2_ODIN1_LOCALIZATION_GUIDE.md",
            "docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md",
            "docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md",
        }
        for relative_path in linked_guides:
            self.assertIn(f"]({relative_path})", text)
            self.assertTrue((ROOT / relative_path).is_file(), relative_path)

        prohibited_text = {
            "/home/libofan/",
            "Licensed under the MIT License",
            "Apache License 2.0",
        }
        for item in prohibited_text:
            self.assertNotIn(item, text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
