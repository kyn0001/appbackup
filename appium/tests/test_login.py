"""示例：登录流程自动化（按 accessibilityIdentifier 查找并点击）。

运行：
  export APP_BUNDLE_ID=com.yourcompany.yourapp
  export IOS_UDID=<真机 UDID>          # 模拟器可省略
  pytest -v appium/tests
"""

from appium.webdriver.common.appiumby import AppiumBy
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait


def wait_element(driver, accessibility_id: str, timeout: int = 15):
    return WebDriverWait(driver, timeout).until(
        EC.presence_of_element_located((AppiumBy.ACCESSIBILITY_ID, accessibility_id)),
        message=f"找不到 accessibilityIdentifier = {accessibility_id}",
    )


def tap(driver, accessibility_id: str, timeout: int = 15):
    element = wait_element(driver, accessibility_id, timeout)
    element.click()
    return element


def input_text(driver, accessibility_id: str, text: str, timeout: int = 15):
    element = wait_element(driver, accessibility_id, timeout)
    element.click()
    current = element.get_attribute("value")
    if current:
        element.clear()
    element.send_keys(text)
    return element


def exists(driver, accessibility_id: str, timeout: int = 5) -> bool:
    try:
        WebDriverWait(driver, timeout).until(
            EC.presence_of_element_located((AppiumBy.ACCESSIBILITY_ID, accessibility_id))
        )
        return True
    except Exception:
        return False


def test_login_succeeds(driver):
    input_text(driver, "login.username", "demo@example.com")
    input_text(driver, "login.password", "Pa55w0rd!")
    tap(driver, "login.submit")

    assert wait_element(driver, "home.title", 20).is_displayed(), "登录后没有进入首页"


def test_login_shows_error_for_wrong_password(driver):
    input_text(driver, "login.username", "demo@example.com")
    input_text(driver, "login.password", "wrong-password")
    tap(driver, "login.submit")

    assert exists(driver, "login.error", 10), "密码错误时应显示错误提示"


def test_dump_page_source_when_needed(driver):
    """找不到标识时，打印整页无障碍树（对应 XCTest 的 app.debugDescription）"""
    print(driver.page_source)
