# Odin1 真实彩色地图 RViz 操作手册

本文档规定 Odin1 重定位地图在 RViz 中的默认显示方式。后续无论 Odin1
直连本机，还是安装在宇树 G1 上，只要打开静态重定位地图，都应使用真实
RGB 点云，不再把灰色 XYZ 点云或按高度生成的彩虹色当作正常操作界面。

## 1. 强制默认规则

标准 RViz 地图必须满足：

```text
消息类型：sensor_msgs/PointCloud2
坐标系：  map
字段：    x、y、z、rgb
RViz：    Color Transformer = RGB8
```

以下显示方式只能用于临时诊断，不能作为以后画箭头或观察实时定位的默认界面：

```text
XYZ-only PLY
Color Transformer = AxisColor
Axis = Z
Use rainbow = true
固定黑白颜色
```

标准启动脚本不会再静默退回这些旧显示方式。缺少真实彩色 PCD 或彩色 RViz
配置时会直接退出，并显示需要准备的文件路径。

## 2. BIN、PLY 和 PCD 的职责

一张地图至少保留两条独立链路：

```text
<map>.bin
└── Odin1 重定位算法加载，文件头必须是 MAPV0001

<map>_colored_rviz.pcd
└── RViz 显示真实颜色、画 /initialpose、观察实时定位
```

完整离线彩色点云可以保留为：

```text
<map>_colored_full.ply
```

不能把 PLY/PCD 传给 Odin1 代替 BIN，也不能把彩色 PCD 的坐标做额外平移、
旋转、缩放或 Global Shift。必须满足：

```text
彩色点云坐标
= 重定位 BIN 坐标
= RViz map 坐标
= /initialpose 坐标
```

## 3. 真实颜色从哪里来

Odin `MAPV0001 .bin` 通常只保证重定位需要的几何数据，不保证保留可直接用于
RViz 的相机 RGB。真实颜色应从建图工程的优化后彩色缓存取得。

优先选择：

```text
OfflineRender 输出
优化位姿重新着色后的缓存
后处理得到的 colored cloud/cache
```

不要仅因为一个文件能导出 `red/green/blue` 字段，就认定它是最终自然颜色。
还必须实际检查地面、墙、树木和标识是否呈现连续、合理的自然色。

### 3.1 yinhe_square 的已验证结论

原始工程：

```text
/home/libofan/repository/manifoldtech/project/yinhesquare-20260730-185444
```

最终使用：

```text
c.bin
```

不要使用：

```text
MANIFOLD_yinhesquare-20260730-185444.lx
```

两者都能被官方转换工具识别成带 `x/y/z/red/green/blue` 的 raw-cache，
但实际对比结果不同：

| 数据源 | 点数 | RViz 颜色结果 |
|---|---:|---|
| `.lx` 在线缓存 | 15,262,829 | 高饱和彩色噪点，不作为最终地图 |
| `c.bin` 优化缓存 | 30,233,968 | 与 MindCloud 自然画面一致 |

因此，MindCloud Studio 不是导出所必需的软件；只要优化后的 `c.bin` 仍在，
本机脚本可以直接转换、裁剪、下采样并发布。但是如果工程中只有原始图像、
标定和位姿，而没有优化彩色缓存，就需要使用 MindCloud OfflineRender，或自行
实现图像重投影着色。

## 4. yinhe_square 一键导出

进入仓库：

```bash
cd /home/libofan/repository/manifoldtech
```

运行：

```bash
./odin_ws_0.13.1/scripts/export_yinhe_square_colored_map.sh
```

脚本会：

1. 使用官方 `map_to_ply_amd64` 转换 `c.bin`；
2. 根据 `odin_ws_0.13.1/maps/yinhe_square.ply` 的几何边界裁剪；
3. 删除非有限点和地图外点；
4. 使用 `0.25 m` 体素进行 RGB 保真下采样；
5. 写出二进制 `x/y/z/rgb` PCD；
6. 验证点数处于 40 万～100 万范围。

当前输出：

```text
exported_map/yinhe_square_colored_full.ply
├── 30,233,968 点
└── 约 453.5 MB

exported_map/yinhe_square_colored_rviz.pcd
├── 409,972 点
├── point_step = 16
└── 约 6.56 MB
```

## 5. 给一张新地图生成真实彩色 PCD

先准备：

