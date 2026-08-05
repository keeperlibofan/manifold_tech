# Odin1 本机直连 Docker 部署与双拓扑文档设计

## 状态

- 设计日期：2026-07-31
- 目标主机：`libofan-JIAOLONG-Series`
- 宿主机系统：Ubuntu 24.04.4 LTS，x86_64
- 连接方式：Odin1 通过 USB 3.x 直连本机
- Odin1 USB：VID:PID `2207:0019`
- Odin1 序列号：`6dc033768b3640d0`
- 当前链路：USB 3.2，5 Gbit/s
- 目标固件：0.13.3
- 目标驱动：Odin ROS Driver 0.13.1
- 官方驱动提交：`93592682573597e6ccb27fdb898689e4dadab696`
- 目标 ROS：Docker 内 ROS1 Noetic
- 用户确认：Docker + ROS1 Noetic + Driver 0.13.1；固件按需升级，同版本不重刷

## 目标

在不向 Ubuntu 24.04 宿主机原生安装 ROS1 Noetic 的前提下，为本机直连的 Odin1 建立可重复、可验证的 ROS1 Docker 运行环境。环境必须支持 Odin1 驱动启动、固件版本检查、按需固件升级、点云/图像/IMU/里程计/TF 验证、RViz、建图和重定位。

同时重构现有操作文档，明确区分以下两种物理拓扑：

1. 本机通过网络访问 G1 PC2，由 G1 PC2 通过 USB 连接 Odin1；
2. Odin1 通过 USB 直接连接本机，由本机 Docker 运行 ROS1 驱动和 RViz。

## 已核实的当前状态

### 宿主机

```text
Ubuntu 24.04.4 LTS
x86_64
未安装 /opt/ros/*
Docker 已安装
已有 osrf/ros:noetic-desktop-full 镜像
```

### Odin1 USB

```text
VID:PID: 2207:0019
Product: manifold hawk
Serial: 6dc033768b3640d0
bcdUSB: 3.20
实际链路: 5000M
```

### 固件资源

```text
/home/libofan/Documents/xwechat_files/wxid_adm7xhxkrvag21_10ea/msg/file/2026-07/
  odin1_firmware_update_pack_0.13.3_20260722_release.zip
```

压缩包包含：

```text
odin1_firmware_update_0.13.3.tar.gz
odin1_firmware_update_tool_0.4.9_amd64
odin1_firmware_update_tool_0.5.0_amd64
odin1固件升级工具使用说明.pdf
```

厂商说明规定：

- 当前固件不高于 0.12.4 时使用工具 0.4.9；
- 当前固件不低于 0.13.0 时使用工具 0.5.0；
- 工具没有独立的只读版本查询模式；
- 启动升级工具前必须停止 ROS Driver；
- 升级期间必须保持供电和 USB 稳定；
- 升级成功后必须完全断电再上电；
- 烧写期间出现一次 `LIBUSB_ERROR_NO_DEVICE` 可以是设备正常重启，只能以最终重新连接并打印新版本为成功依据。

### 官方驱动

```text
Repository: https://github.com/manifoldsdk/odin_ros_driver.git
Version: v0.13.1
Commit: 93592682573597e6ccb27fdb898689e4dadab696
Required firmware: >= 0.13.0
```

官方推荐 ROS1 Noetic 或 ROS2 Humble；Ubuntu 24.04 不属于官方原生支持环境。

## 部署方案比较

### 方案一：Docker 内 ROS1 Noetic（采用）

```text
Ubuntu 24.04 host
├── USB/udev
├── 固件升级工具（仅需要升级时运行）
├── 地图、配置和日志
└── Docker ROS1 Noetic
    ├── roscore
    ├── Odin ROS Driver 0.13.1
    ├── 地图发布与 initialpose 捕获
    └── RViz
```

优点：

- 复用已经在 G1 上验证过的 ROS1 话题、TF、配置和重定位脚本；
- 不污染 Ubuntu 24.04 宿主机；
- 本机已经缓存 Noetic Desktop Full 镜像；
- RViz 与驱动使用相同 ROS1 ABI；
- 容器镜像和启动脚本可以固定版本，便于重现。

代价：

- 必须正确处理 USB 热插拔权限、X11 和持久化目录；
- Docker 内的 ROS 节点需要统一网络环境。

