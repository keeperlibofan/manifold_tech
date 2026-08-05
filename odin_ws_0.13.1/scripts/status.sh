#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

printf 'USB\n'
lsusb -d 2207:0019 || true
lsusb -t

printf 'CONTAINERS\n'
docker ps -a --filter name=odin1-direct --format '{{.Names}}|{{.Status}}'

printf 'ROS_NODES\n'
timeout 8 docker run --rm \
  "${docker_ros_args[@]}" \
  "$IMAGE" \
  bash -lc '
    source /opt/ros/noetic/setup.bash
    rosnode list
  ' || true
