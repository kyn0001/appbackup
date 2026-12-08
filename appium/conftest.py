"""Appium + pytest 夹具：连接 iOS 设备/模拟器并启动被测 App。

环境变量：
  APPIUM_URL      Appium server 地址，默认 http://127.0.0.1:4723
  APP_BUNDLE_ID   被测 App 的 bundle id（必填，用你自己的 App）
  IOS_UDID        设备 UDID（真机必填；模拟器可留空）
"""

import os

import pytest
from appium import webdriver
from appium.options.ios import XCUITestOptions

APPIUM_URL = os.environ.get("APPIUM_URL", "http://127.0.0.1:4723")
BUNDLE_ID = os.environ.get("APP_BUNDLE_ID", "com.example.yourapp")
IOS_UDID = os.environ.get("IOS_UDID", "").strip()


@pytest.fixture()
def driver():
    options = XCUITestOptions()
    options.platform_name = "iOS"
    options.automation_name = "XCUITest"
    options.bundle_id = BUNDLE_ID
    options.no_reset = True
    options.set_capability("wdaLaunchTimeout", 180000)
    options.set_capability("newCommandTimeout", 180)

    if IOS_UDID:
        options.udid = IOS_UDID

    session = webdriver.Remote(APPIUM_URL, options=options)
    # 统一用显式等待，避免隐式等待掩盖时序问题
    session.implicitly_wait(0)

    try:
        yield session
    finally:
        session.quit()
