#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

COLOR_CACHE="$ROOT/project/yinhesquare-20260730-185444/c.bin"
REFERENCE_PLY="$WS/maps/yinhe_square.ply"
FULL_PLY="$ROOT/exported_map/yinhe_square_colored_full.ply"
FULL_PLY_TMP="$FULL_PLY.tmp"
RVIZ_PCD="$ROOT/exported_map/yinhe_square_colored_rviz.pcd"
CONVERTER="$WS/tools/map_to_ply_amd64"

test -x "$CONVERTER"
test -f "$COLOR_CACHE"
test -f "$REFERENCE_PLY"
mkdir -p "$ROOT/exported_map"

cleanup() {
  rm -f "$FULL_PLY_TMP"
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
  bash -lc '
    cd /ws/src/odin_ros_driver
    python3 scripts/export_colored_rviz_map.py \
      --source-ply /exported_map/yinhe_square_colored_full.ply.tmp \
      --reference-ply /ws/maps/yinhe_square.ply \
      --output-pcd /exported_map/yinhe_square_colored_rviz.pcd \
      --voxel-size 0.25 \
      --crop-margin 0.5
  '

python3 - "$RVIZ_PCD" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
fields = None
points = None
data = None
with path.open("rb") as stream:
    while True:
        raw_line = stream.readline()
        if not raw_line:
            raise SystemExit("PCD header is missing DATA")
        line = raw_line.decode("ascii").strip()
        if line.startswith("FIELDS "):
            fields = line.split()[1:]
        elif line.startswith("POINTS "):
            points = int(line.split()[1])
        elif line.startswith("DATA "):
            data = line.split()[1]
            break

if fields != ["x", "y", "z", "rgb"]:
    raise SystemExit("unexpected PCD fields: %r" % (fields,))
if data != "binary":
    raise SystemExit("unexpected PCD encoding: %r" % data)
if points is None or not 400000 <= points <= 1000000:
    raise SystemExit("RViz point count is outside target range: %r" % points)
print("validated RViz PCD points: %d" % points)
PY

mv "$FULL_PLY_TMP" "$FULL_PLY"
trap - EXIT

printf 'Saved optimized true-color files:\n'
printf '  %s\n' "$FULL_PLY"
printf '  %s\n' "$RVIZ_PCD"
