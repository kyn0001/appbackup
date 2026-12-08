# UITapTweak（自研 App 的 UI 自动化调试 Tweak）

注入你自己的 App，提供两个能力：

1. **dump 视图树**：输出每个 `UIView` 的类名、`accessibilityIdentifier`、`accessibilityLabel`、frame、hidden
2. **按标识点击**：给一个 `accessibilityIdentifier`（或 label），找到控件并触发 `TouchUpInside`；非 `UIControl` 走 `accessibilityActivate`

指令通过本地 plist 文件下发，**不监听任何网络端口**，也**不修改 App 业务逻辑**。

## 0. 两种安装方式

| 方式 | 条件 | 产物 |
| --- | --- | --- |
| TrollStore + TrollFools 注入 | 无需越狱，目标 App 能被 TrollFools 选择 | `UITapTweak.dylib`（Actions 的 `uitap-tweak-dylib`） |
| Sileo / Zebra 装 deb | 越狱（rootless） | `com.zoo.uitaptweak_1.0.0_iphoneos-arm64.deb` |

> TrollFools 是按目标 App 注入的，作用对象由你在注入时选择 —— **只选你自己开发的 App**。
> 若你在自己 App 里不方便加 `accessibilityIdentifier`，先 dump 一次看现有 `label=`，也能按 label 点击。

## 1. 文件通道（沙盒内，两种方式通用）

```
<App容器>/Documents/uitaptweak.plist          ← 下发指令（读到即删）
<App容器>/Documents/uitaptweak.dump.plist     ← dump 结果（字符串数组，每行一个节点）
<App容器>/Documents/uitaptweak.log            ← 最近 200 条日志
```

容器路径形如 `/var/mobile/Containers/Data/Application/<UUID>/Documents`。

越狱环境额外兼容旧路径（只读回退）：
`/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist`

> 为什么用 Documents：TrollStore 注入的代码运行在 App 沙盒内，写不了全局 Preferences。
> Documents 在两种环境都可写，所以指令与结果都放这里。

## 2. 指令格式

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>action</key>
	<string>tap</string>          <!-- 或 dump -->
	<key>identifier</key>
	<string>login.submit</string>
</dict>
</plist>
```

tweak 每 0.5 秒轮询一次，读到后**立刻删除文件**再执行，不会重复点击。

## 3. 下发方式

### A. SSH + 脚本（越狱或已装 OpenSSH）

```bash
# 第二个参数是你自己 App 的 bundle id，脚本会自动定位容器
bash ../scripts/dump.sh 192.168.1.20 com.yourcompany.yourapp
bash ../scripts/tap.sh  192.168.1.20 com.yourcompany.yourapp login.submit
```

### B. Filza 手动（TrollStore 环境推荐）

进入目标 App 的「数据目录 → Documents」，用 Filza 的 plist 编辑器修改 `uitaptweak.plist`。

## 4. 读取结果

| 文件（都在 App 的 Documents 下） | 内容 |
| --- | --- |
| `uitaptweak.dump.plist` | dump 结果（字符串数组，每行一个节点） |
| `uitaptweak.log` | 最近 200 条日志（注入、收到指令、命中/未命中） |

```bash
ssh root@192.168.1.20 "cat '<容器>/Documents/uitaptweak.log'"
```

## 5. 已支持 / 未支持

- ✅ `UIButton`、`UISwitch`、`UISegmentedControl`、`UISlider`、`UITextField` 等 `UIControl`：直接投递 `TouchUpInside`
- ✅ 自定义视图：调用 `accessibilityActivate`
- ✅ 按 `accessibilityLabel` 兜底匹配
- ❌ 纯坐标点击、模拟键盘输入、滑动手势
- ❌ 作用于第三方 App（TrollFools 里请只选自己的 App；deb 版请在 Filter 里写自己的 bundle id）

需要输入文本或滑动时，用 XCTest / Appium 这类官方自动化通道。

## 6. 卸载

- TrollFools：在 TrollFools 里对目标 App 取消注入
- deb：Sileo 卸载 `com.zoo.uitaptweak`

然后删除目标 App `Documents/` 下的三个 `uitaptweak*` 文件（以及越狱环境的
`/var/mobile/Library/Preferences/com.zoo.uitaptweak.*`，如果存在），重启 App。

## 7. 编译

云端：见主 [README](../README.md) 的「云端编译」。
本地：`scripts/build-tweak-wsl.cmd`（固定 rootless），或

```bash
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1
```
