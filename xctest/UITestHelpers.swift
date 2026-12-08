import XCTest

/// UI 测试统一入口：按 accessibilityIdentifier 查找、点击、输入、断言。
/// 所有方法在失败时都会带上调用处的文件名与行号，便于定位。
enum UITest {

    /// 按 identifier 查找元素（支持任意类型：button / textField / cell / 自定义视图）
    @discardableResult
    static func element(_ app: XCUIApplication,
                        id: String,
                        timeout: TimeInterval = 10,
                        file: StaticString = #filePath,
                        line: UInt = #line) -> XCUIElement {
        let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: timeout),
                      "找不到 accessibilityIdentifier = \(id) 的元素",
                      file: file, line: line)
        return element
    }

    /// 点击
    static func tap(_ app: XCUIApplication,
                    id: String,
                    timeout: TimeInterval = 10,
                    file: StaticString = #filePath,
                    line: UInt = #line) {
        let element = self.element(app, id: id, timeout: timeout, file: file, line: line)
        XCTAssertTrue(element.isHittable, "元素存在但当前不可点击：\(id)", file: file, line: line)
        element.tap()
    }

    /// 输入文本（会先清空已有内容）
    static func input(_ app: XCUIApplication,
                      id: String,
                      text: String,
                      timeout: TimeInterval = 10,
                      file: StaticString = #filePath,
                      line: UInt = #line) {
        let element = self.element(app, id: id, timeout: timeout, file: file, line: line)
        element.tap()
        element.clearTextIfNeeded()
        element.typeText(text)
    }

    /// 等待元素出现（不触发断言失败，返回 Bool）
    static func waitForExistence(_ app: XCUIApplication, id: String, timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any).matching(identifier: id).firstMatch.waitForExistence(timeout: timeout)
    }

    /// 等待元素消失
    @discardableResult
    static func waitForDisappearance(_ app: XCUIApplication, id: String, timeout: TimeInterval = 10) -> Bool {
        let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// 断言元素存在
    static func expectExists(_ app: XCUIApplication,
                             id: String,
                             timeout: TimeInterval = 10,
                             message: String? = nil,
                             file: StaticString = #filePath,
                             line: UInt = #line) {
        let exists = waitForExistence(app, id: id, timeout: timeout)
        XCTAssertTrue(exists, message ?? "期望出现元素：\(id)", file: file, line: line)
    }

    /// 断言元素不存在
    static func expectNotExists(_ app: XCUIApplication,
                                id: String,
                                timeout: TimeInterval = 5,
                                message: String? = nil,
                                file: StaticString = #filePath,
                                line: UInt = #line) {
        let exists = waitForExistence(app, id: id, timeout: timeout)
        XCTAssertFalse(exists, message ?? "期望元素消失：\(id)", file: file, line: line)
    }

    /// 找不到元素时打印整棵无障碍树，用来反查标识
    static func dumpTree(_ app: XCUIApplication) {
        print("=== ACCESSIBILITY TREE ===")
        print(app.debugDescription)
        print("=== END TREE ===")
    }
}

extension XCUIElement {

    /// 清空输入框已有内容
    func clearTextIfNeeded() {
        guard let currentValue = value as? String, !currentValue.isEmpty else {
            return
        }
        let placeholder = (self.placeholderValue ?? "")
        guard currentValue != placeholder else {
            return
        }
        let deleteSequence = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count)
        typeText(deleteSequence)
    }
}
