include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Toolbox

Toolbox_FILES = main.m \
	AppDelegate.m \
	TBStore.m \
	TBZipWriter.m \
	TBAppScanner.m \
	TBSnapshotManager.m \
	TBProfilesViewController.m \
	TBAppsViewController.m \
	TBSettingsViewController.m \
	TBProgressHUD.m

Toolbox_FRAMEWORKS = UIKit Foundation QuartzCore
Toolbox_LIBRARIES = z
Toolbox_CFLAGS = -fobjc-arc -Wall -Wno-unused-parameter
# 越狱/TrollStore 环境需要放开沙盒，才能读写其它 App 的数据容器
Toolbox_CODESIGN_FLAGS = -Sentitlements.plist
Toolbox_INSTALL_PATH = /Applications

include $(THEOS_MAKE_PATH)/application.mk

after-install::
	install.exec "killall -9 Toolbox || true"
