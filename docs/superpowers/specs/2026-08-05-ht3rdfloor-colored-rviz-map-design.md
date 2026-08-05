# ht3rdfloor True-Color RViz Map Design

## Status

- Date: 2026-08-05
- Scope: generate the missing `ht3rdfloor` true-color RViz artifacts
- Decision: reuse the already validated `yinhe_square` and `caocang` pipeline without introducing a new conversion path

## Goal

Generate a natural-color, coordinate-preserving RViz reference map for drawing
the Odin1 initial-pose arrow and visually checking live localization on Go2.
The output is visualization-only. The Odin1 relocalization algorithm continues
to use the existing `ht3rdfloor.bin` unchanged.

## Inputs

Optimized color cache from the original `ht3floor` mapping project:

```text
/home/libofan/repository/manifold_tech/project/ht3floor-20260731-144411/c.bin
```

Relocalization geometry reference generated from the exact algorithm map:

```text
/home/libofan/repository/manifold_tech/odin_ws_0.13.1/maps/ht3rdfloor.ply
```

Existing algorithm map:

```text
/home/libofan/repository/manifold_tech/odin_ws_0.13.1/maps/ht3rdfloor.bin
```

The BIN has the `MAPV0001` header and SHA-256:

```text
2976589d251d24c31b129fc038f1f0dc6598c7f3751e5c829fb825700c0cbd48
```

## Outputs

Create:

```text
/home/libofan/repository/manifold_tech/exported_map/ht3rdfloor_colored_full.ply
/home/libofan/repository/manifold_tech/exported_map/ht3rdfloor_colored_rviz.pcd
/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/config/ht3rdfloor_colored_initialpose.rviz
/home/libofan/repository/manifold_tech/odin_ws_0.13.1/src/odin_ros_driver/config/ht3rdfloor_colored_live_localization.rviz
```

## Existing Pipeline to Reuse

1. Run the existing official converter:

   ```text
   odin_ws_0.13.1/tools/map_to_ply_amd64 --format auto --binary
   ```

   Convert `project/ht3floor-20260731-144411/c.bin` to a temporary binary
   XYZRGB PLY. Require `red`, `green`, and `blue` PLY properties.

2. Run the existing `scripts/export_colored_rviz_map.py` inside the pinned ROS1
   Noetic Docker image. Use `ht3rdfloor.ply` as the reference geometry, crop
   with the same `0.5 m` margin, reject invalid points, and preserve RGB during
   voxel downsampling.

3. The initial trial used the same `0.25 m` voxel size as the existing
   `yinhe_square` export launcher. Numeric and visual QA selected `0.020 m`,
   producing 421,488 points while retaining useful indoor structure and true
   color. The ht3rdfloor wrapper therefore defaults to `0.020 m`; callers may
   still pass an explicit voxel size. Do not change the crop margin or modify
   the source caches.

4. Atomically rename validated temporary files to the final output names. A
   failed conversion or validation must leave the algorithm BIN, geometry PLY,
   existing RViz files, and any previous final artifacts untouched.

5. Copy the existing true-color RViz templates to the two `ht3rdfloor_colored`
   configuration names. Keep:

   ```text
   Fixed Frame: map
   map topic: /odin1/relocalization_map
   live topic: /odin1/cloud_slam
   Color Transformer: RGB8
   Channel Name: rgb
   2D Pose Estimate -> /initialpose
   ```

   Only the camera view parameters may be tuned to fit the `ht3rdfloor` bounds.

## Acceptance Criteria

- The full PLY contains finite XYZ coordinates and real RGB properties.
- The final PCD is binary and has exactly `x`, `y`, `z`, and `rgb` fields.
- The PCD coordinate bounds overlap the unchanged `ht3rdfloor.ply` bounds.
- No translation, rotation, scale, projection, or Global Shift is applied.
- The retained point count is within the established RViz target range, or the
  smallest practical result is explicitly reported if this small map cannot
  reach 400,000 points without duplicating data.
- Colors are visually natural rather than height pseudocolor, grayscale, or
  saturated speckle.
- The initial-pose RViz configuration can publish `/initialpose` in `map`.
- The live-localization configuration can display the static colored map and
  `/odin1/cloud_slam` together after real relocalization provides the TF link.
- `ht3rdfloor.bin` and `ht3rdfloor.ply` retain their original hashes.

## Explicit Non-Goals

- Do not use `MANIFOLD_ht3floor-20260731-144411.lx` as the final color source.
- Do not regenerate, rewrite, or replace `ht3rdfloor.bin`.
- Do not alter map coordinates to improve visual appearance.
- Do not change the Odin1 driver or Go2 runtime in this artifact-generation
  step.
