# Odin1 操作文档入口

本目录维护两套互相独立的 Odin1 部署拓扑。操作前先确认 Odin1 的 USB 线实际接在哪台电脑上；同一个物理 Odin1 不能同时由两套 Driver 访问。

所有拓扑打开 RViz 静态地图时，都必须先阅读：

[Odin1 真实彩色地图 RViz 操作手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)

真实彩色 `x/y/z/rgb` PCD 和 `RGB8` 是默认显示规范；XYZ-only PLY、固定黑白和
按 Z 高度生成的彩虹色只允许用于临时诊断。

## 选择正确的文档

### Odin1 直接连接本机

```text
Ubuntu 24.04 本机
└── Docker / ROS1 Noetic
    └── USB 3.x
        └── Odin1
```

使用：

[Odin1 本机 USB 直连操作手册](ODIN1_DIRECT_HOST_GUIDE.md)

适用情况：

- 本机 `lsusb` 能看到 `2207:0019`；
- Odin1 USB 线没有接到 G1；
- Driver、ROS Master 和 RViz 都由本机 Docker 运行；
- 地图位于 `/home/libofan/repository/manifoldtech/odin_ws_0.13.1/maps`。

### Odin1 安装在宇树 G1 上

```text
本机
└── Ethernet / SSH / ROS1
    └── G1 PC2
        └── USB 3.x
            └── Odin1
```

使用：

[Odin1 经宇树 G1 间接连接的重定位操作手册](ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md)

适用情况：

- G1 上的 `lsusb` 能看到 `2207:0019`；
- 本机通过 `unitree@192.168.123.164` 管理 G1；
- Driver 和 ROS Master 在 G1 上运行；
- 本机只运行远程 RViz；
- 地图位于 `/home/unitree/odin_ws_0.13.1/maps`。

## 快速判断当前拓扑

本机执行：

```bash
lsusb -d 2207:0019
```

有输出：优先阅读本机直连手册。

没有输出时检查 G1：

```bash
ssh unitree@192.168.123.164 'lsusb -d 2207:0019'
```

G1 有输出：阅读经 G1 间接连接手册。

两边都没有输出：检查 Odin1 供电、USB 线、接口和设备是否完全上电。

## 公共原则

### 固件和 Driver

当前验证组合：

```text
Odin1 firmware: 0.13.3
Odin ROS Driver: 0.13.1
Official commit: 93592682573597e6ccb27fdb898689e4dadab696
```

已经是 0.13.3 时不重复刷写固件。版本较低时根据厂商规则选择升级工具；升级前必须停止所有 Driver。

### 地图格式

算法地图必须是原生：

```text
MAPV0001 .bin
```

PLY/PCD 只用于 RViz、CloudCompare 或 Open3D 可视化，不能替代 Odin1 重定位使用的 BIN。

### RViz 真实彩色地图

标准静态地图话题必须包含：

```text
x、y、z、rgb
frame_id = map
```

RViz 必须使用：

```text
Color Transformer = RGB8
```

标准脚本缺少 `${MAP_NAME}_colored_rviz.pcd` 时会明确报错，不会静默退回
`AxisColor`。完整流程见
[真实彩色地图手册](ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)。

### 真正的重定位成功

以下只表示地图传输成功：

```text
Relocalization map set successfully
```

真正成功必须看到：

```text
relocalization success!
```

或能持续查询：

```text
map -> odom
```

### 禁止同时运行两个 Driver

操作前检查：

```bash
docker ps --format '{{.Names}}' | grep odin1-direct-driver
ssh unitree@192.168.123.164 "pgrep -af '[h]ost_sdk_sample'"
```

如果 Odin1 接在本机，停止 G1 Driver；如果 Odin1 接在 G1，停止本机容器。USB 连接在哪台机器上，Driver 就只能在哪台机器上运行。

## 从 G1 切换到本机

1. 停止 G1 Driver；
2. Odin1 完全断电；
3. 从 G1 拔下 USB；
4. USB 3.x 直连本机；
5. 给 Odin1 上电；
6. 本机确认 `lsusb -t` 为 `5000M`；
7. 按本机直连手册启动。

## 从本机切换回 G1

1. 执行本机 `odin_ws_0.13.1/scripts/stop_all.sh`；
2. 确认本机没有 `odin1-direct-*` 容器；
3. Odin1 完全断电；
4. 将 USB 接回 G1；
5. 给 Odin1 上电；
6. G1 确认 `lsusb -t` 为 USB 3.x；
7. 按经 G1 间接连接手册启动。
