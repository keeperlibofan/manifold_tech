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
    dtype=np.dtype(
        [("x", "<f4"), ("y", "<f4"), ("z", "<f4"), ("rgb", "<u4")]
    ),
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
