# Odin1 Driver 0.13.1 and Relocalization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deploy the official Odin ROS Driver 0.13.1 in an isolated ROS1 Noetic workspace on the Unitree G1, preserve the existing 0.10.5 workspace, migrate the existing relocalization operations, and start monitored relocalization against `big_meeting2.bin` using the confirmed coarse pose.

**Architecture:** Keep `/home/unitree/odin_ws` unchanged and create `/home/unitree/odin_ws_0.13.1`. Pin the new source checkout to official commit `93592682573597e6ccb27fdb898689e4dadab696`, migrate only launch/config/helper scripts, build with ROS1 Noetic, and run the new headless driver while referencing the existing map data by absolute path.

**Tech Stack:** Ubuntu 20.04, AArch64, ROS1 Noetic, catkin, C++17, Python 3, Bash, YAML, Unitree G1, Odin1 firmware 0.13.3.

---

## File Structure

Remote source and runtime paths:

```text
/home/unitree/odin_ws                          # existing workspace; never modified
/home/unitree/odin_ws_0.13.1                   # new ROS1 workspace
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver
/home/unitree/odin_ws_0.13.1/scripts           # migrated operational scripts
/home/unitree/odin_ws_0.13.1/tests             # deployment/config tests
/home/unitree/odin_ws_0.13.1/log/relocalization
/home/unitree/backups/odin_ws_0.10.5_<stamp>    # full old-workspace backup
```

Existing authoritative map data:

```text
/home/unitree/odin_ws/maps/big_meeting2.bin
/home/unitree/odin_ws/maps/big_meeting2.ply
/home/unitree/odin_ws/maps/rviz_initialpose.yaml
```

Files migrated into the official package:

```text
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/config/odin1_initialpose.rviz
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_relocalization_headless.launch
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/publish_odin_map.py
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py
```

Operational scripts migrated and path-adjusted:

```text
/home/unitree/odin_ws_0.13.1/scripts/run_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/start_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/check_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/odin_mode.py
```

Deployment test:

```text
/home/unitree/odin_ws_0.13.1/tests/test_relocalization_deployment.py
```

---

### Task 1: Capture Baseline and Create Verified Backup

**Files:**
- Create: `/home/unitree/backups/odin_ws_0.10.5_<stamp>/`
- Create: `/home/unitree/backups/odin_ws_0.10.5_<stamp>.manifest.txt`
- Preserve: `/home/unitree/odin_ws/`

- [ ] **Step 1: Confirm that no process is using Odin1**

Run:

```bash
ssh unitree@192.168.123.164 '
  test -z "$(pgrep -x host_sdk_sample || true)"
  test -z "$(pgrep -f "[o]din1_firmware_update_tool" || true)"
  lsusb -d 2207:0019
'
```

Expected: both process checks succeed and `lsusb` reports `2207:0019`.

- [ ] **Step 2: Record the old workspace baseline**

Run:

```bash
ssh unitree@192.168.123.164 '
  stamp=$(date +%Y%m%d_%H%M%S)
  manifest=/home/unitree/backups/odin_ws_0.10.5_${stamp}.manifest.txt
  mkdir -p /home/unitree/backups
  {
    date --iso-8601=seconds
    du -sh /home/unitree/odin_ws
    git -C /home/unitree/odin_ws/src/odin_ros_driver rev-parse HEAD
    git -C /home/unitree/odin_ws/src/odin_ros_driver status --short
    sha256sum /home/unitree/odin_ws/src/odin_ros_driver/config/control_command.yaml
    sha256sum /home/unitree/odin_ws/scripts/* 2>/dev/null || true
    sha256sum /home/unitree/odin_ws/maps/big_meeting2.bin
    sha256sum /home/unitree/odin_ws/maps/big_meeting2.ply
  } > "$manifest"
  printf "%s\n" "$stamp" > /home/unitree/backups/.odin_backup_stamp_0131
  printf "%s\n" "$stamp"
'
```

Expected: a timestamp is printed, the manifest is nonempty, and the same timestamp is stored in `/home/unitree/backups/.odin_backup_stamp_0131`.

