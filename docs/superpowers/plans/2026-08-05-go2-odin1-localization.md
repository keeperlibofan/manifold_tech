# Go2 Odin1 Headless Localization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deploy the existing ht3rdfloor arrow-initialized Odin1 localization workflow onto the Go2 Jetson while keeping only RViz on the operator computer.

**Architecture:** Go2 runs the ROS master, colored static-map publisher, `/initialpose` capture, native ARM64 Odin driver, and localization status checks. The operator computer runs RViz against the remote ROS master. Deployment copies only required scripts and verified BIN/PCD artifacts and never overwrites the remote runtime configuration directly.

**Tech Stack:** Bash, Python 3, ROS1 Noetic, RViz, SSH, tar, SHA-256, `unittest`, Unitree Go2 Jetson ARM64.

---

## File structure

```text
/home/libofan/repository/manifold_tech/
├── tests/
│   ├── test_apply_initialpose.py
│   └── test_go2_localization_deployment.py
├── docs/
│   └── GO2_ODIN1_LOCALIZATION_GUIDE.md
└── odin_ws_0.13.1/scripts/
    ├── apply_initialpose.py
    ├── deploy_go2.sh
    ├── go2_runtime.sh
    └── start_go2_rviz.sh

/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/
├── launch_ROS1/odin1_relocalization_headless.launch
├── scripts/capture_initialpose.py
└── tests/test_colored_map_tools.py
```

### Task 1: Support native Go2 map paths

**Files:**
- Modify: `/home/libofan/repository/manifold_tech/tests/test_apply_initialpose.py`
- Modify: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/scripts/apply_initialpose.py`

- [ ] **Step 1: Add a failing native-runtime-path test**

Add a test that calls:

```python
updated = module.update_config_text(
    source,
    pose,
    "ht3rdfloor",
    runtime_map_dir=Path("/home/unitree/odin_ws_0.13.1/maps"),
)
```

Assert that the result contains:

```text
relocalization_map_abs_path: "/home/unitree/odin_ws_0.13.1/maps/ht3rdfloor.bin"
mapping_result_dest_dir: "/home/unitree/odin_ws_0.13.1/maps"
```

- [ ] **Step 2: Run the focused test and verify RED**

Run:

```bash
python3 -m unittest -v \
  tests.test_apply_initialpose.ApplyInitialPoseTest.test_update_config_supports_native_runtime_map_dir
```

Expected: `TypeError` because `runtime_map_dir` is not accepted yet.

- [ ] **Step 3: Implement the native directory option**

Change the function signature to:

```python
def update_config_text(
    text: str,
    pose: list[float],
    map_name: str,
    runtime_map_dir: Path = Path("/ws/maps"),
) -> str:
```

Require an absolute directory, build the BIN path from it, and use the same
directory for `mapping_result_dest_dir`. Add CLI argument:

```python
parser.add_argument(
    "--runtime-map-dir",
    type=Path,
    default=Path("/ws/maps"),
)
```

Pass `args.runtime_map_dir` to `update_config_text`.

- [ ] **Step 4: Run the focused and existing tests and verify GREEN**

Run:

```bash
python3 -m unittest -v tests/test_apply_initialpose.py
```

Expected: all tests pass and the existing Docker `/ws/maps` behavior remains unchanged.

### Task 2: Add the Go2 runtime controller

**Files:**
- Create: `/home/libofan/repository/manifold_tech/tests/test_go2_localization_deployment.py`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/scripts/go2_runtime.sh`

- [ ] **Step 1: Write a failing runtime-script contract**

The test must require commands `map-ui`, `localize`, `status`, and `stop`, native
defaults `192.168.123.18` and `/home/unitree/odin_ws_0.13.1`, exact
`host_sdk_sample` process matching, the colored PCD and algorithm BIN names,
`--runtime-map-dir "$WS/maps"`, and success checks for both
`relocalization success!` and `tf_echo map odom`.

- [ ] **Step 2: Run the focused test and verify RED**

Run:

```bash
python3 -m unittest -v \
  tests.test_go2_localization_deployment.Go2LocalizationDeploymentTest.test_runtime_controller_contract
```

Expected: failure because `go2_runtime.sh` does not exist.

- [ ] **Step 3: Implement the controller**

Create an executable Bash script with:

```text
go2_runtime.sh map-ui ht3rdfloor
go2_runtime.sh localize ht3rdfloor
go2_runtime.sh status ht3rdfloor
go2_runtime.sh stop ht3rdfloor
```

The script must source native Noetic and the built workspace, start `roscore`
only if needed, own background process groups through PID files under
`runtime/go2`, preserve logs, stop only its map UI group plus exact
`host_sdk_sample`/headless-launch processes, apply the captured YAML with the
native map directory, and wait at most 45 seconds for localization evidence.
On timeout it must leave the driver running and exit nonzero.

- [ ] **Step 4: Verify syntax and GREEN**

Run:

```bash
bash -n odin_ws_0.13.1/scripts/go2_runtime.sh
python3 -m unittest -v tests/test_go2_localization_deployment.py
```

