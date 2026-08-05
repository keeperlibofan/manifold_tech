# Go2 Odin1 Headless Localization Design

## Status and confirmed constraints

- Target robot: Unitree Go2 Jetson at `192.168.123.18`.
- Operator computer robot-network address: `192.168.123.222`.
- Odin1 is mounted in the same forward direction as the Go2 body; no yaw
  compensation is applied.
- First map: `ht3rdfloor`.
- Phase one provides localization only. The user drives Go2 manually and uses
  RViz to judge alignment, drift, and relocalization stability.
- Go2 runs ROS1 Noetic and the already-built ARM64 Odin ROS Driver 0.13.1.
- Go2 system time is currently incorrect. Runtime scripts must not use wall
  clock time as a localization-success signal.

## Selected topology

Go2 owns the complete headless runtime:

```text
Go2 Jetson
├── ROS master at 192.168.123.18:11311
├── Odin1 USB driver
├── ht3rdfloor.bin used by Odin mode 2
├── ht3rdfloor_colored_rviz.pcd latched on /odin1/relocalization_map
├── /initialpose capture to ht3rdfloor_initialpose.yaml
└── start, stop, status, logs, and success checks

Operator computer
└── RViz only, connected to the Go2 ROS master
```

This keeps USB traffic and localization computation on the robot. The computer
only receives ROS visualization data and publishes the RViz arrow.

## Runtime phases

### 1. Deploy

Copy only the required versioned scripts and the two ignored map artifacts to
`/home/unitree/odin_ws_0.13.1`. Verify the local and remote SHA-256 of
`ht3rdfloor.bin` and `ht3rdfloor_colored_rviz.pcd`. Do not overwrite the
remote `control_command.yaml` during deployment.

### 2. Initial-pose selection

Stop only the Odin USB driver. Keep or start the Go2 ROS master. Launch the
latched colored-map publisher and `/initialpose` capture node on Go2. Start
RViz on the operator computer with:

- `ROS_MASTER_URI=http://192.168.123.18:11311`;
- `ROS_IP=192.168.123.222`;
- hostname mapping `ubuntu -> 192.168.123.18`;
- fixed frame `map`;
- topic `/odin1/relocalization_map`;
- `2D Pose Estimate` output `/initialpose`.

The captured YAML must use frame `map`, contain seven finite pose values, and
contain a normalized quaternion.

### 3. Localization

Apply the captured pose to the remote configuration using native Go2 paths:

```yaml
custom_map_mode: 2
relocalization_map_abs_path: "/home/unitree/odin_ws_0.13.1/maps/ht3rdfloor.bin"
mapping_result_dest_dir: "/home/unitree/odin_ws_0.13.1/maps"
custom_init_pose_search_radius: 4.0
custom_init_pose_max_rot_deg: 45.0
```

Then start the existing headless Odin launch. The colored-map publisher stays
running because it does not access Odin USB and is required by RViz.

## Success and failure rules

Localization is successful only when at least one of these is observed:

- the current driver log contains `relocalization success!`;
- a finite transform between `map` and `odom` is available.

`Relocalization map set successfully` only confirms map upload and is not a
success result. If localization does not succeed, leave the driver running,
preserve its log and configuration backup, and return a nonzero status so the
operator can redraw the arrow without losing evidence.

## Safety boundaries

- Stop processes by exact Odin process name or owned PID file; do not stop Go2
  motion-control services.
- Do not modify Odin firmware during this phase. Firmware V0.13.1 satisfies
  the driver minimum requirement V0.13.0.
- Do not publish autonomous velocity commands.
- Do not change map coordinates or the Odin-to-Go2 mounting transform.
- Preserve existing remote configuration backups and logs.

## Verification

- Unit tests cover native map-directory configuration and shell contracts.
- Shell scripts pass `bash -n`.
- Remote hashes match the verified local artifacts.
- The computer can receive Odin image, IMU, odometry, and point-cloud headers
  from the Go2 ROS master.
- RViz receives the latched colored reference map and publishes `/initialpose`.
- After the arrow is applied, the driver reports real localization success or
  exposes the map/odom transform while the user manually walks Go2.
