#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GO2_IP="${GO2_IP:-192.168.123.18}"
WS="${ODIN_WS:-/home/unitree/odin_ws_0.13.1}"
ROS_MASTER_URI="${ROS_MASTER_URI:-http://$GO2_IP:11311}"
ROS_IP="${ROS_IP:-$GO2_IP}"
DRIVER_START_TIMEOUT_SECONDS="${DRIVER_START_TIMEOUT_SECONDS:-15}"
LOCALIZATION_TIMEOUT_SECONDS="${LOCALIZATION_TIMEOUT_SECONDS:-45}"
RUNTIME_DIR="$WS/runtime/go2"

export ROS_MASTER_URI ROS_IP

set +u
source /opt/ros/noetic/setup.bash
source "$WS/devel/setup.bash"
set -u

mkdir -p "$RUNTIME_DIR" "$WS/maps"

validate_map_name() {
  local map_name="${1:-}"
  if [[ ! "$map_name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    printf 'Invalid map name: %s\n' "$map_name" >&2
    return 1
  fi
}

new_log_path() {
  local prefix="$1"
  printf '%s/%s_%s_%s.log\n' "$RUNTIME_DIR" "$prefix" "$(date +%s)" "$$"
}

stop_pid_file() {
  local pid_file="$1"
  local pid=""
  if test -f "$pid_file"; then
    pid="$(cat "$pid_file" 2>/dev/null || true)"
  fi
  if [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null; then
    kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    for _ in $(seq 1 20); do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    if kill -0 "$pid" 2>/dev/null; then
      kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
    fi
  fi
  rm -f "$pid_file"
}

stop_driver() {
  stop_pid_file "$RUNTIME_DIR/driver.pid"
  pkill -TERM -x host_sdk_sample 2>/dev/null || true
  pkill -TERM -f '[r]oslaunch odin_ros_driver odin1_relocalization_headless.launch' \
    2>/dev/null || true
  for _ in $(seq 1 30); do
    pgrep -x host_sdk_sample >/dev/null 2>&1 || return 0
    sleep 0.1
  done
  pkill -KILL -x host_sdk_sample 2>/dev/null || true
}

stop_map_ui() {
  stop_pid_file "$RUNTIME_DIR/map_ui.pid"
  pkill -TERM -f '[r]oslaunch odin_ros_driver odin1_map_initialpose_ui.launch' \
    2>/dev/null || true
}

start_roscore() {
  if rosnode list >/dev/null 2>&1; then
    return 0
  fi
  local log
  log="$(new_log_path roscore)"
  setsid roscore >"$log" 2>&1 < /dev/null &
  printf '%s\n' "$!" > "$RUNTIME_DIR/roscore.pid"
  ln -sfn "$log" "$RUNTIME_DIR/roscore.latest.log"
  for _ in $(seq 1 50); do
    rosnode list >/dev/null 2>&1 && return 0
    sleep 0.1
  done
  printf 'ROS master did not become ready; log: %s\n' "$log" >&2
  return 1
}

start_map_ui() {
  local map_name="$1"
  local pcd="$WS/maps/${map_name}_colored_rviz.pcd"
  local pose="$WS/maps/${map_name}_initialpose.yaml"
  local log

  test -f "$pcd"
  test -f "$WS/src/odin_ros_driver/scripts/publish_odin_map.py"
  test -f "$WS/src/odin_ros_driver/scripts/capture_initialpose.py"
  start_roscore
  stop_driver
  stop_map_ui

  if test -f "$pose"; then
    mv "$pose" "$pose.before_go2_$(date +%s)_$$"
  fi

  log="$(new_log_path map_ui)"
  setsid roslaunch odin_ros_driver odin1_map_initialpose_ui.launch \
    map_path:="$pcd" \
    initialpose_output_path:="$pose" \
    map_stride:=1 \
    >"$log" 2>&1 < /dev/null &
  printf '%s\n' "$!" > "$RUNTIME_DIR/map_ui.pid"
  ln -sfn "$log" "$RUNTIME_DIR/map_ui.latest.log"

  for _ in $(seq 1 100); do
    if rostopic info /odin1/relocalization_map 2>/dev/null | grep -q 'Type: sensor_msgs/PointCloud2'; then
      printf 'Go2 colored map and /initialpose capture are ready.\n'
      printf 'Pose output: %s\n' "$pose"
      printf 'Log: %s\n' "$log"
      return 0
    fi
    sleep 0.1
  done
  printf 'Map UI did not become ready; log: %s\n' "$log" >&2
  return 1
}

start_localization() {
  local map_name="$1"
  local bin="$WS/maps/${map_name}.bin"
  local pose="$WS/maps/${map_name}_initialpose.yaml"
  local config="$WS/src/odin_ros_driver/config/control_command.yaml"
  local log
  local driver_pid
  local driver_started=0

  test -f "$bin"
  test -f "$pose"
  test -f "$config"
  start_roscore

  "$SCRIPT_DIR/apply_initialpose.py" "$map_name" \
    --pose "$pose" \
    --config "$config" \
    --runtime-map-dir "$WS/maps"

  stop_driver
  log="$(new_log_path driver)"
  setsid roslaunch odin_ros_driver odin1_relocalization_headless.launch \
    >"$log" 2>&1 < /dev/null &
  driver_pid="$!"
  printf '%s\n' "$driver_pid" > "$RUNTIME_DIR/driver.pid"
  ln -sfn "$log" "$RUNTIME_DIR/driver.latest.log"

  for _ in $(seq 1 "$DRIVER_START_TIMEOUT_SECONDS"); do
    if pgrep -x host_sdk_sample >/dev/null 2>&1; then
      driver_started=1
      break
    fi
    if ! kill -0 "$driver_pid" 2>/dev/null; then
      break
    fi
    sleep 1
  done
  if (( driver_started == 0 )); then
    printf 'Odin driver did not start; log: %s\n' "$log" >&2
    tail -n 80 "$log" >&2 || true
    return 1
  fi

  for second in $(seq 1 "$LOCALIZATION_TIMEOUT_SECONDS"); do
    if grep -q 'relocalization success!' "$log" 2>/dev/null; then
      printf 'ODIN1_RELOCALIZATION_SUCCESS source=driver_log seconds=%s\n' "$second"
      printf 'Log: %s\n' "$log"
      return 0
    fi
    if (( second % 5 == 0 )); then
      if timeout 1 rosrun tf tf_echo map odom 2>/dev/null | grep -q 'Translation:'; then
        printf 'ODIN1_RELOCALIZATION_SUCCESS source=tf_echo seconds=%s\n' "$second"
        printf 'Log: %s\n' "$log"
        return 0
      fi
    fi
    if ! pgrep -x host_sdk_sample >/dev/null 2>&1; then
      printf 'Odin driver exited before localization; log: %s\n' "$log" >&2
      tail -n 80 "$log" >&2 || true
      return 1
    fi
    sleep 1
  done

  printf 'Localization not confirmed within %s seconds; driver left running.\n' \
    "$LOCALIZATION_TIMEOUT_SECONDS" >&2
  grep -E 'Custom map mode|Relocalization map set|relocalization success|fail|ERROR|FATAL' \
    "$log" | tail -n 80 >&2 || true
  printf 'Log: %s\n' "$log" >&2
  return 2
}

show_status() {
  local map_name="$1"
  printf 'ROS_MASTER_URI=%s ROS_IP=%s\n' "$ROS_MASTER_URI" "$ROS_IP"
  lsusb -d 2207:0019 || true
  ps -eo pid,etimes,cmd | grep -E '[h]ost_sdk_sample|[r]oslaunch .*odin1_(map_initialpose_ui|relocalization_headless)' || true
  test -f "$WS/maps/${map_name}.bin" && sha256sum "$WS/maps/${map_name}.bin"
  test -f "$WS/maps/${map_name}_colored_rviz.pcd" && \
    sha256sum "$WS/maps/${map_name}_colored_rviz.pcd"
  if test -L "$RUNTIME_DIR/driver.latest.log"; then
    grep -E 'Custom map mode|Relocalization map set|relocalization success|fail|ERROR|FATAL' \
      "$RUNTIME_DIR/driver.latest.log" | tail -n 40 || true
  fi
  timeout 5 rosrun tf tf_echo map odom || true
}

COMMAND="${1:-status}"
MAP_NAME="${2:-ht3rdfloor}"
validate_map_name "$MAP_NAME"

case "$COMMAND" in
  map-ui)
    start_map_ui "$MAP_NAME"
    ;;
  localize)
    start_localization "$MAP_NAME"
    ;;
  status)
    start_roscore
    show_status "$MAP_NAME"
    ;;
  stop)
    stop_driver
    stop_map_ui
    printf 'Stopped Go2 Odin driver and map UI.\n'
    ;;
  *)
    printf 'Usage: %s {map-ui|localize|status|stop} [MAP_NAME]\n' "$0" >&2
    exit 64
    ;;
esac
