#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

require_odin_usb
docker rm -f odin1-direct-driver >/dev/null 2>&1 || true

docker run --detach \
  --name odin1-direct-driver \
  "${docker_ros_args[@]}" \
  "${docker_usb_args[@]}" \
  "$IMAGE" \
  bash -lc '
    source /opt/ros/noetic/setup.bash
    source /ws/devel/setup.bash
    exec roslaunch odin_ros_driver odin1_relocalization_headless.launch
  '

printf 'Started odin1-direct-driver.\n'
printf 'Follow logs with: docker logs -f odin1-direct-driver\n'