- [ ] **Step 3: Copy the complete old workspace without modifying it**

Run with the timestamp from Step 2:

```bash
ssh unitree@192.168.123.164 '
  stamp=$(cat /home/unitree/backups/.odin_backup_stamp_0131)
  cp -a /home/unitree/odin_ws /home/unitree/backups/odin_ws_0.10.5_${stamp}
  test -d /home/unitree/backups/odin_ws_0.10.5_${stamp}/src/odin_ros_driver
  test -r /home/unitree/backups/odin_ws_0.10.5_${stamp}/maps/big_meeting2.bin
  du -sh /home/unitree/odin_ws /home/unitree/backups/odin_ws_0.10.5_${stamp}
'
```

Expected: both workspace sizes are approximately 1.5 GB and the backed-up map is readable.

- [ ] **Step 4: Verify the backup map and configuration hashes**

Run:

```bash
ssh unitree@192.168.123.164 '
  stamp=$(cat /home/unitree/backups/.odin_backup_stamp_0131)
  test "$(sha256sum /home/unitree/odin_ws/maps/big_meeting2.bin | cut -d" " -f1)" = \
       "$(sha256sum /home/unitree/backups/odin_ws_0.10.5_${stamp}/maps/big_meeting2.bin | cut -d" " -f1)"
  test "$(sha256sum /home/unitree/odin_ws/src/odin_ros_driver/config/control_command.yaml | cut -d" " -f1)" = \
       "$(sha256sum /home/unitree/backups/odin_ws_0.10.5_${stamp}/src/odin_ros_driver/config/control_command.yaml | cut -d" " -f1)"
  echo BACKUP_VERIFIED
'
```

Expected: `BACKUP_VERIFIED`.

---

### Task 2: Create the Isolated Official 0.13.1 Workspace

**Files:**
- Create: `/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/`

- [ ] **Step 1: Assert that the target workspace does not contain an active deployment**

Run:

```bash
ssh unitree@192.168.123.164 '
  if [ -e /home/unitree/odin_ws_0.13.1 ]; then
    test ! -e /home/unitree/odin_ws_0.13.1/devel/lib/odin_ros_driver/host_sdk_sample
  fi
'
```

Expected: exit status 0. If a previous built deployment exists, stop and inspect it rather than deleting it.

- [ ] **Step 2: Clone the official repository and pin the approved commit**

Run:

```bash
ssh unitree@192.168.123.164 '
  mkdir -p /home/unitree/odin_ws_0.13.1/src
  git clone https://github.com/manifoldsdk/odin_ros_driver.git \
    /home/unitree/odin_ws_0.13.1/src/odin_ros_driver
  git -C /home/unitree/odin_ws_0.13.1/src/odin_ros_driver checkout \
    93592682573597e6ccb27fdb898689e4dadab696
'
```

Expected: checkout succeeds in detached-HEAD state at the pinned commit.

- [ ] **Step 3: Verify source identity and version constants**

Run:

```bash
ssh unitree@192.168.123.164 '
  repo=/home/unitree/odin_ws_0.13.1/src/odin_ros_driver
  test "$(git -C "$repo" rev-parse HEAD)" = 93592682573597e6ccb27fdb898689e4dadab696
  grep -F "#define ros_driver_version \"0.13.1\"" "$repo/src/host_sdk_sample.cpp"
  grep -F "#define required_firmware_version_minor 13" "$repo/src/host_sdk_sample.cpp"
  file "$repo/lib/liblydHostApi_arm.a"
'
```

Expected: exact commit match, driver version 0.13.1, minimum firmware minor 13, and a valid archive library.

---

### Task 3: Add a Failing Deployment Test Before Migration

**Files:**
- Create: `/home/unitree/odin_ws_0.13.1/tests/test_relocalization_deployment.py`

- [ ] **Step 1: Create the test with exact configuration and path expectations**

Create this file:

```python
#!/usr/bin/env python3
import math
import subprocess
import unittest
from pathlib import Path

import yaml


DRIVER_WS = Path("/home/unitree/odin_ws_0.13.1")
PACKAGE = DRIVER_WS / "src" / "odin_ros_driver"
MAP_FILE = Path("/home/unitree/odin_ws/maps/big_meeting2.bin")
EXPECTED_POSE = [
    -0.8455345630645752,
    0.4112092852592468,
    0.0,
    0.0,
    0.0,
    0.006726063829537006,
    0.9999773797768433,
]


class RelocalizationDeploymentTest(unittest.TestCase):
    def load_keys(self):
        config = PACKAGE / "config" / "control_command.yaml"
        with config.open(encoding="utf-8") as stream:
            return yaml.safe_load(stream)["register_keys"]

    def test_map_header(self):
        self.assertTrue(MAP_FILE.is_file())
        with MAP_FILE.open("rb") as stream:
            self.assertEqual(stream.read(8), b"MAPV0001")

    def test_relocalization_configuration(self):
        keys = self.load_keys()
        self.assertEqual(keys["custom_map_mode"], 2)
        self.assertEqual(keys["relocalization_map_abs_path"], str(MAP_FILE))
        self.assertEqual(keys["custom_init_pos"], EXPECTED_POSE)
        self.assertEqual(float(keys["custom_init_pose_search_radius"]), 4.0)
        self.assertEqual(float(keys["custom_init_pose_max_rot_deg"]), 45.0)
        quaternion = [float(value) for value in keys["custom_init_pos"][3:]]
        self.assertLess(abs(math.sqrt(sum(v * v for v in quaternion)) - 1.0), 1e-3)

    def test_migrated_package_files_exist(self):
        expected = [
            PACKAGE / "config" / "odin1_initialpose.rviz",
            PACKAGE / "launch_ROS1" / "odin1_relocalization_headless.launch",
            PACKAGE / "launch_ROS1" / "odin1_map_initialpose_ui.launch",
            PACKAGE / "scripts" / "publish_odin_map.py",
            PACKAGE / "scripts" / "capture_initialpose.py",
        ]
        for path in expected:
            self.assertTrue(path.is_file(), str(path))

    def test_operational_scripts_target_new_workspace(self):
        expected = [
            DRIVER_WS / "scripts" / "run_odin_relocalization.sh",
            DRIVER_WS / "scripts" / "start_odin_relocalization.sh",
            DRIVER_WS / "scripts" / "stop_odin_relocalization.sh",
            DRIVER_WS / "scripts" / "check_odin_relocalization.sh",
            DRIVER_WS / "scripts" / "odin_mode.py",
        ]
        for path in expected:
            self.assertTrue(path.is_file(), str(path))
            text = path.read_text(encoding="utf-8")
            self.assertNotIn('WS_DIR="/home/unitree/odin_ws"', text)
        run_script = expected[0].read_text(encoding="utf-8")
        self.assertIn('WS_DIR="/home/unitree/odin_ws_0.13.1"', run_script)

    def test_official_source_is_pinned(self):
        result = subprocess.run(
            [
                "git",
                "-C",
                "/home/unitree/odin_ws_0.13.1/src/odin_ros_driver",
                "merge-base",
                "--is-ancestor",
                "93592682573597e6ccb27fdb898689e4dadab696",
                "HEAD",
            ],
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
```

- [ ] **Step 2: Run the test and verify that migration expectations fail**

Run:

```bash
ssh unitree@192.168.123.164 '
  cd /home/unitree/odin_ws_0.13.1
  python3 -m unittest -v tests/test_relocalization_deployment.py
'
```

Expected: failures for official default `custom_map_mode: 0`, missing migrated files, or both. The map-header and pinned-source tests should pass.

---

### Task 4: Migrate the Operational Files and Configure Relocalization

**Files:**
- Modify: `/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml`
- Create: the migrated package and operational files listed in the File Structure section

- [ ] **Step 1: Copy the known-good package customizations**

Run:

