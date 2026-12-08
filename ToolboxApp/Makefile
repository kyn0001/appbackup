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
	TBProgressHUD.m \
	TBDeviceIdScanner.m \
	TBDeviceIdViewController.m

# 明确把 Info.plist 作为 bundle 资源装进 Toolbox.app，
# 否则 Theos 在子工程目录下可能找不到 <AppName>-Info.plist，产出无 Info.plist 的 app。
Toolbox_RESOURCE_FILES = Info.plist

Toolbox_FRAMEWORKS = UIKit Foundation QuartzCore
Toolbox_LIBRARIES = z
# -Wno-nullability-completeness：不同 clang 版本对可空性标注的严格程度不同，避免阻断构建
Toolbox_CFLAGS = -fobjc-arc -Wall -Wno-unused-parameter -Wno-nullability-completeness
# 越狱/TrollStore 环境需要放开沙盒，才能读写其它 App 的数据容器
Toolbox_CODESIGN_FLAGS = -Sentitlements.plist
Toolbox_INSTALL_PATH = /Applications

include $(THEOS_MAKE_PATH)/application.mk

after-install::
	install.exec "killall -9 Toolbox || true"
