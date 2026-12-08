#import <UIKit/UIKit.h>
#import "TBAppScanner.h"

NS_ASSUME_NONNULL_BEGIN

/// 设备标识扫描页：只读列出容器内可能存放设备标识的文件，并可把这些文件纳入快照备份。
@interface TBDeviceIdViewController : UIViewController

- (instancetype)initWithApp:(nullable TBInstalledApp *)app;

@end

NS_ASSUME_NONNULL_END
