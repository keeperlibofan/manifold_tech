#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WS="$ROOT/odin_ws_0.13.1"
IMAGE="manifoldtech/odin1-noetic:0.13.1"
GO2_IP="${GO2_IP:-192.168.123.18}"
OPERATOR_IP="${OPERATOR_IP:-192.168.123.222}"
DISPLAY_VALUE="${DISPLAY:-:1}"

MAP_NAME="${1:-ht3rdfloor}"
MODE="${2:-initial}"
if [[ ! "$MAP_NAME" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  printf 'Invalid map name: %s\n' "$MAP_NAME" >&2
  exit 64
fi
MAP_NAME="${MAP_NAME%_colored}"
DISPLAY_NAME="${MAP_NAME}_colored"

case "$MODE" in
  initial)
    RVIZ_CONFIG="$WS/src/odin_ros_driver/config/${DISPLAY_NAME}_initialpose.rviz"
    ;;
  live)
    RVIZ_CONFIG="$WS/src/odin_ros_driver/config/${DISPLAY_NAME}_live_localization.rviz"
    ;;
  *)
    printf 'Usage: %s [MAP_NAME] {initial|live}\n' "$0" >&2
    exit 64
    ;;
esac

test -f "$RVIZ_CONFIG"
test -S "/tmp/.X11-unix/X${DISPLAY_VALUE#:}"
xhost +SI:localuser:root >/dev/null
docker rm -f odin1-go2-rviz >/dev/null 2>&1 || true

docker run --detach \
  --name odin1-go2-rviz \
  --network host \
  --add-host "ubuntu:$GO2_IP" \
  --env "ROS_MASTER_URI=http://$GO2_IP:11311" \
  --env "ROS_IP=$OPERATOR_IP" \
  --env "DISPLAY=$DISPLAY_VALUE" \
  --env QT_X11_NO_MITSHM=1 \
  --env "RVIZ_CONFIG=/ws/src/odin_ros_driver/config/$(basename "$RVIZ_CONFIG")" \
  --volume "$WS:/ws:ro" \
  --volume /tmp/.X11-unix:/tmp/.X11-unix:rw \
  "$IMAGE" \
  bash -lc '
    source /opt/ros/noetic/setup.bash
    exec rviz -d "$RVIZ_CONFIG"
  '

printf 'Started Go2 remote-ROS RViz in %s mode for %s.\n' "$MODE" "$MAP_NAME"
printf 'ROS master: http://%s:11311; operator ROS IP: %s\n' \
  "$GO2_IP" "$OPERATOR_IP"
