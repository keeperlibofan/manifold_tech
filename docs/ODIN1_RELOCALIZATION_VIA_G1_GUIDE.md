# Odin1 经宇树 G1 间接连接的重定位操作手册

本文档只适用于以下拓扑：Odin1 通过 USB 安装在宇树 G1 的 PC2 上，本机通过以太网、SSH 和 ROS1 访问 G1。Odin1 如果已经拆下并直接连接本机，请使用 [Odin1 本机 USB 直连操作手册](ODIN1_DIRECT_HOST_GUIDE.md)。

静态地图的默认显示必须遵循
[Odin1 真实彩色地图 RViz 操作手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)：消息字段
包含 `x/y/z/rgb`，RViz 使用 `RGB8`。按 Z 高度生成的彩虹色不再作为正常操作
界面。

> 同一个物理 Odin1 不能同时由 G1 Driver 和本机 Driver 访问。开始本流程前，必须确认 USB 设备 `2207:0019` 实际出现在 G1，而不是本机。

文档覆盖两种模式：

1. 手动初始位姿重定位：在 RViz 中画箭头，给 Odin1 提供大致的 `x、y、z、方向`；
2. 自动重定位：不使用人工箭头，让 Odin1 根据当前传感器观测在整张地图中自行搜索。

本文档中的示例地图为：

```text
big_meeting2.bin
```

替换为其他地图时，只需要统一修改地图文件名和路径。

---

## 1. 已验证的运行环境

| 项目 | 当前环境 |
|---|---|
| 本机机器人网口 | `192.168.123.222/24` |
| G1 PC2 地址 | `192.168.123.164` |
| G1 用户名 | `unitree` |
| G1 系统 | Ubuntu 20.04 |
| ROS | ROS1 Noetic |
| Odin1 固件 | `0.13.3` |
| Odin ROS Driver | `0.13.1` |
| G1 新驱动工作空间 | `/home/unitree/odin_ws_0.13.1` |
| G1 地图数据工作空间 | `/home/unitree/odin_ws_0.13.1/maps` |
| Odin 连接方式 | USB 3.x，VID:PID `2207:0019` |
| 本机 RViz 方式 | Docker：`osrf/ros:noetic-desktop-full` |

当前已验证的官方驱动基础提交：

```text
93592682573597e6ccb27fdb898689e4dadab696
release 0.13.1
```

G1 重定位定制提交：

```text
ba111e41bfc4c40d3a5236c78c6bd0b0f699d815
branch: local/g1-relocalization-0.13.1
```

旧工作空间没有被覆盖，并已完整备份到：

```text
/home/unitree/backups/odin_ws_0.10.5_20260729_210548
```

本机和机器人之间的基本链路：

```text
本机 192.168.123.222
        │
        │ ROS1 / SSH
        ▼
G1 PC2 192.168.123.164
        │
        │ USB 3.x
        ▼
      Odin1
```

---

## 2. 重要文件和脚本

### 2.1 本机地图目录

```text
/home/libofan/repository/manifoldtech/exported_map
```

例如：

```text
/home/libofan/repository/manifoldtech/exported_map/big_meeting2.bin
```

### 2.2 G1 地图数据目录

```text
/home/unitree/odin_ws_0.13.1/maps
```

例如：

```text
/home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin
/home/unitree/odin_ws_0.13.1/maps/big_meeting2.ply
```

用途：

```text
big_meeting2.bin
└── 给 Odin1 重定位算法加载

big_meeting2.ply
└── 从算法 BIN 转换的几何坐标参考

big_meeting2_colored_rviz.pcd
└── 给 RViz 真实彩色显示和画箭头
```

不能把 PLY 或 PCD 当作 Odin1 的重定位地图。

### 2.3 Odin 配置文件

```text
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml
```

### 2.4 地图可视化和初始位姿节点

```text
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/publish_odin_map.py
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/scripts/capture_initialpose.py
/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/launch_ROS1/odin1_map_initialpose_ui.launch
```

