#import "TBAppScanner.h"

static NSString *const kTBDataContainersRoot = @"/var/mobile/Containers/Data/Application";

@implementation TBInstalledApp

- (BOOL)hasBackupableData {
	return self.dataContainerPath.length > 0;
}

- (NSString *)description {
	return [NSString stringWithFormat:@"<%@ %@ -> %@>", self.displayName, self.bundleID, self.dataContainerPath];
}

@end

@implementation TBAppScanner

+ (NSArray<NSString *> *)bundleRoots {
	// 覆盖：普通用户 App、越狱后安装到系统盘的 App（rootful / rootless）
	return @[
		@"/var/containers/Bundle/Application",
		@"/var/mobile/Containers/Bundle/Application",
		@"/Applications",
		@"/var/jb/Applications",
	];
}

+ (NSString *)appBundleInsidePath:(NSString *)path {
	NSFileManager *fileManager = [NSFileManager defaultManager];

	if ([path.pathExtension isEqualToString:@"app"]) {
		return path;
	}

	BOOL isDirectory = NO;
	if (![fileManager fileExistsAtPath:path isDirectory:&isDirectory] || !isDirectory) {
		return nil;
	}

	NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:path error:NULL];
	for (NSString *child in children) {
		if ([child.pathExtension isEqualToString:@"app"]) {
			return [path stringByAppendingPathComponent:child];
		}
	}
	return nil;
}

+ (NSDictionary<NSString *, NSString *> *)dataContainerMap {
	NSMutableDictionary<NSString *, NSString *> *map = [NSMutableDictionary dictionary];
	NSFileManager *fileManager = [NSFileManager defaultManager];

	NSArray<NSString *> *uuids = [fileManager contentsOfDirectoryAtPath:kTBDataContainersRoot error:NULL];
	for (NSString *uuid in uuids) {
		NSString *containerPath = [kTBDataContainersRoot stringByAppendingPathComponent:uuid];
		NSString *metadataPath = [containerPath stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"];
		NSDictionary *metadata = [NSDictionary dictionaryWithContentsOfFile:metadataPath];
		NSString *bundleID = metadata[@"MCMMetadataIdentifier"];
		if ([bundleID isKindOfClass:[NSString class]] && bundleID.length > 0) {
			map[bundleID] = containerPath;
		}
	}
	return map;
}

+ (NSArray<TBInstalledApp *> *)scanInstalledApps {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSDictionary<NSString *, NSString *> *containers = [self dataContainerMap];
	NSMutableDictionary<NSString *, TBInstalledApp *> *uniqueApps = [NSMutableDictionary dictionary];

	for (NSString *root in [self bundleRoots]) {
		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:root error:NULL];
		for (NSString *child in children) {
			NSString *candidate = [root stringByAppendingPathComponent:child];
			NSString *bundlePath = [self appBundleInsidePath:candidate];
			if (!bundlePath) {
				continue;
			}

			NSString *infoPath = [bundlePath stringByAppendingPathComponent:@"Info.plist"];
			NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:infoPath];
			NSString *bundleID = info[@"CFBundleIdentifier"];
			if (![bundleID isKindOfClass:[NSString class]] || bundleID.length == 0) {
				continue;
			}
			// 系统应用不列出，减少噪音（如需备份系统 App，自行去掉这行）
			if ([bundleID hasPrefix:@"com.apple."]) {
				continue;
			}
			if (uniqueApps[bundleID]) {
				continue;
			}

			NSString *name = info[@"CFBundleDisplayName"];
			if (![name isKindOfClass:[NSString class]] || name.length == 0) {
				name = info[@"CFBundleName"];
			}
			if (![name isKindOfClass:[NSString class]] || name.length == 0) {
				name = [bundlePath.lastPathComponent stringByDeletingPathExtension];
			}

			TBInstalledApp *app = [[TBInstalledApp alloc] init];
			app.bundleID = bundleID;
			app.displayName = name;
			app.bundlePath = bundlePath;
			app.dataContainerPath = containers[bundleID];
			uniqueApps[bundleID] = app;
		}
	}

	NSArray<TBInstalledApp *> *result = [uniqueApps allValues];
	return [result sortedArrayUsingComparator:^NSComparisonResult(TBInstalledApp *a, TBInstalledApp *b) {
		return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
	}];
}

+ (BOOL)hasContainerAccess {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSArray<NSString *> *items = [fileManager contentsOfDirectoryAtPath:@"/var/mobile/Containers/Data" error:NULL];
	return items.count > 0;
}

+ (NSString *)accessDiagnosis {
	NSFileManager *fileManager = [NSFileManager defaultManager];
	if (![fileManager fileExistsAtPath:@"/var/mobile/Containers/Data"]) {
		return @"当前环境看不到 Data 容器目录，请确认是用 TrollStore 安装的 ipa。";
	}
	if (![self hasContainerAccess]) {
		return @"没有容器读取权限：请确认应用带 platform-application 权限，并用 TrollStore 安装。";
	}
	return @"权限正常，可以读取其它 App 的数据容器。";
}

@end
