#!/usr/bin/env bash

set -euo pipefail

COMMON_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$COMMON_DIR/../.." && pwd)"
WS="$ROOT/odin_ws_0.13.1"
IMAGE="manifoldtech/odin1-noetic:0.13.1"
ROS_MASTER_URI="http://127.0.0.1:11311"
ROS_IP="127.0.0.1"
DISPLAY_VALUE="${DISPLAY:-:1}"

export ROOT WS IMAGE ROS_MASTER_URI ROS_IP DISPLAY_VALUE

docker_usb_args=(
  --device-cgroup-rule="c 189:* rmw"
  --volume /dev/bus/usb:/dev/bus/usb
)

docker_ros_args=(
  --network host
  --env "ROS_MASTER_URI=$ROS_MASTER_URI"
  --env "ROS_IP=$ROS_IP"
  --env DISABLE_ROS1_EOL_WARNINGS=1
  --volume "$WS:/ws"
)

require_odin_usb() {
  if ! lsusb -d 2207:0019 >/dev/null 2>&1; then
    printf 'Odin1 USB 2207:0019 is not connected.\n' >&2
    return 1
  fi
}

validate_map_name() {
  local map_name="${1:-}"
  if [[ ! "$map_name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    printf 'Invalid map name: %s\n' "$map_name" >&2
    return 1
  fi
}
