#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WS="$ROOT/odin_ws_0.13.1"
GO2_HOST="${GO2_HOST:-192.168.123.18}"
GO2_USER="${GO2_USER:-unitree}"
REMOTE_HOME="${GO2_HOME:-/home/unitree}"
REMOTE_WS="$REMOTE_HOME/odin_ws_0.13.1"
TARGET="$GO2_USER@$GO2_HOST"

BIN_REL="odin_ws_0.13.1/maps/ht3rdfloor.bin"
PCD_SOURCE_REL="exported_map/ht3rdfloor_colored_rviz.pcd"
PCD_REMOTE_REL="odin_ws_0.13.1/maps/ht3rdfloor_colored_rviz.pcd"

required_files=(
  "$BIN_REL"
  "$PCD_SOURCE_REL"
  "odin_ws_0.13.1/scripts/apply_initialpose.py"
  "odin_ws_0.13.1/scripts/go2_runtime.sh"
  "odin_ws_0.13.1/src/odin_ros_driver/scripts/colored_map_tools.py"
  "odin_ws_0.13.1/src/odin_ros_driver/scripts/publish_odin_map.py"
  "odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py"
  "odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch"
  "odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_relocalization_headless.launch"
)

for path in "${required_files[@]}"; do
  if ! test -f "$ROOT/$path"; then
    printf 'Required deployment file is missing: %s\n' "$ROOT/$path" >&2
    exit 1
  fi
done

BIN_SHA="$(sha256sum "$ROOT/$BIN_REL" | awk '{print $1}')"
PCD_SHA="$(sha256sum "$ROOT/$PCD_SOURCE_REL" | awk '{print $1}')"

printf 'Deploying ht3rdfloor Odin1 localization assets to %s.\n' "$TARGET"
printf 'SSH may request the Go2 password once.\n'

tar \
  --create \
  --gzip \
  --file - \
  --directory "$ROOT" \
  --transform='s|^exported_map/ht3rdfloor_colored_rviz.pcd$|odin_ws_0.13.1/maps/ht3rdfloor_colored_rviz.pcd|' \
  "${required_files[@]}" \
| ssh -o StrictHostKeyChecking=accept-new "$TARGET" "
    set -euo pipefail
    mkdir -p '$REMOTE_WS/maps' '$REMOTE_WS/scripts' '$REMOTE_WS/runtime/go2'
    tar --extract --gzip --file - --no-same-owner --directory '$REMOTE_HOME'
    chmod +x \
      '$REMOTE_WS/scripts/apply_initialpose.py' \
      '$REMOTE_WS/scripts/go2_runtime.sh' \
      '$REMOTE_WS/src/odin_ros_driver/scripts/publish_odin_map.py' \
      '$REMOTE_WS/src/odin_ros_driver/scripts/capture_initialpose.py'
    printf '%s  %s\n%s  %s\n' \
      '$BIN_SHA' '$REMOTE_WS/maps/ht3rdfloor.bin' \
      '$PCD_SHA' '$REMOTE_WS/maps/ht3rdfloor_colored_rviz.pcd' \
      | sha256sum -c -
  "

printf 'Deployment and remote hash verification completed.\n'
printf 'Next: ssh %s %q\n' \
  "$TARGET" "$REMOTE_WS/scripts/go2_runtime.sh map-ui ht3rdfloor"
