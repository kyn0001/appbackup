#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TBAppearance) {
	TBAppearanceSystem = 0,
	TBAppearanceLight = 1,
	TBAppearanceDark = 2,
};

/// 偏好设置：外观、缓存排除、当前正在管理（做账号快照）的目标 App。
@interface TBStore : NSObject

+ (instancetype)sharedStore;

@property (nonatomic) TBAppearance appearance;
/// 默认 YES：创建快照时跳过 tmp/、Library/Caches 等纯缓存目录
@property (nonatomic) BOOL excludeCaches;
/// 目标 App 的 Bundle ID（多个账号所在的那个 App）
@property (nonatomic, copy, nullable) NSString *targetBundleID;
/// 目标 App 的显示名，便于界面上直接展示
@property (nonatomic, copy, nullable) NSString *targetDisplayName;

- (void)applyAppearance;

@end

NS_ASSUME_NONNULL_END
