#import "TBSnapshotManager.h"
#import "TBZipWriter.h"

#import <sys/sysctl.h>
#import <signal.h>
#import <string.h>
#import <unistd.h>

static NSString *const kTBSnapshotErrorDomain = @"com.zoo.appbackup.snapshot";
static NSString *const kTBMetaFileName = @"meta.plist";
static NSString *const kTBContainerMetadataName = @".com.apple.mobile_container_manager.metadata.plist";

static NSError *TBSnapshotError(NSString *message) {
	return [NSError errorWithDomain:kTBSnapshotErrorDomain
	                           code:1
	                       userInfo:@{ NSLocalizedDescriptionKey: message }];
}

static NSString *TBSanitizedFileName(NSString *name) {
	NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"];
	NSString *safe = [[name componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@"_"];
	safe = [safe stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (safe.length == 0) {
		safe = @"账号";
	}
	if (safe.length > 60) {
		safe = [safe substringToIndex:60];
	}
	return safe;
}

static BOOL TBRelativePathMatches(NSString *relative, NSString *prefix) {
	if ([relative isEqualToString:prefix]) {
		return YES;
	}
	return [relative hasPrefix:[prefix stringByAppendingString:@"/"]];
}

/// 登录数据体积护栏
static const unsigned long long kTBMaxLoginFileBytes = 8ULL * 1024 * 1024;   // 单文件 8 MB
static const unsigned long long kTBMaxLoginTotalBytes = 64ULL * 1024 * 1024;  // 合计 64 MB

/// 登录态常见存放目录
static BOOL TBPathIsLoginDirectory(NSString *relative) {
	return TBRelativePathMatches(relative, @"Library/Preferences") ||
	       TBRelativePathMatches(relative, @"Library/Cookies") ||
	       TBRelativePathMatches(relative, @"Library/SyncedPreferences") ||
	       TBRelativePathMatches(relative, @"Library/WebKit") ||
	       TBRelativePathMatches(relative, @"Library/Application Support");
}

/// 容器根 / Documents / Library 下的配置文件也算登录数据
static BOOL TBPathIsConfigFile(NSString *relative) {
	static NSSet<NSString *> *extensions = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		extensions = [NSSet setWithArray:@[ @"plist", @"json", @"db", @"sqlite", @"sqlite3", @"cfg", @"conf" ]];
	});
	if (![extensions containsObject:relative.pathExtension.lowercaseString]) {
		return NO;
	}
	NSArray<NSString *> *components = [relative componentsSeparatedByString:@"/"];
	if (components.count == 1) {
		return YES;
	}
	if (components.count == 2) {
		NSString *top = components.firstObject;
		return [top isEqualToString:@"Documents"] || [top isEqualToString:@"Library"];
	}
	return NO;
}

static BOOL TBShouldIncludeLoginFile(NSString *relative) {
	return TBPathIsLoginDirectory(relative) || TBPathIsConfigFile(relative);
}

static BOOL TBShouldEnterLoginDirectory(NSString *relative) {
	return TBPathIsLoginDirectory(relative) ||
	       [relative isEqualToString:@"Documents"] ||
	       [relative isEqualToString:@"Library"];
}

/// 结束名为 executableName 的进程（p_comm 截断到 16 字节）
static int TBKillProcessNamed(NSString *executableName, BOOL *wasRunning) {
	if (executableName.length == 0) {
		return 0;
	}

	int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
	size_t size = 0;
	if (sysctl(mib, 4, NULL, &size, NULL, 0) != 0 || size == 0) {
		return 0;
	}

	struct kinfo_proc *procs = malloc(size);
	if (!procs) {
		return 0;
	}
	if (sysctl(mib, 4, procs, &size, NULL, 0) != 0) {
		free(procs);
		return 0;
	}

	int killCount = 0;
	const char *target = executableName.UTF8String;
	int count = (int)(size / sizeof(struct kinfo_proc));

	for (int i = 0; i < count; i++) {
		const char *comm = procs[i].kp_proc.p_comm;
		if (comm && strncmp(comm, target, sizeof(procs[i].kp_proc.p_comm) - 1) == 0) {
			if (wasRunning) {
				*wasRunning = YES;
			}
			if (kill(procs[i].kp_proc.p_pid, SIGKILL) == 0) {
				killCount++;
			}
		}
	}

	free(procs);
	return killCount;
}

#pragma mark - TBSnapshot

@implementation TBSnapshot

