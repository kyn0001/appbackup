export TARGET = iphone:clang:latest:14.0
export ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = IdfvTweak
IdfvTweak_FILES = Tweak.xm
IdfvTweak_CFLAGS = -fobjc-arc
IdfvTweak_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
