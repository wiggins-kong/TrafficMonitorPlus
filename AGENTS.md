# TrafficMonitorPlus 开发文档

> 目的：让任何一台电脑上的开发者 / agent 能无缝接手本项目。
> 文件名为约定俗成的 `AGENTS.md`（原 `development.md`）。
> 最后更新：2026-11-29（对应版本 V1.86.5，分支 `master`）

---

## 0. 新会话接手顺序

新开 Codex / 开发会话时，按以下顺序获取上下文：

1. 运行 `git status --short --branch`，确认当前分支和工作区是否干净。
2. 阅读 `README.md`，了解项目定位、当前版本和面向用户的改动。
3. 阅读 `changelog.md` 顶部的最新版本章节，确认最近一次发布范围。
4. 阅读本文件，重点查看“当前状态”“构建”“发布流程”和“待办 / 已知问题”。
5. 运行一次与任务匹配的构建，确认基线可编译。
6. 修改代码后，同步更新 `changelog.md`；准备发版时再执行第 2 节的版本号清单。

### 当前状态

- 当前版本：**V1.86.5**。
- `master` 是唯一发布线，标签格式为 `V<major>.<minor>.<patch>`。
- 文档入口：
  - `README.md`：面向用户和下载者。
  - `changelog.md`：版本更新记录，也是 GitHub Release note 的来源。
  - `AGENTS.md`：本文件（原 `development.md`），记录架构、构建、验证和发版流程。
  - `皮肤制作教程.md`：面向皮肤作者的完整教程。
- V1.86.5 将硬件监控库由 LibreHardwareMonitor **0.9.4 升级到 0.9.6**（内核通道由 WinRing0 换成 PawnIO，随包补齐 8 个托管依赖），见 4.3 / 4.4 / 4.5。
- 完整版发行包现已内置官方 PawnIO 2.2.0 安装器，CPU/主板监控启用时检测驱动缺失或过旧并弹窗一键安装（V1.86.5 起），见 4.4 / 4.5。
- V1.86.4 修复"显示桌面"（Win+D / Win+M / 点击任务栏右下角）时悬浮窗被桌面窗口遮住或被最小化的问题（见第 9 节）。
- V1.86.3 修复切换系统深浅色主题时任务栏假死的问题（换图标改 `NIM_MODIFY`、主题切换期间托盘预留静默，见 8.4 节）。
- V1.86.2 新增皮肤跟随 Windows 深浅色自动切换，并补齐了完整皮肤制作教程。
- V1.86.1 的硬件监控崩溃修复仍然保留，回归测试时不要破坏相关异常保护。

---

## 1. 项目定位与仓库

| 角色 | 仓库 | 说明 |
| --- | --- | --- |
| 本仓库 | https://github.com/wiggins-kong/TrafficMonitorPlus | 发布线，`master` 即发布分支 |
| 直接上游（fork 自） | https://github.com/mackid1993/TrafficMonitor | `feature/reserve-taskbar-space` 分支提供"在系统托盘中预留空间"功能 |
| 原作者 | https://github.com/zhongyang219/TrafficMonitor | 原始项目，使用说明见其 README / Help.md |

### 远程与分支约定

- `origin` = `wiggins-kong/TrafficMonitorPlus`（本仓库，提交和标签都推送到这里）
- `upstream` 可配置为 `mackid1993/TrafficMonitor`（仅用于对比和合并上游，不作为推送目标）

```
git remote add upstream https://github.com/mackid1993/TrafficMonitor
```

- `master` = 上游 master + mackid1993 的 `feature/reserve-taskbar-space` + 本仓库的修改（**发布线**）。
  当前 master 的历史脉络：`... → 430f14d(上游 1.86) → 69974ac..617dcd7(mackid1993 的预留空间功能) → V1.86.1 → V1.86.2 → V1.86.3 → V1.86.4 → V1.86.5`。
- 工作分支命名参考：`feat/skin-theme-auto-switch`。
- 发布：在 `master` 上打 `V<版本>` 标签并推送，工作流会自动编译并发布 Release（见第 7 节）。

---

## 2. 版本号与发版修改清单

发版前需要同步修改的 **4 个位置**：

| 文件 | 需要修改的内容 | 作用 |
| --- | --- | --- |
| `TrafficMonitor/stdafx.h` | `#define VERSION L"1.86.5"` | 程序显示的版本（关于对话框、崩溃日志的 `Version:`、`config.ini` 的 `[app] version`） |
| `TrafficMonitor/TrafficMonitor.rc` | `FILEVERSION 1,86,5,0`、`PRODUCTVERSION 1,86,5,0`、`VALUE "FileVersion", "1.86.5.0"`、`VALUE "ProductVersion", "1.86.5.0"` | 可执行文件属性里的版本 |
| `version.info` | `<version>1.86.5</version>` | 更新信息文件元数据（Gitee 用） |
| `version_utf8.info` | `<version>1.86.5</version>` | 更新信息文件元数据（GitHub 用） |

注意事项：

- `TrafficMonitor.rc` 是 **UTF-16LE** 编码，请用支持 UTF-16 的编辑器修改；命令行里 grep 要加 `-a`。
- `FILEVERSION` 的编码方式：上游把 1.86 写成 `1,8,6,0`（把 86 视作 8.6）。本仓库从 1.86.1 起改成与显示版本一致的四段形式，例如 V1.86.5 对应 `1,86,5,0`，**不要改回 `1,8,6,5`**。
- 程序运行时**不读**本地的 `version.info` / `version_utf8.info`；它们只是随包提供的元数据。程序内置的更新检查请求的是上游仓库的 URL（见 `TrafficMonitor/UpdateHelper.cpp`，仍然是 `zhongyang219`），如果要改成 TrafficMonitorPlus 自己的更新通道，需要同时改这里和上面的下载链接（见第 8 节待办）。

