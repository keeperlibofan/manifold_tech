# Odin1 本机 USB 直连操作手册

本文档适用于 Odin1 通过 USB 3.x 直接连接本机的部署方式。宿主机保持 Ubuntu 24.04，不原生安装 ROS1；Odin ROS Driver、ROS Master 和 RViz 统一运行在 ROS1 Noetic Docker 中。

如果 Odin1 安装在宇树 G1 上，请改用 [Odin1 经宇树 G1 间接连接的重定位操作手册](ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md)。

本手册所有 RViz 地图操作都遵循
[Odin1 真实彩色地图 RViz 操作手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)。后续标准
入口不再打开 XYZ-only、固定黑白或 Z 高度伪彩色地图。

## 1. 已验证环境

2026-07-31 实际验证结果：

| 项目 | 值 |
|---|---|
| 宿主机 | Ubuntu 24.04.4 LTS，x86_64 |
| 宿主机 ROS | 不安装 |
| Docker ROS | ROS1 Noetic |
| Docker image | `manifoldtech/odin1-noetic:0.13.1` |
| Odin ROS Driver | `0.13.1` |
| 官方提交 | `93592682573597e6ccb27fdb898689e4dadab696` |
| Odin1 firmware | `0.13.3` |
| Odin1 VID:PID | `2207:0019` |
| Odin1 serial | `6dc033768b3640d0` |
| USB | 3.2，实际 `5000M` |
| 显示器 | `DISPLAY=:1` |

固件内部版本：

```text
kernel_version: V5.10.209
mcu_version: V1.5.2
soc_version: V0.13.3
Daemon_proc_version: V0.6.1
slam_version: V0.12.1
```

## 2. 物理和软件拓扑

```text
Ubuntu 24.04 本机
├── /dev/bus/usb
│   └── Odin1 2207:0019
├── exported_map
├── odin_ws_0.13.1
└── Docker host network
    ├── odin1-direct-map-ui
    │   ├── roscore
    │   ├── 静态地图发布
    │   └── /initialpose 捕获
    ├── odin1-direct-driver
    │   └── host_sdk_sample
    └── odin1-direct-rviz
        └── RViz
```

同一个物理 Odin1 不能同时由 G1 Driver 和本机 Driver 访问。

## 3. 目录结构

```text
/home/libofan/repository/manifoldtech
├── config/99-odin-usb.rules
├── docker/odin1-noetic/Dockerfile
├── exported_map
│   ├── yinhe_square.bin
│   ├── yinhe_square_colored_full.ply
│   └── yinhe_square_colored_rviz.pcd
├── firmware/odin1/0.13.3
│   ├── odin1_firmware_update_0.13.3.tar.gz
│   ├── odin1_firmware_update_tool_0.4.9_amd64
│   ├── odin1_firmware_update_tool_0.5.0_amd64
│   ├── odin1固件升级工具使用说明.pdf
│   └── SHA256SUMS
├── odin_ws_0.13.1
│   ├── src/odin_ros_driver
│   ├── maps
│   ├── tools/map_to_ply_amd64
│   ├── logs
│   ├── runtime
│   └── scripts
└── tests
```

## 4. 第一次部署

### 4.1 USB 检查

```bash
lsusb -d 2207:0019
lsusb -t
```

正确结果应包含：

```text
2207:0019
5000M
```

检查 USB 描述符：

```bash
lsusb -d 2207:0019 -v | grep bcdUSB
```

应为：

```text
bcdUSB 3.20
```

低于 USB 3.0 时不要启动建图或重定位，先更换线缆、接口并给 Odin1 重新上电。

### 4.2 安装 udev 规则

项目已准备：

```text
/home/libofan/repository/manifoldtech/config/99-odin-usb.rules
```

内容：

```text
SUBSYSTEM=="usb", ATTR{idVendor}=="2207", ATTR{idProduct}=="0019", MODE="0666", GROUP="plugdev"
```

需要一次管理员权限：

```bash
sudo install -m 0644 \
  /home/libofan/repository/manifoldtech/config/99-odin-usb.rules \
  /etc/udev/rules.d/99-odin-usb.rules

sudo udevadm control --reload-rules
sudo udevadm trigger \
  --subsystem-match=usb \
  --attr-match=idVendor=2207 \
  --attr-match=idProduct=0019
```

断电重连 Odin1 后检查：

```bash
ls -l /dev/bus/usb/$(lsusb -d 2207:0019 | awk '{print $2"/"substr($4,1,3)}')
```

### 4.3 构建 Docker 镜像和 Driver

```bash
cd /home/libofan/repository/manifoldtech
./odin_ws_0.13.1/scripts/build_driver.sh
```

该脚本会：

