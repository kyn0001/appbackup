# 给控件加 accessibilityIdentifier（约定）

XCTest 与 Appium 都靠 `accessibilityIdentifier` 定位控件。你 App 里给关键控件加上它，
自动化脚本才稳定（比按文案匹配可靠得多，也不受多语言影响）。

## 命名规范

```
<页面>.<元素名>
```

| 页面 | 示例 |
| --- | --- |
| 登录 | `login.username`、`login.password`、`login.submit`、`login.error` |
| 首页 | `home.title`、`home.settings`、`home.list` |
| 设置 | `settings.logout`、`settings.theme` |
| 通用 | `common.back`、`common.done`、`common.cancel` |

规则：

- 全小写，`点` 分隔，不要用中文与空格
- 同一页内唯一；列表行可用 `list.item.\(index)` 或 `list.item.\(stableID)`
- 只在需要被自动化/无障碍访问的控件上设置，不必全量

## Swift（UIKit）

```swift
usernameField.accessibilityIdentifier = "login.username"
passwordField.accessibilityIdentifier = "login.password"
submitButton.accessibilityIdentifier = "login.submit"

// 自定义容器视图也可以设置，便于整体点击
cell.accessibilityIdentifier = "list.item.\(item.id)"
```

## Swift（SwiftUI）

```swift
TextField("账号", text: $username)
    .accessibilityIdentifier("login.username")

Button("登录") { login() }
    .accessibilityIdentifier("login.submit")
```

## Objective-C

```objc
self.usernameField.accessibilityIdentifier = @"login.username";
self.passwordField.accessibilityIdentifier = @"login.password";
self.submitButton.accessibilityIdentifier = @"login.submit";
```

## 校验方式

Xcode 里用 **Accessibility Inspector**（Xcode → Open Developer Tool）指向模拟器，
或直接跑 `LoginFlowTests.testDumpAccessibilityTree()`，看 `app.debugDescription`
里每个节点的 `identifier:` 是否与约定一致。

## 和越狱 tweak 的关系

[`../tweak/Tweak.xm`](../tweak/Tweak.xm) 的 dump 输出里 `id=` 就是
`accessibilityIdentifier`，`label=` 是 `accessibilityLabel`。两边用同一套命名即可复用定位逻辑。

## 注意

- 不要把敏感信息（手机号、token）放进 identifier
- App 上架前保留这些 identifier 是正常做法（无障碍与自动化测试都需要）
- 若某控件是纯 `UILabel`，`accessibilityIdentifier` 同样有效，可直接断言其存在
