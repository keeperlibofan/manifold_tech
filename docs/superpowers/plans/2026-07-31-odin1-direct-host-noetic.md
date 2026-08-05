# Odin1 Direct-Host ROS1 Noetic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Run the USB-connected Odin1 locally with ROS1 Noetic Driver 0.13.1, display `ht_zoulang` in host RViz, capture a user-drawn `/initialpose`, and start relocalization with persistent, documented local tooling.

**Architecture:** Ubuntu 24.04 remains ROS-free. A pinned Docker image supplies ROS1 Noetic and build dependencies; the official Driver 0.13.1 source, maps, configuration, runtime state, and logs remain under `/home/libofan/repository/manifoldtech/odin_ws_0.13.1`. The host exposes the Odin1 USB bus and X11 socket to Docker using host networking.

**Tech Stack:** Docker, ROS1 Noetic, catkin, Odin ROS Driver 0.13.1, Python 3, Bash, RViz, libusb, YAML, `sensor_msgs/PointCloud2`.

---

## File Structure

```text
/home/libofan/repository/manifoldtech/
├── docker/odin1-noetic/Dockerfile
├── odin_ws_0.13.1/
│   ├── src/odin_ros_driver/                 # official source plus local operational files
│   ├── maps/ht_zoulang.bin
│   ├── maps/ht_zoulang.ply
│   ├── maps/rviz_initialpose.yaml
│   ├── logs/
│   ├── runtime/
│   └── scripts/
│       ├── common.sh
│       ├── build_driver.sh
│       ├── start_map_ui.sh
│       ├── start_rviz.sh
│       ├── stop_all.sh
│       ├── status.sh
│       └── apply_initialpose.py
├── firmware/odin1/0.13.3/
├── tests/test_odin1_direct_host_deployment.py
└── docs/
    ├── ODIN1_GUIDES.md
    ├── ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md
    └── ODIN1_DIRECT_HOST_GUIDE.md
```

The current directory is not a Git repository. Git commit steps are intentionally omitted; source pinning is verified inside `odin_ws_0.13.1/src/odin_ros_driver`, which is its own clone.

---

### Task 1: Establish Failing Deployment Tests

**Files:**
- Create: `/home/libofan/repository/manifoldtech/tests/test_odin1_direct_host_deployment.py`

- [ ] **Step 1: Write tests for required local assets and topology isolation**

The test must assert:

```python
ROOT = Path("/home/libofan/repository/manifoldtech")
WS = ROOT / "odin_ws_0.13.1"
DRIVER = WS / "src/odin_ros_driver"
MAP = WS / "maps/ht_zoulang.bin"
EXPECTED_COMMIT = "93592682573597e6ccb27fdb898689e4dadab696"
```

It must verify the Dockerfile, scripts, driver checkout, `MAPV0001` header, local-only runtime paths, valid control YAML, initialpose quaternion normalization, and absence of G1 IPs/users in direct-host scripts.

- [ ] **Step 2: Run the test and verify RED**

Run:

```bash
python3 -m unittest -v tests/test_odin1_direct_host_deployment.py
```

Expected: failures for missing Dockerfile, local workspace, scripts, and driver source.

---

### Task 2: Prepare Firmware Assets and Official Driver Source

**Files:**
- Create directory: `/home/libofan/repository/manifoldtech/firmware/odin1/0.13.3`
- Create clone: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver`

- [ ] **Step 1: Extract the matching AMD64 tools, firmware archive, and PDF**

Use the single vendor archive:

```text
/home/libofan/Documents/xwechat_files/wxid_adm7xhxkrvag21_10ea/msg/file/2026-07/odin1_firmware_update_pack_0.13.3_20260722_release.zip
```

Extract only:

```text
odin1_firmware_update_0.13.3.tar.gz
odin1_firmware_update_tool_0.4.9_amd64
odin1_firmware_update_tool_0.5.0_amd64
odin1固件升级工具使用说明.pdf
```

Record SHA-256 values in `firmware/odin1/0.13.3/SHA256SUMS`.

- [ ] **Step 2: Clone and pin the official driver**

Run:

```bash
git clone https://github.com/manifoldsdk/odin_ros_driver.git \
  /home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver
git -C /home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver \
  checkout 93592682573597e6ccb27fdb898689e4dadab696