### 方案二：Docker 内 ROS2 Humble（不采用）

优点：

- ROS2 Humble 属于官方推荐组合；
- 对未来 ROS2 系统更自然。

缺点：

- 现有 G1 操作层是 ROS1；
- `/initialpose` 捕获、地图发布、RViz 配置和启停脚本需要整体移植；
- 本次目标是尽快建立与已验证链路一致的直连环境，迁移成本没有直接收益。

### 方案三：Ubuntu 24.04 原生 ROS 环境（不采用）

原生 ROS1 Noetic 不支持 Ubuntu 24.04。原生 ROS2 Jazzy虽然匹配宿主机，但官方 Odin Driver 0.13.1 没有把 Jazzy列为正式支持组合，且需要额外兼容修改。该方案不适合作为当前稳定基线。

## 目录设计

本机 Odin1 直连资产统一放在当前项目目录，不复用 G1 的绝对路径：

```text
/home/libofan/repository/manifoldtech/
├── docker/odin1-noetic/
│   └── Dockerfile
├── odin_ws_0.13.1/
│   ├── src/odin_ros_driver/
│   ├── maps/
│   ├── logs/
│   ├── runtime/
│   └── scripts/
├── exported_map/
├── firmware/odin1/0.13.3/
├── docs/
│   ├── ODIN1_GUIDES.md
│   ├── ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md
│   └── ODIN1_DIRECT_HOST_GUIDE.md
└── tmp/
```

职责边界：

- `docker/odin1-noetic`：可重建的 ROS1 编译和运行环境；
- `odin_ws_0.13.1/src`：固定到官方 0.13.1 的驱动和本机操作层；
- `odin_ws_0.13.1/maps`：本机运行使用的 BIN、PLY 和 initialpose；
- `odin_ws_0.13.1/logs`：驱动、固件检查和验收日志；
- `firmware/odin1/0.13.3`：经过哈希验证的 AMD64 工具、升级包和厂商说明；
- `exported_map`：地图原始交付目录，不直接作为驱动运行时写入目录；
- `docs`：用户操作文档。

大文件不提交到 Git；文档记录来源、大小和 SHA-256。

## Docker 设计

### 镜像

基于：

```text
osrf/ros:noetic-desktop-full
```

目标镜像名：

```text
manifoldtech/odin1-noetic:0.13.1
```

镜像安装：

- `build-essential`
- `cmake`
- `git`
- `libusb-1.0-0-dev`
- `libyaml-cpp-dev`
- `libopencv-dev`
- `libssl-dev`
- `libeigen3-dev`
- ROS1 驱动需要的消息、TF、image transport 和 cv_bridge 依赖
- Python 3 YAML 支持
- 运行和诊断工具

驱动源码和地图不烘焙进镜像，使用宿主机挂载，避免每次改配置或切地图都重建镜像。

### USB

宿主机创建 udev 规则：

```text
SUBSYSTEM=="usb", ATTR{idVendor}=="2207", ATTR{idProduct}=="0019", MODE="0666", GROUP="plugdev"
```

容器使用：

```text
--device-cgroup-rule='c 189:* rmw'
-v /dev/bus/usb:/dev/bus/usb
```

该组合允许 Odin1 在固件/驱动触发重启并重新枚举为不同设备号后继续被容器访问。正常驱动容器不默认使用 `--privileged`。

### 网络

使用：

```text
--network host
ROS_MASTER_URI=http://127.0.0.1:11311
ROS_IP=127.0.0.1
```

驱动、地图节点和 RViz 均运行在本机 host network，避免 G1 场景中使用 `192.168.123.164`、`192.168.123.222` 或主机名 `ubuntu`。

### 图形界面

RViz 通过 X11 使用当前宿主机显示：

```text
DISPLAY=$DISPLAY
/tmp/.X11-unix:/tmp/.X11-unix
QT_X11_NO_MITSHM=1
```

优先使用宿主机 GPU/DRI；如驱动兼容性不稳定，允许回退到 llvmpipe，但必须在文档中说明性能影响。

## 驱动源码与定制层

官方源码固定到：

```text
93592682573597e6ccb27fdb898689e4dadab696
```

本机定制仅包含：