- (NSString *)description {
	return [NSString stringWithFormat:@"<%@ %@ files=%lu bytes=%llu>",
	                                  self.name, self.snapshotID,
	                                  (unsigned long)self.fileCount, self.totalBytes];
}

@end

#pragma mark - TBSnapshotManager

@implementation TBSnapshotManager

+ (instancetype)sharedManager {
	static TBSnapshotManager *manager = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		manager = [[TBSnapshotManager alloc] init];
	});
	return manager;
}

- (NSString *)documentsDirectory {
	NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
	return documents.length > 0 ? documents : NSTemporaryDirectory();
}

- (NSString *)snapshotsRoot {
	return [[self documentsDirectory] stringByAppendingPathComponent:@"Snapshots"];
}

- (BOOL)shouldSkipRelativePath:(NSString *)relative {
	return TBRelativePathMatches(relative, @"tmp") ||
	       TBRelativePathMatches(relative, @"Library/Caches") ||
	       TBRelativePathMatches(relative, @"Library/SplashBoard") ||
	       TBRelativePathMatches(relative, @"Library/Logs");
}

#pragma mark 枚举

- (TBSnapshot *)snapshotAtDirectory:(NSString *)directory {
	NSString *metaPath = [directory stringByAppendingPathComponent:kTBMetaFileName];
	NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:metaPath];
	if (![meta isKindOfClass:[NSDictionary class]]) {
		return nil;
	}

	TBSnapshot *snapshot = [[TBSnapshot alloc] init];
	snapshot.directory = directory;
	snapshot.snapshotID = directory.lastPathComponent;
	snapshot.name = meta[@"name"] ?: @"未命名账号";
	snapshot.createdAt = meta[@"createdAt"] ?: [NSDate date];
	snapshot.fileCount = [meta[@"fileCount"] unsignedIntegerValue];
	snapshot.totalBytes = [meta[@"totalBytes"] unsignedLongLongValue];
	snapshot.scope = (TBSnapshotScope)[meta[@"scope"] integerValue];
	return snapshot;
}

- (NSArray<TBSnapshot *> *)snapshotsForBundleID:(NSString *)bundleID {
	if (bundleID.length == 0) {
		return @[];
	}

	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSString *bundleRoot = [[self snapshotsRoot] stringByAppendingPathComponent:bundleID];
	NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:bundleRoot error:NULL];

	NSMutableArray<TBSnapshot *> *snapshots = [NSMutableArray array];
	for (NSString *child in children) {
		NSString *directory = [bundleRoot stringByAppendingPathComponent:child];
		TBSnapshot *snapshot = [self snapshotAtDirectory:directory];
		if (snapshot) {
			[snapshots addObject:snapshot];
		}
	}

	[snapshots sortUsingComparator:^NSComparisonResult(TBSnapshot *a, TBSnapshot *b) {
		return [b.createdAt compare:a.createdAt];
	}];
	return snapshots;
}

#pragma mark 创建

