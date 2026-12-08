#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface TBInstalledApp : NSObject

@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *bundlePath;
/// 数据容器（Documents / Library 所在目录），无权限或未运行时可能为 nil
@property (nonatomic, copy, nullable) NSString *dataContainerPath;

@property (nonatomic, readonly) BOOL hasBackupableData;

@end

@interface TBAppScanner : NSObject

/// 同步扫描全部已安装 App，请在后台线程调用。
+ (NSArray<TBInstalledApp *> *)scanInstalledApps;

/// 快速自检：是否有遍历 Data 容器的权限（越狱 + entitlements 生效时为 YES）
+ (BOOL)hasContainerAccess;

/// 数据容器根目录可读性说明，用于界面提示
+ (NSString *)accessDiagnosis;

@end

NS_ASSUME_NONNULL_END