1. Docker 构建和启动脚本；
2. 本机绝对路径和持久化目录；
3. 地图发布节点；
4. `/initialpose` 捕获节点；
5. 里程计、建图、重定位模式切换；
6. 驱动启停和状态检查；
7. RViz 初始位姿和实时定位配置；
8. 本机部署测试。

不修改核心 SDK 和 C++ 数据处理代码，除非官方 0.13.1 在 x86_64 Docker 中出现可复现的兼容性问题。

## 固件处理设计

### 版本检查

不使用升级工具查询版本，因为厂商工具在传入升级包后会进入升级流程。

版本检查顺序：

1. 确认没有其他进程占用 Odin1 USB；
2. 使用 Driver 0.13.1 的里程计模式启动；
3. 从驱动启动日志提取：
   - SOC app version；
   - daemon version；
   - install version；
   - MCU version；
   - kernel version；
4. 驱动能够正常开流后停止驱动；
5. 记录检查结果和日志 SHA-256。

### 升级决策

- SOC app version = 0.13.3：不升级；
- SOC app version < 0.13.0：使用工具 0.4.9 升级到 0.13.3；
- SOC app version >= 0.13.0 且 < 0.13.3：使用工具 0.5.0 升级到 0.13.3；
- SOC app version > 0.13.3：停止操作，不自动降级；
- 版本无法可靠读取：先诊断 USB/驱动，不猜测版本并刷写。

### 升级要求

- ROS Driver、RViz 和所有可能访问 USB 的容器全部停止；
- 使用 AMD64 工具；
- 工具和升级包来自同一个厂商压缩包；
- 运行前验证文件 SHA-256；
- 升级过程完整记录；
- 仅以最终打印新版本和退出码 0 判定升级成功；
- 成功后要求 Odin1 完全断电再上电；
- 重新运行驱动完成版本与数据流复核。

## 分阶段运行与验收

### 阶段一：只验证设备与驱动

使用里程计模式：

```yaml
custom_map_mode: 0
```

验收：

- Driver 日志显示 0.13.1；
- Odin1 固件版本成功读取；
- USB 3.x 检查通过；
- `/odin1/image/compressed` 有当前消息；
- `/odin1/image` 有当前消息；
- `/odin1/imu` 有当前消息；
- `/odin1/cloud_raw` 有当前消息；
- `/odin1/cloud_slam` 有当前消息；
- `/odin1/odometry` 有当前消息；
- `/tf` 有 `odom -> imu` 或驱动实际使用的 Odin base frame；
- 节点持续运行，不出现固件不兼容、USB busy 或反复重连。

### 阶段二：RViz

RViz 固定坐标先使用 `odom`，显示：

- 原始点云；
- SLAM 点云；
- 彩色渲染点云；
- 图像；
- TF；
- 里程计轨迹。

确认观察画面、点云方向和运动方向一致。

### 阶段三：建图与地图保存

使用：

```yaml
custom_map_mode: 1
```

地图输出到本机：

```text
/home/libofan/repository/manifoldtech/odin_ws_0.13.1/maps
```

保存后验证：

- 文件头为 `MAPV0001`；
- 文件大小非零；
- SHA-256 已记录；
- BIN 保持为算法地图；
- PLY 仅用于显示。

### 阶段四：重定位

复用已经验证的两种流程：

1. RViz 画粗略箭头，将 `/initialpose` 写入 `custom_init_pos`；
2. 不提供粗略位姿，让 Odin1 在地图中自行尝试匹配。

真正成功必须满足：

- 日志出现 `relocalization success!`；或
- 存在有效 `map -> odom` TF。

`Relocalization map set successfully` 只表示地图上传成功，不能作为定位成功判据。

## 错误处理

- USB 不是 5 Gbit/s：停止驱动，检查线缆、接口和供电；
- `LIBUSB_ERROR_BUSY`：查找并停止重复的驱动或升级工具；
- 容器找不到 USB：检查 udev、字符设备规则和 `/dev/bus/usb` 挂载；
- 驱动版本与固件不兼容：停止运行，不自动尝试其他固件；
- 固件升级失败且提示未提交：保留完整日志，根据厂商说明重试或联系支持；
- 固件刷写后短暂 `LIBUSB_ERROR_NO_DEVICE`：等待最终重连和版本输出，不把单条错误当作失败；
- 图像正常、点云异常：分别检查 DTOF、confidence 阈值和 USB 带宽；
- RViz 卡顿：降低静态地图发布 stride 或点云显示队列，不改变算法使用的 BIN；
- 重定位失败：先检查地图一致性和初始位姿，不重复刷固件。