- (TBSnapshot *)createSnapshotForApp:(TBInstalledApp *)app
                                name:(NSString *)name
                               scope:(TBSnapshotScope)scope
                            progress:(void (^)(NSUInteger, NSString *))progress
                               error:(NSError **)error {
	NSString *container = app.dataContainerPath;
	if (container.length == 0) {
		if (error) {
			*error = TBSnapshotError(@"该 App 没有可访问的数据容器（请先启动一次该 App，并确认权限正常）");
		}
		return nil;
	}

	NSFileManager *fileManager = [NSFileManager defaultManager];
	BOOL isDirectory = NO;
	if (![fileManager fileExistsAtPath:container isDirectory:&isDirectory] || !isDirectory) {
		if (error) {
			*error = TBSnapshotError([NSString stringWithFormat:@"数据容器不存在：%@", container]);
		}
		return nil;
	}

	NSString *displayName = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (displayName.length == 0) {
		if (error) {
			*error = TBSnapshotError(@"账号名不能为空");
		}
		return nil;
	}

	NSString *snapshotID = [[NSUUID UUID] UUIDString];
	NSString *bundleRoot = [[self snapshotsRoot] stringByAppendingPathComponent:app.bundleID];
	NSString *snapshotDirectory = [bundleRoot stringByAppendingPathComponent:snapshotID];
	NSString *filesDirectory = [snapshotDirectory stringByAppendingPathComponent:@"files"];

	NSError *createError = nil;
	if (![fileManager createDirectoryAtPath:filesDirectory
	            withIntermediateDirectories:YES
	                             attributes:nil
	                                  error:&createError]) {
		if (error) {
			*error = createError ?: TBSnapshotError(@"无法创建快照目录");
		}
		return nil;
	}

	NSUInteger copied = 0;
	NSUInteger skipped = 0;
	unsigned long long bytes = 0;
	NSMutableArray<NSString *> *stack = [NSMutableArray arrayWithObject:container];

	while (stack.count > 0) {
		NSString *current = stack.lastObject;
		[stack removeLastObject];

		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:current error:NULL];
		if (!children) {
			skipped++;
			continue;
		}

		for (NSString *child in children) {
			NSString *sourcePath = [current stringByAppendingPathComponent:child];
			if (sourcePath.length <= container.length + 1) {
				continue;
			}
			NSString *relative = [sourcePath substringFromIndex:container.length + 1];
			if ([relative isEqualToString:kTBContainerMetadataName]) {
				continue;
			}

			NSDictionary *attributes = [fileManager attributesOfItemAtPath:sourcePath error:NULL];
			if (!attributes) {
				skipped++;
				continue;
			}

			NSString *type = attributes[NSFileType];
			if ([type isEqualToString:NSFileTypeSymbolicLink]) {
				skipped++;
				continue;
			}

			NSString *destinationPath = [filesDirectory stringByAppendingPathComponent:relative];

			if ([type isEqualToString:NSFileTypeDirectory]) {
				if ([self shouldSkipRelativePath:relative]) {
					continue; // 缓存类目录在任何范围下都不备份
				}
				if (scope == TBSnapshotScopeLogin && !TBShouldEnterLoginDirectory(relative)) {
					BOOL neededByExtra = NO;
					NSString *prefix = [relative stringByAppendingString:@"/"];
					for (NSString *extra in [TBStore sharedStore].extraIncludePaths) {
						if ([extra hasPrefix:prefix]) {
							neededByExtra = YES;
							break;
						}
					}
					if (!neededByExtra) {
						continue;
					}
				}
				if (![fileManager createDirectoryAtPath:destinationPath
				        withIntermediateDirectories:YES
				                         attributes:nil
				                              error:NULL]) {
					skipped++;
					continue;
				}
				[stack addObject:sourcePath];
				continue;
			}

			if (![type isEqualToString:NSFileTypeRegular]) {
				skipped++;
				continue;
			}

			if (scope == TBSnapshotScopeLogin) {
				BOOL extraIncluded = [[TBStore sharedStore].extraIncludePaths containsObject:relative];
				if (!extraIncluded && !TBShouldIncludeLoginFile(relative)) {
					skipped++;
					continue;
				}
				unsigned long long fileBytes = [attributes[NSFileSize] unsignedLongLongValue];
				if (fileBytes > kTBMaxLoginFileBytes || bytes + fileBytes > kTBMaxLoginTotalBytes) {
					skipped++; // 体积护栏：登录范围内的超大文件跳过
					continue;
				}
			}

			[fileManager createDirectoryAtPath:[destinationPath stringByDeletingLastPathComponent]
			        withIntermediateDirectories:YES
			                         attributes:nil
			                              error:NULL];

			NSError *copyError = nil;
			if (![fileManager copyItemAtPath:sourcePath toPath:destinationPath error:&copyError]) {
				skipped++;
				continue;
			}

			copied++;
			bytes += [attributes[NSFileSize] unsignedLongLongValue];
			if (progress && (copied % 50 == 0)) {
				progress(copied, relative);
			}
		}
	}

	if (copied == 0) {
		[fileManager removeItemAtPath:snapshotDirectory error:NULL];
		if (error) {
			*error = TBSnapshotError(@"没有可读取的文件，快照未创建（可能缺少容器权限）");
		}
		return nil;
	}

	if (progress) {
		progress(copied, @"完成");
	}

	NSDictionary *meta = @{
		@"name": displayName,
		@"createdAt": [NSDate date],
		@"fileCount": @(copied),
		@"totalBytes": @(bytes),
		@"skipped": @(skipped),
		@"bundleID": app.bundleID,
		@"scope": @(scope),
	};
	[meta writeToFile:[snapshotDirectory stringByAppendingPathComponent:kTBMetaFileName] atomically:YES];

	return [self snapshotAtDirectory:snapshotDirectory];
}

#pragma mark 恢复

- (NSString *)executableNameForApp:(TBInstalledApp *)app {
	NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app.bundlePath stringByAppendingPathComponent:@"Info.plist"]];
	NSString *executable = info[@"CFBundleExecutable"];
	return [executable isKindOfClass:[NSString class]] ? executable : nil;
}

