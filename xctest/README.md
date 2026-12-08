# XCTest 方案（官方 UI 自动化）

按 `accessibilityIdentifier` 查找并点击控件，走 Apple 官方 XCUITest，不修改 App 行为。
**必须在 macOS + Xcode 上运行**（Windows 只能编辑代码）。

## 1. 前置：给控件加标识

见 [`AccessibilityIdentifier.md`](AccessibilityIdentifier.md)。没有 identifier 也能按文案点，
但脚本会很脆，不建议。

## 2. 接入你的工程

1. Xcode 打开你的 App 工程
2. **File → New → Target → UI Testing Bundle**，名字例如 `MyAppUITests`
3. 把 [`UITestHelpers.swift`](UITestHelpers.swift) 与 [`LoginFlowTests.swift`](LoginFlowTests.swift)
   加入这个 UI Test target（不要加到主 App target）
4. 把 `LoginFlowTests` 里的 identifier 换成你 App 的实际值

## 3. 运行

命令行：

```bash
xcodebuild test \
  -workspace MyApp.xcworkspace \
  -scheme MyApp \
  -destination 'platform=iOS Simulator,name=iPhone 15' \
  -only-testing:MyAppUITests/LoginFlowTests
```

Xcode 里：Product → Test（⌘U），或点测试方法左侧的菱形按钮。

## 4. 建议给 App 加两个启动参数

在 `AppDelegate` / `SceneDelegate` 里读取，用于让测试可控：

| 参数 | 作用 |
| --- | --- |
| `-ui-testing` | 关闭动画、跳过引导页、使用测试环境域名 |
| `-reset-state` | 清空本地缓存/登录态，保证用例从干净状态开始 |
| `UITEST_ACCOUNT`（环境变量） | 测试账号，避免硬编码 |

示例：

```swift
let isUITesting = ProcessInfo.processInfo.arguments.contains("-ui-testing")
if isUITesting {
    UIView.setAnimationsEnabled(false)
}
if ProcessInfo.processInfo.arguments.contains("-reset-state") {
    UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
}
```

## 5. 需要多点几个节点做多账号测试

在用例里循环即可，每个账号一段：

```swift
func testSwitchBetweenAccounts() {
    for account in ["accountA@example.com", "accountB@example.com"] {
        UITest.input(app, id: "login.username", text: account)
        UITest.input(app, id: "login.password", text: "Pa55w0rd!")
        UITest.tap(app, id: "login.submit")
        UITest.expectExists(app, id: "home.title", timeout: 15)
        UITest.tap(app, id: "home.settings")
        UITest.tap(app, id: "settings.logout")
    }
}
```

## 6. 常见问题

**`element.isHittable == false`**
控件被遮挡、在屏幕外或动画未结束。先 `swipeUp()` 滚到可见区域，或在测试模式下关掉动画。

**点击没反应**
目标可能是非 `UIControl` 的自定义视图。给它加 `accessibilityIdentifier` 并实现
`accessibilityActivate()` 返回 `true`；或改成用 `UIButton` 承载点击。

**找不到元素但界面上明明有**
跑 `testDumpAccessibilityTree()` 打印 `app.debugDescription`，对照真实 identifier。