## 自动化脚本边界

脚本可以自动完成：

- 环境和文件预检；
- Docker 镜像构建；
- 驱动编译；
- 里程计/建图/重定位模式切换；
- 容器启停；
- ROS 话题、频率和 TF 检查；
- 日志归档；
- 固件版本解析；
- 已知版本下的升级工具选择。

脚本不得自动完成：

- 在无法读取固件版本时盲刷；
- 自动降级固件；
- 在驱动仍运行时启动升级工具；
- 在升级失败后无限循环重试；
- 删除用户地图或历史日志。

## 文档重构

### 总入口

创建：

```text
docs/ODIN1_GUIDES.md
```

内容：

- 两种拓扑图；
- 如何判断应阅读哪份文档；
- 公共概念：BIN/PLY、固件/驱动兼容、真正定位成功判据；
- 设备从 G1 拆到本机时的切换检查表。

### 经 G1 间接连接

将：

```text
docs/ODIN1_RELOCALIZATION_GUIDE.md
```

改名为：

```text
docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md
```

该文档只描述：

```text
本机 -> Ethernet/ROS/SSH -> G1 PC2 -> USB -> Odin1
```

并修正当前已经过期的内容：

- G1 地图目录改为 `/home/unitree/odin_ws_0.13.1/maps`；
- 不再把 `/home/unitree/odin_ws/maps` 当作现役目录；
- 明确本机 RViz 是远程 ROS 客户端；
- 保留 G1 固件 0.13.3、Driver 0.13.1 和重定位流程；
- 增加“设备已经拆下直连本机时不得运行 G1 驱动”的说明。

### 本机直连

创建：

```text
docs/ODIN1_DIRECT_HOST_GUIDE.md
```

覆盖：

1. 物理连接和 USB 速度检查；
2. udev；
3. 固件包准备、版本判断和按需升级；
4. Docker 镜像构建；
5. Driver 0.13.1 获取、固定提交和编译；
6. 驱动启动/停止/状态；
7. ROS 话题和 TF 验收；
8. RViz；
9. 建图；
10. 手动粗位姿重定位；
11. 自动重定位；
12. 日志、备份和故障处理；
13. 从本机重新装回 G1 的切换流程。

## 测试设计

### 静态测试

- Dockerfile 构建成功；
- Shell 脚本通过 `bash -n`；
- Python 脚本通过 `py_compile`；
- YAML 可解析；
- launch XML 可解析；
- 官方源码提交正确；
- 运行文件不存在 G1 的用户、IP 或绝对路径；
- G1 文档不存在已经废弃的地图目录；
- 文档中的本机命令不存在 G1 地址。

### 运行测试

- USB 设备可见且 5 Gbit/s；
- Driver 能打开唯一 Odin1；
- 固件版本解析成功；
- 必要 ROS 话题存在并有新时间戳；
- 点云和图像非空；
- TF 可查询；
- RViz 能加载配置；
- 停止脚本不会留下 `host_sdk_sample`；
- 容器删除后可以用同一脚本重建运行状态；
- Odin1 断电重连后仍能再次启动。

## 成功标准

本任务完成需要同时满足：

1. 本机直连 Odin1 的 Driver 0.13.1 可重复启动；
2. 固件版本得到可靠验证；若低于 0.13.3，已按厂商规则升级并在断电重连后确认；
3. USB、图像、IMU、点云、里程计和 TF 通过运行验证；
4. RViz 在本机显示实时数据；
5. 本机直连的建图和重定位入口可用；
6. 原文档完成改名和 G1 路径修正；
7. 新增本机直连完整文档和总入口；
8. 所有运行文件和文档均不混淆两种连接拓扑。

## 非目标

- 不把 ROS1 Noetic 原生安装到 Ubuntu 24.04；
- 不自动重刷已经是 0.13.3 的设备；
- 不自动降级高于 0.13.3 的设备；
- 不修改 Odin SDK 核心算法；
- 不删除 G1 上的工作空间、地图或日志；
- 不同时运行本机和 G1 两套 Driver 访问同一个物理 Odin1。
