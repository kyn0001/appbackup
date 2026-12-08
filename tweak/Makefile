export TARGET = iphone:clang:latest:14.0
export ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = UITapTweak
UITapTweak_FILES = Tweak.xm
UITapTweak_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
UITapTweak_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
