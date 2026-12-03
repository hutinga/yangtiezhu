# 杨铁柱 Windows 版

## 下载安装

**[点击下载 Windows 10 / 11 安装版（EXE）](https://github.com/hutinga/yangtiezhu/releases/latest/download/yangtiezhu-windows-setup.exe)**。双击安装，完成后可在开始菜单搜索「杨铁柱」。通过系统「设置 → 应用 → 已安装的应用」卸载，养成存档保留在当前用户目录。

想免安装，可以[点击下载 Windows 便携版（ZIP）](https://github.com/hutinga/yangtiezhu/releases/latest/download/yangtiezhu-windows.zip)。把整个压缩包解压到同一个文件夹，再双击里面的 `yangtiezhu.exe`。程序通过 .NET Framework 4.8 或 4.8.1 运行，`Resources` 文件夹需与 EXE 同级。本发行包采用便携方式，无需管理员权限；EXE 未做商业代码签名。

## 第一次打开

右键桌宠或网速面板 →「更换宠物」，可以在橘白短尾猫、柴犬、哈士奇、赤狐、羊驼、雄鹿和栗色马之间切换。下次启动会恢复所选伙伴，切换时保留鱼篓和亲密度。

桌宠默认在副屏散步，没有副屏时使用主屏。右上角的小面板每秒更新网卡的合计下载和上传速率。点猫可以摸头，右键猫咪或网速面板可以喂鱼、钓鱼、洗脸、哄睡、切换屏幕或打开玩具盒。点纸箱可以让它探头，下载流量越大，泡泡升得越快。托盘图标可以找回桌宠或退出。

右键「立即全屏出场」可以预览大猫，点击即可收起，8 秒后也会自动结束。「每 25 分钟全屏出场」可单独关闭。

## 可选 AI

程序启动时离线。右键「AI 设置…」，填写完整的聊天接口地址、模型名称和可选密钥。接口需支持 Chat Completions 风格请求和 JSON 对象回复；远程服务使用 HTTPS，本机回环地址可用 HTTP。保存后可选择「和杨铁柱说话…」，或勾选「AI 自主陪伴」。服务可能按调用量收费。

Windows 版向你选定的服务发送选中的物种、当前动作、鱼数、亲密度、鼠标远近和最多八个近期姿态；主动说话时还会附本次输入。服务地址、密钥和自主开关仅在本次运行有效。网速数值留在本机。宠物状态与显示偏好保存在当前用户的本地应用数据目录 `Yangtiezhu/pet.json`。

## 从源码构建

从仓库根目录在 Windows PowerShell 中运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Windows\build.ps1 -Test
```

构建使用 .NET Framework 自带的 C# 编译器、WPF 和系统程序集，无需 NuGet 包。`-Test` 会打开测试窗口，验证透明绘制、动作切换、全屏出场、网卡计数器和本机模拟模型服务。输出为 `build/yangtiezhu-windows.zip`。

如需生成安装向导，安装 Inno Setup 6 后运行 `Windows/package.ps1 -Test`。它也会验证安装、副本启动以及卸载。