### 2.5 重定位辅助脚本

```text
/home/unitree/odin_ws_0.13.1/scripts/start_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/run_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/check_odin_relocalization.sh
/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh
```

当前 `run_odin_relocalization.sh` 已改为从 `control_command.yaml` 动态读取：

```yaml
relocalization_map_abs_path
```

因此不再固定使用旧的 `map_merged.bin`。

新驱动运行状态文件：

```text
/tmp/odin_relocalization_0131_roslaunch.pid
/tmp/odin_relocalization_0131_log_path
```

新驱动运行日志目录：

```text
/home/unitree/odin_ws_0.13.1/log/relocalization
```

---

## 3. 什么才算配准成功

以下日志只表示地图上传成功：

```text
Relocalization map set successfully
```

以下日志只表示 Odin 数据流已经启动：

```text
Device ready and streams activated
```

这两条都不能单独证明重定位成功。

真正的成功判据必须至少满足以下一项，最好两项同时满足：

### 3.1 驱动日志出现

```text
relocalization success!
```

### 3.2 TF 中存在

```text
map → odom
```

检查命令：

```bash
ssh unitree@192.168.123.164

source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash

rosrun tf tf_echo map odom
```

成功时会持续输出类似：

```text
At time ...
- Translation: [x, y, z]
- Rotation: in Quaternion [qx, qy, qz, qw]
```

`2026-07-29` 使用 `big_meeting2.bin` 和本文手动粗位姿完成的实际结果为：

```text
relocalization success!

map → odom
Translation: [-0.723, 0.394, -0.048]
Quaternion:  [-0.002, -0.001, 0.066, 0.998]
RPY degree:  [-0.283, -0.128, 7.572]
```

失败时通常显示：

```text
"map" passed to lookupTransform argument target_frame does not exist
```

并且 TF 树中只有：

```text
odom → odin1_base_link
```

这表示 Odin 里程计正常，但重定位尚未成功。

---

## 4. 每次操作前的基础检查

### 4.1 检查本机机器人网口

```bash
ip -brief addr show
```

应能看到类似：

```text
enx... UP 192.168.123.222/24
```

### 4.2 检查 G1 网络

```bash
ping -c 3 192.168.123.164
```

### 4.3 检查 SSH

```bash
ssh unitree@192.168.123.164
```

### 4.4 检查是否已有 Odin 驱动占用 USB

登录 G1 后执行：

```bash
pgrep -af host_sdk_sample
```

如果要重新配置地图或 `init_pos`，必须先停止当前驱动：

```bash
/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh
```

不要同时运行两个 `host_sdk_sample`，否则可能出现：

```text
LIBUSB_ERROR_BUSY
```

---

## 5. 地图准备

这一部分只需要在第一次使用某张地图时执行。

### 5.1 检查本机 BIN 文件头

以 `big_meeting2.bin` 为例：

```bash
MAP=/home/libofan/repository/manifoldtech/exported_map/big_meeting2.bin

ls -lh "$MAP"
head -c 8 "$MAP"
sha256sum "$MAP"
```

文件头必须是：

```text
MAPV0001
```

如果输出是：

```text
CCB2
```

则它是 CloudCompare 文件，不能直接给 Odin1 重定位。

### 5.2 上传地图到 G1

先上传到临时文件：

```bash
scp \
  /home/libofan/repository/manifoldtech/exported_map/big_meeting2.bin \
  unitree@192.168.123.164:/home/unitree/odin_ws_0.13.1/maps/.big_meeting2.bin.uploading
```

在 G1 上检查：

```bash
ssh unitree@192.168.123.164

head -c 8 /home/unitree/odin_ws_0.13.1/maps/.big_meeting2.bin.uploading
sha256sum /home/unitree/odin_ws_0.13.1/maps/.big_meeting2.bin.uploading
```

确认哈希与本机一致后再改为正式文件名：

```bash
mv \
  /home/unitree/odin_ws_0.13.1/maps/.big_meeting2.bin.uploading \
  /home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin
```