```

Expected: detached HEAD at the official `v0.13.1` commit.

- [ ] **Step 3: Copy and validate the runtime BIN map**

Copy:

```text
exported_map/ht_zoulang.bin
-> odin_ws_0.13.1/maps/ht_zoulang.bin
```

Require identical SHA-256 and header `MAPV0001`.

---

### Task 3: Build the Noetic Docker Image and Driver

**Files:**
- Create: `/home/libofan/repository/manifoldtech/docker/odin1-noetic/Dockerfile`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/build_driver.sh`

- [ ] **Step 1: Extend the failing test with Dockerfile requirements**

Require base image `osrf/ros:noetic-desktop-full` and packages for catkin, libusb, yaml-cpp, OpenCV, OpenSSL, Eigen, TF, RViz, and Python YAML.

- [ ] **Step 2: Verify the new assertion fails**

Run the deployment test and expect a missing Dockerfile failure.

- [ ] **Step 3: Create the minimal Dockerfile**

The Dockerfile installs the dependencies and sets:

```dockerfile
ENV ROS_DISTRO=noetic
ENV DISABLE_ROS1_EOL_WARNINGS=1
WORKDIR /ws
```

- [ ] **Step 4: Build the image**

Run:

```bash
docker build -t manifoldtech/odin1-noetic:0.13.1 \
  /home/libofan/repository/manifoldtech/docker/odin1-noetic
```

Expected: image build exits 0.

- [ ] **Step 5: Build the driver in the mounted workspace**

Run catkin inside the image with `/home/libofan/repository/manifoldtech/odin_ws_0.13.1` mounted at `/ws`:

```bash
source /opt/ros/noetic/setup.bash
cd /ws
catkin_make -DBUILD_SYSTEM=ROS1 -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

Expected executable:

```text
odin_ws_0.13.1/devel/lib/odin_ros_driver/host_sdk_sample
```

---

### Task 4: Add Direct-Host Operational Layer

**Files:**
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/common.sh`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/start_map_ui.sh`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/start_rviz.sh`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/stop_all.sh`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/status.sh`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/scripts/apply_initialpose.py`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/scripts/publish_odin_map.py`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py`
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch`

- [ ] **Step 1: Extend tests for local-only scripts**

Require scripts to reference `/ws`, `127.0.0.1`, and `odin1-direct-*` container names; reject `unitree`, `192.168.123.164`, and `/home/unitree`.

- [ ] **Step 2: Verify RED**

Run the deployment test and confirm failures are caused by missing scripts.

- [ ] **Step 3: Implement the minimal scripts**

`common.sh` defines:

```bash
ROOT=/home/libofan/repository/manifoldtech
WS=$ROOT/odin_ws_0.13.1
IMAGE=manifoldtech/odin1-noetic:0.13.1
ROS_MASTER_URI=http://127.0.0.1:11311
ROS_IP=127.0.0.1
```

Container commands use host networking, `/dev/bus/usb`, device cgroup rule `c 189:* rmw`, `/tmp/.X11-unix`, and the workspace mounted at `/ws`.

`capture_initialpose.py` validates `frame_id == map`, normalizes the quaternion, and atomically writes `/ws/maps/rviz_initialpose.yaml`.

`apply_initialpose.py` loads the capture file, validates seven finite values and the quaternion norm, and updates only these YAML keys:

```text
custom_map_mode
custom_init_pos
custom_init_pose_search_radius
custom_init_pose_max_rot_deg
relocalization_map_abs_path
mapping_result_dest_dir
```

- [ ] **Step 4: Rebuild and run static validation**

Run `catkin_make`, `bash -n`, `python3 -m py_compile`, XML parse, and deployment tests.

---

### Task 5: Obtain an RViz PLY Without Changing Map Coordinates