```bash
MAP_NAME=<地图名，不带扩展名>
ROOT=/home/libofan/repository/manifoldtech
WS="$ROOT/odin_ws_0.13.1"
COLOR_CACHE=/绝对路径/优化后的彩色缓存.bin
```

算法地图仍按正常流程放置：

```text
$ROOT/exported_map/${MAP_NAME}.bin
$WS/maps/${MAP_NAME}.bin
$WS/maps/${MAP_NAME}.ply
```

其中 `${MAP_NAME}.ply` 必须从同一张 `MAPV0001` BIN 原样转换，作为裁剪边界和
坐标一致性参考：

```bash
"$WS/tools/map_to_ply_amd64" \
  "$WS/maps/${MAP_NAME}.bin" \
  "$WS/maps/${MAP_NAME}.ply"
```

将优化彩色缓存转为完整 PLY：

```bash
"$WS/tools/map_to_ply_amd64" \
  --format auto \
  --binary \
  "$COLOR_CACHE" \
  "$ROOT/exported_map/${MAP_NAME}_colored_full.ply"
```

在 Noetic 容器中裁剪、下采样并写 PCD：

```bash
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$WS:/ws:ro" \
  --volume "$ROOT/exported_map:/exported_map" \
  manifoldtech/odin1-noetic:0.13.1 \
  bash -lc "
    cd /ws/src/odin_ros_driver
    python3 scripts/export_colored_rviz_map.py \\
      --source-ply /exported_map/${MAP_NAME}_colored_full.ply \\
      --reference-ply /ws/maps/${MAP_NAME}.ply \\
      --output-pcd /exported_map/${MAP_NAME}_colored_rviz.pcd \\
      --voxel-size 0.25 \\
      --crop-margin 0.5
  "
```

目标点数：

```text
400,000～1,000,000
```

如果点数过多，提高 `--voxel-size`；如果过少，降低该值。通常从
`0.20～0.30 m` 之间选择。不要通过简单 stride 抽点破坏空间均匀性。

## 6. 创建新地图的彩色 RViz 配置

使用已经准备好的通用 RGB8 模板：

```bash
cp \
  "$WS/src/odin_ros_driver/config/odin1_colored_initialpose.rviz" \
  "$WS/src/odin_ros_driver/config/${MAP_NAME}_colored_initialpose.rviz"

cp \
  "$WS/src/odin_ros_driver/config/odin1_colored_live_localization.rviz" \
  "$WS/src/odin_ros_driver/config/${MAP_NAME}_colored_live_localization.rviz"
```

模板已经包含：

```text
Fixed Frame: map
Topic: /odin1/relocalization_map
Channel Name: rgb
Color Transformer: RGB8
```

只需要根据地图范围调整：

```text
Views → Current View → Focal Point
Views → Current View → Distance
```

不要把静态地图改回 `AxisColor`。

## 7. 打开彩色地图并画箭头

停止当前 Odin Driver，但保持 Odin1 供电：

```bash
docker rm -f odin1-direct-driver 2>/dev/null || true
```

标准入口现在会同时启动彩色地图发布、`/initialpose` 捕获和 RViz：

```bash
cd /home/libofan/repository/manifoldtech
./odin_ws_0.13.1/scripts/start_map_ui.sh "$MAP_NAME"
```

也可以显式调用彩色入口：

```bash
./odin_ws_0.13.1/scripts/start_colored_map_ui.sh "$MAP_NAME"
```

如果只需要重启 RViz，而地图发布节点仍在运行：

```bash
./odin_ws_0.13.1/scripts/start_rviz.sh "$MAP_NAME"
```

三个入口都会强制查找：

```text
exported_map/${MAP_NAME}_colored_rviz.pcd
config/${MAP_NAME}_colored_initialpose.rviz
```

检查消息：

```bash
docker exec odin1-direct-map-ui bash -lc '
  source /opt/ros/noetic/setup.bash
  rostopic echo -n1 /odin1/relocalization_map/fields
  rostopic echo -n1 /odin1/relocalization_map/header
  rostopic echo -n1 /odin1/relocalization_map/point_step
  rostopic info /initialpose
'
```

应看到：

```text
fields: x、y、z、rgb
frame_id: map
point_step: 16
/initialpose subscriber: /odin_initialpose_capture
```

在 RViz 顶部点击：

```text
2D Pose Estimate
```

操作：