### 5.3 转换出坐标参考 PLY

在 G1 上执行：

```bash
/home/unitree/odin_ws/tools/map_to_ply_arm64 \
  /home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin \
  /home/unitree/odin_ws_0.13.1/maps/big_meeting2.ply
```

成功时会输出地图版本、关键帧数和点数，例如：

```text
format: MAPV0001
version: 5
keyframes: 333
output points: 1514633
```

检查 PLY 头：

```bash
python3 - <<'PY'
p = "/home/unitree/odin_ws_0.13.1/maps/big_meeting2.ply"
with open(p, "rb") as stream:
    while True:
        line = stream.readline()
        if not line:
            break
        print(line.decode("ascii", "replace").rstrip())
        if line.strip() == b"end_header":
            break
PY
```

当前官方转换器从 `MAPV0001` 输出的 PLY 通常只有：

```text
property float x
property float y
property float z
```

这个 PLY 只有几何坐标，用于确认地图边界和裁剪真实彩色点云，不再作为标准
RViz 显示文件。

### 5.4 准备真实彩色 PCD

先在本机按照
[真实彩色地图 RViz 手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md) 从建图工程的优化后
颜色缓存生成：

```text
/home/libofan/repository/manifoldtech/exported_map/
  big_meeting2_colored_rviz.pcd
```

如果没有 `big_meeting2` 对应的优化彩色缓存，不能用 Z 高度伪彩色假装完成这一步；
应找到原始建图工程并完成 OfflineRender/优化后着色。

上传到 G1：

```bash
scp \
  /home/libofan/repository/manifoldtech/exported_map/big_meeting2_colored_rviz.pcd \
  unitree@192.168.123.164:/home/unitree/odin_ws_0.13.1/maps/
```

G1 的地图发布代码必须已经同步当前版本：

```text
scripts/publish_odin_map.py
scripts/colored_map_tools.py
launch_ROS1/odin1_map_initialpose_ui.launch
```

检查 PCD 头：

```bash
ssh unitree@192.168.123.164 \
  "head -n 12 /home/unitree/odin_ws_0.13.1/maps/big_meeting2_colored_rviz.pcd"
```

必须包含：

```text
FIELDS x y z rgb
DATA binary
```

---

## 6. 启动静态地图和 `/initialpose` 捕获节点

先停止 Odin 重定位驱动：

```bash
ssh unitree@192.168.123.164 \
  '/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh'
```

登录 G1：

```bash
ssh unitree@192.168.123.164
```

加载 ROS 环境：

```bash
source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash
```

启动地图 UI 节点：

```bash
roslaunch odin_ros_driver odin1_map_initialpose_ui.launch \
  map_path:=/home/unitree/odin_ws_0.13.1/maps/big_meeting2_colored_rviz.pcd
```

保持这个终端不关闭。

它会启动：

```text
/odin_relocalization_map_publisher
/odin_initialpose_capture
```

并发布：

```text
/odin1/relocalization_map
/initialpose
```

另开一个 G1 SSH 终端检查：

```bash
source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash

rosnode list
rostopic info /odin1/relocalization_map
rostopic info /initialpose
```

地图消息必须满足：

```text
Type: sensor_msgs/PointCloud2
frame_id: map
fields: x、y、z、rgb
point_step: 16
```

---

## 7. 在本机启动地图 RViz

### 7.1 准备 RViz 配置

使用本机当前工作区的真实彩色模板：

```bash
cp \
  /home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/config/odin1_colored_initialpose.rviz \
  /tmp/odin1_colored_initialpose.rviz
```

### 7.2 允许 Docker 使用本机 X11

```bash
xhost +SI:localuser:root
```

### 7.3 启动 RViz Docker

先确认显示号：

```bash
echo "$DISPLAY"
```

当前通常为：

```text
:1
```

启动：

