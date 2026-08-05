#!/usr/bin/env bash

set -euo pipefail

for container in odin1-direct-rviz odin1-direct-map-ui odin1-direct-driver; do
  docker rm -f "$container" >/dev/null 2>&1 || true
done

xhost -SI:localuser:root >/dev/null 2>&1 || true
printf 'Stopped all direct-host Odin1 containers.\n'
