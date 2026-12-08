#import "TBStore.h"
#import <UIKit/UIKit.h>

static NSString *const kTBAppearanceKey = @"TB.appearance";
static NSString *const kTBSnapshotScopeKey = @"TB.snapshotScope";
static NSString *const kTBTargetBundleIDKey = @"TB.targetBundleID";
static NSString *const kTBTargetDisplayNameKey = @"TB.targetDisplayName";
static NSString *const kTBExtraIncludePathsKey = @"TB.extraIncludePaths";

@interface TBStore ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, strong) NSMutableArray<NSString *> *extraIncludePaths;
@end

@implementation TBStore

+ (instancetype)sharedStore {
	static TBStore *store = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		store = [[TBStore alloc] init];
	});
	return store;
}

- (instancetype)init {
	self = [super init];
	if (self) {
		_defaults = [NSUserDefaults standardUserDefaults];
		_appearance = (TBAppearance)[_defaults integerForKey:kTBAppearanceKey];

		_snapshotScope = (TBSnapshotScope)[_defaults integerForKey:kTBSnapshotScopeKey];

		_targetBundleID = [_defaults stringForKey:kTBTargetBundleIDKey];
		_targetDisplayName = [_defaults stringForKey:kTBTargetDisplayNameKey];

		NSArray *storedPaths = [_defaults arrayForKey:kTBExtraIncludePathsKey];
		_extraIncludePaths = [NSMutableArray array];
		for (id item in storedPaths) {
			if ([item isKindOfClass:[NSString class]] && [item length] > 0) {
				[_extraIncludePaths addObject:item];
			}
		}
	}
	return self;
}

- (void)setAppearance:(TBAppearance)appearance {
	_appearance = appearance;
	[self.defaults setInteger:appearance forKey:kTBAppearanceKey];
	[self.defaults synchronize];
	[self applyAppearance];
}

- (void)setSnapshotScope:(TBSnapshotScope)snapshotScope {
	_snapshotScope = snapshotScope;
	[self.defaults setInteger:snapshotScope forKey:kTBSnapshotScopeKey];
	[self.defaults synchronize];
}

- (void)setTargetBundleID:(NSString *)targetBundleID {
	_targetBundleID = [targetBundleID copy];
	[self.defaults setObject:targetBundleID forKey:kTBTargetBundleIDKey];
	[self.defaults synchronize];
}

- (void)setTargetDisplayName:(NSString *)targetDisplayName {
	_targetDisplayName = [targetDisplayName copy];
	[self.defaults setObject:targetDisplayName forKey:kTBTargetDisplayNameKey];
	[self.defaults synchronize];
}

#pragma mark - 额外纳入备份的文件

- (void)persistExtraIncludePaths {
	[self.defaults setObject:[self.extraIncludePaths copy] forKey:kTBExtraIncludePathsKey];
	[self.defaults synchronize];
}

- (void)addExtraIncludePaths:(NSArray<NSString *> *)paths {
	for (NSString *path in paths) {
		if (path.length == 0 || [self.extraIncludePaths containsObject:path]) {
			continue;
		}
		[self.extraIncludePaths addObject:path];
	}
	[self persistExtraIncludePaths];
}

- (void)removeExtraIncludePath:(NSString *)path {
	if (path.length == 0) {
		return;
	}
	[self.extraIncludePaths removeObject:path];
	[self persistExtraIncludePaths];
}

- (void)clearExtraIncludePaths {
	[self.extraIncludePaths removeAllObjects];
	[self persistExtraIncludePaths];
}

- (void)applyAppearance {
	UIUserInterfaceStyle style = UIUserInterfaceStyleUnspecified;
	if (self.appearance == TBAppearanceLight) {
		style = UIUserInterfaceStyleLight;
	} else if (self.appearance == TBAppearanceDark) {
		style = UIUserInterfaceStyleDark;
	}
	for (UIWindow *window in [UIApplication sharedApplication].windows) {
		window.overrideUserInterfaceStyle = style;
	}
}

@end
