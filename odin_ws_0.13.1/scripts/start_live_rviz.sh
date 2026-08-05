#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

MAP_NAME="${1:?Usage: start_live_rviz.sh MAP_NAME}"
validate_map_name "$MAP_NAME"
BASE_MAP_NAME="${MAP_NAME%_colored}"
DISPLAY_NAME="${BASE_MAP_NAME}_colored"
RVIZ_CONFIG="$WS/src/odin_ros_driver/config/${DISPLAY_NAME}_live_localization.rviz"
PCD_PATH="$ROOT/exported_map/${BASE_MAP_NAME}_colored_rviz.pcd"

test -S "/tmp/.X11-unix/X${DISPLAY_VALUE#:}"
if ! test -f "$PCD_PATH"; then
  printf 'True-color RViz map is required but missing: %s\n' "$PCD_PATH" >&2
  exit 1
fi
if ! test -f "$RVIZ_CONFIG"; then
  printf 'True-color live-localization RViz config is required but missing: %s\n' \
    "$RVIZ_CONFIG" >&2
  exit 1
fi
xhost +SI:localuser:root >/dev/null
docker rm -f odin1-direct-rviz >/dev/null 2>&1 || true

docker run --detach \
  --name odin1-direct-rviz \
  "${docker_ros_args[@]}" \
  --env "DISPLAY=$DISPLAY_VALUE" \
  --env "ODIN_MAP_NAME=$DISPLAY_NAME" \
  --env QT_X11_NO_MITSHM=1 \
  --volume /tmp/.X11-unix:/tmp/.X11-unix:rw \
  "$IMAGE" \
  bash -lc '
    source /opt/ros/noetic/setup.bash
    source /ws/devel/setup.bash
    exec rviz -d /ws/src/odin_ros_driver/config/${ODIN_MAP_NAME}_live_localization.rviz
  '

printf 'Started true-color live RViz for map %s on DISPLAY=%s.\n' \
  "$BASE_MAP_NAME" "$DISPLAY_VALUE"
