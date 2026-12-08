# iOS UI 自动化（仅用于你自己开发的 App）

三种可落地的「按节点/标识点击」方案，按你的环境选：

| 方案 | 运行环境 | 是否需要越狱 | 能否在 Windows 上执行 |
| --- | --- | --- | --- |
| [XCTest](xctest/README.md) | macOS + Xcode | 否 | 不能（只能写代码） |
| [Appium](appium/README.md) | macOS + Xcode（XCUITest driver） | 否 | 不能（只能写代码） |
| [越狱 Tweak](tweak/README.md) | 越狱 iPhone | 是 | **能**（CI/WSL 编译 deb，SSH 下发命令） |

> 共同前提：都是按 **`accessibilityIdentifier`** 定位控件，所以你的 App 里要给关键控件加上标识，
> 约定见 [`xctest/AccessibilityIdentifier.md`](xctest/AccessibilityIdentifier.md)。

## 目录

```
ios-ui-auto/
├── tweak/      越狱注入：dump 视图树 + 按 identifier 点击（Filter 限定 bundle id）
├── scripts/    SSH 下发指令的小工具（tap.sh / dump.sh）
├── xctest/     XCTest 基类与登录流程示例
└── appium/     Appium 2 + pytest 用例
```

## 边界

- 只用于**你自己开发**的 App。tweak 的 `Filter` 里只允许填你自己 App 的 bundle id。
- 不提供针对第三方 App 的注入、批量操作或界面自动点击脚本。
- Appium/XCTest 走的是 Apple 官方自动化通道（`XCUITest`），不修改任何 App 行为。
- 越狱 tweak 只是读视图树 + 触发控件事件，不改 App 逻辑、不伪造设备信息。

## 云端编译（GitHub Actions，推荐）

仓库里已带工作流 [`.github/workflows/build-tweak.yml`](.github/workflows/build-tweak.yml)，**只构建 rootless 包**（`iphoneos-arm64`），无需选择架构。

1. 打开 **Actions → Build UITapTweak (rootless) → Run workflow**
2. **Branch 选 `ui-auto`**（重要：`main` 上是主项目，没有本工程的 tweak 源码）
3. `bundle_id` 填**你自己 App** 的 bundle id，例如 `com.yourcompany.yourapp`
4. 运行结束后在该次运行的 **Artifacts** 下载 `uitap-tweak-deb`，就是可直接安装的
   `com.zoo.uitaptweak_1.0.0_iphoneos-arm64.deb`
5. 用 Sileo / Zebra 安装

适用：Dopamine、palera1n rootless，或设备上存在 `/var/jb` 的越狱环境。

推送代码到 `ui-auto` 分支也会自动构建一次（用默认占位 bundle id）。构建日志无论成功失败都会推到 `ci-logs` 分支的 `build-log.txt`。

## 巨魔（TrollStore）怎么用

TrollStore 只能装 ipa，装不了 deb。两种用法：

### A. 巨魔 + TrollFools 注入 dylib（无需越狱）

1. Actions 构建完成后，在该次运行的 Artifacts 下载 **`uitap-tweak-dylib`**，解压得到 `UITapTweak.dylib`
2. 用 TrollStore 安装 **TrollFools**（IPA）
3. 打开 TrollFools → 选择**你自己开发的 App** → 注入 → 选中 `UITapTweak.dylib`
4. 重启该 App（TrollFools 会重签，正常现象）

流水线会打印校验结果：`OK: 不依赖 libsubstrate` 表示可以在 TrollStore 环境加载。
若打印 `WARN: 仍引用 libsubstrate`，说明该产物需要越狱环境，请改用 deb。

> TrollFools 是按「目标 App」注入的，作用对象由你在注入时选择——**只选你自己的 App**。

### B. 有越狱：直接装 deb

在该次运行的 Artifacts 下载 **`uitap-tweak-deb`**，用 Sileo / Zebra 安装
（`com.zoo.uitaptweak_1.0.0_iphoneos-arm64.deb`）。

### 两种方式共同的指令通道（沙盒内，无需越狱权限）

注入/安装后行为一致，文件都在**目标 App 自己的 Documents**：

