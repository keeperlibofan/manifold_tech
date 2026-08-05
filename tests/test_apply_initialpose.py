#!/usr/bin/env python3
import importlib.util
import inspect
import math
import tempfile
import unittest
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "odin_ws_0.13.1" / "scripts" / "apply_initialpose.py"


class ApplyInitialPoseTest(unittest.TestCase):
    def load_module(self):
        self.assertTrue(SCRIPT.is_file(), str(SCRIPT))
        spec = importlib.util.spec_from_file_location("apply_initialpose", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_load_pose_normalizes_and_validates_map_frame(self):
        module = self.load_module()
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "pose.yaml"
            path.write_text(
                yaml.safe_dump(
                    {
                        "frame_id": "map",
                        "custom_init_pos": [1, 2, 0, 0, 0, 0.6, 0.8],
                    }
                ),
                encoding="utf-8",
            )
            pose = module.load_pose(path)
        self.assertEqual(pose[:3], [1.0, 2.0, 0.0])
        self.assertLess(abs(math.sqrt(sum(v * v for v in pose[3:])) - 1.0), 1e-9)

    def test_update_config_text_sets_local_relocalization_values(self):
        module = self.load_module()
        self.assertEqual(len(inspect.signature(module.update_config_text).parameters), 4)
        source = """register_keys:
  custom_map_mode: 0
  custom_init_pos: [0, 0, 0, 0, 0, 0, 1]
  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 180.0
  relocalization_map_abs_path: ""
  mapping_result_dest_dir: ""
"""
        pose = [1.0, 2.0, 0.0, 0.0, 0.0, 0.6, 0.8]
        updated = module.update_config_text(source, pose, "ht3rdfloor")
        keys = yaml.safe_load(updated)["register_keys"]
        self.assertEqual(keys["custom_map_mode"], 2)
        self.assertEqual(keys["custom_init_pos"], pose)
        self.assertEqual(float(keys["custom_init_pose_search_radius"]), 4.0)
        self.assertEqual(float(keys["custom_init_pose_max_rot_deg"]), 45.0)
        self.assertEqual(keys["relocalization_map_abs_path"], "/ws/maps/ht3rdfloor.bin")
        self.assertEqual(keys["mapping_result_dest_dir"], "/ws/maps")

    def test_update_config_supports_native_runtime_map_dir(self):
        module = self.load_module()
        source = """register_keys:
  custom_map_mode: 0
  custom_init_pos: [0, 0, 0, 0, 0, 0, 1]
  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 180.0
  relocalization_map_abs_path: ""
  mapping_result_dest_dir: ""
"""
        pose = [1.0, 2.0, 0.0, 0.0, 0.0, 0.6, 0.8]
        runtime_map_dir = Path("/home/unitree/odin_ws_0.13.1/maps")
        updated = module.update_config_text(
            source,
            pose,
            "ht3rdfloor",
            runtime_map_dir=runtime_map_dir,
        )
        keys = yaml.safe_load(updated)["register_keys"]
        self.assertEqual(
            keys["relocalization_map_abs_path"],
            "/home/unitree/odin_ws_0.13.1/maps/ht3rdfloor.bin",
        )
        self.assertEqual(
            keys["mapping_result_dest_dir"],
            "/home/unitree/odin_ws_0.13.1/maps",
        )

    def test_rejects_unsafe_map_name(self):
        module = self.load_module()
        self.assertTrue(hasattr(module, "validate_map_name"))
        with self.assertRaises(ValueError):
            module.validate_map_name("../bad-map")

    def test_update_config_rejects_relative_runtime_map_dir(self):
        module = self.load_module()
        source = """register_keys:
  custom_map_mode: 0
  custom_init_pos: [0, 0, 0, 0, 0, 0, 1]
  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 180.0
  relocalization_map_abs_path: ""
  mapping_result_dest_dir: ""
"""
        with self.assertRaises(ValueError):
            module.update_config_text(
                source,
                [1.0, 2.0, 0.0, 0.0, 0.0, 0.0, 1.0],
                "ht3rdfloor",
                runtime_map_dir=Path("relative/maps"),
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)