1. 构建 `manifoldtech/odin1-noetic:0.13.1`；
2. 将 `odin_ws_0.13.1` 挂载为 `/ws`；
3. 执行 ROS1 `catkin_make`；
4. 验证 x86-64 `host_sdk_sample`。

检查：

```bash
docker image inspect manifoldtech/odin1-noetic:0.13.1
file odin_ws_0.13.1/devel/lib/odin_ros_driver/host_sdk_sample
```

## 5. 固件检查和升级策略

### 5.1 不使用升级工具探测版本

厂商 `0.5.0` 工具没有独立只读查询参数；传入固件包后会进入升级流程。因此先用 Driver 的里程计模式读取版本。

确认配置：

```yaml
custom_map_mode: 0
relocalization_map_abs_path: ""
```

启动：

```bash
cd /home/libofan/repository/manifoldtech
./odin_ws_0.13.1/scripts/start_driver.sh
docker logs -f odin1-direct-driver
```

查版本：

```bash
docker logs odin1-direct-driver 2>&1 | grep -E \
  'ros_driver_version|kernel_version|mcu_version|soc_version|Daemon_proc_version|slam_version'
```

如果是：

```text
ros_driver_version:0.13.1
soc_version: V0.13.3
```

不重新刷写。

### 5.2 只有低版本才升级

升级前停止：

```bash
./odin_ws_0.13.1/scripts/stop_all.sh
docker ps --format '{{.Names}}' | grep odin1-direct || true
```

工具选择：

```text
当前固件 <= 0.12.4          使用 0.4.9
当前固件 >= 0.13.0 < 0.13.3 使用 0.5.0
当前固件 = 0.13.3           不升级
当前固件 > 0.13.3           不自动降级
```

进入固件目录验证：

```bash
cd /home/libofan/repository/manifoldtech/firmware/odin1/0.13.3
sha256sum -c SHA256SUMS
```

升级示例：

```bash
sudo ./odin1_firmware_update_tool_0.5.0_amd64 \
  odin1_firmware_update_0.13.3.tar.gz
```

只以最后打印新版本且退出码为 0 判断成功。升级成功后必须完全断电再上电，再用 Driver 复核。

## 6. 验证实时数据

启动里程计模式后：

```bash
docker exec odin1-direct-driver bash -lc '
  source /opt/ros/noetic/setup.bash
  rostopic list | grep ^/odin1/
'
```

当前已经验证：

```text
/odin1/image/compressed
/odin1/image
/odin1/imu
/odin1/cloud_raw
/odin1/cloud_slam
/odin1/cloud_render
/odin1/odometry
/odin1/odometry_highfreq
/odin1/path
/tf
```

不要 `rostopic echo` 整帧图像或点云。只检查 header：

```bash
docker exec odin1-direct-driver bash -lc '
  source /opt/ros/noetic/setup.bash
  rostopic echo -n 1 /odin1/cloud_slam/header
  rostopic echo -n 1 /odin1/odometry/header
'
```

## 7. 准备算法地图和真实彩色 RViz 地图

以下使用已经完整验证的 `yinhe_square` 为例。地图名只写 basename，不带扩展名：

```bash
MAP_NAME=yinhe_square
ROOT=/home/libofan/repository/manifoldtech
WS="$ROOT/odin_ws_0.13.1"
```

检查算法地图：

```bash
head -c 8 "$ROOT/exported_map/${MAP_NAME}.bin"
sha256sum "$ROOT/exported_map/${MAP_NAME}.bin"
```

文件头必须为：

```text
MAPV0001
```

复制到运行目录并生成几何参考 PLY：

```bash
cp --reflink=auto --preserve=mode,timestamps \
  "$ROOT/exported_map/${MAP_NAME}.bin" \
  "$WS/maps/${MAP_NAME}.bin"

"$WS/tools/map_to_ply_amd64" \
  "$WS/maps/${MAP_NAME}.bin" \
  "$WS/maps/${MAP_NAME}.ply"
```

职责必须分开：

```text
${MAP_NAME}.bin
└── Odin1 重定位算法

${MAP_NAME}.ply
└── 算法地图几何边界和坐标参考，不作为标准 RViz 显示

${MAP_NAME}_colored_rviz.pcd
└── RViz 真实彩色显示、画箭头和实时定位
```

### 7.1 生成真实彩色点云

`yinhe_square` 直接运行：

```bash
cd "$ROOT"
./odin_ws_0.13.1/scripts/export_yinhe_square_colored_map.sh
```

脚本从优化后的：

```text
project/yinhesquare-20260730-185444/c.bin
```

生成：

```text
exported_map/yinhe_square_colored_full.ply
exported_map/yinhe_square_colored_rviz.pcd
```

不要使用该工程的 `.lx` 作为最终彩色源；它虽然有 RGB 字段，但实际显示为高饱和
彩色噪点。其他地图如何选择颜色缓存、转换和验证，见
[真实彩色地图 RViz 手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)。

