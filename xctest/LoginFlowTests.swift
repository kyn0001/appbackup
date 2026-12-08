import XCTest

/// 示例：登录流程 UI 测试
/// 把这两个文件加入你 Xcode 工程的 UI Test target 即可（不需要改 App 源码，
/// 但 App 里要给控件设置 accessibilityIdentifier，见 AccessibilityIdentifier.md）。
final class LoginFlowTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // 建议你 App 里处理这些启动参数：清空本地状态、使用测试账号
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launchEnvironment = ["UITEST_ACCOUNT": "demo@example.com"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    func testLoginSucceeds() throws {
        XCTAssertTrue(UITest.waitForExistence(app, id: "login.username", timeout: 15),
                      "登录页没出现，先确认 App 启动正常")

        UITest.input(app, id: "login.username", text: "demo@example.com")
        UITest.input(app, id: "login.password", text: "Pa55w0rd!")
        UITest.tap(app, id: "login.submit")

        UITest.expectExists(app, id: "home.title", timeout: 15,
                            message: "登录成功后没有进入首页")
    }

    func testLoginShowsErrorWhenPasswordWrong() throws {
        UITest.input(app, id: "login.username", text: "demo@example.com")
        UITest.input(app, id: "login.password", text: "wrong-password")
        UITest.tap(app, id: "login.submit")

        UITest.expectExists(app, id: "login.error", timeout: 10,
                            message: "密码错误时应显示错误提示")
    }

    func testLogoutReturnsToLogin() throws {
        UITest.input(app, id: "login.username", text: "demo@example.com")
        UITest.input(app, id: "login.password", text: "Pa55w0rd!")
        UITest.tap(app, id: "login.submit")
        UITest.expectExists(app, id: "home.title", timeout: 15)

        UITest.tap(app, id: "home.settings")
        UITest.tap(app, id: "settings.logout")

        UITest.expectExists(app, id: "login.username", timeout: 10,
                            message: "退出后应回到登录页")
    }

    /// 写用例时找不到标识，就先跑这个把整棵树打出来
    func testDumpAccessibilityTree() throws {
        UITest.dumpTree(app)
    }
}
