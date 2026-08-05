#!/usr/bin/env python3
import math
import subprocess
import unittest
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[1]
WS = ROOT / "odin_ws_0.13.1"
DRIVER = WS / "src" / "odin_ros_driver"
MAP = WS / "maps" / "ht_zoulang.bin"
FIRMWARE_DIR = ROOT / "firmware" / "odin1" / "0.13.3"
EXPECTED_BASE_COMMIT = "93592682573597e6ccb27fdb898689e4dadab696"


class DirectHostDeploymentTest(unittest.TestCase):
    def test_required_layout_exists(self):
        required = [
            ROOT / "docker" / "odin1-noetic" / "Dockerfile",
            ROOT / "config" / "99-odin-usb.rules",
            DRIVER / "package.xml",
            WS / "scripts" / "common.sh",
            WS / "scripts" / "build_driver.sh",
            WS / "scripts" / "start_driver.sh",
            WS / "scripts" / "start_map_ui.sh",
            WS / "scripts" / "start_rviz.sh",
            WS / "scripts" / "start_live_rviz.sh",
            WS / "scripts" / "stop_all.sh",
            WS / "scripts" / "status.sh",
            WS / "scripts" / "apply_initialpose.py",
            DRIVER / "scripts" / "publish_odin_map.py",
            DRIVER / "scripts" / "capture_initialpose.py",
            DRIVER / "launch_ROS1" / "odin1_map_initialpose_ui.launch",
            DRIVER / "launch_ROS1" / "odin1_relocalization_headless.launch",
            DRIVER / "config" / "odin1_initialpose.rviz",
        ]
        for path in required:
            self.assertTrue(path.is_file(), str(path))

    def test_docker_image_includes_driver_usb_probe_dependency(self):
        dockerfile = ROOT / "docker" / "odin1-noetic" / "Dockerfile"
        self.assertTrue(dockerfile.is_file(), str(dockerfile))
        text = dockerfile.read_text(encoding="utf-8")
        self.assertRegex(text, r"(?m)^\s*usbutils\s*\\$")

    def test_host_udev_rule_is_narrowly_scoped_to_odin1(self):
        rule = ROOT / "config" / "99-odin-usb.rules"
        self.assertTrue(rule.is_file(), str(rule))
        text = rule.read_text(encoding="utf-8").strip()
        self.assertIn('ATTR{idVendor}=="2207"', text)
        self.assertIn('ATTR{idProduct}=="0019"', text)
        self.assertIn('MODE="0666"', text)
        self.assertIn('GROUP="plugdev"', text)

    def test_firmware_assets_are_present(self):
        required = [
            FIRMWARE_DIR / "odin1_firmware_update_0.13.3.tar.gz",
            FIRMWARE_DIR / "odin1_firmware_update_tool_0.4.9_amd64",
            FIRMWARE_DIR / "odin1_firmware_update_tool_0.5.0_amd64",
            FIRMWARE_DIR / "odin1固件升级工具使用说明.pdf",
            FIRMWARE_DIR / "SHA256SUMS",
        ]
        for path in required:
            self.assertTrue(path.is_file(), str(path))

    def test_map_is_native_odin_bin(self):
        self.assertTrue(MAP.is_file(), str(MAP))
        with MAP.open("rb") as stream:
            self.assertEqual(stream.read(8), b"MAPV0001")

    def test_driver_contains_pinned_0131_base(self):
        self.assertTrue((DRIVER / ".git").exists(), str(DRIVER))
        result = subprocess.run(
            [
                "git",
                "-C",
                str(DRIVER),
                "merge-base",
                "--is-ancestor",
                EXPECTED_BASE_COMMIT,
                "HEAD",
            ],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_ht3rdfloor_true_color_export_reuses_existing_pipeline(self):
        exporter = WS / "scripts" / "export_ht3rdfloor_colored_map.sh"
        self.assertTrue(exporter.is_file(), str(exporter))
        text = exporter.read_text(encoding="utf-8")
        self.assertIn("project/ht3floor-20260731-144411/c.bin", text)
        self.assertNotIn("MANIFOLD_ht3floor-20260731-144411.lx", text)
        self.assertIn("map_to_ply_amd64", text)
        self.assertIn("export_colored_rviz_map.py", text)
        self.assertIn('VOXEL_SIZE="${1:-0.020}"', text)
        self.assertIn("--crop-margin 0.5", text)
        self.assertIn('RVIZ_PCD_TMP="${RVIZ_PCD%.pcd}.tmp.pcd"', text)
        self.assertNotIn('RVIZ_PCD_TMP="$RVIZ_PCD.tmp"', text)
        self.assertIn("ht3rdfloor_colored_full.ply", text)
        self.assertIn("ht3rdfloor_colored_rviz.pcd", text)

        config_dir = DRIVER / "config"
        for name in (
            "ht3rdfloor_colored_initialpose.rviz",
            "ht3rdfloor_colored_live_localization.rviz",
        ):
            path = config_dir / name
            self.assertTrue(path.is_file(), str(path))
            config = path.read_text(encoding="utf-8")
            self.assertIn("Channel Name: rgb", config)
            self.assertIn("Color Transformer: RGB8", config)
            self.assertIn("Topic: /odin1/relocalization_map", config)
            self.assertIn("Fixed Frame: map", config)

    def test_direct_host_scripts_have_no_g1_runtime_dependency(self):
        scripts = [
            WS / "scripts" / "common.sh",
            WS / "scripts" / "build_driver.sh",
            WS / "scripts" / "start_driver.sh",
            WS / "scripts" / "start_map_ui.sh",
            WS / "scripts" / "start_rviz.sh",
            WS / "scripts" / "start_live_rviz.sh",
            WS / "scripts" / "stop_all.sh",
            WS / "scripts" / "status.sh",
            WS / "scripts" / "apply_initialpose.py",
        ]
        forbidden = ["unitree", "192.168.123.164", "/home/unitree"]
        for path in scripts:
            self.assertTrue(path.is_file(), str(path))
            text = path.read_text(encoding="utf-8")
            for value in forbidden:
                self.assertNotIn(value, text, str(path))

    def test_static_map_publisher_is_latched_without_periodic_republish(self):
        publisher = DRIVER / "scripts" / "publish_odin_map.py"
        self.assertTrue(publisher.is_file(), str(publisher))
        text = publisher.read_text(encoding="utf-8")
        self.assertIn("latch=True", text)
        self.assertIn("publisher.publish(message)", text)
        self.assertIn("rospy.spin()", text)
        self.assertNotIn("rospy.Rate(0.2)", text)

    def test_driver_uses_headless_launch(self):
        launch = DRIVER / "launch_ROS1" / "odin1_relocalization_headless.launch"
        self.assertTrue(launch.is_file(), str(launch))
        text = launch.read_text(encoding="utf-8")
        self.assertIn('type="host_sdk_sample"', text)
        self.assertNotIn('type="rviz"', text)
        start_script = (WS / "scripts" / "start_driver.sh").read_text(encoding="utf-8")
        self.assertIn("odin1_relocalization_headless.launch", start_script)

    def test_map_workflow_requires_an_explicit_safe_map_name(self):
        common = (WS / "scripts" / "common.sh").read_text(encoding="utf-8")
        map_ui = (WS / "scripts" / "start_map_ui.sh").read_text(encoding="utf-8")
        colored_map_ui = (WS / "scripts" / "start_colored_map_ui.sh").read_text(
            encoding="utf-8"
        )
        rviz = (WS / "scripts" / "start_rviz.sh").read_text(encoding="utf-8")
        live_rviz_path = WS / "scripts" / "start_live_rviz.sh"
        self.assertTrue(live_rviz_path.is_file(), str(live_rviz_path))
        live_rviz = live_rviz_path.read_text(encoding="utf-8")
        self.assertIn("validate_map_name", common)
        self.assertIn('MAP_NAME="${1:?', map_ui)
        self.assertIn('validate_map_name "$MAP_NAME"', map_ui)
        self.assertIn('start_colored_map_ui.sh" "$MAP_NAME"', map_ui)
        self.assertIn('${MAP_NAME}_colored_rviz.pcd', colored_map_ui)
        self.assertIn('${MAP_NAME}_initialpose.yaml', colored_map_ui)
        self.assertIn('MAP_NAME="${1:?', rviz)
        self.assertIn('validate_map_name "$MAP_NAME"', rviz)
        self.assertIn('DISPLAY_NAME="${BASE_MAP_NAME}_colored"', rviz)
        self.assertIn('--env "ODIN_MAP_NAME=$DISPLAY_NAME"', rviz)
        self.assertIn('${ODIN_MAP_NAME}_initialpose.rviz', rviz)
        self.assertIn('MAP_NAME="${1:?', live_rviz)
        self.assertIn('validate_map_name "$MAP_NAME"', live_rviz)
        self.assertIn('DISPLAY_NAME="${BASE_MAP_NAME}_colored"', live_rviz)
        self.assertIn('${ODIN_MAP_NAME}_live_localization.rviz', live_rviz)

    def test_relocalization_configuration_is_local(self):
        config = DRIVER / "config" / "control_command.yaml"
        self.assertTrue(config.is_file(), str(config))
        with config.open(encoding="utf-8") as stream:
            keys = yaml.safe_load(stream)["register_keys"]
        self.assertIn(int(keys["custom_map_mode"]), (0, 1, 2))
        map_path = str(keys.get("relocalization_map_abs_path", ""))
        if map_path:
            self.assertRegex(map_path, r"^/ws/maps/[A-Za-z0-9][A-Za-z0-9._-]*\.bin$")
            self.assertTrue((WS / "maps" / Path(map_path).name).is_file())
        init_pos = [float(value) for value in keys["custom_init_pos"]]
        self.assertEqual(len(init_pos), 7)
        self.assertTrue(all(math.isfinite(value) for value in init_pos))
        norm = math.sqrt(sum(value * value for value in init_pos[3:]))
        self.assertLess(abs(norm - 1.0), 1.0e-3)


if __name__ == "__main__":
    unittest.main(verbosity=2)
