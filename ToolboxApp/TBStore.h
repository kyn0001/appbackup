#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TBAppearance) {
	TBAppearanceSystem = 0,
	TBAppearanceLight = 1,
	TBAppearanceDark = 2,
};

/// 快照范围：决定一份快照要备份多少数据
typedef NS_ENUM(NSInteger, TBSnapshotScope) {
	/// 仅登录相关（默认）：Preferences / Cookies / WebKit / SyncedPreferences 与顶层配置文件，体积很小
	TBSnapshotScopeLogin = 0,
	/// 全部数据：仍排除 tmp、Library/Caches、Logs、SplashBoard 等缓存
	TBSnapshotScopeEverything = 1,
};

/// 偏好设置：外观、快照范围、当前正在管理（做账号快照）的目标 App。
@interface TBStore : NSObject

+ (instancetype)sharedStore;

@property (nonatomic) TBAppearance appearance;
/// 默认 TBSnapshotScopeLogin（只存登录数据，避免快照过大）
@property (nonatomic) TBSnapshotScope snapshotScope;
/// 目标 App 的 Bundle ID（多个账号所在的那个 App）
@property (nonatomic, copy, nullable) NSString *targetBundleID;
/// 目标 App 的显示名，便于界面上直接展示
@property (nonatomic, copy, nullable) NSString *targetDisplayName;

/// 「设备标识扫描」里手动纳入备份的额外文件（相对数据容器路径）
@property (nonatomic, strong, readonly) NSArray<NSString *> *extraIncludePaths;
- (void)addExtraIncludePaths:(NSArray<NSString *> *)paths;
- (void)removeExtraIncludePath:(NSString *)path;
- (void)clearExtraIncludePaths;

- (void)applyAppearance;

@end

NS_ASSUME_NONNULL_END
