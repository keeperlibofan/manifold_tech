# ht3rdfloor True-Color RViz Map Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Generate and visually verify the missing `ht3rdfloor` true-color RViz reference map using the repository's existing colored-map pipeline, while initializing a root Git repository that excludes generated and large binary artifacts.

**Architecture:** Reuse the existing official `map_to_ply_amd64` converter and `export_colored_rviz_map.py` pipeline already used by `yinhe_square`. Treat `ht3rdfloor.bin` as immutable algorithm data, use `ht3rdfloor.ply` only for coordinate bounds, and write the RGB PLY/PCD outputs under `exported_map`. Track scripts, tests, configs, docs, and artifact metadata in Git while ignoring map data, bags, firmware, logs, build outputs, and the nested driver repository from the new root repository.

**Tech Stack:** Bash, Python 3, `unittest`, NumPy, ROS1 Noetic Docker, PLY, binary PCD, RViz, Git.

---

## File Structure

```text
/home/libofan/repository/manifold_tech/
├── .gitignore                                      # root repository hygiene
├── tests/
│   ├── test_repository_hygiene.py                  # ignore-policy regression tests
│   ├── test_odin1_direct_host_deployment.py        # dynamic root and ht3 export contract
│   └── test_apply_initialpose.py                    # dynamic root
├── docs/
│   ├── HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md         # generated-artifact hashes and bounds
│   └── superpowers/
│       ├── specs/2026-08-05-ht3rdfloor-colored-rviz-map-design.md
│       └── plans/2026-08-05-ht3rdfloor-colored-rviz-map.md
├── odin_ws_0.13.1/
│   └── scripts/
│       └── export_ht3rdfloor_colored_map.sh         # existing-pipeline wrapper
├── exported_map/                                   # ignored generated artifacts
│   ├── ht3rdfloor_colored_full.ply
│   └── ht3rdfloor_colored_rviz.pcd
└── odin_ws_0.13.1/src/odin_ros_driver/             # independent existing Git repository
    ├── config/
    │   ├── ht3rdfloor_colored_initialpose.rviz
    │   └── ht3rdfloor_colored_live_localization.rviz
    └── tests/test_colored_map_tools.py
```

### Task 1: Initialize root repository hygiene

**Files:**
- Create: `/home/libofan/repository/manifold_tech/tests/test_repository_hygiene.py`
- Create: `/home/libofan/repository/manifold_tech/.gitignore`

- [ ] **Step 1: Write the failing ignore-policy test**

Create `tests/test_repository_hygiene.py`:

```python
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
```

- [ ] **Step 2: Run the test and verify RED**

Run:

```bash
python3 -m unittest -v tests/test_repository_hygiene.py
```

Expected: FAIL because `.gitignore` does not exist.

- [ ] **Step 3: Create the root `.gitignore`**

Create `.gitignore` with exactly these policies:

```gitignore
# Browser brainstorming state
/.superpowers/

# Large source and generated map data
/exported_map/
/project/
/firmware/
/tmp/
/logs/
/RUN_LOG/
/output/
/odin_diagnostics/
/haitian2.bin

# ROS/Catkin runtime and generated data
/odin_ws_0.13.1/build/
/odin_ws_0.13.1/devel/
/odin_ws_0.13.1/install/
/odin_ws_0.13.1/log/
/odin_ws_0.13.1/logs/
/odin_ws_0.13.1/maps/
/odin_ws_0.13.1/runtime/
/odin_ws_0.13.1/diagnostics/
/odin_ws_0.13.1/tools/
/odin_ws_0.13.1/*.bag

# The driver is already an independent Git repository
/odin_ws_0.13.1/src/odin_ros_driver/

# Binary artifacts
*.bag
*.bag.active
*.bin
*.ply
*.pcd
*.tar.gz
*.zip
*.deb

# Python/editor noise
__pycache__/
*.pyc
*.swp
*~
```

- [ ] **Step 4: Run the ignore-policy test and verify GREEN**

Run:

```bash
python3 -m unittest -v tests/test_repository_hygiene.py
```

Expected: one test passes.

- [ ] **Step 5: Initialize Git and audit the initial staging set**

Run:

```bash
git init -b main
git config user.name "libofan"
git config user.email "libofan@localhost"
git add -A
git status --short
git diff --cached --stat
```