```bash
ssh unitree@192.168.123.164 '
  old=/home/unitree/odin_ws
  new=/home/unitree/odin_ws_0.13.1
  mkdir -p "$new/src/odin_ros_driver/scripts" "$new/scripts" "$new/log/relocalization"
  cp -a "$old/src/odin_ros_driver/config/odin1_initialpose.rviz" \
        "$new/src/odin_ros_driver/config/odin1_initialpose.rviz"
  cp -a "$old/src/odin_ros_driver/launch_ROS1/odin1_relocalization_headless.launch" \
        "$new/src/odin_ros_driver/launch_ROS1/odin1_relocalization_headless.launch"
  cp -a "$old/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch" \
        "$new/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch"
  cp -a "$old/src/odin_ros_driver/scripts/publish_odin_map.py" \
        "$new/src/odin_ros_driver/scripts/publish_odin_map.py"
  cp -a "$old/src/odin_ros_driver/scripts/capture_initialpose.py" \
        "$new/src/odin_ros_driver/scripts/capture_initialpose.py"
  cp -a "$old/scripts/run_odin_relocalization.sh" \
        "$old/scripts/start_odin_relocalization.sh" \
        "$old/scripts/stop_odin_relocalization.sh" \
        "$old/scripts/check_odin_relocalization.sh" \
        "$old/scripts/odin_mode.py" \
        "$new/scripts/"
'
```

Expected: all listed files exist in the new workspace.

- [ ] **Step 2: Apply the exact workspace-path changes to operational scripts**

Required replacements:

```diff
-WS_DIR="/home/unitree/odin_ws"
+WS_DIR="/home/unitree/odin_ws_0.13.1"
```

Apply to:

```text
run_odin_relocalization.sh
start_odin_relocalization.sh
check_odin_relocalization.sh
```

Use unique process-state files in `start_odin_relocalization.sh` and `stop_odin_relocalization.sh`:

```diff
-PID_FILE="/tmp/odin_relocalization_roslaunch.pid"
-LOG_PATH_FILE="/tmp/odin_relocalization_log_path"
+PID_FILE="/tmp/odin_relocalization_0131_roslaunch.pid"
+LOG_PATH_FILE="/tmp/odin_relocalization_0131_log_path"
```

Change `odin_mode.py` constants to:

```python
WS_DIR = Path("/home/unitree/odin_ws_0.13.1")
CONFIG_FILE = WS_DIR / "src" / "odin_ros_driver" / "config" / "control_command.yaml"
MAP_DIR = Path("/home/unitree/odin_ws/maps")
```

Expected: no operational script sources `/home/unitree/odin_ws/devel/setup.bash`.

- [ ] **Step 3: Configure the official YAML with the confirmed map and pose**

Apply this exact YAML change to the official configuration:

```diff
-  custom_map_mode: 0
-  custom_init_pos: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0]
-  custom_init_pose_search_radius: 4.0
-  custom_init_pose_max_rot_deg: 180.0
-  relocalization_map_abs_path: ""
+  custom_map_mode: 2
+  custom_init_pos: [-0.8455345630645752, 0.4112092852592468, 0.0, 0.0, 0.0, 0.006726063829537006, 0.9999773797768433]
+  custom_init_pose_search_radius: 4.0
+  custom_init_pose_max_rot_deg: 45.0
+  relocalization_map_abs_path: "/home/unitree/odin_ws/maps/big_meeting2.bin"
```

Also set:

```diff
-  mapping_result_dest_dir: ""
+  mapping_result_dest_dir: "/home/unitree/odin_ws/maps"
```

Keep `use_host_ros_time: 0` and `tf_extra_publish_rate: 0` for ROS1 Noetic.

- [ ] **Step 4: Set executable permissions only where required**

Run:

```bash
ssh unitree@192.168.123.164 '
  new=/home/unitree/odin_ws_0.13.1
  chmod 755 "$new"/scripts/*.sh "$new"/scripts/odin_mode.py
  chmod 755 "$new"/src/odin_ros_driver/scripts/*.py
  chmod 644 "$new"/src/odin_ros_driver/config/control_command.yaml
  chmod 644 "$new"/src/odin_ros_driver/launch_ROS1/*.launch
'
```

