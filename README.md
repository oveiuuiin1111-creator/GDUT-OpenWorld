# 给她爱广工 · GDUT Open World

**0.4.0 西区更新 · Godot 4.8 · GDScript · GPL-3.0-only**

从三饭出发，往西走到西七，沿宿舍楼梯上四楼，再从露天天桥走到西一。这个项目以广工大学城校区为原型，探索如何让步行、骑车和驾驶在同一个校园里自然衔接。

> **本仓库提供游戏运行代码和着色器。** 目前未附带 367 个运行资源、资源生成工具、安装包或签名配置。单独克隆后会显示缺少资源的提示，无法进入完整校园。请勿把个人实拍或存档提交到仓库。

## 从哪里开始读

| 想改进的部分 | 入口 |
| --- | --- |
| 输入、视角与移动 | [输入](controls.gd) · [步行](walker.gd) · [主循环](main.gd) |
| 西七、寝室与连廊 | [宿舍](residence.gd) · [寝室](room.gd) · [天桥](overpass.gd) |
| 道路和车辆 | [街道](avenue.gd) · [驾驶](drivetrain.gd) · [车队](fleet.gd) |
| 性能与稳定性 | [帧率和分辨率](limiter.gd) · [存档校验](save_store.gd) |

## 验证代码

使用 Godot 4.8 标准版。在仓库根目录执行以下命令，无需地图就能运行存档校验测试。

~~~sh
godot --headless --path . --script test_save.gd
~~~

看到 Save validation: PASS 表示基本数值检查与空存档拒绝测试通过。该测试不读取玩家存档。

如已持有原生 0.4.0 开发资源，将对应 data 目录与 project.godot 放在同一层，执行以下命令。校验成功后再导入并启动。不要用旧版本数据混搭。

~~~sh
python check_assets.py
godot --headless --path . --import
godot --path .
~~~

电脑使用 WASD 行走，鼠标转头，V 切换视角，F 上下车，E 互动，K 选择地点，F3 查看性能。源码版使用独立存档目录。

## 参与共建

欢迎在 Issues 提交建筑纠错和性能反馈。请附上游戏版本、地点、朝向和复现步骤。卡顿问题请注明分辨率、显卡、画面设置和走路、转头或开车时的表现。只提交有权分享的材料，避免拍入人脸、门牌和个人信息。提交代码请参阅 [贡献说明](CONTRIBUTING.md)。

## 授权与说明

独立创作的虚构校园游戏，不代表校方。角色与情节均属虚构，场景存在估算和简化，不用于现实导航。仓库原创代码采用 [GNU GPL v3.0 only](LICENSE)，允许商用和修改，分发时需遵守许可证。许可不涵盖未发布的素材和品牌标识。原版运行资源来源见 [制作与署名](CREDITS.txt)。地图数据 © OpenStreetMap contributors，使用 [ODbL 1.0](https://www.openstreetmap.org/copyright)。

## English

A student campus exploration game inspired by Guangdong University of Technology. This repository contains the native 0.4.0 runtime source and shaders. The 367 runtime assets are **not included**. Run the headless save test above without assets. To enter the campus you need a matching development data directory. Verify it with Python 3 before importing the project into Godot 4.8. Contributions are welcome in English or Chinese.
