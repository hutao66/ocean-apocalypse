# 海洋末日

从九块木板和两名幸存者开始，在被海水淹没的地球上搭建自己的浮台。打捞漂流物，做出第一壶淡水，再决定是扩建聚落、建立生产线，还是开船去岛屿与沉城找补给。

## Windows 直接游玩

下载 `ocean-apocalypse.exe` 后双击即可启动。EXE 自带 Godot 运行时和游戏资源，无需安装 Godot 或解压文件。需要支持 Direct3D 12 的 64 位 Windows 电脑。[下载 Windows EXE（约 164 MB）](https://media.githubusercontent.com/media/hutao66/ocean-apocalypse/main/windows/ocean-apocalypse.exe)

如需在独立版中启用本地 AI，先按下文启动推理服务，再双击 EXE。下载文件的 SHA-256 为 `4abec1f2332b804cfc51cbc584795e4251d9796f491738e1073a93b67d52d49d`。[Godot 许可](windows/Godot-LICENSE.txt)

## 在 Godot 中运行

1. 安装 **Godot 4.7.2 标准版**。游戏脚本使用 GDScript，Windows 桌面工程使用 Forward+（Direct3D 12）。[Godot 下载](https://godotengine.org/download/windows/)
2. 克隆仓库。

   ```powershell
   git clone https://github.com/hutao66/ocean-apocalypse.git
   ```

3. 在 Godot 项目管理器点「导入」，选择仓库里的 `海洋末日/project.godot`。等待首次资源导入完成，按 **F5** 从游戏启动画面开始。[工程入口](海洋末日/project.godot)

## 从第一天开始

- **建好自己的浮台**。捞木料和金属，扩甲板，安装取水口、手摇泵、膜滤器和储罐。只有经过淡化的水才能供船员和农田使用。
- **安排生产与生活**。造浮式避难所招揽居民，接通水路、气路和电力。种水稻、养鱼、培育菌菇和树木，再把收成送进厨房或仓库。
- **沿海图往外走**。通过船坞准备勘察艇或潜艇，前往水上聚落、岛屿和水下废墟。建好贸易港后可以交易现货、承接合同并分批交货。
- **按自己的顺序经营**。左侧「任务手册」提供八章路线和可选支线。「航簿」可保存与载入航次，也可以载入验收档查看各设备。

## 本地 AI（可选）

要启用本地推理，请克隆仓库，在 Windows PowerShell 中从仓库根目录依次运行以下命令。

```powershell
powershell.exe -NoProfile -File .\LocalAI\InstallLocalAI.ps1
powershell.exe -NoProfile -File .\LocalAI\StartLocalAI.ps1
```

第一条命令下载固定版本的 Qwen2.5 0.5B 量化模型和 llama.cpp CPU 运行库，并校验文件大小及 SHA-256。第二条命令在 `127.0.0.1:18123` 启动推理服务。保持窗口运行，再双击 `ocean-apocalypse.exe` 或在 Godot 中按 **F5**。初次下载完成后可离线使用，在 PowerShell 窗口按 **Ctrl+C** 停止服务。

- 在「船上电台」向联系人发报，了解他们的专长和船况建议。
- 在创造台填写装配需求，生成可检查、可调整的机器草案。
- 天气和远征事件会根据当前海况选择变化，并在游戏内显示简报。

运行库提示缺少 DLL 时，可安装 Microsoft Visual C++ x64 可再发行组件。模型与运行库的许可随仓库提供。[微软运行库](https://aka.ms/vs/17/release/vc_redist.x64.exe) · [第三方许可](LocalAI/licenses/)

## 工程目录

| 目录 | 用途 |
| --- | --- |
| [海洋末日](海洋末日/) | Godot 工程、场景、玩法数据、模型、模型生成工具与验证脚本 |
| [桌面伙伴检视](桌面伙伴检视/) | 桌面图鉴使用的 26 个高精度伙伴模型 |
| [LocalAI](LocalAI/) | 本地 AI 安装和启动脚本、启动器源文件与第三方许可 |
| [windows](windows/) | 独立 Windows 游戏 EXE，由 Git LFS 管理，以及 Godot 许可 |
