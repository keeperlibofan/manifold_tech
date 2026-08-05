#!/usr/bin/env python3
from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import os
import re
import shutil
from pathlib import Path

import yaml


DEFAULT_WS = Path(__file__).resolve().parents[1]
MAP_NAME_PATTERN = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")


def validate_map_name(map_name: str) -> str:
    if not MAP_NAME_PATTERN.fullmatch(map_name):
        raise ValueError(f"invalid map name: {map_name!r}")
    return map_name


def load_pose(path: Path) -> list[float]:
    with path.open(encoding="utf-8") as stream:
        document = yaml.safe_load(stream)
    if document.get("frame_id") != "map":
        raise ValueError("initial pose frame_id must be 'map'")
    values = [float(value) for value in document.get("custom_init_pos", [])]
    if len(values) != 7 or not all(math.isfinite(value) for value in values):
        raise ValueError("custom_init_pos must contain seven finite numbers")
    norm = math.sqrt(sum(value * value for value in values[3:]))
    if norm < 1.0e-6:
        raise ValueError("initial pose quaternion has zero length")
    values[3:] = [value / norm for value in values[3:]]
    return values


def replace_yaml_value(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"^(\s*{re.escape(key)}:\s*)(.*?)(\s*(#.*)?)$", re.MULTILINE)
    updated, count = pattern.subn(
        lambda match: f"{match.group(1)}{value}{match.group(3)}", text, count=1
    )
    if count != 1:
        raise ValueError(f"configuration key not found: {key}")
    return updated


def update_config_text(
    text: str,
    pose: list[float],
    map_name: str,
    runtime_map_dir: Path = Path("/ws/maps"),
) -> str:
    map_name = validate_map_name(map_name)
    runtime_map_dir = Path(runtime_map_dir)
    if not runtime_map_dir.is_absolute():
        raise ValueError("runtime_map_dir must be an absolute path")
    text = replace_yaml_value(text, "custom_map_mode", "2")
    text = replace_yaml_value(text, "custom_init_pos", json.dumps(pose))
    text = replace_yaml_value(text, "custom_init_pose_search_radius", "4.0")
    text = replace_yaml_value(text, "custom_init_pose_max_rot_deg", "45.0")
    text = replace_yaml_value(
        text,
        "relocalization_map_abs_path",
        json.dumps(str(runtime_map_dir / f"{map_name}.bin")),
    )
    text = replace_yaml_value(
        text,
        "mapping_result_dest_dir",
        json.dumps(str(runtime_map_dir)),
    )
    return text


def main() -> None:
    parser = argparse.ArgumentParser(description="Apply RViz /initialpose to Odin1 config")
    parser.add_argument("map_name", help="Map basename without .bin or .ply")
    parser.add_argument(
        "--pose",
        type=Path,
        default=None,
    )
    parser.add_argument(
        "--config",
        type=Path,
        default=DEFAULT_WS / "src" / "odin_ros_driver" / "config" / "control_command.yaml",
    )
    parser.add_argument(
        "--runtime-map-dir",
        type=Path,
        default=Path("/ws/maps"),
    )
    args = parser.parse_args()

    map_name = validate_map_name(args.map_name)
    pose_path = args.pose or DEFAULT_WS / "maps" / f"{map_name}_initialpose.yaml"
    pose = load_pose(pose_path)
    source = args.config.read_text(encoding="utf-8")
    updated = update_config_text(
        source,
        pose,
        map_name,
        runtime_map_dir=args.runtime_map_dir,
    )
    backup = args.config.with_suffix(
        args.config.suffix + ".bak_" + dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    )
    shutil.copy2(args.config, backup)
    temporary = args.config.with_suffix(args.config.suffix + ".tmp")
    temporary.write_text(updated, encoding="utf-8")
    os.replace(temporary, args.config)
    print(f"Applied custom_init_pos: {pose}")
    print(f"Backup: {backup}")


if __name__ == "__main__":
    main()