```bash
docker rm -f odin1-rviz 2>/dev/null || true

docker run --rm --name odin1-rviz \
  --network host \
  --add-host ubuntu:192.168.123.164 \
  -e ROS_MASTER_URI=http://192.168.123.164:11311 \
  -e ROS_IP=192.168.123.222 \
  -e DISPLAY=:1 \
  -e DISABLE_ROS1_EOL_WARNINGS=1 \
  -e QT_X11_NO_MITSHM=1 \
  -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
  -v /tmp/odin1_colored_initialpose.rviz:/config/odin1_colored_initialpose.rviz:ro \
  osrf/ros:noetic-desktop-full \
  bash -lc 'source /opt/ros/noetic/setup.bash && exec rviz -d /config/odin1_colored_initialpose.rviz'
```

`--add-host` 很重要，因为 G1 ROS 节点可能把自己注册为：

```text
ubuntu
```

如果缺少这一项，RViz 可能报：

```text
Couldn't find an AF_INET address for [ubuntu]
```

### 7.4 RViz 基本设置

在 RViz 中设置：

```text
Global Options
└── Fixed Frame: map
```

添加地图：

```text
Add
→ By topic
→ /odin1/relocalization_map
→ PointCloud2
```

推荐俯视：

```text
Views
→ Type
→ TopDownOrtho
```

静态地图必须使用真实 RGB：

```text
Odin Relocalization Map
├── Channel Name: rgb
├── Color Transformer: RGB8
└── Use rainbow: false
```

如果下拉列表中没有 `RGB8`，检查 `/odin1/relocalization_map/fields` 是否真的包含
`rgb`；只修改 RViz 配置无法给 XYZ-only 点云创造真实颜色。

---

## 8. 模式一：手动初始位姿重定位

适用于：

- 大致知道机器人在地图的哪个房间、路口或走廊段；
- 知道机器人的正前方；
- 希望缩小 Odin 搜索范围；
- 地图较大或存在重复结构。

### 8.1 停止当前 Odin 驱动

```bash
ssh unitree@192.168.123.164 \
  '/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh'
```

`init_pos` 必须在 Odin 开流前设置，所以不能只在已经运行的驱动中重新画箭头。

### 8.2 在 RViz 画箭头

在 RViz 顶部选择：

```text
2D Pose Estimate
```

也可以按键盘：

```text
P
```

操作：

```text
在机器人当前位置按住鼠标左键
→ 朝 Odin1/G1 的实际正前方拖动
→ 松开鼠标左键
```

含义：

```text
按下位置 = x、y
拖动方向 = yaw
箭头长度 = 无物理意义
```

尽量满足：

```text
位置误差 < 1 m
朝向误差 < 10°
```

如果 Odin1 的安装方向与 G1 机头存在固定偏角，应按 Odin 算法使用的传感器前向画，而不是简单按 G1 机头画。

### 8.3 读取捕获位姿

```bash
ssh unitree@192.168.123.164 \
  'cat /home/unitree/odin_ws_0.13.1/maps/rviz_initialpose.yaml'
```

示例：

```yaml
frame_id: map
custom_init_pos:
- -0.8455345630645752
- 0.4112092852592468
- 0.0
- 0.0
- 0.0
- 0.006726063829537006
- 0.9999773797768433
source_topic: /initialpose
```

对应关系：

```text
position.x     → custom_init_pos[0]
position.y     → custom_init_pos[1]
position.z     → custom_init_pos[2]
orientation.x  → custom_init_pos[3]
orientation.y  → custom_init_pos[4]
orientation.z  → custom_init_pos[5]
orientation.w  → custom_init_pos[6]
```

### 8.4 Z 高度注意事项

RViz 的 `2D Pose Estimate` 固定生成：

```text
z  = 0
qx = 0
qy = 0
```

这意味着它只设置：

```text
x、y、yaw
```

但 `z=0` 不一定代表物理地面。Odin/Q9000 的 `map` 原点通常接近建图启动时的传感器坐标，所以：

```text
传感器轨迹可能在 z≈0
地面可能在 z≈-传感器高度
```

例如 `big_meeting2` 中某次实际检查得到：