### 7.2 创建地图专用彩色 RViz 配置

```bash
cp \
  "$WS/src/odin_ros_driver/config/odin1_colored_initialpose.rviz" \
  "$WS/src/odin_ros_driver/config/${MAP_NAME}_colored_initialpose.rviz"

cp \
  "$WS/src/odin_ros_driver/config/odin1_colored_live_localization.rviz" \
  "$WS/src/odin_ros_driver/config/${MAP_NAME}_colored_live_localization.rviz"
```

模板已经设置：

```text
Fixed Frame: map
Channel Name: rgb
Color Transformer: RGB8
```

只需要按地图范围修改 `Focal Point` 与 `Distance`。不要改回 `AxisColor`。

当前 `yinhe_square` 已验证：

```text
完整彩色 PLY: 30,233,968 点，约 453.5 MB
RViz 彩色 PCD: 409,972 点，约 6.56 MB
PCD fields: x、y、z、rgb
point_step: 16
frame_id: map
```

## 8. 在 RViz 画粗略初始位姿

先停止 Driver，但保留 Odin1 电源：

```bash
docker rm -f odin1-direct-driver 2>/dev/null || true
```

标准入口会同时启动真实彩色地图发布、捕获节点和 RViz：

```bash
cd /home/libofan/repository/manifoldtech
MAP_NAME=yinhe_square
./odin_ws_0.13.1/scripts/start_map_ui.sh "$MAP_NAME"
```

该入口强制使用：

```text
exported_map/${MAP_NAME}_colored_rviz.pcd
config/${MAP_NAME}_colored_initialpose.rviz
```

缺少任一文件时会报错退出，不会退回黑白或高度伪彩色。

检查：

```bash
docker exec odin1-direct-map-ui bash -lc '
  source /opt/ros/noetic/setup.bash
  rosnode list
  rostopic info /odin1/relocalization_map
'
```

应看到：

```text
/odin_relocalization_map_publisher
/odin_initialpose_capture
/rviz_...
```

在 RViz 顶部选择：

```text
2D Pose Estimate
```

操作：

1. 在 Odin1 当前大概位置按住左键；
2. 朝 Odin1 传感器本身的实际正前方拖动；
3. 松开左键。

每张地图使用独立位姿文件：

```text
odin_ws_0.13.1/maps/${MAP_NAME}_initialpose.yaml
```

检查：

```bash
cat "odin_ws_0.13.1/maps/${MAP_NAME}_initialpose.yaml"
```

## 9. 应用位姿并启动重定位

```bash
cd /home/libofan/repository/manifoldtech
./odin_ws_0.13.1/scripts/apply_initialpose.py "$MAP_NAME"
```

该脚本会验证：

- `frame_id == map`；
- 七个数值全部有限；
- 四元数有效并归一化；
- 地图名不包含路径穿越字符。

然后写入：

```yaml
custom_map_mode: 2
custom_init_pose_search_radius: 4.0
custom_init_pose_max_rot_deg: 45.0
relocalization_map_abs_path: "/ws/maps/${MAP_NAME}.bin"
mapping_result_dest_dir: "/ws/maps"
```

启动：

```bash
./odin_ws_0.13.1/scripts/start_driver.sh
docker logs -f odin1-direct-driver
```

## 10. 判断重定位是否成功

只表示地图上传成功：

```text
Relocalization map set successfully
```

真正成功：

```text
relocalization success!
```

检查日志：

```bash
docker logs odin1-direct-driver 2>&1 | grep -E \
  'init_pos|Custom map mode|Relocalization map set|relocalization success|fail|ERROR|FATAL'
```

检查 TF：

```bash
docker exec odin1-direct-map-ui bash -lc '
  source /opt/ros/noetic/setup.bash
  rosrun tf tf_echo map odom
'
```

### 10.1 `ht3rdfloor` 的实际成功记录

这是 2026-07-31 的算法重定位历史记录，发生在“真实彩色 RViz 强制默认”规范
启用之前。它证明该 BIN 可以重定位，不表示当前已经为 `ht3rdfloor` 准备好
`${MAP_NAME}_colored_rviz.pcd`；再次打开该地图前仍需按彩色地图手册生成文件。

2026-07-31 使用：

```yaml
custom_init_pos:
  [0.2875858545303345, 1.4813318252563477, 0.0,
   0.0, 0.0, -0.03753971940686534, 0.9992951363170212]
custom_init_pose_search_radius: 4.0
custom_init_pose_max_rot_deg: 45.0
relocalization_map_abs_path: "/ws/maps/ht3rdfloor.bin"
```

结果：

```text
Detected USB version: 3.2
ros_driver_version:0.13.1
soc_version: V0.13.3
Relocalization map set successfully
Device ready and streams activated
relocalization success!
```