---

## 3. 构建

### 3.1 需要的环境

Visual Studio 2022（本机为 Community 17.14，MSVC 工具集 14.44 / v143）+ Windows SDK（10.0.26100 已验证），并且必须安装以下组件：

| 组件 ID | 内容 | 为什么需要 |
| --- | --- | --- |
| `Microsoft.VisualStudio.Component.VC.Tools.x86.x64` | MSVC v143 | 编译器 |
| `Microsoft.VisualStudio.Component.VC.ATLMFC` | C++ MFC/ATL | 主程序是 MFC 程序 |
| `Microsoft.VisualStudio.Component.VC.CLI.Support` | C++/CLI 支持 | 桥接项目 `OpenHardwareMonitorApi` 是 `/clr` 项目 |
| `Microsoft.Net.Component.4.7.2.TargetingPack` | .NET Framework 4.7.2 目标包 | 桥接项目 `TargetFrameworkVersion=v4.7.2` |

检查是否已安装（返回路径表示已装，为空表示缺失）：

```
"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -products * -requires Microsoft.VisualStudio.Component.VC.ATLMFC -property installationPath
```

补装（**需要管理员权限**，`--passive` 会显示安装界面；`--quiet` 全静默）：

```
"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\setup.exe" modify ^
  --installPath "C:\Program Files\Microsoft Visual Studio\2022\Community" ^
  --add Microsoft.VisualStudio.Component.VC.ATLMFC ^
  --add Microsoft.VisualStudio.Component.VC.CLI.Support ^
  --add Microsoft.Net.Component.4.7.2.TargetingPack ^
  --passive --norestart
```

> 注意：`setup.exe` **没有** `--wait` 参数（写了会报 "Option 'wait' is unknown" 并直接退出，什么都不装）；需要等待时用 `Start-Process ... -Wait` 包一层。

### 3.2 编译命令

```
MSBuild.exe TrafficMonitor.sln      /p:Configuration=Release            /p:Platform=x64 /m
MSBuild.exe TrafficMonitor_Lite.sln /p:"Configuration=Release (lite)"   /p:Platform=x64 /m
```

