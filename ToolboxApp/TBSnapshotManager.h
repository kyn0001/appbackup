#import <Foundation/Foundation.h>
#import "TBAppScanner.h"
#import "TBStore.h"

NS_ASSUME_NONNULL_BEGIN

/// 一份快照 = 某个 App 在「某个账号已登录」状态下，数据容器的完整副本。
@interface TBSnapshot : NSObject

@property (nonatomic, copy) NSString *snapshotID;
@property (nonatomic, copy) NSString *name;        // 用户起的账号名
@property (nonatomic, strong) NSDate *createdAt;
@property (nonatomic) NSUInteger fileCount;
@property (nonatomic) unsigned long long totalBytes;
@property (nonatomic, copy) NSString *directory;   // 快照根目录（内含 files/ 与 meta.plist）
@property (nonatomic) TBSnapshotScope scope;       // 创建时使用的备份范围

@end

@interface TBSnapshotManager : NSObject

+ (instancetype)sharedManager;

/// ~/Documents/Snapshots
- (NSString *)snapshotsRoot;

/// 某个目标 App 的全部快照，按创建时间倒序
- (NSArray<TBSnapshot *> *)snapshotsForBundleID:(NSString *)bundleID;

/// 创建快照：把目标 App 的数据容器复制一份（不改变原数据，不影响当前登录）
- (nullable TBSnapshot *)createSnapshotForApp:(TBInstalledApp *)app
                                         name:(NSString *)name
                                        scope:(TBSnapshotScope)scope
                                     progress:(void (^_Nullable)(NSUInteger done, NSString *currentItem))progress
                                        error:(NSError *_Nullable *_Nullable)error;

/// 恢复快照：先结束目标 App 进程，再把快照内容整体写回数据容器
- (BOOL)restoreSnapshot:(TBSnapshot *)snapshot
                  toApp:(TBInstalledApp *)app
               progress:(void (^_Nullable)(NSUInteger done, NSString *currentItem))progress
                  error:(NSError *_Nullable *_Nullable)error;

- (BOOL)renameSnapshot:(TBSnapshot *)snapshot newName:(NSString *)newName error:(NSError *_Nullable *_Nullable)error;
- (BOOL)deleteSnapshot:(TBSnapshot *)snapshot error:(NSError *_Nullable *_Nullable)error;

/// 导出为 zip（存到 ~/Documents/Exports），返回 zip 路径
- (nullable NSString *)exportSnapshotToZip:(TBSnapshot *)snapshot error:(NSError *_Nullable *_Nullable)error;

- (unsigned long long)totalSnapshotSize;
/// 所有 App、所有账号的快照总数
- (NSUInteger)totalSnapshotCount;
- (BOOL)clearAllSnapshotsWithError:(NSError *_Nullable *_Nullable)error;

/// 该相对路径是否属于「仅登录数据」范围（供设备标识扫描页展示与过滤用）
+ (BOOL)isLoginScopeRelativePath:(NSString *)relative isDirectory:(BOOL)isDirectory;

@end

NS_ASSUME_NONNULL_END