```text
附近地面约 z=-1.28 m
初始传感器位姿 z=0
附近天花板约 z=+3.22 m
```

这种情况下 `z=0` 是合理的传感器高度，并不是把箭头放到地面里。

如果是多楼层、楼梯或斜坡场景，应根据原始轨迹或地图侧视图手动设置正确的：

```text
z、roll、pitch
```

完整格式始终是：

```text
[x, y, z, qx, qy, qz, qw]
```

### 8.5 备份并修改配置

登录 G1：

```bash
ssh unitree@192.168.123.164
```

备份：

```bash
CFG=/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml
cp -a "$CFG" "${CFG}.bak_$(date +%Y%m%d_%H%M%S)_before_manual_relocalization"
```

编辑：

```bash
nano "$CFG"
```

设置：

```yaml
register_keys:
  custom_map_mode: 2

  custom_init_pos:
    [x, y, z, qx, qy, qz, qw]

  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 45.0

  relocalization_map_abs_path:
    "/home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin"
```

驱动 `0.13.1` 已验证支持 `custom_init_pose_search_radius` 和 `custom_init_pose_max_rot_deg`。

建议范围：

| 粗定位精度 | 位置搜索半径 | 朝向搜索范围 |
|---|---:|---:|
| 位置和方向较准确 | `2.0`～`4.0 m` | `15°`～`45°` |
| 位置误差约 4～5 m | `6.0`～`8.0 m` | `45°`～`90°` |
| 只知道大概区域和方向 | 不超过 `10.0 m` | 最多 `180°` |

重复走廊中应尽量缩小搜索范围，避免相似结构导致错误匹配或长时间不收敛。

`2026-07-29` 在 `big_meeting2.bin` 上已经验证成功的完整粗位姿配置：

```yaml
register_keys:
  custom_map_mode: 2
  custom_init_pos:
    [-0.8455345630645752, 0.4112092852592468, 0.0,
     0.0, 0.0, 0.006726063829537006, 0.9999773797768433]
  custom_init_pose_search_radius: 4.0
  custom_init_pose_max_rot_deg: 45.0
  relocalization_map_abs_path: "/home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin"
```

该次启动后约 16 秒完成设备连接、参数下发、地图确认、开流和重定位，日志最终出现：

```text
ros_driver_version:0.13.1
soc_version: V0.13.3
Relocalization map set successfully
relocalization success!
```

### 8.6 启动重定位

```bash
/home/unitree/odin_ws_0.13.1/scripts/start_odin_relocalization.sh
```

脚本会输出：

```text
Odin1 relocalization started.
PID: ...
Log: /home/unitree/odin_ws_0.13.1/log/relocalization/relocalization_....log
```

`start_odin_relocalization.sh` 启动后的完整执行顺序为：

```text
启动 ROS Master
→ 加载 Odin ROS Driver 0.13.1
→ 设置已有粗略位姿
→ 设置 4 米 / 45° 搜索范围
→ 加载 big_meeting2.bin
→ 启动 Odin1 数据流
→ 开始重定位
```

对应的关键配置为：

```yaml
custom_map_mode: 2
custom_init_pose_search_radius: 4.0
custom_init_pose_max_rot_deg: 45.0
relocalization_map_abs_path: "/home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin"
```

注意：脚本输出“已启动”只表示后台进程创建成功。最终仍应通过日志中的 `relocalization success!` 或有效的 `map → odom` TF 判断是否真正完成重定位。

### 8.7 检查状态

```bash
/home/unitree/odin_ws_0.13.1/scripts/check_odin_relocalization.sh
```

查看日志：

```bash
LOG=$(cat /tmp/odin_relocalization_0131_log_path)
tail -f "$LOG"
```

只看关键行：

```bash
grep -E \
  'init_pos|Custom map mode|Relocalization map set successfully|relocalization success|fail|error' \
  "$LOG"
```

检查 TF：

```bash
source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash
rosrun tf tf_echo map odom
```

### 8.8 手动模式重试

