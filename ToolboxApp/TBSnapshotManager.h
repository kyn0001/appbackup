#import <Foundation/Foundation.h>
#import "TBAppScanner.h"

/// 一份快照 = 某个 App 在「某个账号已登录」状态下，数据容器的完整副本。
@interface TBSnapshot : NSObject

@property (nonatomic, copy) NSString *snapshotID;
@property (nonatomic, copy) NSString *name;        // 用户起的账号名
@property (nonatomic, strong) NSDate *createdAt;
@property (nonatomic) NSUInteger fileCount;
@property (nonatomic) unsigned long long totalBytes;
@property (nonatomic, copy) NSString *directory;   // 快照根目录（内含 files/ 与 meta.plist）

@end

@interface TBSnapshotManager : NSObject

+ (instancetype)sharedManager;

/// ~/Documents/Snapshots
- (NSString *)snapshotsRoot;

/// 某个目标 App 的全部快照，按创建时间倒序
- (NSArray<TBSnapshot *> *)snapshotsForBundleID:(NSString *)bundleID;

/// 创建快照：把目标 App 的数据容器复制一份（不改变原数据，不影响当前登录）
- (TBSnapshot *)createSnapshotForApp:(TBInstalledApp *)app
                                name:(NSString *)name
                       excludeCaches:(BOOL)excludeCaches
                            progress:(void (^_Nullable)(NSUInteger done, NSString *currentItem))progress
                               error:(NSError **)error;

/// 恢复快照：先结束目标 App 进程，再把快照内容整体写回数据容器
- (BOOL)restoreSnapshot:(TBSnapshot *)snapshot
                  toApp:(TBInstalledApp *)app
               progress:(void (^_Nullable)(NSUInteger done, NSString *currentItem))progress
                  error:(NSError **)error;

- (BOOL)renameSnapshot:(TBSnapshot *)snapshot newName:(NSString *)newName error:(NSError **)error;
- (BOOL)deleteSnapshot:(TBSnapshot *)snapshot error:(NSError **)error;

/// 导出为 zip（存到 ~/Documents/Exports），返回 zip 路径
- (NSString *)exportSnapshotToZip:(TBSnapshot *)snapshot error:(NSError **)error;

- (unsigned long long)totalSnapshotSize;
/// 所有 App、所有账号的快照总数
- (NSUInteger)totalSnapshotCount;
- (BOOL)clearAllSnapshotsWithError:(NSError **)error;

@end