Expected: scripts are executable; YAML and launch files are not globally executable.

- [ ] **Step 5: Re-run the deployment test and verify that it passes**

Run:

```bash
ssh unitree@192.168.123.164 '
  cd /home/unitree/odin_ws_0.13.1
  python3 -m unittest -v tests/test_relocalization_deployment.py
'
```

Expected: all five test methods pass.

- [ ] **Step 6: Commit the migrated operational layer in the new source repository**

Run:

```bash
ssh unitree@192.168.123.164 '
  repo=/home/unitree/odin_ws_0.13.1/src/odin_ros_driver
  git -C "$repo" switch -c local/g1-relocalization-0.13.1
  git -C "$repo" add config/control_command.yaml config/odin1_initialpose.rviz \
    launch_ROS1/odin1_relocalization_headless.launch \
    launch_ROS1/odin1_map_initialpose_ui.launch \
    scripts/publish_odin_map.py scripts/capture_initialpose.py
  git -C "$repo" commit -m "feat: migrate G1 relocalization operations to driver 0.13.1"
'
```

Expected: one local commit on `local/g1-relocalization-0.13.1`. If Git identity is missing, set repository-local `user.name` and `user.email` before retrying; do not use global configuration.

---

### Task 5: Perform Static Validation Before Building

**Files:**
- Test: migrated Bash, Python, YAML, XML, and map files

- [ ] **Step 1: Validate shell syntax**

Run:

```bash
ssh unitree@192.168.123.164 '
  for script in /home/unitree/odin_ws_0.13.1/scripts/*.sh; do
    bash -n "$script"
  done
  echo SHELL_SYNTAX_OK
'
```

Expected: `SHELL_SYNTAX_OK` with no syntax errors.

- [ ] **Step 2: Validate Python syntax without starting ROS nodes**

Run:

```bash
ssh unitree@192.168.123.164 '
  python3 -m py_compile \
    /home/unitree/odin_ws_0.13.1/scripts/odin_mode.py \
    /home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/publish_odin_map.py \
    /home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py \
    /home/unitree/odin_ws_0.13.1/tests/test_relocalization_deployment.py
  echo PYTHON_SYNTAX_OK
'
```

Expected: `PYTHON_SYNTAX_OK`.

- [ ] **Step 3: Validate launch XML**

Run:

```bash
ssh unitree@192.168.123.164 '
  python3 - <<"PY"
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path("/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1")
for name in ["odin1_relocalization_headless.launch", "odin1_map_initialpose_ui.launch"]:
    ET.parse(root / name)
    print("XML_OK", name)
PY
'
```

Expected: two `XML_OK` lines.

- [ ] **Step 4: Validate map header, map size, USB speed, and pose norm**

Run:

```bash
ssh unitree@192.168.123.164 '
  map=/home/unitree/odin_ws/maps/big_meeting2.bin
  test "$(dd if="$map" bs=1 count=8 status=none)" = MAPV0001
  test "$(stat -c %s "$map")" -eq 324087130
  lsusb -d 2207:0019 -v 2>/dev/null | grep "bcdUSB.*3.20"
  cd /home/unitree/odin_ws_0.13.1
  python3 -m unittest -v tests/test_relocalization_deployment.py
'
```

Expected: USB 3.20 and all deployment tests pass.

---

### Task 6: Build the ROS1 Noetic Driver and Verify the Artifact

**Files:**
- Create: `/home/unitree/odin_ws_0.13.1/build/`
- Create: `/home/unitree/odin_ws_0.13.1/devel/`
- Create: `/home/unitree/odin_ws_0.13.1/build_0.13.1.log`

- [ ] **Step 1: Build with the approved ROS1 command**

Run:

```bash
ssh unitree@192.168.123.164 '
  set -o pipefail
  source /opt/ros/noetic/setup.bash
  cd /home/unitree/odin_ws_0.13.1
  catkin_make -DBUILD_SYSTEM=ROS1 -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -j4 \
    2>&1 | tee build_0.13.1.log
'
```

Expected: command exits 0 and ends with successful build targets including `host_sdk_sample`.