如果箭头画错：

```text
停止 Odin 驱动
→ 在 RViz 重新画箭头
→ 读取新的 rviz_initialpose.yaml
→ 修改 control_command.yaml
→ 重新启动 Odin
```

安全停止：

```bash
/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh
```

---

## 9. 模式二：自动重定位

适用于：

- 不知道机器人在地图中的位置；
- 希望 Odin 根据当前观测自动全图搜索；
- 场景具有足够明显且唯一的几何或视觉特征。

自动模式仍然使用：

```yaml
custom_map_mode: 2
```

区别是把 `custom_init_pos` 设置为默认单位位姿：

```yaml
custom_init_pos: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0]
```

官方 `0.13.1` 重定位指南将单位位姿作为自动搜索用法。当前 `big_meeting2` 已验证成功的是“给定粗位姿”模式；自动模式可以启动和加载地图，但尚未在这张大地图上验证到成功，因此优先使用手动粗位姿。

### 9.1 停止当前驱动

```bash
ssh unitree@192.168.123.164 \
  '/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh'
```

### 9.2 备份并修改配置

```bash
ssh unitree@192.168.123.164

CFG=/home/unitree/odin_ws_0.13.1/src/odin_ros_driver/config/control_command.yaml
cp -a "$CFG" "${CFG}.bak_$(date +%Y%m%d_%H%M%S)_before_auto_relocalization"
nano "$CFG"
```

设置：

```yaml
register_keys:
  custom_map_mode: 2
  custom_init_pos: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0]
  custom_init_pose_search_radius: 10.0
  custom_init_pose_max_rot_deg: 180.0
  relocalization_map_abs_path: "/home/unitree/odin_ws_0.13.1/maps/big_meeting2.bin"
```

### 9.3 启动

```bash
/home/unitree/odin_ws_0.13.1/scripts/start_odin_relocalization.sh
```

### 9.4 验证设备实际收到的是自动模式参数

```bash
LOG=$(cat /tmp/odin_relocalization_0131_log_path)

grep -E \
  'Loaded custom parameter|Successfully set custom parameter|Custom map mode|Relocalization map set successfully' \
  "$LOG"
```

应该看到：

```text
init_pos = [0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 1.0000]
init_pose_search_radius = 10.0000
init_pose_max_rot_deg = 180.0000
Custom map mode: 2
Relocalization map set successfully
```

### 9.5 检查是否成功

与手动模式相同：

```bash
grep 'relocalization success!' "$LOG"
```

以及：

```bash
source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash
rosrun tf tf_echo map odom
```

自动模式可能比手动模式慢，因为搜索范围更大。

---

## 10. 打开真实彩色静态地图和 Odin1 实时点云

静态重定位地图和实时观测是两条不同链路。

静态地图：

```text
/odin1/relocalization_map
frame_id: map
```

实时彩色点云：

```text
/odin1/cloud_slam
frame_id: odom
fields: x, y, z, rgb
```

实时相机：

```text
/odin1/image
```

重定位成功后，使用本机当前工作区的彩色实时定位模板：

```bash
cp \
  /home/libofan/repository/manifoldtech/odin_ws_0.13.1/src/odin_ros_driver/config/odin1_colored_live_localization.rviz \
  /tmp/odin1_colored_live_localization.rviz
```

启动：

```bash
docker rm -f odin1-live-rviz 2>/dev/null || true

docker run --rm --name odin1-live-rviz \
  --network host \
  --add-host ubuntu:192.168.123.164 \
  -e ROS_MASTER_URI=http://192.168.123.164:11311 \
  -e ROS_IP=192.168.123.222 \
  -e DISPLAY=:1 \
  -e DISABLE_ROS1_EOL_WARNINGS=1 \
  -e QT_X11_NO_MITSHM=1 \
  -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
  -v /tmp/odin1_colored_live_localization.rviz:/config/odin1_colored_live_localization.rviz:ro \
  osrf/ros:noetic-desktop-full \
  bash -lc 'source /opt/ros/noetic/setup.bash && exec rviz -d /config/odin1_colored_live_localization.rviz'
```

