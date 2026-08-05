# Odin1 ROS Driver 0.13.1 Upgrade and Relocalization Design

## Status

- Design date: 2026-07-29
- Selected approach: isolated ROS1 workspace (方案一)
- Target host: Unitree G1 PC2, `unitree@192.168.123.164`
- Host architecture: AArch64
- Host ROS distribution: ROS1 Noetic
- Odin1 firmware: 0.13.3
- Official driver target: 0.13.1, upstream commit `93592682573597e6ccb27fdb898689e4dadab696`

## Objective

Deploy the official Odin ROS Driver 0.13.1 into a new, isolated ROS1 workspace on the G1, preserve the existing customized 0.10.5 workspace unchanged, migrate only the operational relocalization customizations, build and validate the new driver, and start relocalization against `big_meeting2.bin` using the existing coarse initial pose.

## Current State

The existing workspace is:

```text
/home/unitree/odin_ws
```

It contains:

- Odin ROS Driver 0.10.5;
- ROS1 Noetic build products;
- maps, including `big_meeting2.bin` and `big_meeting2.ply`;
- custom ROS1 launch files;
- map publication and `/initialpose` capture nodes;
- scripts for starting, stopping, checking, mapping, and relocalization;
- historical configurations and logs.

Inspection shows that most tracked-file changes are executable-bit changes. The meaningful customizations are concentrated in:

```text
config/control_command.yaml
config/odin1_initialpose.rviz
launch_ROS1/odin1_relocalization_headless.launch
launch_ROS1/odin1_map_initialpose_ui.launch
scripts/publish_odin_map.py
scripts/capture_initialpose.py
/home/unitree/odin_ws/scripts/*.sh
/home/unitree/odin_ws/scripts/odin_mode.py
```

The core C++ driver does not contain required project-specific modifications and will not be manually merged.

## Selected Architecture

Create a separate workspace:

```text
/home/unitree/odin_ws_0.13.1
```

The workspace will contain a clean checkout of the official driver at the pinned commit. The existing `/home/unitree/odin_ws` remains untouched and serves as the rollback reference and source of maps and custom operational files.

The new workspace owns:

- official 0.13.1 source;
- migrated launch and helper scripts;
- new ROS1 build and devel products;
- new relocalization runtime logs.

The existing workspace continues to own the map data:

```text
/home/unitree/odin_ws/maps/big_meeting2.bin
/home/unitree/odin_ws/maps/big_meeting2.ply
/home/unitree/odin_ws/maps/rviz_initialpose.yaml
```

The new driver configuration uses absolute paths to those existing data files. No map coordinate conversion, translation, rotation, scaling, or Global Shift is applied.

## Backup and Rollback Design

Before creating the new workspace:

1. Confirm that no `host_sdk_sample` or Odin firmware update process is running.
2. Record the existing workspace size, source commit, Git status, configuration SHA-256 values, script SHA-256 values, and map SHA-256 values.
3. Create a timestamped full filesystem backup of `/home/unitree/odin_ws` under `/home/unitree/backups/`.
4. Verify that the backup exists and has a nonzero size before continuing.

The old workspace will never be reset, cleaned, pulled, or rebuilt during this operation.

Rollback from the new deployment consists of:

1. stopping the new relocalization process group;
2. preserving the new logs;
3. leaving Odin1 idle while the new driver issue is diagnosed.

The old 0.10.5 core driver is retained for forensic comparison but is not automatically restarted with firmware 0.13.3 because the vendor requires a current driver for 0.13.x firmware.

## Official Driver Source

The new workspace will use:

```text
Repository: https://github.com/manifoldsdk/odin_ros_driver.git
Branch: main
Pinned commit: 93592682573597e6ccb27fdb898689e4dadab696
Reported driver version: 0.13.1
Minimum recommended firmware: 0.13.0
```

The deployment must verify the checked-out commit before building. It must not silently follow a newer moving `main` commit.

## Customization Migration

Only these capabilities are migrated:

1. Headless ROS1 launch containing only `host_sdk_sample`.
2. Map display and `/initialpose` capture launch.
3. Binary little-endian XYZ PLY to latched `sensor_msgs/PointCloud2` publication.
4. `/initialpose` capture with frame validation and quaternion normalization.
5. Relocalization start, stop, preflight, and status scripts.
6. Mode-switching utility for odometry, mapping, and relocalization.
7. Existing RViz initial-pose configuration.

The migrated scripts will distinguish between:

```text
DRIVER_WS=/home/unitree/odin_ws_0.13.1
MAP_DATA_DIR=/home/unitree/odin_ws/maps
```

This avoids ambiguous references to the old build environment while keeping one authoritative copy of each large map.

No `/initialpose`-to-SDK runtime bridge is added in this operation. The current relocalization run uses the confirmed static initial pose in YAML. The RViz capture workflow remains available for later retries.

## Relocalization Configuration

The new `control_command.yaml` starts from the official 0.13.1 configuration and changes only operational values needed for the current run:

```yaml
register_keys:
  strict_usb3.0_check: 0
  use_host_ros_time: 0
  streamctrl: 1
  sendrgbcompressed: 1
  sendrgb: 1
  sendimu: 1
  sendodom: 1
  send_odom_baselink_tf: 1
  senddtof: 1
  sendcloudslam: 1
  sendcloudrender: 1

  custom_map_mode: 2
  custom_init_pos:
    [-0.8455345630645752, 0.4112092852592468, 0.0,
     0.0, 0.0, 0.006726063829537006, 0.9999773797768433]
  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 45.0
  relocalization_map_abs_path: "/home/unitree/odin_ws/maps/big_meeting2.bin"

  mapping_result_dest_dir: "/home/unitree/odin_ws/maps"
  mapping_result_file_name: ""
```