**Files:**
- Create: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/maps/ht_zoulang.ply`

- [ ] **Step 1: Prefer a previously generated known-good PLY**

Use the known map metadata as validation:

```text
vertex count: 1,174,618
SHA-256: 62d6d1608f6c54fb1b0698a6441b9702bfc5997da40fc37bceefd6ab4417c1f1
format: binary_little_endian XYZ
```

If the G1 copy is reachable, copy exactly:

```text
/home/unitree/odin_ws_0.13.1/maps/ht_zoulang.ply
```

If it is not reachable, obtain the official AMD64 `map_to_ply` converter and regenerate from the verified BIN. Do not translate, rotate, scale, or apply Global Shift.

- [ ] **Step 2: Validate the PLY**

Require binary little-endian, exactly float `x/y/z`, 1,174,618 vertices, and the expected SHA-256.

---

### Task 6: Verify the Direct Odin1 Firmware and Data Streams

**Files:**
- Modify: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml`
- Create logs under: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/logs`

- [ ] **Step 1: Configure odometry mode for safe identification**

Set:

```yaml
custom_map_mode: 0
relocalization_map_abs_path: ""
```

- [ ] **Step 2: Start the driver container with the USB device**

Expected: exactly one `host_sdk_sample` opens `2207:0019`.

- [ ] **Step 3: Parse firmware versions from fresh logs**

Require SOC, daemon, install, MCU, and kernel values. If SOC is `0.13.3`, stop and do not flash. If lower, stop all containers and follow the matching vendor updater path before continuing.

- [ ] **Step 4: Verify live topics**

Require current messages from image, compressed image, IMU, raw point cloud, SLAM point cloud, rendered point cloud, odometry, and TF.

- [ ] **Step 5: Stop the driver before initialpose capture**

No `host_sdk_sample` may remain when preparing a new `init_pos`.

---

### Task 7: Start the Map UI and RViz for User Input

**Files:**
- Use: `/home/libofan/repository/manifoldtech/tmp/rviz/ht_zoulang_initialpose.rviz`

- [ ] **Step 1: Start the map publisher and initialpose capture container**

Require ROS nodes:

```text
/odin_relocalization_map_publisher
/odin_initialpose_capture
```

Require topic:

```text
/odin1/relocalization_map
frame_id: map
width: 1174618
```

- [ ] **Step 2: Start host RViz**

Run RViz in the Noetic image with `DISPLAY=:1`, fixed frame `map`, the static map PointCloud2 display, and `2D Pose Estimate` available.

- [ ] **Step 3: Verify RViz subscribes**

`rostopic info /odin1/relocalization_map` must list the RViz subscriber. Keep the map and capture nodes running, then ask the user to draw the arrow.

---

### Task 8: Apply the User Pose and Start Relocalization

**Files:**
- Read: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/maps/rviz_initialpose.yaml`
- Modify: `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml`

- [ ] **Step 1: Validate the newly captured pose**

Require `frame_id: map`, seven finite values, normalized quaternion, and a fresh modification time.

- [ ] **Step 2: Apply the pose and map path**

Use:

```yaml
custom_map_mode: 2
custom_init_pose_search_radius: 4.0
custom_init_pose_max_rot_deg: 45.0
relocalization_map_abs_path: "/ws/maps/ht_zoulang.bin"
mapping_result_dest_dir: "/ws/maps"
```

- [ ] **Step 3: Stop map UI driver conflicts and start Odin1 relocalization**

The map publisher may remain; no second `host_sdk_sample` may exist.

- [ ] **Step 4: Verify success**

Require `Relocalization map set successfully`, then `relocalization success!` or a valid `map -> odom` TF. Switch RViz to `ht_zoulang_live_localization.rviz` after success.

---

### Task 9: Complete the Two-Topology Documentation

**Files:**
- Rename: `/home/libofan/repository/manifoldtech/docs/ODIN1_RELOCALIZATION_GUIDE.md` to `/home/libofan/repository/manifoldtech/docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md`
- Create: `/home/libofan/repository/manifoldtech/docs/ODIN1_GUIDES.md`
- Create: `/home/libofan/repository/manifoldtech/docs/ODIN1_DIRECT_HOST_GUIDE.md`

- [ ] **Step 1: Rename and correct the G1 guide**

Replace active G1 map paths with `/home/unitree/odin_ws_0.13.1/maps` and state that the physical Odin1 must be attached to G1 before running that topology.

- [ ] **Step 2: Write the direct-host guide from verified commands**

Only include commands that passed in Tasks 1-8. Record the device serial, USB speed, image name, source commit, firmware decision, topics, RViz workflow, and cleanup.

- [ ] **Step 3: Add the guide index**

Explain how to select the direct-host or via-G1 document and prohibit running both drivers against one physical Odin1.

- [ ] **Step 4: Validate documentation topology isolation**

Direct-host guide must not contain `unitree@192.168.123.164`. G1 guide must not claim the Odin1 is directly attached to the workstation.

---

## Final Verification

Run:

```bash
python3 -m unittest -v tests/test_odin1_direct_host_deployment.py
docker image inspect manifoldtech/odin1-noetic:0.13.1
lsusb -t
```

Then verify live ROS state and retain fresh logs. Do not claim localization success from map upload alone.