Then verify no staged file exceeds 10 MiB:

```bash
git diff --cached --name-only -z | xargs -0 -r stat -c '%s %n' | awk '$1 > 10485760 {print}'
```

Expected: no output from the 10 MiB audit; generated maps, bags, firmware, build outputs, `.superpowers`, and the nested driver repository are absent from the staging set.

- [ ] **Step 6: Create the root baseline commit**

Run:

```bash
git commit -m "chore: initialize manifold tech repository"
```

Expected: the project scripts, tests, Dockerfile, configuration, and documentation are committed without large artifacts.

### Task 2: Add a failing ht3rdfloor export contract

**Files:**
- Modify: `/home/libofan/repository/manifold_tech/tests/test_odin1_direct_host_deployment.py`
- Modify: `/home/libofan/repository/manifold_tech/tests/test_apply_initialpose.py`

- [ ] **Step 1: Make root discovery independent of the old directory spelling**

In `tests/test_odin1_direct_host_deployment.py`, replace the fixed root and exact-HEAD check with:

```python
ROOT = Path(__file__).resolve().parents[1]
WS = ROOT / "odin_ws_0.13.1"
DRIVER = WS / "src" / "odin_ros_driver"
MAP = WS / "maps" / "ht_zoulang.bin"
FIRMWARE_DIR = ROOT / "firmware" / "odin1" / "0.13.3"
EXPECTED_BASE_COMMIT = "93592682573597e6ccb27fdb898689e4dadab696"
```

Use an ancestor check so local driver documentation/config commits remain valid:

```python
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
```

In `tests/test_apply_initialpose.py`, replace the fixed script path with:

```python
ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "odin_ws_0.13.1" / "scripts" / "apply_initialpose.py"
```

- [ ] **Step 2: Add the ht3rdfloor exporter/config contract**

Add this test to `DirectHostDeploymentTest`:

```python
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
```

- [ ] **Step 3: Run the focused test and verify RED**

Run:

```bash
python3 -m unittest -v \
  tests.test_odin1_direct_host_deployment.DirectHostDeploymentTest.test_ht3rdfloor_true_color_export_reuses_existing_pipeline
```

Expected: FAIL because the exporter and colored RViz configs do not exist.

### Task 3: Implement the existing-pipeline ht3rdfloor exporter

**Files:**
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh`

- [ ] **Step 1: Create the exporter wrapper**

Create the script with the same conversion path as the existing Yinhe exporter:

```bash
#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

VOXEL_SIZE="${1:-0.020}"
COLOR_CACHE="$ROOT/project/ht3floor-20260731-144411/c.bin"
REFERENCE_PLY="$WS/maps/ht3rdfloor.ply"
FULL_PLY="$ROOT/exported_map/ht3rdfloor_colored_full.ply"
FULL_PLY_TMP="$FULL_PLY.tmp"
RVIZ_PCD="$ROOT/exported_map/ht3rdfloor_colored_rviz.pcd"
RVIZ_PCD_TMP="${RVIZ_PCD%.pcd}.tmp.pcd"
CONVERTER="$WS/tools/map_to_ply_amd64"

test -x "$CONVERTER"
test -f "$COLOR_CACHE"
test -f "$REFERENCE_PLY"
mkdir -p "$ROOT/exported_map"

cleanup() {
  rm -f "$FULL_PLY_TMP" "$RVIZ_PCD_TMP"
}
trap cleanup EXIT

"$CONVERTER" \
  --format auto \
  --binary \
  "$COLOR_CACHE" \
  "$FULL_PLY_TMP"

docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$WS:/ws:ro" \
  --volume "$ROOT/exported_map:/exported_map" \
  "$IMAGE" \
  bash -lc "
    cd /ws/src/odin_ros_driver
    python3 scripts/export_colored_rviz_map.py \\
      --source-ply /exported_map/ht3rdfloor_colored_full.ply.tmp \\
      --reference-ply /ws/maps/ht3rdfloor.ply \\
      --output-pcd /exported_map/ht3rdfloor_colored_rviz.tmp.pcd \\
      --voxel-size '$VOXEL_SIZE' \\
      --crop-margin 0.5
  "

