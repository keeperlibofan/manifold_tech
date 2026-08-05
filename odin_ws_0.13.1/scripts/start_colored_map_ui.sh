#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

MAP_NAME="${1:-yinhe_square}"
validate_map_name "$MAP_NAME"
MAP_NAME="${MAP_NAME%_colored}"
DISPLAY_NAME="${MAP_NAME}_colored"
PCD_NAME="${MAP_NAME}_colored_rviz.pcd"
PCD_PATH="$ROOT/exported_map/$PCD_NAME"
POSE_PATH="$WS/maps/${MAP_NAME}_initialpose.yaml"

if docker ps --format '{{.Names}}' | grep -qx odin1-direct-driver; then
  printf 'Stop odin1-direct-driver before capturing a new initial pose.\n' >&2
  exit 1
fi

RVIZ_CONFIG="$WS/src/odin_ros_driver/config/${DISPLAY_NAME}_initialpose.rviz"

if ! test -f "$PCD_PATH"; then
  printf 'True-color RViz map is required but missing: %s\n' "$PCD_PATH" >&2
  printf 'Export %s before opening this map in RViz.\n' "$PCD_NAME" >&2
  exit 1
fi
if ! test -f "$RVIZ_CONFIG"; then
  printf 'True-color initial-pose RViz config is required but missing: %s\n' \
    "$RVIZ_CONFIG" >&2
  exit 1
fi

if test -f "$POSE_PATH"; then
  mv "$POSE_PATH" "$POSE_PATH.before_colored_$(date +%Y%m%d_%H%M%S)"
fi

docker rm -f odin1-direct-map-ui >/dev/null 2>&1 || true

docker run --detach \
  --name odin1-direct-map-ui \
  "${docker_ros_args[@]}" \
  --volume "$ROOT/exported_map:/exported_map:ro" \
  "$IMAGE" \
  bash -lc "
    source /opt/ros/noetic/setup.bash
    source /ws/devel/setup.bash
    exec roslaunch odin_ros_driver odin1_map_initialpose_ui.launch \\
      map_path:=/exported_map/${MAP_NAME}_colored_rviz.pcd \\
      initialpose_output_path:=/ws/maps/${MAP_NAME}_initialpose.yaml \\
      map_stride:=1
  "

"$SCRIPT_DIR/start_rviz.sh" "$MAP_NAME"

printf 'Started true-color map %s and RViz for /initialpose.\n' "$MAP_NAME"