The `z` value remains `0.0`. RViz 2D Pose Estimate produces a planar pose in the map frame; the value is an initial map-frame estimate rather than a marker height, and it does not place a physical arrow on the ground inside Odin's matcher.

## Preflight Validation

Before starting the new driver, the deployment validates:

- G1 architecture is `aarch64`;
- `/opt/ros/noetic/setup.bash` exists;
- Odin1 is present as USB `2207:0019`;
- USB reports at least USB 3.0 and currently reports 5 Gbit/s / `bcdUSB 3.20`;
- no other `host_sdk_sample` process is using the device;
- `big_meeting2.bin` exists, is readable, and starts with `MAPV0001`;
- the configured map path matches the validated file;
- `custom_map_mode` equals `2`;
- `custom_init_pos` contains seven finite numeric values;
- the quaternion norm differs from 1.0 by no more than `1e-3`;
- the search radius equals `4.0` meters;
- the maximum rotation search equals `45.0` degrees.

Any failed preflight check prevents driver startup and leaves Odin1 idle.

## Build Design

The new workspace will be built directly with ROS1 Noetic rather than relying on the upstream wrapper script:

```bash
source /opt/ros/noetic/setup.bash
cd /home/unitree/odin_ws_0.13.1
catkin_make -DBUILD_SYSTEM=ROS1 -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

Direct invocation avoids the upstream wrapper's dependence on an unset `WS_DIR` variable.

Build validation requires:

- `catkin_make` exits with status 0;
- `/home/unitree/odin_ws_0.13.1/devel/lib/odin_ros_driver/host_sdk_sample` exists and is executable;
- the executable is AArch64;
- required dynamic libraries resolve;
- the generated ROS package can be found after sourcing the new `devel/setup.bash`;
- custom Python scripts compile with `python3 -m py_compile`;
- shell scripts pass `bash -n`;
- launch XML is accepted by `roslaunch --files` or an equivalent non-device parse check.

## Runtime Design

The start script will:

1. run all preflight checks;
2. source ROS1 Noetic and only the new workspace overlay;
3. set `ROS_MASTER_URI=http://192.168.123.164:11311`;
4. set `ROS_IP=192.168.123.164`;
5. start the headless relocalization launch in a new process group;
6. save stdout and stderr to a timestamped log under the new workspace;
7. record the process ID and log path;
8. fail immediately if the process exits during startup.

The launch starts only `host_sdk_sample`. RViz and map publication remain separate so a visualization issue cannot obscure driver diagnosis.

## Runtime Verification and Success Criteria

The deployment verifies all of the following after startup:

1. Driver reports `ros_driver_version: 0.13.1`.
2. Device reports `soc_version: V0.13.3`.
3. Driver reports USB 3.x operation.
4. Relocalization map upload succeeds.
5. `/odin1/odometry` publishes current samples.
6. Odin point-cloud topics publish current samples.
7. No firmware-version incompatibility error appears.
8. The driver process remains alive.

Relocalization is declared successful only when at least one of these authoritative signals appears:

- the driver logs `relocalization success`;
- a valid `map -> odom` TF becomes available.

Map upload success alone is not considered registration success.

The process is observed for an initial diagnostic window of approximately three minutes. If registration has not succeeded by then, the driver is left running when safe, and the failure evidence is reported. The next recovery action is to open the map/RViz UI and capture a new initial pose rather than repeatedly flashing firmware or restarting the G1.

## Error Handling

- Build failure: preserve logs, do not start the device process, and keep the old workspace untouched.
- USB unavailable: stop before launch and report the missing device.
- Map validation failure: stop before launch and report the exact path/header failure.
- Driver exits during startup: preserve the complete log and do not automatically retry in a loop.
- Map upload failure: stop the process before changing configuration or retrying.
- No odometry or point cloud: inspect driver and ROS topic logs before attempting relocalization again.
- Relocalization timeout: keep the valid driver session available for observation and request a new RViz pose.
- Firmware mismatch: stop immediately; do not downgrade firmware automatically.

## Non-Goals

This operation does not:

- flash Odin1 firmware again;
- rebuild `big_meeting2.bin`;
- alter map coordinates;
- automatically move the G1;
- add a live `/initialpose` SDK bridge inside the C++ driver;
- delete or overwrite `/home/unitree/odin_ws`;
- treat map upload as proof of registration success.

## Acceptance Checklist

- [ ] Existing workspace has a verified timestamped backup.
- [ ] New workspace is checked out at the pinned official commit.
- [ ] Custom operational files are migrated without modifying core C++.
- [ ] New configuration contains the confirmed map, pose, 4 m radius, and 45 degree rotation limit.
- [ ] ROS1 build succeeds.
- [ ] Static script, YAML, launch, executable, and dependency checks succeed.
- [ ] Driver connects with version 0.13.1 to firmware 0.13.3.
- [ ] Map upload succeeds.
- [ ] Odometry and point-cloud data publish.
- [ ] Relocalization process is started and monitored.
- [ ] Success is reported only from `relocalization success` or `map -> odom`.
- [ ] All relevant logs and rollback paths are reported to the user.
