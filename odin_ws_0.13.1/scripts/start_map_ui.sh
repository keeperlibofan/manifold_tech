#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

MAP_NAME="${1:?Usage: start_map_ui.sh MAP_NAME}"
validate_map_name "$MAP_NAME"

if docker ps --format '{{.Names}}' | grep -qx odin1-direct-driver; then
  printf 'Stop odin1-direct-driver before capturing a new initial pose.\n' >&2
  exit 1
fi

exec "$SCRIPT_DIR/start_colored_map_ui.sh" "$MAP_NAME"
