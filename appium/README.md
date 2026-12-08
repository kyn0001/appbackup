# Appium 方案（Python + pytest）

用 Appium 2 + XCUITest driver 按 `accessibilityIdentifier` 操作你自己的 App。
**iOS 端必须由 macOS 承载**（WebDriverAgent 需要 Xcode 编译），Windows 上只能作为客户端连远程 Mac。

## 1. 环境（在 macOS 上）

```bash
# Node.js 18+ 之后
npm install -g appium
appium driver install xcuitest

# Python 依赖
python3 -m venv .venv && source .venv/bin/activate
pip install -r appium/requirements.txt
```

启动 Appium server：

```bash
appium --base-path /wd/hub      # 或直接 appium
```

## 2. 配置被测 App

```bash
export APPIUM_URL=http://127.0.0.1:4723
export APP_BUNDLE_ID=com.yourcompany.yourapp   # 你自己的 App
export IOS_UDID=<真机 UDID>                     # 模拟器可省略
```

真机还需：

- 设备已信任、已开启开发者模式
- 首次运行会编译并安装 WebDriverAgent，耗时 1–3 分钟
- 用免费证书时需要在 Xcode 里给 WDA 配好签名（或直接用模拟器先跑通）

## 3. 运行用例

```bash
pytest -v appium/tests
```

## 4. 用例写法

```python
tap(driver, "login.submit")                        # 按 identifier 点击
input_text(driver, "login.username", "demo")       # 输入
assert exists(driver, "home.title")                # 断言出现
print(driver.page_source)                          # 打印整页节点树
```

`tests/test_login.py` 里的 helper（`wait_element` / `tap` / `input_text` / `exists`）
可以直接复制到你自己的测试目录继续扩展。

## 5. 与 XCTest 的分工

| 场景 | 建议 |
| --- | --- |
| 只测 iOS、就在本机跑 | XCTest（更快，无需 server） |
| 要多设备/多平台、或用 Python 组织用例 | Appium |
| 想在 Windows 上驱动 iOS | Appium 客户端 + 远程 Mac 上的 Appium server |
| 想在越狱机上直接点自家 App 的节点 | [`../tweak/`](../tweak/README.md) |

## 6. 常见问题

**`Unable to start WebDriverAgent`**
Xcode 命令行工具未选对：`sudo xcode-select -s /Applications/Xcode.app`；
真机还需处理 WDA 签名。

**`element not found`**
先 `print(driver.page_source)` 看真实 identifier；确认元素在可视区域（必要时先 `driver.swipe(...)`）。

**点击无效**
目标不是 `UIControl` 且未实现 `accessibilityActivate`。改控件实现，或退化为点击其父级可交互视图。