docker run --rm \
  --volume "$WS:/ws:ro" \
  --volume "$ROOT/exported_map:/exported_map:ro" \
  "$IMAGE" \
  bash -lc '
    cd /ws/src/odin_ros_driver
    python3 - <<"PY"
from pathlib import Path
import numpy as np
from scripts.colored_map_tools import load_point_cloud

path = Path("/exported_map/ht3rdfloor_colored_rviz.tmp.pcd")
cloud = load_point_cloud(path)
if cloud.field_names != ("x", "y", "z", "rgb"):
    raise SystemExit("unexpected PCD fields: %r" % (cloud.field_names,))
if cloud.point_step != 16 or cloud.count < 1:
    raise SystemExit("invalid PCD layout or empty cloud")
points = np.frombuffer(
    cloud.payload,
    dtype=np.dtype([("x", "<f4"), ("y", "<f4"), ("z", "<f4"), ("rgb", "<u4")]),
)
rgb = points["rgb"]
red = (rgb >> 16) & 0xFF
green = (rgb >> 8) & 0xFF
blue = rgb & 0xFF
non_gray = np.count_nonzero((red != green) | (green != blue))
print("validated_points=%d" % cloud.count)
print("non_gray_rgb=%.2f%%" % (100.0 * non_gray / cloud.count))
print("bounds_min=%.6f %.6f %.6f" % cloud.mins)
print("bounds_max=%.6f %.6f %.6f" % cloud.maxs)
PY
  '

mv "$FULL_PLY_TMP" "$FULL_PLY"
mv "$RVIZ_PCD_TMP" "$RVIZ_PCD"
trap - EXIT

printf 'Saved ht3rdfloor true-color files with voxel size %s m:\n' "$VOXEL_SIZE"
printf '  %s\n' "$FULL_PLY"
printf '  %s\n' "$RVIZ_PCD"
```

- [ ] **Step 2: Mark the script executable and validate shell syntax**

Run:

```bash
chmod +x odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh
bash -n odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh
```

Expected: exit 0.

### Task 4: Add ht3rdfloor true-color RViz configurations

**Files:**
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/config/ht3rdfloor_colored_initialpose.rviz`
- Create: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/config/ht3rdfloor_colored_live_localization.rviz`
- Modify: `/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/tests/test_colored_map_tools.py`

- [ ] **Step 1: Extend the nested driver test and verify RED**

Add this pair to `config_pairs` in `test_colored_initial_and_live_configs_use_rgb8_static_map`:

```python
(
    config_dir / "ht3rdfloor_colored_initialpose.rviz",
    config_dir / "ht3rdfloor_colored_live_localization.rviz",
),
```

Run:

```bash
docker run --rm \
  --volume "$PWD/odin_ws_0.13.1:/ws" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc 'source /opt/ros/noetic/setup.bash; cd /ws/src/odin_ros_driver; python3 -m unittest -v tests.test_colored_map_tools.ColoredMapToolsTest.test_colored_initial_and_live_configs_use_rgb8_static_map'
```

Expected: FAIL because the two files do not exist.

- [ ] **Step 2: Create the two configs from the existing true-color templates**

The initial-pose file must match `odin1_colored_initialpose.rviz` except for the already validated `ht3rdfloor` camera view:

```yaml
Distance: 48
Focal Point:
  X: -0.618914
  Y: -14.124104
  Z: 5.453392
Pitch: 1.5
```

The live-localization file must match `odin1_colored_live_localization.rviz` except for:

```yaml
Distance: 48
Focal Point:
  X: -0.618914
  Y: -14.124104
  Z: 5.453392
Pitch: 1.3
```

Both files must retain `Channel Name: rgb`, `Color Transformer: RGB8`, `/odin1/relocalization_map`, and `Fixed Frame: map`. The live file must also retain `/odin1/cloud_slam`, `/odin1/odometry`, `/odin1/path`, and TF.

- [ ] **Step 3: Run the nested driver tests and verify GREEN**

Run:

```bash
docker run --rm \
  --volume "$PWD/odin_ws_0.13.1:/ws" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc 'source /opt/ros/noetic/setup.bash; cd /ws/src/odin_ros_driver; python3 -m unittest -v tests.test_colored_map_tools'