- [ ] **Step 2: Verify the executable architecture and dependencies**

Run:

```bash
ssh unitree@192.168.123.164 '
  exe=/home/unitree/odin_ws_0.13.1/devel/lib/odin_ros_driver/host_sdk_sample
  test -x "$exe"
  file "$exe" | grep -E "ARM aarch64|aarch64"
  test -z "$(ldd "$exe" | grep "not found" || true)"
  strings "$exe" | grep -F "0.13.1" | head -n 1
'
```

Expected: executable exists, is AArch64, all libraries resolve, and the driver version string is present.

- [ ] **Step 3: Verify ROS package discovery and launch parsing**

Run:

```bash
ssh unitree@192.168.123.164 '
  source /opt/ros/noetic/setup.bash
  source /home/unitree/odin_ws_0.13.1/devel/setup.bash
  test "$(rospack find odin_ros_driver)" = \
       /home/unitree/odin_ws_0.13.1/src/odin_ros_driver
  roslaunch --nodes odin_ros_driver odin1_relocalization_headless.launch \
    | grep -F /host_sdk_sample
'
```

Expected: `rospack` resolves the new workspace and the launch contains `/host_sdk_sample`.

---

### Task 7: Start the New Driver in Relocalization Mode

**Files:**
- Create: `/home/unitree/odin_ws_0.13.1/log/relocalization/relocalization_<stamp>.log`
- Create: `/tmp/odin_relocalization_0131_roslaunch.pid`
- Create: `/tmp/odin_relocalization_0131_log_path`

- [ ] **Step 1: Re-run device and process preflight immediately before startup**

Run:

```bash
ssh unitree@192.168.123.164 '
  test -z "$(pgrep -x host_sdk_sample || true)"
  test -z "$(pgrep -f "[o]din1_firmware_update_tool" || true)"
  lsusb -d 2207:0019
  cd /home/unitree/odin_ws_0.13.1
  python3 -m unittest -v tests/test_relocalization_deployment.py
'
```

Expected: no conflicting process, Odin USB is present, and all tests pass.

- [ ] **Step 2: Start headless relocalization**

Run:

```bash
ssh unitree@192.168.123.164 \
  '/home/unitree/odin_ws_0.13.1/scripts/start_odin_relocalization.sh'
```

Expected: output includes `Odin1 relocalization started`, a live PID, and a new-workspace log path.

- [ ] **Step 3: Verify startup identity and map upload in the log**

Run:

```bash
ssh unitree@192.168.123.164 '
  log=$(cat /tmp/odin_relocalization_0131_log_path)
  timeout 60s bash -c "until grep -q \"ros_driver_version:0.13.1\" \"$log\"; do sleep 2; done"
  grep -E "ros_driver_version|soc_version|Custom map mode|relocalization.*map|Relocalization.*map" "$log" | tail -n 80
'
```

Expected: driver 0.13.1, device SoC 0.13.3, custom map mode 2, and successful map upload. Absence of map upload success stops further success claims.

---

### Task 8: Verify Streams, TF, and Registration Result

**Files:**
- Read: new relocalization log
- Read: ROS graph and TF

- [ ] **Step 1: Verify node and topic availability**

Run:

```bash
ssh unitree@192.168.123.164 '
  export ROS_MASTER_URI=http://192.168.123.164:11311
  export ROS_IP=192.168.123.164
  source /opt/ros/noetic/setup.bash
  source /home/unitree/odin_ws_0.13.1/devel/setup.bash
  rosnode list
  rostopic list | grep "^/odin1/" | sort
'
```

Expected: `/host_sdk_sample` and Odin topics are present.

- [ ] **Step 2: Verify fresh odometry and point-cloud messages**

Run:

```bash
ssh unitree@192.168.123.164 '
  export ROS_MASTER_URI=http://192.168.123.164:11311
  export ROS_IP=192.168.123.164
  source /opt/ros/noetic/setup.bash
  source /home/unitree/odin_ws_0.13.1/devel/setup.bash
  timeout 10s rostopic echo -n 1 /odin1/odometry
  cloud_topic=$(rostopic list | grep -E "^/odin1/(cloud_slam|cloud_raw|pointcloud)" | head -n 1)
  test -n "$cloud_topic"
  timeout 10s rostopic echo -n 1 "$cloud_topic"
'
```