当时 `map -> odom`：

```text
Translation: [-0.195, -0.855, -0.778]
Quaternion:  [-0.013, -0.011, 0.002, 1.000]
Yaw:          0.292 degree
```

日志：

```text
odin_ws_0.13.1/logs/relocalization_ht3rdfloor_20260731_1518.log
```

## 11. 实时定位 RViz

重定位成功后：

```bash
./odin_ws_0.13.1/scripts/start_live_rviz.sh "$MAP_NAME"
```

显示：

- `/odin1/relocalization_map` 真实 RGB 静态地图；
- `/odin1/cloud_slam` 实时 RGB 点云；
- `/odin1/odometry`；
- `/odin1/path`；
- `map -> odom -> imu` TF；
- Odin1 当前姿态坐标轴。

RViz 的 Fixed Frame 必须是：

```text
map
```

## 12. 切换到另一张地图

假设切换到 `ht_zoulang`：

```bash
MAP_NAME=ht_zoulang

docker rm -f odin1-direct-driver odin1-direct-rviz odin1-direct-map-ui \
  2>/dev/null || true

./odin_ws_0.13.1/scripts/start_map_ui.sh "$MAP_NAME"
```

`start_map_ui.sh` 已经同时启动地图、位姿捕获和真实彩色 RViz，不再需要第二条
`start_rviz.sh` 命令。

画完箭头：

```bash
./odin_ws_0.13.1/scripts/apply_initialpose.py "$MAP_NAME"
./odin_ws_0.13.1/scripts/start_driver.sh
```

每张地图的文件互相隔离：

```text
${MAP_NAME}.bin
${MAP_NAME}.ply
${MAP_NAME}_colored_full.ply
${MAP_NAME}_colored_rviz.pcd
${MAP_NAME}_initialpose.yaml
${MAP_NAME}_colored_initialpose.rviz
${MAP_NAME}_colored_live_localization.rviz
```

## 13. 状态检查和停止

状态：

```bash
./odin_ws_0.13.1/scripts/status.sh
```

容器：

```bash
docker ps --filter name=odin1-direct \
  --format '{{.Names}}|{{.Status}}'
```

全部停止：

```bash
./odin_ws_0.13.1/scripts/stop_all.sh
```

停止后应不存在：

```text
odin1-direct-driver
odin1-direct-map-ui
odin1-direct-rviz
```

## 14. 常见问题

### 14.1 Driver 把 USB 3.2 误报成 USB 2.0

Driver 0.13.1 使用 `lsusb` 获取 `bcdUSB`。Docker 镜像必须安装：

```text
usbutils
```

本项目 Dockerfile 已包含。容器内检查：

```bash
docker run --rm \
  --device-cgroup-rule='c 189:* rmw' \
  -v /dev/bus/usb:/dev/bus/usb \
  manifoldtech/odin1-noetic:0.13.1 \
  lsusb -d 2207:0019 -v
```

### 14.2 `LIBUSB_ERROR_BUSY`

已有其他 Driver 或升级工具占用 Odin1：

```bash
docker ps --format '{{.Names}}' | grep odin1
ps -ef | grep '[h]ost_sdk_sample'
```

停止重复进程后再启动。

### 14.3 RViz 有 NVIDIA/DRI 警告

如果 RViz 仍能注册 ROS 节点并订阅点云，通常是容器回退到软件 OpenGL，不影响算法，但大地图显示可能占用较高 CPU。静态地图发布节点已使用 latched 单次发布，不会每隔数秒重复传输整图。

### 14.4 RViz 有地图但看不到实时点云

检查：

```bash
docker exec odin1-direct-map-ui bash -lc '
  source /opt/ros/noetic/setup.bash
  rostopic info /odin1/cloud_slam
  rosrun tf tf_echo map odom
'
```

没有 `map -> odom` 时，实时 `odom` 点云无法转换到 `map`，说明尚未真正重定位成功。

### 14.5 地图上传成功但一直无法定位

依次检查：

1. 当前区域是否属于这张地图；
2. 箭头位置是否接近原始轨迹；
3. Odin1 正前方是否画反；
4. 是否处于正确楼层；
5. `custom_init_pos` 是否来自当前地图专用 YAML；
6. 搜索范围是否合理；
7. 环境是否与建图时变化过大；
8. BIN 是否为原生 `MAPV0001`。

不要因为配准失败而重复刷同版本固件。

## 15. 切回 G1

1. 本机执行 `stop_all.sh`；
2. 确认没有 `odin1-direct-*` 容器；
3. Odin1 完全断电；
4. USB 从本机拔下并接回 G1；
5. Odin1 上电；
6. G1 执行 `lsusb -d 2207:0019`；
7. 使用经 G1 间接连接文档启动。

不能让 G1 和本机同时认为自己拥有 Odin1 USB。