```

Expected: all colored-map tests pass.

- [ ] **Step 4: Run the root tests and verify GREEN**

Run:

```bash
python3 -m unittest -v tests/test_repository_hygiene.py tests/test_apply_initialpose.py tests/test_odin1_direct_host_deployment.py
```

Expected: all root tests pass after stale fixed-root and exact-HEAD assumptions are corrected.

### Task 5: Generate and numerically validate the real artifacts

**Files:**
- Create: `/home/libofan/repository/manifold_tech/exported_map/ht3rdfloor_colored_full.ply`
- Create: `/home/libofan/repository/manifold_tech/exported_map/ht3rdfloor_colored_rviz.pcd`
- Create: `/home/libofan/repository/manifold_tech/docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md`

- [ ] **Step 1: Capture immutable-input hashes**

Run:

```bash
sha256sum \
  project/ht3floor-20260731-144411/c.bin \
  odin_ws_0.13.1/maps/ht3rdfloor.bin \
  odin_ws_0.13.1/maps/ht3rdfloor.ply
```

Expected: the algorithm BIN hash remains `2976589d251d24c31b129fc038f1f0dc6598c7f3751e5c829fb825700c0cbd48`.

- [ ] **Step 2: Run the initial existing-pipeline trial at 0.25 m**

Run:

```bash
./odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh 0.25 \
  | tee /tmp/ht3rdfloor_colored_export.log
```

Expected: the official converter creates a binary XYZRGB PLY and the existing Python exporter creates a binary XYZRGB PCD.

- [ ] **Step 3: Select and record the accepted PCD voxel size**

The initial `0.25 m` trial was too sparse for useful arrow placement. Further
numeric and visual QA selected `0.020 m`, yielding 421,488 points. Regenerate
the accepted artifact with no positional argument so the wrapper's default is
also exercised:

```bash
./odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh \
  | tee /tmp/ht3rdfloor_colored_export.log
```

Do not change the crop margin, coordinate frame, converter format, source cache,
or reference PLY. Do not apply translation, rotation, scaling, projection, or
Global Shift.

- [ ] **Step 4: Verify format, bounds, colors, and immutable hashes**

Run the validator in the pinned image:

```bash
docker run --rm \
  --volume "$PWD/odin_ws_0.13.1:/ws:ro" \
  --volume "$PWD/exported_map:/exported_map:ro" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc '
    cd /ws/src/odin_ros_driver
    python3 - <<"PY"
from pathlib import Path
import numpy as np
from scripts.colored_map_tools import load_point_cloud, read_xyz_bounds

pcd = load_point_cloud(Path("/exported_map/ht3rdfloor_colored_rviz.pcd"))
ref_min, ref_max = read_xyz_bounds(Path("/ws/maps/ht3rdfloor.ply"))
assert pcd.field_names == ("x", "y", "z", "rgb")
assert pcd.point_step == 16
assert pcd.count > 0
for low, high, ref_low, ref_high in zip(pcd.mins, pcd.maxs, ref_min, ref_max):
    assert low >= ref_low - 0.500001
    assert high <= ref_high + 0.500001
points = np.frombuffer(
    pcd.payload,
    dtype=np.dtype([("x", "<f4"), ("y", "<f4"), ("z", "<f4"), ("rgb", "<u4")]),
)
rgb = points["rgb"]
r = (rgb >> 16) & 255
g = (rgb >> 8) & 255
b = rgb & 255
non_gray = np.count_nonzero((r != g) | (g != b))
print("points=%d" % pcd.count)
print("non_gray_rgb=%.2f%%" % (100.0 * non_gray / pcd.count))
print("pcd_min=%r" % (pcd.mins,))
print("pcd_max=%r" % (pcd.maxs,))
print("reference_min=%r" % (ref_min,))
print("reference_max=%r" % (ref_max,))
PY
  '

sha256sum \
  odin_ws_0.13.1/maps/ht3rdfloor.bin \
  odin_ws_0.13.1/maps/ht3rdfloor.ply \
  exported_map/ht3rdfloor_colored_full.ply \
  exported_map/ht3rdfloor_colored_rviz.pcd
