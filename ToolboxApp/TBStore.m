#import "TBStore.h"
#import <UIKit/UIKit.h>

static NSString *const kTBAppearanceKey = @"TB.appearance";
static NSString *const kTBSnapshotScopeKey = @"TB.snapshotScope";
static NSString *const kTBTargetBundleIDKey = @"TB.targetBundleID";
static NSString *const kTBTargetDisplayNameKey = @"TB.targetDisplayName";

@interface TBStore ()
@property (nonatomic, strong) NSUserDefaults *defaults;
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