- (BOOL)restoreSnapshot:(TBSnapshot *)snapshot
                  toApp:(TBInstalledApp *)app
               progress:(void (^)(NSUInteger, NSString *))progress
                  error:(NSError **)error {
	NSString *container = app.dataContainerPath;
	if (container.length == 0) {
		if (error) {
			*error = TBSnapshotError(@"该 App 没有可访问的数据容器，无法写回");
		}
		return NO;
	}

	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSString *filesDirectory = [snapshot.directory stringByAppendingPathComponent:@"files"];
	if (![fileManager fileExistsAtPath:filesDirectory]) {
		if (error) {
			*error = TBSnapshotError(@"快照数据缺失，无法恢复");
		}
		return NO;
	}

	// 1. 结束目标 App，避免 App 正在写入导致恢复被覆盖
	BOOL wasRunning = NO;
	NSString *executableName = [self executableNameForApp:app];
	TBKillProcessNamed(executableName, &wasRunning);
	if (wasRunning) {
		usleep(500 * 1000);
	}

	// 2. 文件级合并覆盖：
	//    只把快照里存在的文件逐个覆盖到目标容器，绝不删除快照之外的任何文件。
	//    这样「仅登录数据」快照不会误删 Application Support / 数据库等数据，
	//    避免恢复后目标 App 掉登录。
	NSUInteger done = 0;
	NSUInteger failed = 0;
	NSMutableArray<NSString *> *stack = [NSMutableArray arrayWithObject:filesDirectory];

	while (stack.count > 0) {
		NSString *current = stack.lastObject;
		[stack removeLastObject];

		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:current error:NULL];
		if (!children) {
			failed++;
			continue;
		}

		for (NSString *child in children) {
			NSString *sourcePath = [current stringByAppendingPathComponent:child];
			NSDictionary *attributes = [fileManager attributesOfItemAtPath:sourcePath error:NULL];
			if (!attributes) {
				failed++;
				continue;
			}

			NSString *type = attributes[NSFileType];
			if ([type isEqualToString:NSFileTypeDirectory]) {
				[stack addObject:sourcePath];
				continue;
			}
			if (![type isEqualToString:NSFileTypeRegular]) {
				continue;
			}
			if (sourcePath.length <= filesDirectory.length + 1) {
				continue;
			}

			NSString *relative = [sourcePath substringFromIndex:filesDirectory.length + 1];
			if ([relative isEqualToString:kTBContainerMetadataName]) {
				continue;
			}

			NSString *destinationPath = [container stringByAppendingPathComponent:relative];

			[fileManager createDirectoryAtPath:[destinationPath stringByDeletingLastPathComponent]
			        withIntermediateDirectories:YES
			                         attributes:nil
			                              error:NULL];
			// 覆盖前只删这一个目标文件，目录结构保留
			[fileManager removeItemAtPath:destinationPath error:NULL];

			NSError *copyError = nil;
			if (![fileManager copyItemAtPath:sourcePath toPath:destinationPath error:&copyError]) {
				failed++;
			}

			done++;
			if (progress) {
				progress(done, relative);
			}
		}
	}

	if (failed > 0) {
		if (error) {
			*error = TBSnapshotError([NSString stringWithFormat:
				@"有 %lu 个文件写回失败。请确保目标 App 已完全退出、且本 App 具备容器写入权限。",
				(unsigned long)failed]);
		}
		return NO;
	}

	if (done == 0) {
		if (error) {
			*error = TBSnapshotError(@"快照里没有可写回的文件");
		}
		return NO;
	}

	return YES;
}

#pragma mark 重命名 / 删除