Expected: syntax exit 0 and all deployment contract tests pass.

### Task 3: Add deployment and remote RViz launchers

**Files:**
- Modify: `/home/libofan/repository/manifold_tech/tests/test_go2_localization_deployment.py`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/scripts/deploy_go2.sh`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/scripts/start_go2_rviz.sh`
- Create: `/home/libofan/repository/manifold_tech/docs/GO2_ODIN1_LOCALIZATION_GUIDE.md`

- [ ] **Step 1: Add failing deployment and RViz contracts**

Require `deploy_go2.sh` to use SSH/tar, preserve `control_command.yaml`, deploy
the BIN, PCD, runtime/apply scripts, map publisher/capture scripts and launch
files, and verify the two remote hashes. Require `start_go2_rviz.sh` to use host
networking, `ROS_MASTER_URI=http://192.168.123.18:11311`,
`ROS_IP=192.168.123.222`, `--add-host ubuntu:192.168.123.18`, container name
`odin1-go2-rviz`, and both initial/live RViz configurations.

- [ ] **Step 2: Run the tests and verify RED**

Run:

```bash
python3 -m unittest -v tests/test_go2_localization_deployment.py
```

Expected: failures because the two launchers and guide do not exist.

- [ ] **Step 3: Implement the deployer**

Use a single tar stream over SSH so interactive password entry happens once.
Transform `exported_map/ht3rdfloor_colored_rviz.pcd` into
`odin_ws_0.13.1/maps/ht3rdfloor_colored_rviz.pcd` during archive creation.
After extraction, set script permissions, verify exact SHA-256 values, and
print the next `map-ui` command. Do not include or edit `control_command.yaml`.

- [ ] **Step 4: Implement the remote RViz launcher and guide**

The launcher accepts:

```text
start_go2_rviz.sh ht3rdfloor initial
start_go2_rviz.sh ht3rdfloor live
```

It starts the pinned Noetic image on the operator computer using host network,
the Go2 ROS master, the Go2 hostname mapping, X11, and the matching committed
RViz config. The guide documents deploy, arrow capture, localization, live
view, status, stop, success rules, and the incorrect Go2 wall clock caveat.

- [ ] **Step 5: Verify syntax and GREEN**

Run:

```bash
bash -n odin_ws_0.13.1/scripts/deploy_go2.sh
bash -n odin_ws_0.13.1/scripts/start_go2_rviz.sh
python3 -m unittest -v tests/test_go2_localization_deployment.py
```

Expected: all checks pass.

### Task 4: Track required driver-side headless assets

**Files:**
- Modify: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/tests/test_colored_map_tools.py`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_relocalization_headless.launch`

- [ ] **Step 1: Add a failing driver asset test**

Require the capture script to subscribe to `/initialpose`, enforce frame
`map`, normalize the quaternion, and atomically replace the YAML. Require the
headless launch to start `host_sdk_sample` without RViz.

- [ ] **Step 2: Temporarily remove the untracked assets from the test view and verify RED**

Run the focused test inside the pinned Docker image with the files temporarily
renamed, then restore them immediately. Expected: failure for missing assets.

- [ ] **Step 3: Verify the existing implementations satisfy the contract**

Run:

```bash
docker run --rm \
  --volume "$PWD/odin_ws_0.13.1:/ws" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc 'source /opt/ros/noetic/setup.bash; cd /ws/src/odin_ros_driver; python3 -m unittest -v tests.test_colored_map_tools'
```

Expected: all driver tests pass.

- [ ] **Step 4: Commit only the three driver files**

Stage the test, capture script, and headless launch only. Verify the staged
diff excludes existing `control_command.yaml` and unrelated untracked configs.

### Task 5: Deploy and perform live acceptance

**Files:**
- Remote generated files under `/home/unitree/odin_ws_0.13.1/maps`, `scripts`, and `runtime/go2`

- [ ] **Step 1: Run all local tests**

Run the root 16-test suite, the new Go2 deployment tests, and the nested driver
suite. Run `git diff --check` on the root and staged-only checks in the nested
repository.

- [ ] **Step 2: Deploy to Go2 and verify hashes**

Run:

```bash
./odin_ws_0.13.1/scripts/deploy_go2.sh
```

Expected: remote BIN and PCD hashes exactly match the locally documented
artifacts.

- [ ] **Step 3: Start arrow capture and RViz**

Run the remote `map-ui ht3rdfloor` command, then:

```bash
./odin_ws_0.13.1/scripts/start_go2_rviz.sh ht3rdfloor initial
```

Expected: RViz displays `/odin1/relocalization_map` in frame `map`, and drawing
one arrow creates the remote `ht3rdfloor_initialpose.yaml`.

- [ ] **Step 4: Start localization and verify real success**

Run remote `localize ht3rdfloor`, switch local RViz to live mode, and accept
success only from `relocalization success!` or finite map/odom TF output.
Preserve the driver log whether the first arrow succeeds or needs redrawing.

- [ ] **Step 5: Commit root implementation files**

Commit only source, tests, and documentation. Confirm generated maps, remote
runtime files, logs, and pose YAML remain ignored.
