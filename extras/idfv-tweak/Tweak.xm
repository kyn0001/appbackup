// IdfvTweak —— 仅对 IdfvTweak.plist 中列出的 bundle id 生效
// 用途：在你「自己开发」的 App 上做多账号/多环境测试时，固定 identifierForVendor
// 注意：请只填写你自己 App 的 bundle id，不要指向他人 App。

#import <UIKit/UIKit.h>

static NSString *const kIdfvTweakPrefsPath = @"/var/mobile/Library/Preferences/com.zoo.idfvtweak.plist";

/// 固定值来源：/var/mobile/Library/Preferences/com.zoo.idfvtweak.plist 的 UUID 键
/// 若文件不存在或键为空，会生成一次并写回，之后始终返回同一个值。
static NSUUID *TBFixedVendorIdentifier(void) {
	static NSUUID *cached = nil;
	static dispatch_once_t onceToken;

	dispatch_once(&onceToken, ^{
		NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:kIdfvTweakPrefsPath] mutableCopy];
		if (!prefs) {
			prefs = [NSMutableDictionary dictionary];
		}

		NSString *value = prefs[@"UUID"];
		if (![value isKindOfClass:[NSString class]] || value.length == 0) {
			value = [NSUUID UUID].UUIDString;
			prefs[@"UUID"] = value;
			[prefs writeToFile:kIdfvTweakPrefsPath atomically:YES];
		}

		cached = [[NSUUID alloc] initWithUUIDString:value];
		if (!cached) {
			cached = [NSUUID UUID];
		}
	});

	return cached;
}

%hook UIDevice

- (NSUUID *)identifierForVendor {
	return TBFixedVendorIdentifier();
}

%end