Expected: one current odometry message and one current point-cloud message.

- [ ] **Step 3: Observe authoritative relocalization signals for up to three minutes**

Poll every 10 seconds without restarting the driver:

```bash
ssh unitree@192.168.123.164 '
  export ROS_MASTER_URI=http://192.168.123.164:11311
  export ROS_IP=192.168.123.164
  source /opt/ros/noetic/setup.bash
  source /home/unitree/odin_ws_0.13.1/devel/setup.bash
  log=$(cat /tmp/odin_relocalization_0131_log_path)
  for attempt in $(seq 1 18); do
    if grep -qi "relocalization success" "$log"; then
      echo RELOCALIZATION_SUCCESS_FROM_LOG
      exit 0
    fi
    if timeout 3s rosrun tf tf_echo map odom >/tmp/odin_0131_map_odom.txt 2>&1; then
      if grep -q "Translation" /tmp/odin_0131_map_odom.txt; then
        echo RELOCALIZATION_SUCCESS_FROM_TF
        cat /tmp/odin_0131_map_odom.txt
        exit 0
      fi
    fi
    sleep 10
  done
  echo RELOCALIZATION_NOT_CONFIRMED
  exit 2
'
```

Expected success: `RELOCALIZATION_SUCCESS_FROM_LOG` or `RELOCALIZATION_SUCCESS_FROM_TF`.

Expected pending result: exit 2 with `RELOCALIZATION_NOT_CONFIRMED`; leave the valid driver process running and collect evidence rather than repeatedly restarting it.

- [ ] **Step 4: Capture final status evidence**

Run:

```bash
ssh unitree@192.168.123.164 '
  log=$(cat /tmp/odin_relocalization_0131_log_path)
  printf "PID="; cat /tmp/odin_relocalization_0131_roslaunch.pid
  printf "LOG=%s\n" "$log"
  pgrep -a -x host_sdk_sample || true
  grep -Ei "ros_driver_version|soc_version|map set|relocalization|error|fail" "$log" | tail -n 160
'
```

Expected: the exact PID, log path, version evidence, map result, and registration status are available for the user.

---

### Task 9: Handle a Non-Converged Registration Without Damaging the Deployment

**Files:**
- Use: `/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch`
- Preserve: current driver log and process

- [ ] **Step 1: If registration succeeds, do not launch the initial-pose UI**

Record the `map -> odom` transform and keep the new driver running.

- [ ] **Step 2: If registration is not confirmed, report the live state before any retry**

Report:

```text
driver version
firmware version
map upload result
odometry status
point-cloud status
driver PID
log path
absence of map -> odom
```

- [ ] **Step 3: Prepare the next retry path without applying it automatically**

The next retry is:

```text
start map publisher and RViz
capture a new /initialpose
validate the new seven-value pose
stop the current driver cleanly
update control_command.yaml
restart once with the new pose
```

Do not flash firmware, rebuild the map, or automatically broaden the search beyond the approved 4 m / 45 degree limits.

---

## Plan Self-Review

- Spec coverage: backup, pinned source, isolated workspace, limited migration, exact pose/map/search configuration, preflight, build, launch, streams, TF, success criteria, timeout behavior, and rollback are all mapped to tasks.
- Completeness scan: every command uses concrete paths or reads the backup timestamp from `/home/unitree/backups/.odin_backup_stamp_0131`; no manual value substitution is required.
- Type and revision consistency: `custom_init_pos` is always a seven-element float list; search radius and maximum rotation are floats; all workspace and map paths are absolute; the pinned official commit must remain an ancestor after the local migration commit.
- Scope: no firmware flashing, map rebuilding, robot motion, or live C++ `/initialpose` bridge is included.
- Execution mode: inline execution in the current session because subagent delegation is unavailable for this task.
