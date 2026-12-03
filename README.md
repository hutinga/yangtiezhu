# 杨铁柱 · yangtiezhu

一只会即兴表演的 macOS 与 Windows 桌宠。杨铁柱是橘白短尾猫，会在桌面上散步、藏进纸箱，也会追着随下载流量冒出来的泡泡。接入模型后，它可以自己编一小段动作，并为鼠标靠近的瞬间准备另一种反应。

## 下载安装

| 你的电脑 | 点这里下载 | 安装方式 |
| --- | --- | --- |
| **Windows 10 / 11** | **[下载 Windows 安装版（EXE）](https://github.com/hutinga/yangtiezhu/releases/download/v0.2.0/yangtiezhu-windows-setup.exe)** | 双击安装包，点「安装」，完成后从开始菜单打开「杨铁柱」。 |
| **Mac（macOS 13 或更高）** | **[下载 Mac 安装版（PKG）](https://github.com/hutinga/yangtiezhu/releases/download/v0.2.0/yangtiezhu-macos-universal.pkg)** | 双击安装包，按向导安装，再到「应用程序」打开「杨铁柱」。Intel 和 Apple 芯片使用同一包。 |
| Windows，想免安装 | [下载 Windows 便携版（ZIP）](https://github.com/hutinga/yangtiezhu/releases/download/v0.2.0/yangtiezhu-windows.zip) | 完整解压后双击文件夹里的 `yangtiezhu.exe`。 |

Windows 需要 .NET Framework 4.8 或 4.8.1。首次公开发行采用未商业签名的安装包，Windows 或 macOS 可能会提示开发者身份未验证。请从本仓库的 [Releases](https://github.com/hutinga/yangtiezhu/releases) 下载。[Windows 使用与卸载说明](Windows/README.md)

![杨铁柱跳进纸箱，探出头，又悄悄缩回去](docs/peek.gif)

## macOS 源码构建

需要 Mac 和支持 macOS 13 或更高版本的 SDK。安装 Xcode 或 Xcode Command Line Tools 后，在源码目录运行：

```sh
./build.sh
open build/杨铁柱.app
```

构建使用系统的 Swift 编译器和 AppKit，图片随源码提供。构建脚本采用本机临时签名。应用从桌面浮窗提供控制，右键猫咪或网速面板即可打开菜单。

- 点猫咪摸头。右键打开「玩具盒」，选「纸箱躲猫猫」，等它钻进去，再把鼠标移到箱口。
- 面板每秒显示一次本机上传和下载速率。右键可以喂鱼、陪玩和安排午睡。
- 有多台显示器时，杨铁柱优先在副屏活动。「活动屏幕」可以更改位置，「全屏出场间隔」可以调整或关闭定时出场。

## 在 macOS 上让模型编动作

首次启动为离线模式。要使用 AI，右键选择「AI 设置…」，填入你自己服务的**完整聊天接口地址**、模型名称以及服务需要的密钥。服务须支持 Chat Completions 风格的请求和 JSON 对象回复。远程地址需要 HTTPS，本机回环地址也支持 HTTP。

选择「使用此服务」后，可以打开「和杨铁柱说话…」试一句「往前挪两步，停一下；如果我靠近，就缩回去」。想让杨铁柱自己发起游戏，再勾选「AI 自主陪伴」。自主模式会定期调用所选服务，用量由服务提供方计费。选择「AI 设置…」中的「断开服务」可结束连接。模型设置、密钥和自主开关仅在本次运行有效。

模型可以组合凝神、探头、低伏走、屈腿、跳跃、探爪、回看和迈步等姿态，并指定时长、位移、幅度与朝向。应用在本地约束动作范围、处理动画和鼠标反应。

## macOS 数据流

- 网速在本机通过系统网络接口的字节计数计算。应用偏好保存饱腹度、精力、鱼篓、位置、选项及近期动作类型。
- 主动开启 AI 后，选定的服务会收到宠物状态、本地小时、鼠标相对猫咪的粗略远近，以及近期动作和玩具互动摘要。发送对话时还会附上本次输入及最多四轮对话上下文。
- 网速数值、桌面截图、文件、其他应用的设置和按键内容均不在模型请求中。应用只查询距最近一次输入事件的时间，用于在长时间离开时暂停自主请求。聊天上下文保存在内存中。

## 从哪里改起

| 想做的事 | 对应文件 |
| --- | --- |
| 调整杨铁柱怎么想、何时行动 | Sources/CatDirector.swift、Sources/ModelGateway.swift |
| 新增身体姿态或鼠标靠近时的动作 | Sources/Gesture.swift |
| 做一个新玩具 | Sources/ToyStage.swift |
| 调整漫游、屏幕选择和全屏出场 | Sources/Outings.swift |

源码采用 [MIT](LICENSE)。美术素材的授权、步态参考模型的作者及改动说明见 [ASSETS.md](ASSETS.md)。
