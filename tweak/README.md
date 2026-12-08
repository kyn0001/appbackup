# UITapTweak（自研 App 的 UI 自动化调试 Tweak）

注入你自己的 App，提供两个能力：

1. **dump 视图树**：输出每个 `UIView` 的类名、`accessibilityIdentifier`、`accessibilityLabel`、frame、hidden
2. **按标识点击**：给一个 `accessibilityIdentifier`（或 label），找到控件并触发 `TouchUpInside`；非 `UIControl` 走 `accessibilityActivate`

指令通过本地 plist 文件下发，**不监听任何网络端口**，也**不修改 App 业务逻辑**。

## 1. 指定作用对象

编辑 [`UITapTweak.plist`](UITapTweak.plist)，把占位符改成**你自己 App** 的 bundle id：

```xml
{
	Filter = {
		Bundles = (
			"com.yourcompany.yourapp"
		);
	};
}
```

## 2. 编译

需要 Theos（WSL / macOS）：

```bash
make -C ios-ui-auto/tweak package FINALPACKAGE=1
# 产物：ios-ui-auto/tweak/packages/com.zoo.uitaptweak_1.0.0_iphoneos-arm64.deb
```

rootless 越狱（Dopamine / palera1n rootless）：

```bash
make -C ios-ui-auto/tweak THEOS_PACKAGE_SCHEME=rootless package FINALPACKAGE=1
```

## 3. 安装

Sileo / Zebra 安装上面的 deb → 上滑杀掉你的 App → 重新打开。

注入成功会在日志文件里留一行「UITapTweak 已注入 <bundle id>」。

## 4. 下发指令

指令文件：`/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist`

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

tweak 每 0.5 秒轮询一次，读到指令后**立刻删除该文件**再执行，所以不会重复点击。

三种下发方式：

- SSH：用 [`../scripts/tap.sh`](../scripts/tap.sh) / [`../scripts/dump.sh`](../scripts/dump.sh)
- Filza：直接编辑上面的 plist
- 你自己的调试 App / 脚本用 `scp` 上传

## 5. 读取结果

| 文件 | 内容 |
| --- | --- |
| `/var/mobile/Library/Preferences/com.zoo.uitaptweak.dump.plist` | dump 结果（字符串数组，每行一个节点） |
| `/var/mobile/Library/Preferences/com.zoo.uitaptweak.log` | 最近 200 条操作日志（注入、收到指令、命中/未命中） |

取回示例：

```bash
ssh root@192.168.1.20 "cat /var/mobile/Library/Preferences/com.zoo.uitaptweak.dump.plist"
```

## 6. 已支持 / 未支持

- ✅ `UIButton`、`UISwitch`、`UISegmentedControl`、`UISlider`、`UITextField` 等 `UIControl` 子类：直接投递 `TouchUpInside`
- ✅ 自定义视图（带手势或实现了 `accessibilityActivate`）：调用 `accessibilityActivate`
- ✅ 按 `accessibilityLabel` 兜底匹配
- ❌ 纯坐标点击（不做，避免变成通用外挂）
- ❌ 模拟键盘输入 / 滑动
- ❌ 作用于第三方 App（Filter 只允许一个明确 bundle id）

需要输入文本时，建议用 XCTest/Appium（官方自动化通道），或让 App 暴露一个调试用的 `NSUserDefaults` 开关。

## 7. 卸载

Sileo 卸载 `com.zoo.uitaptweak`，并删除：

```
/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist
/var/mobile/Library/Preferences/com.zoo.uitaptweak.dump.plist
/var/mobile/Library/Preferences/com.zoo.uitaptweak.log
```

重启你的 App 即恢复原状。
