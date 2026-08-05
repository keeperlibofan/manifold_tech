# Go2 + Odin1：ht3rdfloor 画箭头定位

这套方式把 Odin1 驱动、参考地图发布、箭头保存和模式 2 重定位都放在
Go2 的 Jetson 上。电脑只运行 RViz，不向机械狗发送自主运动指令。

固定网络参数：

```text
Go2 Jetson: 192.168.123.18
操作电脑:   192.168.123.222
ROS master: http://192.168.123.18:11311
```

Odin1 与 Go2 机头完全同向，所以 RViz 箭头直接指向机械狗正前方，不做额外
yaw 补偿。

## 1. 部署

在项目根目录运行：

```bash
./odin_ws_0.13.1/scripts/deploy_go2.sh
```

脚本通过一个 tar 流传输，SSH 通常只询问一次 Go2 密码。它部署并校验：

- `ht3rdfloor.bin`：Odin 模式 2 使用的算法地图；
- `ht3rdfloor_colored_rviz.pcd`：RViz 画箭头使用的彩色参考地图；
- Go2 启停、位姿应用、地图发布和箭头捕获脚本。

脚本不会覆盖 Go2 当前的 `control_command.yaml`；真正开始定位时才会由
`apply_initialpose.py` 备份并原子更新该文件。

## 2. 让 Go2 发布彩色地图并等待箭头

```bash
ssh unitree@192.168.123.18 \
  '/home/unitree/odin_ws_0.13.1/scripts/go2_runtime.sh map-ui ht3rdfloor'
```

该命令只停止 Odin USB 驱动，不停止 Go2 的运动控制服务。Go2 会发布：

```text
/odin1/relocalization_map
```

并等待电脑在 `/initialpose` 上发送箭头。

## 3. 电脑打开初始位姿 RViz

```bash
./odin_ws_0.13.1/scripts/start_go2_rviz.sh ht3rdfloor initial
```

在 RViz 里选择 `2D Pose Estimate`：

1. 在地图上机械狗当前的大概位置按下鼠标左键；
2. 朝 Go2 机头正前方拖动；
3. 松开鼠标。

箭头会保存在 Go2：

```text
/home/unitree/odin_ws_0.13.1/maps/ht3rdfloor_initialpose.yaml
```

检查文件：

```bash
ssh unitree@192.168.123.18 \
  'cat /home/unitree/odin_ws_0.13.1/maps/ht3rdfloor_initialpose.yaml'
```

## 4. 应用箭头并启动 Odin 模式 2

```bash
ssh unitree@192.168.123.18 \
  '/home/unitree/odin_ws_0.13.1/scripts/go2_runtime.sh localize ht3rdfloor'
```

脚本会把配置写为 Go2 原生路径：

```text
/home/unitree/odin_ws_0.13.1/maps/ht3rdfloor.bin
```

并在 45 秒内检查定位结果。真正成功只认：

```text
relocalization success!
```

或有限的 `map` 与 `odom` TF。下面这句只表示地图上传完成，不代表定位成功：

```text
Relocalization map set successfully
```

第一次箭头不成功时，驱动和日志会保留。重新执行第 2、3、4 步即可重画，旧
位姿和配置都有备份。

## 5. 打开实时定位 RViz

```bash
./odin_ws_0.13.1/scripts/start_go2_rviz.sh ht3rdfloor live
```

实时界面同时显示彩色参考地图、Odin 实时点云、里程计、轨迹和 TF。此时可
用遥控器或你自己的 Go2 控制方式手动走动，观察位置贴合、回环区域稳定性和
静止漂移；本方案不会发布速度命令。

## 6. 状态与停止

```bash
ssh unitree@192.168.123.18 \
  '/home/unitree/odin_ws_0.13.1/scripts/go2_runtime.sh status ht3rdfloor'

ssh unitree@192.168.123.18 \
  '/home/unitree/odin_ws_0.13.1/scripts/go2_runtime.sh stop ht3rdfloor'
```

`stop` 只停止本方案拥有的地图 UI、Odin headless launch 和精确匹配的
`host_sdk_sample`，不会停止 Go2 的运动控制服务。

## 时间注意事项

Go2 当前系统时间仍在 1970 年。Odin 单传感器定位和 ROS 消息持续输出可以
先验证，但不要把日志文件名或墙钟时间当作成功依据。后续接入 Go2 自身状态、
相机或其他传感器做严格同步前，必须先修复系统时间同步。