彩色实时定位配置会显示：

- `/odin1/relocalization_map`：真实 RGB 静态地图；
- `/odin1/cloud_slam`：实时 RGB 点云；
- `/odin1/odometry`、`/odin1/path` 和 TF；
- Fixed Frame：`map`。

在重定位成功前，实时点云不能可靠叠加到静态 `map` 地图，因为还没有：

```text
map → odom
```

不要为了可视化而发布假的 `map → odom`，否则会干扰真实算法结果的判断。

如果重定位尚未成功，只想诊断 Odin1 是否有实时点云和相机数据，可以临时使用
官方 `odin_ros.rviz`，并将 Fixed Frame 设为 `odom`。这是传感器诊断界面，不是
静态地图定位界面，因此不替代真实彩色地图流程。

---

## 11. 一眼判断当前状态

登录 G1 后，可使用下面的简单监视循环：

```bash
source /opt/ros/noetic/setup.bash
source /home/unitree/odin_ws_0.13.1/devel/setup.bash

while true; do
  clear
  date

  LOG=$(cat /tmp/odin_relocalization_0131_log_path 2>/dev/null || true)

  if ! pgrep -f '[h]ost_sdk_sample' >/dev/null; then
    echo 'ODIN1: OFFLINE'
  elif [ -n "$LOG" ] && grep -q 'relocalization success!' "$LOG"; then
    echo 'ODIN1: RELOCALIZATION SUCCESS'
  elif timeout 1 rosrun tf tf_echo map odom 2>/dev/null | grep -q Translation; then
    echo 'ODIN1: RELOCALIZATION SUCCESS'
  else
    echo 'ODIN1: RELOCALIZING...'
  fi

  sleep 1
done
```

停止监视：

```text
Ctrl-C
```

---

## 12. 常见现象与原因

### 12.1 地图上传成功但一直没有 `map → odom`

表现：

```text
Relocalization map set successfully
Device ready and streams activated
```

但没有：

```text
relocalization success!
```

可能原因：

- 初始 `x、y` 超出原始轨迹附近约 1 米；
- 初始 yaw 误差超过约 10°；
- Odin1 安装前向与 G1 机头方向不一致；
- Z 高度或楼层不正确；
- 当前场景与建图时变化较大；
- 机器人不在该地图覆盖区域；
- 地图由非原生点云转换或合并而来，缺少有效关键帧/描述信息；
- 当前区域结构重复，缺乏唯一特征；
- 当前视角与原始建图轨迹差异较大。

### 12.2 自动和手动都无法配准

如果满足以下条件：

- 手动 `init_pos` 已成功写入；
- 自动模式也试过；
- 地图上传成功；
- 点云、IMU、里程计频率正常；
- 长时间没有 `map → odom`；

则应重点检查：

1. 地图与当前区域是否真的对应；
2. 地图是否由 Q9000/Odin 原生 SLAM 模式直接保存；
3. 地图是否经过了只保留 XYZ 的转换或不可靠合并；
4. 当前环境与建图环境是否变化过大；
5. 是否需要使用 Q9000 重新建图。

### 12.3 RViz 报 `Unknown frame map`

重定位成功前没有 `map → odom` 时，实时 `odom` 点云无法转换到 `map`，这是预期现象。

静态地图本身仍可以显示，因为它的消息就是：

```text
frame_id: map
```

### 12.4 RViz 看不到远端点云

检查：

```bash
rostopic info /odin1/relocalization_map
```

如果发布者 URI 使用：

```text
http://ubuntu:端口/
```

本机 Docker 必须添加：

```text
--add-host ubuntu:192.168.123.164
```

### 12.5 静态地图没有真实颜色

`MAPV0001` 经当前官方转换器生成的 PLY 只有 XYZ，这是算法地图的正常限制，
但不再是标准 RViz 的结束状态。

检查是否已经生成并发布：