1. 在 Odin1 当前大概位置按住鼠标左键；
2. 沿 Odin1 实际正前方拖动；
3. 松开左键。

位姿保存到：

```text
odin_ws_0.13.1/maps/${MAP_NAME}_initialpose.yaml
```

## 8. 重定位成功后打开实时彩色 RViz

确认日志出现：

```text
relocalization success!
```

或确认存在：

```text
map → odom
```

然后运行：

```bash
./odin_ws_0.13.1/scripts/start_live_rviz.sh "$MAP_NAME"
```

它会强制加载：

```text
config/${MAP_NAME}_colored_live_localization.rviz
```

实时界面同时显示：

- `/odin1/relocalization_map`：真实 RGB 静态地图；
- `/odin1/cloud_slam`：Odin1 当前实时 RGB 点云；
- `/odin1/odometry`：当前位姿；
- `/odin1/path`：运行轨迹；
- `map → odom → imu`：TF；
- `imu`：机器人/Odin 当前姿态坐标轴。

## 9. 经 G1 间接连接时的处理

Odin1 接在 G1 时，算法 BIN 和 Driver 仍放在 G1。真实彩色 PCD 的发布位置有
两种选择：

1. 将 PCD 和支持 PCD/RGB 的发布脚本同步到 G1，由 G1 发布
   `/odin1/relocalization_map`；
2. 本机连接 G1 的 ROS Master，在本机发布同一个 `map` 坐标系下的彩色 PCD。

无论选哪种，必须保证：

```text
只有一个 /odin1/relocalization_map 发布源
frame_id = map
字段包含 rgb
本机 RViz 使用 RGB8
彩色 PCD 坐标没有额外变换
```

详细网络、SSH、ROS_IP 和远程 Driver 操作继续参照：

[Odin1 经宇树 G1 间接连接的重定位操作手册](ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md)

## 10. 常见问题

### 10.1 有颜色，但像彩色噪点

先检查数据源。颜色字段存在不等于颜色正确。可能误用了在线 `.lx`，或者用了
尚未经过优化位姿重新投影的点云。优先找 OfflineRender/优化后缓存，并与
MindCloud 自然画面做同一视角对比。

### 10.2 RViz 仍显示高度彩虹色

检查：

```text
Color Transformer: RGB8
Channel Name: rgb
```

并检查 ROS 字段：

```bash
rostopic echo -n1 /odin1/relocalization_map/fields
```

如果没有 `rgb`，仅修改 RViz 配置不会产生真实颜色。

### 10.3 RViz 太卡

检查 PCD 点数。不要直接加载 1500 万或 3000 万点的完整 PLY。重新生成
40 万～100 万点的轻量 PCD，并保持静态地图 latched 单次发布。

### 10.4 标准脚本报缺少彩色文件

这是预期保护行为。按报错路径准备：

```text
${MAP_NAME}_colored_rviz.pcd
${MAP_NAME}_colored_initialpose.rviz
${MAP_NAME}_colored_live_localization.rviz
```

不要为了绕过报错而把旧 XYZ PLY 改名成彩色 PCD。

### 10.5 彩色地图与 Odin 配准位置不一致

说明彩色点云与算法 BIN 不在同一坐标系，或导出时应用了 Global Shift、
旋转、缩放、投影坐标转换。停止使用该彩色文件，重新从同一建图工程导出，
并以 BIN 转换得到的 PLY 边界做裁剪和坐标检查。

## 11. 每张新地图的完成检查表

- [ ] `${MAP_NAME}.bin` 文件头为 `MAPV0001`；
- [ ] `${MAP_NAME}.ply` 由同一 BIN 原样转换；
- [ ] 找到并验证优化后自然颜色缓存；
- [ ] 生成 `${MAP_NAME}_colored_full.ply`；
- [ ] 生成 40 万～100 万点的 `${MAP_NAME}_colored_rviz.pcd`；
- [ ] PCD 字段为 `x/y/z/rgb`，`point_step=16`；
- [ ] 彩色地图边界与算法地图一致；
- [ ] 创建两份 `${MAP_NAME}_colored_*.rviz`；
- [ ] 初始位姿界面使用 `RGB8` 并能发布 `/initialpose`；
- [ ] 实时界面的静态地图和实时点云都使用自然 RGB；
- [ ] 将地图源、体素尺寸、点数和验证结果记录到对应项目文档。