```
<App容器>/Documents/uitaptweak.plist          ← 下发指令（读完即删）
<App容器>/Documents/uitaptweak.dump.plist     ← dump 结果（字符串数组）
<App容器>/Documents/uitaptweak.log            ← 最近 200 条日志
```

容器路径形如 `/var/mobile/Containers/Data/Application/<UUID>/Documents`。
TrollStore 环境没有 SSH 时，用 Filza 进入该 App 的「数据目录 → Documents」编辑 plist 即可。

> 早期版本用的 `/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist` 仍会被读取（越狱下兼容），
> 但在 TrollStore（无越狱）环境里 App 沙盒写不了那个路径，所以以 Documents 为准。

## Windows + 越狱机：完整流程（本地编译，备用）

只需要 Windows、WSL 和一台越狱 iPhone，不需要 Mac。全部在 `ios-ui-auto/` 内完成。

### 第 0 步：装 WSL（只做一次）

以管理员打开 PowerShell：

```powershell
wsl --install -d Ubuntu
```

装好后重启，设置 Ubuntu 用户名密码。

### 第 1 步：准备编译环境（只做一次）

在 Windows 的 Git Bash 或 WSL 里执行：

```bash
bash ios-ui-auto/scripts/wsl-setup-theos.sh
```

脚本做的事（与 CI 里 `Randomblock1/theos-action` 一致）：

1. apt 安装 `build-essential fakeroot rsync perl zip wget git libncurses6 libtinfo6 libz3-dev libplist-utils libssl-dev`
2. `git clone --recursive https://github.com/theos/theos` 到 `~/theos`
3. 下载 Linux 工具链 `kabiroberai/swift-toolchain-linux` 的 `swift-5.8-ubuntu22.04.tar.xz` 解压到 `$THEOS/toolchain`
   （这就是 clang / ld64 / ldid 的来源，不是 `theos/toolchain` 那个 404 的仓库）
4. 下载 `theos/sdks` 的 `master.tar.gz` 并解出所有 `*.sdk`

装完把下面两行加入 `~/.bashrc`：

```bash
export THEOS=$HOME/theos
export PATH="$THEOS/bin:$PATH"
```

### 第 2 步：把 tweak 指向你的 App

编辑 [`tweak/UITapTweak.plist`](tweak/UITapTweak.plist)，把 `com.example.yourapp` 改成你 App 的 bundle id：

```xml
{ Filter = { Bundles = ( "com.yourcompany.yourapp" ); }; }
```

### 第 3 步：编译

双击或在 cmd 里运行：

```bat
ios-ui-auto\scripts\build-tweak-wsl.cmd
```

- 产物：`ios-ui-auto\tweak\packages\com.zoo.uitaptweak_1.0.0_iphoneos-arm64.deb`（rootless）
- 脚本已固定使用 `THEOS_PACKAGE_SCHEME=rootless`，并把 `control` 的 `Architecture` 设为
  `iphoneos-arm64`，无需额外参数

### 第 4 步：安装

两种方式任选：

**A. Sileo 安装（最稳）**：把 deb 拷到手机（局域网 / 文件 App / 网盘），Sileo 打开即可安装。

**B. SSH 安装**（设备已装 OpenSSH）：

```bash
bash ios-ui-auto/scripts/deploy-deb.sh 192.168.1.20 MyApp
```

第二个参数是你 App 的 `CFBundleExecutable`（`Info.plist` 里那个可执行名），脚本会顺带重启它。

### 第 5 步：下发点击 / 导出视图树

Windows 自带 OpenSSH 客户端，Git Bash 里直接跑：

```bash
# 第二个参数是你自己 App 的 bundle id，脚本会自动定位它的数据容器
bash ios-ui-auto/scripts/dump.sh 192.168.1.20 com.yourcompany.yourapp
bash ios-ui-auto/scripts/tap.sh  192.168.1.20 com.yourcompany.yourapp login.submit
```

> 如果设备没装 OpenSSH，用 Filza 进入该 App 的数据目录 → `Documents/`，
> 编辑 `uitaptweak.plist`（`action=tap` 或 `dump`，`identifier=...`），
> 结果从同目录的 `uitaptweak.dump.plist` / `uitaptweak.log` 读。
