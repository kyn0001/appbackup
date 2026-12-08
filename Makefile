# ============================================================
#  Toolbox —— 一个 iOS 原生风格的越狱自用 App（免签名）
#  构建：make package FINALPACKAGE=1
#  打包 ipa：./scripts/make-ipa.sh
# ============================================================

export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:14.0

# 需要生成 rootless 的 deb（Dopamine / palera1n rootless）时：
#   make THEOS_PACKAGE_SCHEME=rootless package FINALPACKAGE=1
# TrollStore 安装 ipa 时无需 rootless，默认 rootful 编译即可。

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += ToolboxApp

include $(THEOS_MAKE_PATH)/aggregate.mk
