#!/usr/bin/env python3
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCRIPT_DIR = ROOT / "odin_ws_0.13.1" / "scripts"


class Go2LocalizationDeploymentTest(unittest.TestCase):
    def test_runtime_controller_contract(self):
        path = SCRIPT_DIR / "go2_runtime.sh"
        self.assertTrue(path.is_file(), str(path))
        text = path.read_text(encoding="utf-8")
        self.assertIn('GO2_IP="${GO2_IP:-192.168.123.18}"', text)
        self.assertIn('WS="${ODIN_WS:-/home/unitree/odin_ws_0.13.1}"', text)
        for command in ("map-ui", "localize", "status", "stop"):
            self.assertIn(f"{command})", text)
        self.assertIn('MAP_NAME="${2:-ht3rdfloor}"', text)
        self.assertIn('${map_name}_colored_rviz.pcd', text)
        self.assertIn('${map_name}.bin', text)
        self.assertIn('pkill -TERM -x host_sdk_sample', text)
        self.assertIn('--runtime-map-dir "$WS/maps"', text)
        self.assertIn("relocalization success!", text)
        self.assertIn("tf_echo map odom", text)
        self.assertIn("DRIVER_START_TIMEOUT_SECONDS", text)
        self.assertIn("LOCALIZATION_TIMEOUT_SECONDS", text)
        self.assertNotIn("cmd_vel", text)

    def test_deployer_streams_required_assets_and_verifies_hashes(self):
        path = SCRIPT_DIR / "deploy_go2.sh"
        self.assertTrue(path.is_file(), str(path))
        text = path.read_text(encoding="utf-8")
        self.assertIn('GO2_HOST="${GO2_HOST:-192.168.123.18}"', text)
        self.assertIn('GO2_USER="${GO2_USER:-unitree}"', text)
        self.assertIn("tar", text)
        self.assertIn("ssh", text)
        self.assertIn("ht3rdfloor.bin", text)
        self.assertIn("ht3rdfloor_colored_rviz.pcd", text)
        self.assertIn("go2_runtime.sh", text)
        self.assertIn("apply_initialpose.py", text)
        self.assertIn("capture_initialpose.py", text)
        self.assertIn("publish_odin_map.py", text)
        self.assertIn("odin1_map_initialpose_ui.launch", text)
        self.assertIn("odin1_relocalization_headless.launch", text)
        self.assertIn("sha256sum -c", text)
        self.assertNotIn("config/control_command.yaml", text)

    def test_remote_rviz_launcher_uses_go2_ros_master(self):
        path = SCRIPT_DIR / "start_go2_rviz.sh"
        self.assertTrue(path.is_file(), str(path))
        text = path.read_text(encoding="utf-8")
        self.assertIn('GO2_IP="${GO2_IP:-192.168.123.18}"', text)
        self.assertIn('OPERATOR_IP="${OPERATOR_IP:-192.168.123.222}"', text)
        self.assertIn("http://$GO2_IP:11311", text)
        self.assertIn('--add-host "ubuntu:$GO2_IP"', text)
        self.assertIn("--network host", text)
        self.assertIn("odin1-go2-rviz", text)
        self.assertIn("_initialpose.rviz", text)
        self.assertIn("_live_localization.rviz", text)
        self.assertNotIn("/initialpose selection only", text)

    def test_operator_guide_documents_real_success_rules(self):
        path = ROOT / "docs" / "GO2_ODIN1_LOCALIZATION_GUIDE.md"
        self.assertTrue(path.is_file(), str(path))
        text = path.read_text(encoding="utf-8")
        self.assertIn("deploy_go2.sh", text)
        self.assertIn("map-ui ht3rdfloor", text)
        self.assertIn("localize ht3rdfloor", text)
        self.assertIn("start_go2_rviz.sh ht3rdfloor initial", text)
        self.assertIn("start_go2_rviz.sh ht3rdfloor live", text)
        self.assertIn("relocalization success!", text)
        self.assertIn("map", text)
        self.assertIn("odom", text)
        self.assertIn("1970", text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
