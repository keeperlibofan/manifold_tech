# Manifold Tech — Odin1 Mapping and Relocalization Workflows

This repository contains verified scripts and operating guides for running an Odin1 LiDAR with ROS1 Noetic, publishing algorithm and true-color reference maps, selecting an initial pose in RViz, and performing relocalization on a local Ubuntu host, a Unitree G1, or a Unitree Go2. Large maps, ROS bags, videos, firmware bundles, vendor drivers, and other runtime artifacts are intentionally not included.

## 中文项目概览

本仓库整理并验证了 Odin1 激光雷达的部署、真实彩色地图显示和重定位工作流。它提供可审查的脚本、配置、测试和操作文档，但不是完整的厂商运行镜像，也不分发地图数据、固件包或 Odin 官方 Driver。

当前文档基于以下已验证组合：

- ROS1 Noetic；需要时通过 Docker 运行；
- Odin ROS Driver 0.13.1 基线；
- 已验证环境中的 Odin1 firmware 0.13.3；
- Unitree G1 和 Go2 的局域网部署方式。

## 核心能力

- Odin1 通过 USB 3.x 直连 Ubuntu 主机，并在 Docker 中运行 ROS1 Noetic；
- Odin1 安装在 Unitree G1 上，由操作电脑通过 SSH、ROS1 和远程 RViz 使用；
- 将 Odin1 地图、位姿捕获和模式 2 重定位工作流部署到 Go2 Jetson；
- 生成和显示包含 `x/y/z/rgb` 字段的真实彩色点云，RViz 使用 `RGB8`；
- 捕获 `/initialpose`，更新重定位配置，并检查 `relocalization success!` 与 `map -> odom`；
- 提供部署、启动、状态检查和停止脚本；
- 通过仓库卫生测试防止地图、bag、固件等大文件进入 Git 历史。

## 支持的运行拓扑

| 拓扑 | Odin1 USB 所在主机 | ROS / Driver 所在主机 | 操作界面 | 入口文档 |
|---|---|---|---|---|
| 本机直连 | Ubuntu 操作电脑 | 本机 Docker | 本机 RViz | [本机 USB 直连手册](docs/ODIN1_DIRECT_HOST_GUIDE.md) |
| Unitree G1 | G1 PC2 | G1 PC2 | 操作电脑远程 RViz | [经 G1 间接连接手册](docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md) |
| Unitree Go2 | Go2 Jetson | Go2 Jetson | 操作电脑远程 RViz | [Go2 定位手册](docs/GO2_ODIN1_LOCALIZATION_GUIDE.md) |

同一个物理 Odin1 不能同时由两个 Driver 访问。开始操作前必须确认 USB 实际连接在哪台主机上，并停止另一套运行环境中的 Driver。

## 快速开始与文档入口

第一次使用时先阅读 [Odin1 操作文档入口](docs/ODIN1_GUIDES.md)，根据 USB 所在位置选择正确拓扑。

- [Odin1 本机 USB 直连操作手册](docs/ODIN1_DIRECT_HOST_GUIDE.md)
- [Odin1 经 Unitree G1 间接连接的重定位操作手册](docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md)
- [Go2 + Odin1 画箭头定位手册](docs/GO2_ODIN1_LOCALIZATION_GUIDE.md)
- [Odin1 真实彩色地图 RViz 操作手册](docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)
- [`ht3rdfloor` 彩色地图制品审计](docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md)

详细命令和故障排查由这些文档维护，README 不重复整套流程，以免不同拓扑的命令混用。

## 仓库结构

```text
config/                         Odin1 udev 等宿主机配置
docker/odin1-noetic/            ROS1 Noetic 容器定义
docs/                           操作手册、设计和实施计划
odin_ws_0.13.1/scripts/         部署与运行辅助脚本
tests/                          标准库 unittest 测试
```

这里只列出新克隆能够获得的公共组件。被 `.gitignore` 排除的本地运行目录不属于源码仓库内容。

## 外部依赖与未提交的大文件

以下内容被有意排除，不会提交到普通 Git 或 Git LFS：

- Odin 算法地图和点云：`.bin`、`.ply`、`.pcd`；
- ROS bag 和正在写入的 bag；
- 建图工程、视频、导出地图、日志、诊断数据和生成工作空间；
- 固件包、Debian 包、压缩包和构建产物；
- 独立维护的 `odin_ros_driver` Git 仓库。

请通过有权使用的来源取得厂商 Driver、固件和地图数据，并根据所选拓扑手册放到相应位置。缺少这些外部资源时，仓库中的部分集成测试和运行脚本不会具备完整运行条件。

## 验证

仓库测试只依赖 Python 标准库 `unittest`：

```bash
python3 -m unittest discover -s tests -v
bash -n odin_ws_0.13.1/scripts/*.sh
python3 -m py_compile odin_ws_0.13.1/scripts/apply_initialpose.py
```

发布前还应检查 Git 历史，确认没有大地图、bag、视频或固件对象被提交。

## 安全边界

- Go2 工作流只负责地图、位姿和 Odin1 重定位，不向 Go2 发送自主运动指令；
- 同一台 Odin1 不能同时被两个 Driver 进程占用；
- 固件升级前必须停止所有 Odin Driver；
- 文档中的机器人 IP 是已验证局域网示例，需要按实际网络调整；
- 地图上传成功不代表重定位成功，必须同时检查成功日志和 `map -> odom`。

## License

No open-source license has been selected yet.

仓库当前公开可读，但尚未授予 MIT、Apache-2.0、GPL 或其他开源许可证所包含的使用、修改和再分发权利。在正式选择许可证前，请联系仓库所有者确认可接受的使用方式。
