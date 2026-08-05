#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

docker build --tag "$IMAGE" "$ROOT/docker/odin1-noetic"

docker run --rm \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp/odin-home \
  --volume "$WS:/ws" \
  "$IMAGE" \
  bash -lc '
    mkdir -p "$HOME"
    source /opt/ros/noetic/setup.bash
    cd /ws
    catkin_make -DBUILD_SYSTEM=ROS1 -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
  '

test -x "$WS/devel/lib/odin_ros_driver/host_sdk_sample"
file "$WS/devel/lib/odin_ros_driver/host_sdk_sample"