- 完整版输出：`Bin\x64\Release\`（`TrafficMonitor.exe`、`OpenHardwareMonitorApi.dll`、`LibreHardwareMonitorLib.dll` 及 4.3 表里的 8 个托管依赖会随引用闭包自动复制到输出目录）
- Lite 版输出：`Bin\x64\Release (lite)\`（定义了 `WITHOUT_TEMPERATURE`，无硬件监控、无额外 DLL）
- ⚠️ **不要**用 `TrafficMonitor_Lite.sln` 编译完整版；完整版必须用 `TrafficMonitor.sln`。
- MSBuild 路径示例：`C:\Program Files\Microsoft Visual Studio\2022\Community\MSBuild\Current\Bin\MSBuild.exe`
- 预生成事件会执行 `TrafficMonitor/print_compile_time.bat`，把编译时间写进程序（崩溃日志里的 `Last compiled date`）。

### 3.3 发布包还需要复制这些运行时资源

编译产物之外，发行压缩包还需要（打包脚本 `.github/scripts/package_release.ps1` 已自动处理）：

- `TrafficMonitor/language/*.ini`（18 个语言文件，缺了界面文字会显示成 `TXT_*` 占位符）
- `TrafficMonitor/skins/**`（皮肤，缺了悬浮窗没有皮肤）
- `LICENSE`、`LICENSE_CN`
- **完整版**额外需要 `LibreHardwareMonitorLib.dll` 与 4.3 表中的全部托管依赖 DLL（打包脚本按 `*.dll` 收集），**Lite 版不要**带任何硬件监控相关 DLL

---

## 4. 硬件监控子系统

### 4.1 架构与调用链

```
TrafficMonitor.exe (MFC, 原生)
   └─ OpenHardwareMonitorApi.dll (C++/CLI 桥接层, 项目 OpenHardwareMonitorApi/)
        └─ LibreHardwareMonitorLib.dll (托管库 0.9.6, .NET Framework 4.7.2)
             ├─ DiskInfoToolkit / BlackSharp.Core / RAMSPDToolkit-NDD / HidSharp / System.*（见 4.3）
             └─ \\.\PawnIO 设备 → PawnIO 内核驱动（系统级安装；安装器随完整版 zip 提供，驱动本身不在包内，见 4.4）
```

- 接口定义：`include/OpenHardwareMonitor/OpenHardwareMonitorApi.h`（`IOpenHardwareMonitor`）
- 桥接实现：`OpenHardwareMonitorApi/OpenHardwareMonitorImp.cpp` / `.h`
- 应用侧使用：`TrafficMonitor/TrafficMonitor.cpp`（初始化与启用状态）、`TrafficMonitor/TrafficMonitorDlg.cpp`（取数、设置应用）
- 相关设置：`TrafficMonitor/CommonData.h` 的 `HardwareItem`（`HI_CPU=1`、`HI_GPU=2`、`HI_HDD=4`、`HI_MBD=8`）与 `hardware_monitor_item` 位掩码；`cpu_core_name`、`hard_disk_name` 保存用户选中的传感器/硬盘名

关键流程：

| 流程 | 入口 | 说明 |
| --- | --- | --- |
| 启动初始化 | `CTrafficMonitorApp::InitOpenHardwareLibInThread()` → `InitOpenHardwareMonitorLibThreadFunc()` | 后台线程里 `CreateInstance()`（内部 `computer->Open()`），随后调用 `UpdateOpenHardwareMonitorEnableState()` |
| 启用状态变更 | 选项对话框应用 → `CTrafficMonitorDlg::ApplySettings()` → `CTrafficMonitorApp::UpdateOpenHardwareMonitorEnableState()` | **这里就是 V1.86.1 修复的崩溃点**：设置 `IsXxxEnabled = true` 会让库立即枚举并初始化对应硬件分组 |
| 周期取数 | `CTrafficMonitorDlg::OnTimer` → `DoMonitorAcquisition()` → `m_pMonitor->GetHardwareInfo()` | 上游已用 `__try/__except` + 托管 `catch` 双保险 |
| 关闭硬件监控 | 四项全部取消勾选 → `ApplySettings()` → `SafeDestroyMonitor()` | 析构时库内部会 `computer->Close()` |

### 4.2 异常保护现状（V1.86.1 之后）

| 调用 | 保护方式 | 位置 |
| --- | --- | --- |
| `SetCpuEnable` / `SetGpuEnable` / `SetHddEnable` / `SetMainboardEnable` | 托管 `try/catch`，失败返回 `false` 并把错误信息写入 `error_message`（可用 `OpenHardwareMonitorApi::GetErrorMessage()` 取到） | `OpenHardwareMonitorImp.cpp` |
| `MonitorGlobal::UnInit()`（关闭硬件） | 托管 `try/catch` | `OpenHardwareMonitorImp.cpp` |
| 上述四个 setter 的调用 | 原生 SEH `__try/__except(EXCEPTION_EXECUTE_HANDLER)`（捕获访问冲突等 `catch` 抓不到的异常） | `CTrafficMonitorApp::SafeSetHardwareEnable()` |
| 硬件监控对象析构 | 同上（单独的小函数 `ResetMonitorWithSEH`，因为 `__try` 不能出现在需要对象析构的函数里，否则报 C2712） | `TrafficMonitor.cpp` |
| `GetHardwareInfo` | 上游已有：lambda 内 `__try/__except` + 库内 `catch` | `TrafficMonitorDlg.cpp` |

失败时的行为：`UpdateOpenHardwareMonitorEnableState()` 返回 `false`，把失败的项在 `m_general_data` 中改回禁用（避免每秒取数都失败），并弹出一次 `IDS_HARDWARE_INFO_ACQUIRE_FAILED_ERROR` 提示（附第三方库的原始错误信息）。

### 4.3 LibreHardwareMonitor 版本与依赖（重要）

- 仓库签入的库：`OpenHardwareMonitorApi/LibreHardwareMonitorLib.dll` = **0.9.6**（1,203,200 字节，`AssemblyName` 为 `LibreHardwareMonitorLib, Version=0.9.6.0`，**net472 版**，取自 v0.9.6 发行包 `LibreHardwareMonitor.zip`，不是 `LibreHardwareMonitor.NET.10.zip`）。
- 同目录的 `LibreHardwareMonitorLib.xml` 也换成了 0.9.6 的文档文件，只用于 IDE 提示，运行时不需要。
- 0.9.6 的托管依赖比 0.9.4 多得多，缺任何一个都会在启用对应硬件时抛 `FileNotFoundException`。**下面这些 DLL 全部签入在 `OpenHardwareMonitorApi/`，发行时也必须与 exe 同目录**：

| DLL | 版本 | 来源 / 用途 |
| --- | --- | --- |
| `DiskInfoToolkit.dll` | 1.1.2 | NuGet `DiskInfoToolkit`（`lib/net472`）；0.9.5 起硬盘/SSD 的实现基础 |
| `BlackSharp.Core.dll` | 1.0.7 | NuGet `BlackSharp.Core`（`lib/net472`）；DiskInfoToolkit 与 RAMSPDToolkit 的共同依赖（后者引用 1.0.4，运行时统一用 1.0.7） |
| `RAMSPDToolkit-NDD.dll` | 1.4.2 | 内存 SPD 读取（0.9.6 起内存模块也走 PawnIO 的 SMBus 模块） |
| `HidSharp.dll` | 2.6.4 | USB HID 设备（一体水冷/风扇控制器等） |
| `System.Memory.dll` | 4.0.5.0 | span 支持 |
| `System.Buffers.dll` | 4.0.5.0 | `System.Memory` 的依赖 |
| `System.Numerics.Vectors.dll` | 4.1.6.0 | `System.Memory` 的依赖 |
| `System.Runtime.CompilerServices.Unsafe.dll` | 6.0.3.0 | `System.Memory` / `DiskInfoToolkit` 的依赖 |

  其余引用（`mscorlib`、`System`、`System.Core`、`System.Xml` 等）由 .NET Framework 4.7.2 自带，不需要打包。

- 依赖怎么进输出目录：`OpenHardwareMonitorApi.vcxproj` 里只有一条 `<Reference Include="LibreHardwareMonitorLib"><HintPath>LibreHardwareMonitorLib.dll</HintPath></Reference>`，MSBuild 的 ResolveAssemblyReference 会顺着它解析同目录的依赖闭包并 CopyLocal 到 `Bin\x64\Release`。也就是说**新增依赖只要把 DLL 放进 `OpenHardwareMonitorApi/`，不用改 vcxproj**；反过来，如果误删了其中某个 DLL，编译仍然成功，但运行时才会报缺 DLL——用第 6 节的 lhm_probe 验证最快。打包脚本 `.github/scripts/package_release.ps1` 按 `*.dll` 整体收集完整版的输出目录，所以也不会漏。
- 0.9.4 与 0.9.6 读取到的硬盘温度可能不同（本机实测 J.ZAO SSD：0.9.4 报 47℃，0.9.6 报 64.7℃），排查温度异常时注意这一点。

### 4.4 内核访问：WinRing0 → PawnIO（0.9.6 起）

- **0.9.4**：内嵌 WinRing0。运行时把 `TrafficMonitor.sys` 释放到程序目录，并注册成 `R0TrafficMonitor` 服务；这也是它在部分机器上被安全软件拦、被怀疑是蓝屏元凶的原因。
- **0.9.6**：改用 [PawnIO](https://pawnio.eu/)。**不再释放任何 .sys 文件，也不再注册 `R0TrafficMonitor` 服务**；库把自带的 PawnIO 模块（`IntelMSR.bin`、`LpcIO.bin`、`SmbusI801.bin` 等，已作为资源内嵌进 `LibreHardwareMonitorLib.dll`）通过 `DeviceIoControl` 送进系统里已经安装好的 PawnIO 驱动（设备 `\\?\GLOBALROOT\Device\PawnIO`）。
- **完整版发行包内置官方安装器**：`PawnIO_setup.exe` 2.2.0，3,410,960 字节，SHA256 `1f519a22e47187f70a1379a48ca604981c4fcf694f4e65b734aaa74a9fba3032`，取自 <https://github.com/namazso/PawnIO.Setup/releases/download/2.2.0/PawnIO_setup.exe>，原样分发、不做任何修改。zip 根目录同时附带 `LICENSE_PAWNIO`（GPL-2.0 全文，取自 <https://github.com/namazso/PawnIO/blob/master/COPYING>）和 `PAWNIO_NOTICE.txt`（版本、哈希、源码地址 <https://github.com/namazso/PawnIO>）。**Lite 版不带**这些文件。
- **检测**（全在原生代码里，未改桥接层接口）：`TrafficMonitor/PawnIoHelper.cpp` 的 `GetInstallState()` 读 `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO` 的 `DisplayVersion`——先 64 位视图（`KEY_WOW64_64KEY`），读不到再试 32 位视图（`KEY_WOW64_32KEY`），与 LibreHardwareMonitor 的 `PawnIo.IsInstalled` 做法一致。无卸载项 = 未安装；值缺失、无法解析或低于 2.0.0 = 过旧。
- **触发**：`CTrafficMonitorApp::UpdateOpenHardwareMonitorEnableState()` 全部启用成功，且 `hardware_monitor_item` 含 `HI_CPU` 或 `HI_MBD` 时调用 `CheckPawnIo()`。判定未安装/过旧就弹一次 Yes/No；`m_pawnio_prompt_shown`（`std::atomic<bool>`）保证**每个进程只弹一次**，不是每次取数或每次应用设置都弹，也没有“不再提示”的配置项。提示文案一条同时覆盖“未安装”和“过旧”。
- **安装**：选“是”后 `PawnIoHelper::RunInstaller()` 用 `CreateProcessW` 运行 `<程序目录>\PawnIO_setup.exe -install`（工作目录设为程序目录），`WaitForSingleObject(INFINITE)` 等待结束，再按退出码提示：
  - `0`：已安装，请重启 TrafficMonitor。仓库没有现成的自重启逻辑，只提示；
  - `3010`：安装成功但需要重启电脑；
  - 其他：失败，显示退出码并引导到 <https://pawnio.eu/> 手动安装；
  - 程序目录里没有 `PawnIO_setup.exe` 或它无法启动：提示到 <https://pawnio.eu/> 手动安装，不报错、不崩溃（用户只拷了 exe 时就是这条路径）。
  程序清单本来就要求管理员权限，安装器直接继承当前提权，不需要二次提权。
- **GPL-2.0 聚合分发**：PawnIO 是 GPL-2.0 的独立程序，本项目只原样分发官方安装器（mere aggregation），自身仍沿用原许可证。删除 `LICENSE_PAWNIO` / `PAWNIO_NOTICE.txt` 会违反分发要求，不要删。
- **打包时的安装器来源**：`.github/scripts/package_release.ps1` 优先使用 `Bin/tools/PawnIO_setup.exe`（`Bin/` 已被 .gitignore 忽略，**不要把 exe 签进 git**）；文件不存在、大小或 SHA256 不符时按上面的固定 URL 下载并校验。下载失败会打印两条警告（失败原因 + zip 将缺少的文件、期望大小/哈希/缓存路径）后继续打包其余内容，**不会静默产出缺文件的包**——发版前确认日志里没有这条警告。
- 没装 PawnIO 时的实际行为（依据 v0.9.6 源码）：**不崩溃、不报错**，`SetCpuEnable/SetGpuEnable/SetHddEnable/SetMainboardEnable` 仍返回 true。`PawnIo.LoadModuleFromResource()` 打不开设备时会返回一个未加载的句柄，随后所有 `Execute()` 静默返回全 0；`IntelCpu.Update()` 会用 MSR 的有效位判断，读不到就不激活温度传感器。结果是**需要 ring0 的传感器直接消失**：CPU 温度（Intel/AMD MSR）、主板/EC 传感器、内存 SPD 都取不到，界面上显示 `--`。不依赖 PawnIO 的项按源码不受影响：GPU 温度与占用（厂商 API）、CPU 占用/频率（系统计数器）、网速（网络接口）；硬盘/SSD 走的是 `DeviceIoControl` 磁盘接口而不是 PawnIO，理论上仍能读温度与利用率，但这一条没有在无驱动机器上实测。
- 也就是说，没装驱动属于“静默降级”而不是故障；现在的检测 + 一键安装就是为这条降级路径补的引导（见 4.5 的验证记录）。
- 升级后的残留：旧版（0.9.4）释放的 `TrafficMonitor.sys` 与 `R0TrafficMonitor` 服务不会被 0.9.6 清理，也不会再被使用。排查别人的机器时可用 `sc query R0TrafficMonitor` 看是否有残留，需要清理就 `sc delete R0TrafficMonitor` 并删掉程序目录里的 `TrafficMonitor.sys`。

### 4.5 0.9.6 升级验证记录（2026-11-29）

- 编译（VS 2022 x64 Release）：完整版与 Lite 版均 0 错误。
- 输出目录：`Bin\x64\Release` 里 10 个硬件监控 DLL 齐全（`OpenHardwareMonitorApi.dll` + `LibreHardwareMonitorLib.dll` + 4.3 表里的 8 个依赖）。
- lhm_probe 实测（本机 Windows 11、13 代 Intel CPU、Intel 核显、已装 PawnIO 2.2）：四个 `SetXxxEnable` 全部 `true`、无缺失 DLL 的错误信息；读到 35 个 CPU 温度传感器、2 块 SSD 的温度、GPU 温度 59℃ 与占用率 13%，析构（`computer->Close()`）正常。
- **未验证**：没有 PawnIO 的机器上的表现。本机 `sc stop PawnIO` 返回 1052（驱动正在使用、拒绝停止），又不能为了测试卸载用户已装的驱动，所以上一条结论来自 0.9.6 源码阅读（`PawnIo.cs`、`IntelCpu.cs`、`RAMSPDToolkitDriver.cs`）而非实测；拿到干净机器时值得补一次。

#### PawnIO 安装引导验证（同轮，2026-11-29）

- 完整版与 Lite 版（VS 2022 x64 Release）重新编译 0 错误。
- 检测：临时控制台程序 `pawnio_probe` 直接编译 `PawnIoHelper.cpp`，本机读到 `GetInstallState = Installed, DisplayVersion = "2.2.0.0"`；`IsSupportedVersion` 的 12 组用例（`2.2.0` / `2.0` / `2.2.0.1` / `10.0.0` / `1.9.9` / `2` / `2.` / `2.x` / 空串等）全部符合预期。
- 安装器退出码：同一程序对不存在的目录返回 `-1`；把立即返回指定退出码的桩程序命名为 `PawnIO_setup.exe` 放进目录后，`RunInstaller` 分别得到 `0`、`3010`、`5`，与 `CreateProcessW` + `WaitForSingleObject` 的预期一致。
- 已装 2.2.0 时不弹窗：测试副本（临时改了互斥体名以便和本机正式实例共存，验证后已还原）启用 CPU+主板监控，运行 8 秒无任何对话框；若有硬件初始化失败会出现错误框，因此没有对话框也说明成功路径走到了检测。
- 强制走安装流程的临时构建（验证后已还原）实测四条提示（用自动化脚本记录 `#32770` 对话框文本并点击按钮）：提示框文案与 `IDS_PAWNIO_INSTALL_TIP` 一致；桩安装器返回 0 → “PawnIO 已安装完成，请重启 TrafficMonitor…”；返回 3010 → “需要重启电脑后才能生效”；返回 5 → “安装失败（退出码：5）”；目录里没有安装器 → “没有找到 PawnIO_setup.exe…请手动安装”。
- 打包脚本 `-Version 1.86.4` 四条路径实测：缓存缺失 → 按固定 URL 下载并 SHA256 校验通过；缓存有效 → 直接使用；缓存被改成 7 字节 → 判定无效并重新下载；URL 不可达 → 打印两条警告（下载失败 + zip 将缺少文件）后继续打包。完整版 zip 根目录含 `PawnIO_setup.exe`（3,410,960 字节）、`LICENSE_PAWNIO`、`PAWNIO_NOTICE.txt`；Lite 版三者都没有。
- **未验证**：没有 PawnIO 的真实机器上的“未安装”检测（本机已装 2.2.0，不能卸载）；官方 `PawnIO_setup.exe -install` 的真实静默行为、退出码与是否需要重启（测试用的是桩程序）；安装时本进程已经持有旧版 PawnIO 设备句柄是否会影响覆盖安装（可能表现为返回 3010 或失败）；杀软/反作弊对随包安装器的反应。

---

## 5. V1.86.1 修复的崩溃：根因与复现

> 本章是历史记录：V1.86.1 修复的是"发行包用了 0.9.6 却漏带 `DiskInfoToolkit` / `BlackSharp.Core`"。从本仓库现在签入 0.9.6 并补齐 4.3 的依赖之后，这条崩溃路径已经不存在；下面的复现方法要人为删掉依赖 DLL 才有效。

### 5.1 根因

勾选硬盘 → `Computer.IsStorageEnabled = true` → 库立即构造 `StorageGroup` → `StorageDevice` 引用 `DiskInfoToolkit` → 缺 DLL 抛 `FileNotFoundException` → 该路径无异常保护 → 异常穿过 C++/CLI 与 MFC 代码 → 进程退出（崩溃日志中 `RaiseException` → `VCRUNTIME140_1_CLR0400.dll` → `clr.dll` 的调用栈就是这么来的）。

原版 1.86 不崩的两个原因：① 用 0.9.4，没有 `DiskInfoToolkit` 依赖；② 0.9.4 的 `StorageGroup.AddHardware` 把整段磁盘枚举包在空的 `try/catch` 里，失败会被静默跳过，而 0.9.6 重写后没有这层保护。

### 5.2 如何在无界面环境下复现 / 验证

> 在当前仓库上要复现"缺 DLL"的旧行为，得先删掉 `OpenHardwareMonitorApi\DiskInfoToolkit.dll`（或 `BlackSharp.Core.dll`）再重新编译完整版。

1. 复制一份程序目录（**不要放在 Temp 下**，见 5.3 第 3 条）。
2. 编辑该目录的 `config.ini`：把 `[general]` 段的 `hardware_monitor_item` 设为 `15`（= CPU+显卡+硬盘+主板全部启用），并加上 `no_multistart_warning = true`。
3. 用管理员权限启动 `TrafficMonitor.exe`（程序清单要求管理员）。启动时的后台初始化线程就会走"启用硬盘"这条路径：
   - 未修复的版本：约 1 秒后崩溃，目录下出现 `error.log`，`%TEMP%` 下多一个 `.dmp`；
   - 已修复的版本：不崩溃，弹出一次错误提示，硬盘项自动关闭（`config.ini` 里 `hardware_monitor_item` 会在退出保存时变回 11）。

### 5.3 本机调试时容易踩的坑

1. **多实例互斥**：程序用一个命名互斥体（`TrafficMonitor-e8Ahk24HP6JC8hDy`，见 `TrafficMonitor.cpp`）检查多实例，已有实例在运行时新实例会直接退出（`InitInstance` 里 `return FALSE`）。做端到端测试前必须先退出正在运行的程序，否则会误以为"测试实例一闪而过"。
2. **管理员权限 / UAC**：清单要求 `requireAdministrator`，非管理员启动会弹 UAC。若某台机器把 UAC 设为对管理员静默放行，可直接用 `Start-Process -Verb RunAs` 启动。
3. **程序目录在 Temp 下会被强制改为把配置写到 `%APPDATA%\TrafficMonitor\`**（`TrafficMonitor.cpp` 的 `LoadGlobalConfig()`：路径里含 Temp 目录时 `portable_mode` 被强制置否），于是你改的 `config.ini` 根本不生效、硬件监控也不启动。**测试目录请放在 Temp 之外。**
4. 便携模式判定：程序目录有 `global_cfg.ini`（其中 `portable_mode = true`）时读同目录的 `config.ini`，否则读 `%APPDATA%\TrafficMonitor\config.ini`。

---

## 6. 诊断工具：lhm_probe

源码在 `wiggins-kong/tools/lhm_probe/`，是一个直接调用桥接层 `OpenHardwareMonitorApi.dll` 的控制台程序，用来在没有界面的情况下确认"某项硬件能否启用、失败原因是什么、能读到哪些传感器"。排查硬件监控问题（尤其是别的电脑上的）时非常有用。

用法：

```
:: 1) 编译（需要先编译过完整版，因为要链接 OpenHardwareMonitorApi.lib）
cd wiggins-kong\tools\lhm_probe
build.bat

:: 2) 把 exe 复制到被测程序目录（与 OpenHardwareMonitorApi.dll、LibreHardwareMonitorLib.dll 同级）
copy tm_lhm_probe.exe D:\SomeWhere\TrafficMonitor\

:: 3) 用管理员身份运行，结果写入当前目录的 tm_lhm_probe_out.txt
```

输出内容示例（0.9.6 + 依赖齐全，本机 PawnIO 2.2，节选）：

```
CreateInstance OK
SetCpuEnable(true)       -> true
SetGpuEnable(true)       -> true
SetMainboardEnable(true) -> true
SetHddEnable(true) -> true (seh_guard_caught=no)
    CpuTemperature (TM average) = 52.6
    GpuTemperature             = 59.0
    HddTemperature             = 55.9
    --- AllHDDTemperature (2 items) ---
        HS-SSD-C4000 2048G = 63.1
        YMTC PC411-1TB-B = 55.9
```

缺 DLL 时对应的 `SetXxxEnable` 会返回 `false`，并在 `error_message` 里带上原始异常文本（例如 `未能加载文件或程序集"DiskInfoToolkit, Version=1.1.2.0"...`）。

它内部把 `SetHddEnable` / `GetHardwareInfo` 调用都用 SEH 包住（模拟打补丁后 TrafficMonitor 的行为），所以即使库内部发生访问冲突，它也能继续跑完并记录结果。**注意**：如果要在未打补丁的旧版桥接 DLL 上测试，SEH 依然有效，但崩溃点可能出现在别处。

---

## 7. 发布流程

### 7.1 打标签自动发版

```
git switch master && git pull
# 1) 更新第 2 节的 4 个版本号位置
# 2) 在根目录 changelog.md 顶部新增一节：## V1.86.5
git commit -am "chore: 版本号更新到 V1.86.5"
git push origin master
git tag V1.86.5 && git push origin V1.86.5
```

工作流 `.github/workflows/release.yml` 会在标签推送后：

1. **create-release**（ubuntu）：解析标签得到版本号 → 用 `.github/scripts/extract_changelog.py` 从根目录 `changelog.md` 提取该版本章节 → `gh release create` 创建 Release（标题 `TrafficMonitorPlus V1.86.5`）。
2. **build-and-upload**（windows-2022）：检查并按需补装 MFC/ATL、C++/CLI、.NET 4.7.2 目标包 → 编译完整版与 Lite 版（x64）→ 用 `.github/scripts/package_release.ps1` 打包 → `gh release upload` 上传两个 zip。

说明与注意事项：

- Release 与构建是**两个 job**，创建 Release 在前、构建上传在后；构建 job 设置了 `continue-on-error: true`，所以构建万一失败，Release 仍然存在（只是没有附件），不会出现"什么都没发布"的情况。注意：这样一来工作流整体状态可能显示为成功，需要到 Actions 页面确认构建 job 是否也是 ✓。
- 构建 job **固定使用 `windows-2022` runner**：项目用 `PlatformToolset=v143` 并依赖 MFC/ATL，而 `windows-latest` 已迁移到更新版本的 Visual Studio（实测为 VS 18），缺少 v143 的 MFC 库会直接报 `MSB8041: MFC libraries are required for this project`（伴随 `afxres.h` 找不到）。如果以后 windows-2022 退役，需要改用能提供 v143 + MFC 的镜像，或把项目工具集升级到镜像自带且有 MFC 的版本。
- 构建前必须让 MSBuild 在 PATH 中（工作流用 `microsoft/setup-msbuild@v2`）；否则报 `'msbuild' is not recognized`。
- 打包脚本按 ZIP 规范写入正斜杠条目名，并且用 `Get-ChildItem -Name` 取相对路径（用 `Substring` 算相对路径在 runner 上会因为路径形态差异产生诸如 `64/` 的错误前缀）。
- 也支持手动触发（Actions → Release → Run workflow，填写标签名）；Release 已存在时会用 `gh release edit` 更新说明，附件用 `--clobber` 覆盖，因此可以安全重跑。
- 标签前缀 `v` / `V` 都可以；`changelog.md` 中的章节标题必须能被版本号匹配到（`## V1.86.5`）。
- 附件命名：`TrafficMonitorPlus_V<版本>_x64.zip`（完整版）、`TrafficMonitorPlus_V<版本>_x64_Lite.zip`（Lite 版）。
- 目前只构建 x64；如需 x86 / ARM64EC，参照上游 `.github/workflows/main.yml` 增加 msbuild 调用与打包即可（Lite 解决方案已支持 `--p:Platform=x86` / `ARM64EC`）。

### 7.2 发行包内容

```
TrafficMonitor.exe
OpenHardwareMonitorApi.dll
LibreHardwareMonitorLib.dll        (仅完整版；Lite 版没有)
DiskInfoToolkit.dll                (仅完整版)
BlackSharp.Core.dll                (仅完整版)
RAMSPDToolkit-NDD.dll              (仅完整版)
HidSharp.dll                       (仅完整版)
System.Memory.dll                  (仅完整版)
System.Buffers.dll                 (仅完整版)
System.Numerics.Vectors.dll        (仅完整版)
System.Runtime.CompilerServices.Unsafe.dll (仅完整版)
PawnIO_setup.exe                   (仅完整版；2.2.0，打包时校验大小与 SHA256)
LICENSE_PAWNIO                     (仅完整版；PawnIO 的 GPL-2.0 全文)
PAWNIO_NOTICE.txt                  (仅完整版；版本、哈希与源码地址)
language/*.ini
skins/**
LICENSE
LICENSE_CN
```

完整版的 DLL 由 `package_release.ps1` 按 `Bin\x64\Release\*.dll` 整体收集，清单以 4.3 为准；新增依赖后不用改脚本。`PawnIO_setup.exe` 不进 git，由打包脚本从 `Bin\tools\` 取或按 4.4 的固定 URL 下载；`LICENSE_PAWNIO` / `PAWNIO_NOTICE.txt` 在仓库根目录。

---

## 8. 皮肤与深浅色主题子系统

### 8.1 配置与界面

- 配置结构：`TrafficMonitor/CommonData.h` 的 `MainConfigData`：
  - `skin_auto_adapt`
  - `skin_name_dark_mode`
  - `skin_name_light_mode`
- 配置读写：`CTrafficMonitorApp::LoadConfig()` / `SaveConfig()`，对应 `config.ini` 的 `[skins]` 段。
- 皮肤清单与每个皮肤的独立字体、颜色、文本设置：`SkinManager.cpp`。
- 皮肤选择与自动切换开关：`SkinDlg.cpp`。
- 深色/浅色皮肤下拉框：`SkinAutoAdaptSettingDlg.cpp`。

### 8.2 运行时流程

1. `CWinVersionHelper` 构造时调用 `CWindowsSettingHelper::CheckWindows10LightTheme()`。
2. `CTrafficMonitorDlg::OnInitDialog()` 初始化 `CSkinManager`，再通过 `GetAutoAdaptSkinIndex()`选择启动皮肤。
3. `CTrafficMonitorDlg::OnTimer()` 每秒重新读取 `SystemUsesLightTheme`。
4. 主题状态变化后调用 `GetAutoAdaptSkinIndex()`，目标皮肤发生变化时执行 `ApplySkin()`。
5. `ApplySkin()` 负责重新加载布局、背景、字体、颜色、显示文本，并保存配置。
6. 用户在皮肤设置中确认后，`OnChangeSkin()` 也会立即解析并应用当前模式对应皮肤。

`GetAutoAdaptSkinIndex()` 必须保留以下回退规则：

- 非 Windows 10/11 或未启用自动切换时返回 `-1`；
- 映射为空时返回 `-1`；
- 配置的皮肤名称不存在时返回 `-1`；
- 返回 `-1` 时保持当前皮肤，不能默认使用皮肤索引 `0`。

### 8.3 最小验证

- 启动时 Windows 浅色模式应用浅色映射，深色模式应用深色映射。
- 仅修改映射并确认后，当前皮肤立即更新。
- 删除其中一套皮肤后，程序回退到当前皮肤且不崩溃。
- 两套映射选择同一皮肤时，主题变化不应触发不必要的重新加载。
- 旧配置中的皮肤名称带前导斜杠时，应通过 `SkinNameNormalize()` 正常匹配。

### 8.4 深浅色切换与托盘预留的协作约定（V1.86.3）

切换系统深浅色时资源管理器正在重绘重排任务栏，此时程序发出的任何同步调用（`Shell_NotifyIcon`、`NotifyIconSettings` 注册表扫键、UIA 查询）都会和任务栏线程互相拖慢，最坏情况两边互相卡死、任务栏整体假死甚至重启 explorer。因此约定：

- 通知区图标换色一律用 `Shell_NotifyIcon(NIM_MODIFY)` 就地更新，**绝不**走"删除+添加"——`CTrafficMonitorDlg::AddNotifyIcon()` / `DeleteNotifyIcon()` 在增删图标前后会关闭并重开任务栏窗口，导致托盘预留的占位图标整批销毁重建（V1.86.3 修复的根因）。
- `CTaskbarTrayReserve::NoteShellBusy()`（`TaskbarButtonSpacer.h`）在主题切换广播（`WM_SETTINGCHANGE(ImmersiveColorSet)`、`WM_DWMCOLORIZATIONCOLORCHANGED`、`WM_THEMECHANGED`）时静默 3 秒：期间 `SetReservedWidth()` 不做任何外壳/注册表调用，后台 UIA 查询线程也暂停；静默结束后自动恢复维护并补齐缺失的占位图标。

---

## 9. 显示桌面与最小化行为（V1.86.4）

悬浮窗没有任务栏按钮，被最小化后无法手动还原；点击"显示桌面"（任务栏右下角、Win+D）时桌面窗口会被抬升到悬浮窗之上，把悬浮窗遮住。V1.86.4 的约定：

- `CTrafficMonitorDlg::OnSysCommand()` 忽略 `SC_MINIMIZE`（Win+M / 显示桌面会向窗口发送此命令），避免悬浮窗被最小化。
- `SHOW_DESKTOP_TIMER`（`stdafx.h`，100 ms）在 `OnTimer()` 中：窗口被最小化时用 `ShowWindow(SW_SHOWNOACTIVATE)` 还原；悬浮窗可见且未置顶（`m_always_on_top` 为假、`m_hide_main_window` 为假）时调用 `CheckShowDesktop()`。
- `CheckShowDesktop()` 沿 `GW_HWNDPREV` 查找悬浮窗之前的桌面窗口（`GetShellWindow()` 或宿主 `SHELLDLL_DefView` 的窗口，遇到置顶窗口即停止），发现被遮住后用 `SetWindowPos(&wndNoTopMost, ...)` 把悬浮窗移到所有非置顶窗口之上。
- 桌面窗口只认 `GetShellWindow()` 与 `SHELLDLL_DefView` 的宿主窗口：其他 `WorkerW`（例如右键桌面菜单时短暂出现的）不能当作桌面窗口，否则悬浮窗会因误判而闪烁。

---

## 10. 待办 / 已知问题

- [ ] **显卡温度**：0.9.4 下读不到本机 Intel 核显的温度（只能读到利用率）；升级到 0.9.6 后能读到（本机 lhm_probe 实测 59℃，0.9.6 加入了 Intel iGPU 的 IGCL 遥测）。其他机器若仍显示 `--`，先跑官方 LibreHardwareMonitor GUI 看是否存在温度节点；没有的话属于库/硬件限制，不是 TrafficMonitor 的 bug。
- [ ] **更新通道**：`TrafficMonitor/UpdateHelper.cpp` 仍指向 `zhongyang219` 的仓库；若要改成 TrafficMonitorPlus 自己的更新通道，需要同时更新 `version.info` / `version_utf8.info` 中的链接（目前只改了 `<version>`）。
- [x] **PawnIO 驱动（0.9.6 的新前置条件）**：已随完整版提供官方 `PawnIO_setup.exe` 2.2.0 + `LICENSE_PAWNIO` / `PAWNIO_NOTICE.txt`，并在 CPU/主板监控启用时检测驱动缺失或过旧、弹窗一键安装（见 4.4 / 4.5）。剩余风险：安装器是内核驱动，部分杀软/反作弊可能拦截或误报；`-install` 在个别机器上可能需要重启电脑（退出码 3010）；卸载 TrafficMonitorPlus 不会卸载 PawnIO 驱动，用户需要自行在“应用和功能”里卸载；真实无驱动机器与官方 `-install` 的静默行为尚未实测（见 4.5）。
- [ ] 构建产物默认只有 x64 完整版 + x64 Lite 版；x86 / ARM64EC 未接入自动发布。
- [ ] 后续版本按 `1,86,N,0` 递增 `FILEVERSION` / `PRODUCTVERSION`（V1.86.5 为 `1,86,5,0`，下一版为 `1,86,6,0`），并同步显示版本。
- [ ] 仓库根目录下 `Screenshots/`、`UpdateLog/`、`Help*.md` 仍是上游内容，未做本地化调整（需要时再更新）。
