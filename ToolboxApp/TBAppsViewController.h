#import <UIKit/UIKit.h>
#import "TBAppScanner.h"

NS_ASSUME_NONNULL_BEGIN

/// 已安装 App 列表。
/// - 作为 Tab 时：点击某个 App 即设为目标 App，并跳到「账号快照」页。
/// - 作为选择器时（设置了 onAppSelected）：点击后回调，由调用方关闭页面。
@interface TBAppsViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onAppSelected)(TBInstalledApp *app);

@end

NS_ASSUME_NONNULL_END
