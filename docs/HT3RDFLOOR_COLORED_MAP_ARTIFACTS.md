# ht3rdfloor Colored RViz Map Artifacts

- Generation date: 2026-08-05
- Source color cache: `project/ht3floor-20260731-144411/c.bin`
- Algorithm map: `odin_ws_0.13.1/maps/ht3rdfloor.bin`
- Geometry reference: `odin_ws_0.13.1/maps/ht3rdfloor.ply`
- Pipeline: `odin_ws_0.13.1/scripts/export_ht3rdfloor_colored_map.sh`
- Accepted voxel size: `0.020 m`
- Crop margin: `0.5 m`
- Full colored PLY vertices: `9,309,970`
- Full colored PLY size: `139,649,731 bytes`
- PCD points: `421,488`
- PCD size: `6,743,992 bytes`
- PCD fields: `x y z rgb`
- PCD point step: `16`
- Non-gray RGB: `89.75%`
- PCD minimum bounds: `[-8.140983, -34.234783, -2.344446]`
- PCD maximum bounds: `[6.847551, 5.986575, 13.206189]`
- Reference minimum bounds: `[-8.085379, -34.234783, -2.299406]`
- Reference maximum bounds: `[6.847551, 5.986576, 13.206189]`
- Reference voxel coverage at `0.20 m`: `99.69%`
- Colored voxel overlap at `0.20 m`: `86.77%`
- Mean RGB: `[107.1, 105.0, 104.0]`
- Points with RGB saturation above `0.10`: `27.34%`

## Visual QA

RViz successfully loaded the latched map in frame `map`, reported the map
display status as `OK`, and exposed the `2D Pose Estimate` tool on
`/initialpose`. Orthogonal projections show natural white walls, a window,
door, and indoor objects. The sparse and separated regions visible from above
also exist in the reference geometry; the high voxel coverage confirms that
they are inherited from the source map rather than introduced by conversion.

QA screenshots:

```text
/home/libofan/.codex/visualizations/2026/08/05/019fcfdf-27b1-7332-97d1-43bdbebea561/ht3rdfloor_colored_rviz_qa.png
/home/libofan/.codex/visualizations/2026/08/05/019fcfdf-27b1-7332-97d1-43bdbebea561/ht3rdfloor_colored_map_projections.png
```

## SHA-256

```text
007a52b2aca0ad9db9ed26aff30efe1f3ecde66b90a1778abec9893e7112ac71  project/ht3floor-20260731-144411/c.bin
2976589d251d24c31b129fc038f1f0dc6598c7f3751e5c829fb825700c0cbd48  odin_ws_0.13.1/maps/ht3rdfloor.bin
45d54ecf7b6c96ab3c0a87d6f00c7626f97c41f223c65f955b463f6bb1860bf1  odin_ws_0.13.1/maps/ht3rdfloor.ply
50e03e2137264af4e97d364f157df8242e9a46a6e225f1e159c2444bbd8b7531  exported_map/ht3rdfloor_colored_full.ply
797f9d94eaf4ed975c5533b3375a6f12904e9de746e679527b38a40f9f3eca8a  exported_map/ht3rdfloor_colored_rviz.pcd
```

The PCD is for RViz visualization and `/initialpose` selection only. Odin1
relocalization continues to use the unchanged `ht3rdfloor.bin`.