- (BOOL)renameSnapshot:(TBSnapshot *)snapshot newName:(NSString *)newName error:(NSError **)error {
	NSString *trimmed = [newName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (trimmed.length == 0) {
		if (error) {
			*error = TBSnapshotError(@"账号名不能为空");
		}
		return NO;
	}

	NSString *metaPath = [snapshot.directory stringByAppendingPathComponent:kTBMetaFileName];
	NSMutableDictionary *meta = [[NSDictionary dictionaryWithContentsOfFile:metaPath] mutableCopy];
	if (!meta) {
		meta = [NSMutableDictionary dictionary];
	}
	meta[@"name"] = trimmed;

	if (![meta writeToFile:metaPath atomically:YES]) {
		if (error) {
			*error = TBSnapshotError(@"重命名失败");
		}
		return NO;
	}
	snapshot.name = trimmed;
	return YES;
}

- (BOOL)deleteSnapshot:(TBSnapshot *)snapshot error:(NSError **)error {
	return [[NSFileManager defaultManager] removeItemAtPath:snapshot.directory error:error];
}

#pragma mark 导出

- (NSString *)exportSnapshotToZip:(TBSnapshot *)snapshot error:(NSError **)error {
	NSString *filesDirectory = [snapshot.directory stringByAppendingPathComponent:@"files"];
	NSFileManager *fileManager = [NSFileManager defaultManager];
	if (![fileManager fileExistsAtPath:filesDirectory]) {
		if (error) {
			*error = TBSnapshotError(@"快照数据缺失，无法导出");
		}
		return nil;
	}

	NSString *exportsDirectory = [[self documentsDirectory] stringByAppendingPathComponent:@"Exports"];
	[fileManager createDirectoryAtPath:exportsDirectory
	       withIntermediateDirectories:YES
	                        attributes:nil
	                             error:NULL];

	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	formatter.dateFormat = @"yyyyMMdd-HHmmss";
	NSString *stamp = [formatter stringFromDate:[NSDate date]];
	NSString *baseName = TBSanitizedFileName(snapshot.name);
	NSString *zipPath = [exportsDirectory stringByAppendingPathComponent:
		[NSString stringWithFormat:@"%@-%@.zip", baseName, stamp]];

	[fileManager removeItemAtPath:zipPath error:NULL];

	TBZipWriter *writer = [[TBZipWriter alloc] initWithDestinationPath:zipPath];
	if (!writer) {
		if (error) {
			*error = TBSnapshotError(@"无法创建 zip 文件");
		}
		return nil;
	}

	NSMutableArray<NSString *> *stack = [NSMutableArray arrayWithObject:filesDirectory];
	while (stack.count > 0) {
		NSString *current = stack.lastObject;
		[stack removeLastObject];

		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:current error:NULL];
		for (NSString *child in children) {
			NSString *fullPath = [current stringByAppendingPathComponent:child];
			NSDictionary *attributes = [fileManager attributesOfItemAtPath:fullPath error:NULL];
			if (!attributes) {
				continue;
			}
			NSString *type = attributes[NSFileType];
			if ([type isEqualToString:NSFileTypeDirectory]) {
				[stack addObject:fullPath];
				continue;
			}
			if (![type isEqualToString:NSFileTypeRegular]) {
				continue;
			}
			NSString *relative = [fullPath substringFromIndex:filesDirectory.length + 1];
			NSString *entryName = [baseName stringByAppendingPathComponent:relative];
			[writer addFileAtPath:fullPath entryName:entryName];
		}
	}
	[writer finish];
	return zipPath;
}

#pragma mark 统计 / 清理

+ (BOOL)isLoginScopeRelativePath:(NSString *)relative isDirectory:(BOOL)isDirectory {
	if (isDirectory) {
		return TBShouldEnterLoginDirectory(relative);
	}
	return TBShouldIncludeLoginFile(relative);
}

- (unsigned long long)totalSnapshotSize {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSDirectoryEnumerator *enumerator = [fileManager enumeratorAtPath:[self snapshotsRoot]];
	unsigned long long total = 0;
	for (NSString *__unused relative in enumerator) {
		NSDictionary *attributes = [enumerator fileAttributes];
		if ([attributes[NSFileType] isEqualToString:NSFileTypeRegular]) {
			total += [attributes[NSFileSize] unsignedLongLongValue];
		}
	}
	return total;
}

- (NSUInteger)totalSnapshotCount {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSString *root = [self snapshotsRoot];
	NSArray<NSString *> *bundles = [fileManager contentsOfDirectoryAtPath:root error:NULL];

	NSUInteger count = 0;
	for (NSString *bundleID in bundles) {
		NSString *bundleRoot = [root stringByAppendingPathComponent:bundleID];
		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:bundleRoot error:NULL];
		for (NSString *child in children) {
			NSString *metaPath = [[bundleRoot stringByAppendingPathComponent:child]
				stringByAppendingPathComponent:kTBMetaFileName];
			if ([fileManager fileExistsAtPath:metaPath]) {
				count++;
			}
		}
	}
	return count;
}

- (BOOL)clearAllSnapshotsWithError:(NSError **)error {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSString *root = [self snapshotsRoot];
	if (![fileManager fileExistsAtPath:root]) {
		return YES;
	}
	return [fileManager removeItemAtPath:root error:error];
}

@end