```text
${MAP_NAME}_colored_rviz.pcd
FIELDS x y z rgb
Color Transformer: RGB8
```

如果有 `rgb` 但颜色像高饱和噪点，说明可能误用了在线颜色缓存。应回到原始建图
工程，选择 OfflineRender/优化后缓存。`yinhe_square` 的实际案例中，`.lx` 颜色
不合格，最终使用 `c.bin`。完整诊断见
[真实彩色地图 RViz 手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)。

### 12.6 SSH 能连端口但握手超时

可能是 G1 电脑负载过高、网络瞬时异常或机器人正在关机/重启。

检查：

```bash
ping 192.168.123.164
ssh -vv unitree@192.168.123.164
```

不要在 G1 上同时运行多个大文件转换、多个 RViz、多个 Odin 驱动或多个全量点云解析任务。

---

## 13. 重新使用 Q9000 建图时的建议

如果确认需要重建地图：

1. 使用 Q9000/Odin 原生 SLAM 模式建图；
2. 保证相机镜头和 dToF 视野无遮挡；
3. 使用稳定光照，避免强反光和严重过曝；
4. 经过墙角、门口、路口和不对称结构；
5. 重要区域从多个方向采集；
6. 长走廊中增加回看和横向视角；
7. 完成闭环后再保存；
8. 直接保存原生 `MAPV0001 .bin`；
9. 首先测试未经合并的单张原生地图；
10. 单图重定位成功后，再验证地图合并流程。

不要走以下链路生成导航地图：

```text
CloudCompare CCB2
→ PLY/PCD
→ 再包装成 MAPV0001
```

PLY/PCD 适合可视化，但通常不能恢复原生地图中的关键帧、轨迹和描述信息。

---

## 14. 停止和清理

### 14.1 停止 Odin 驱动

```bash
ssh unitree@192.168.123.164 \
  '/home/unitree/odin_ws_0.13.1/scripts/stop_odin_relocalization.sh'
```

### 14.2 停止地图 UI

如果地图 UI 在前台运行：

```text
Ctrl-C
```

如果此前以后台方式启动并保存了 PID：

```bash
PID=$(cat /tmp/odin_map_ui_roslaunch.pid)
kill -TERM -- "-$PID"
```

### 14.3 停止本机 Docker RViz

```bash
docker rm -f odin1-rviz odin1-live-rviz 2>/dev/null || true
```

### 14.4 撤销 X11 授权

所有 RViz 工作结束后执行：

```bash
xhost -SI:localuser:root
```

---

## 15. 最短操作清单

### 15.1 手动模式

```text
1. 检查 MAPV0001 地图
2. 上传 BIN，转换坐标参考 PLY
3. 从优化后颜色缓存生成并上传真实彩色 PCD
4. 停止 Odin 驱动
5. 启动彩色地图发布和 initialpose 捕获
6. 本机用 RGB8 配置打开地图 RViz
7. 2D Pose Estimate 画位置和朝向
8. 读取 rviz_initialpose.yaml
9. 写入 control_command.yaml
10. custom_map_mode = 2
11. 设置 init_pos、搜索半径和旋转范围
12. 地图路径指向原始 BIN
13. 启动新工作区 start_odin_relocalization.sh
14. 等待 relocalization success! 和 map → odom
```

### 15.2 自动模式

```text
1. 停止 Odin 驱动
2. custom_map_mode = 2
3. custom_init_pos = [0, 0, 0, 0, 0, 0, 1]
4. 使用较宽的搜索范围，例如 10 m / 180°
5. 地图路径指向原始 BIN
6. 启动新工作区 start_odin_relocalization.sh
7. 等待 relocalization success! 和 map → odom
```

自动模式在当前 `big_meeting2` 大地图上尚未验证到成功；如果知道大概位置，应优先使用手动粗位姿模式。

### 15.3 判断失败时不要混淆

```text
地图上传成功
≠
重定位成功
```

最终始终以：

```text
relocalization success!
```

和：

```text
map → odom
```

作为成功判据。