```

Expected: XYZRGB layout, finite in-bounds coordinates, meaningful non-gray color percentage, and unchanged input hashes.

- [ ] **Step 5: Record reproducible artifact metadata**

Create `docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md` only after the accepted run.
Record the generation date, the three fixed input paths, the exporter path, the
accepted numeric voxel size, measured PCD point count, fields, point step,
measured non-gray RGB percentage, measured minimum and maximum bounds, and the
four exact SHA-256 lines emitted in Step 4. End the document with this exact
statement:

```text
The PCD is for RViz visualization and /initialpose selection only. Odin1
relocalization continues to use the unchanged ht3rdfloor.bin.
```

Verify that the document contains no placeholder markers or angle-bracket
substitutions before proceeding.

### Task 6: Perform RViz visual QA and commit the work

**Files:**
- Create: `/home/libofan/.codex/visualizations/2026/08/05/019fcfdf-27b1-7332-97d1-43bdbebea561/ht3rdfloor_colored_rviz_qa.png`
- Commit root repository files
- Commit only this task's files in the nested driver repository

- [ ] **Step 1: Start an isolated local map publisher**

Run:

```bash
docker rm -f odin1-ht3-map-qa odin1-direct-rviz 2>/dev/null || true

docker run --detach \
  --name odin1-ht3-map-qa \
  --network host \
  --env ROS_MASTER_URI=http://127.0.0.1:11311 \
  --env ROS_IP=127.0.0.1 \
  --volume "$PWD/odin_ws_0.13.1:/ws" \
  --volume "$PWD/exported_map:/exported_map:ro" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc '
    source /opt/ros/noetic/setup.bash
    source /ws/devel/setup.bash
    exec roslaunch odin_ros_driver odin1_map_initialpose_ui.launch \
      map_path:=/exported_map/ht3rdfloor_colored_rviz.pcd \
      initialpose_output_path:=/tmp/ht3rdfloor_qa_initialpose.yaml \
      map_stride:=1
  '
```

Expected: `/odin1/relocalization_map` is latched in frame `map` without moving the existing host pose YAML.

- [ ] **Step 2: Start the existing true-color RViz launcher**

Run:

```bash
./odin_ws_0.13.1/scripts/start_rviz.sh ht3rdfloor
```

Expected: `odin1-direct-rviz` stays running and displays the RGB static map with the `2D Pose Estimate` tool.

- [ ] **Step 3: Capture and inspect the RViz window**

Use `xwininfo` to find the `ht3rdfloor_colored_initialpose.rviz` RViz window, capture it with `xwd`, convert it to PNG with `ffmpeg`, and inspect the PNG. Acceptance requires recognizable natural indoor colors, visible structural detail, no saturated speckle field, and a useful initial overview.

- [ ] **Step 4: Stop only the isolated QA containers**

Run:

```bash
docker rm -f odin1-ht3-map-qa odin1-direct-rviz 2>/dev/null || true
```

Do not stop the separate `odin1-go2-rviz` container or the Go2-side Odin diagnostic driver unless later deployment work explicitly requires it.

- [ ] **Step 5: Commit root repository changes**

Run:

```bash
git add \
  .gitignore \
  tests/test_repository_hygiene.py \
  tests/test_odin1_direct_host_deployment.py \
  tests/test_apply_initialpose.py \
  odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh \
  docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md \
  docs/superpowers/specs/2026-08-05-ht3rdfloor-colored-rviz-map-design.md \
  docs/superpowers/plans/2026-08-05-ht3rdfloor-colored-rviz-map.md
git commit -m "feat: add ht3rdfloor true-color RViz map workflow"
```

Expected: generated PLY/PCD files remain ignored and are not committed.

- [ ] **Step 6: Commit only the nested driver config/test files**

Run:

```bash
git -C odin_ws_0.13.1/src/odin_ros_driver add \
  config/ht3rdfloor_colored_initialpose.rviz \
  config/ht3rdfloor_colored_live_localization.rviz \
  tests/test_colored_map_tools.py
git -C odin_ws_0.13.1/src/odin_ros_driver diff --cached --check
git -C odin_ws_0.13.1/src/odin_ros_driver commit \
  -m "feat: add ht3rdfloor true-color RViz configs"
```

Expected: pre-existing modified and untracked driver files remain outside this commit.

- [ ] **Step 7: Final verification**

Run all tests again, verify both Git repositories have no uncommitted files from this task, verify the artifact hashes documented on disk, and confirm the PNG visual QA result matches the acceptance criteria.
