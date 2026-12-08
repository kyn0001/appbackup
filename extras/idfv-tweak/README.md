# IdfvTweak（仅用于自研 App 的调试）

在你**自己开发**的 App 上做多账号 / 多环境测试时，把 `identifierForVendor` 固定成一个稳定值。

- 只 hook `-[UIDevice identifierForVendor]`
- 只在 [`IdfvTweak.plist`](IdfvTweak.plist) 里列出的 bundle id 内生效
- **不涉及** IDFA、Keychain、序列号、MAC 等其它标识
- 请只用于你自己开发的 App，不要把它指向他人 App

## 配置

编辑 [`IdfvTweak.plist`](IdfvTweak.plist)，把占位符换成你 App 的 Bundle ID：

```xml
{
	Filter = {
		Bundles = (
			"com.yourcompany.yourapp"
		);
	};
}
```

固定值的存放位置（首次运行时自动生成并写入）：

```
/var/mobile/Library/Preferences/com.zoo.idfvtweak.plist   →  key: UUID
```

想换一个固定值，直接改这个 plist 里的 `UUID`，然后重启目标 App。

## 编译

在 WSL / macOS 上（需已按主项目 [`scripts/setup-theos.sh`](../../scripts/setup-theos.sh) 装好 Theos）：

```bash
cd extras/idfv-tweak
make package FINALPACKAGE=1
```

产物：`packages/com.zoo.idfvtweak_*_iphoneos-arm64.deb`

## 安装

1. 用 Sileo / Zebra 安装上面生成的 deb（需要越狱环境，rootless 设备请加 `THEOS_PACKAGE_SCHEME=rootless` 重新编译）
2. 完全退出目标 App（上滑杀掉），再重新打开
3. 在 App 内打印或展示 `UIDevice.current.identifierForVendor` 验证已固定

## 卸载

Sileo 里卸载 `com.zoo.idfvtweak`，再删除
`/var/mobile/Library/Preferences/com.zoo.idfvtweak.plist`，重启目标 App 即恢复系统行为。

## 为什么不改你的 App 源码

两者等效：改源码是在 `identifierForVendor` 调用处返回固定值，Tweak 是在运行时拦截同一个返回值。
你不想动工程，就用这个注入方式；如果以后愿意改源码，建议在 Debug 构建里用一个环境变量/`NSUserDefaults` 开关控制，比注入更可控。
