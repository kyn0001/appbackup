// UITapTweak —— 仅对自己开发的 App 使用的 UI 自动化调试工具
// 能力：
//   1) dump 视图树（类名 / accessibilityIdentifier / label / frame）
//   2) 按 accessibilityIdentifier（或 label）找到控件并触发点击
//
// 指令通道（两种环境都能用）：
//   优先：<App沙盒>/Documents/uitaptweak.plist      ← TrollFools 注入（无越狱）也可写
//   兼容：/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist  ← 越狱环境
// 结果输出（固定写沙盒，必定可写）：
//   <App沙盒>/Documents/uitaptweak.dump.plist
//   <App沙盒>/Documents/uitaptweak.log
//
// 请只在自己开发的 App 上使用。

#import <UIKit/UIKit.h>

#pragma mark - 路径

static NSString *TBDocumentsDirectory(void) {
	NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
	NSString *documents = paths.firstObject;
	if (documents.length == 0) {
		documents = NSTemporaryDirectory();
	}
	return documents;
}

// 推荐通道：App 沙盒内，无需越狱权限
static NSString *TBCommandPathInDocuments(void) {
	return [TBDocumentsDirectory() stringByAppendingPathComponent:@"uitaptweak.plist"];
}

// 兼容通道：越狱环境下的全局 Preferences
static NSString *TBCommandPathInPreferences(void) {
	return @"/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist";
}

static NSString *TBDumpFilePath(void) {
	return [TBDocumentsDirectory() stringByAppendingPathComponent:@"uitaptweak.dump.plist"];
}

static NSString *TBLogFilePath(void) {
	return [TBDocumentsDirectory() stringByAppendingPathComponent:@"uitaptweak.log"];
}

#pragma mark - 日志

static void TBLog(NSString *format, ...) {
	va_list args;
	va_start(args, format);
	NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
	va_end(args);

	NSString *path = TBLogFilePath();
	NSMutableArray<NSString *> *lines = [[NSArray arrayWithContentsOfFile:path] mutableCopy];
	if (!lines) {
		lines = [NSMutableArray array];
	}
	[lines addObject:[NSString stringWithFormat:@"%@ %@", [NSDate date], message]];
	while (lines.count > 200) {
		[lines removeObjectAtIndex:0];
	}
	[lines writeToFile:path atomically:YES];
}

#pragma mark - 视图遍历

static UIWindow *TBTargetWindow(void) {
	UIApplication *application = [UIApplication sharedApplication];
	for (UIWindow *window in application.windows) {
		if (window.isKeyWindow) {
			return window;
		}
	}
	return application.windows.firstObject;
}

static void TBCollectViews(UIView *view, NSMutableArray<UIView *> *output) {
	if (!view) {
		return;
	}
	[output addObject:view];
	for (UIView *subview in view.subviews) {
		TBCollectViews(subview, output);
	}
}

static void TBAppendTree(UIView *view, NSInteger depth, NSMutableArray<NSString *> *lines) {
	NSMutableString *indent = [NSMutableString string];
	for (NSInteger i = 0; i < depth; i++) {
		[indent appendString:@"  "];
	}

	CGRect frame = view.frame;
	[lines addObject:[NSString stringWithFormat:@"%@%@ id=%@ label=%@ frame=%.0f,%.0f,%.0f,%.0f hidden=%d",
	                  indent,
	                  NSStringFromClass(view.class),
	                  view.accessibilityIdentifier ?: @"",
	                  view.accessibilityLabel ?: @"",
	                  frame.origin.x, frame.origin.y, frame.size.width, frame.size.height,
	                  (int)view.isHidden]];
}

static void TBDumpTree(void) {
	UIWindow *window = TBTargetWindow();
	if (!window) {
		TBLog(@"dump 失败：没有可用 window（App 可能还没显示界面）");
		return;
	}

	NSMutableArray<NSString *> *lines = [NSMutableArray array];
	TBAppendTree(window, 0, lines);
	[lines writeToFile:TBDumpFilePath() atomically:YES];
	TBLog(@"dump 完成：%lu 行 -> %@", (unsigned long)lines.count, TBDumpFilePath());
}

#pragma mark - 点击

static BOOL TBTapIdentifier(NSString *identifier) {
	if (identifier.length == 0) {
		TBLog(@"tap 失败：identifier 为空");
		return NO;
	}

	UIWindow *window = TBTargetWindow();
	if (!window) {
		TBLog(@"tap 失败：没有可用 window");
		return NO;
	}

	NSMutableArray<UIView *> *views = [NSMutableArray array];
	TBCollectViews(window, views);

	UIView *target = nil;
	for (UIView *view in views) {
		if (view.accessibilityIdentifier.length > 0 &&
		    [view.accessibilityIdentifier isEqualToString:identifier]) {
			target = view;
			break;
		}
	}
	if (!target) {
		for (UIView *view in views) {
			if (view.accessibilityLabel.length > 0 &&
			    [view.accessibilityLabel isEqualToString:identifier]) {
				target = view;
				break;
			}
		}
	}
	if (!target) {
		TBLog(@"tap 失败：视图树里没有 id/label = %@", identifier);
		return NO;
	}

	UIControl *control = nil;
	for (UIView *cursor = target; cursor != nil; cursor = cursor.superview) {
		if ([cursor isKindOfClass:[UIControl class]]) {
			control = (UIControl *)cursor;
			break;
		}
	}

	dispatch_async(dispatch_get_main_queue(), ^{
		if (control) {
			[control sendActionsForControlEvents:UIControlEventTouchUpInside];
			TBLog(@"tap %@ -> 已向 %@ 投递 TouchUpInside", identifier, NSStringFromClass(control.class));
		} else {
			BOOL activated = [target accessibilityActivate];
			TBLog(@"tap %@ -> 非 UIControl，accessibilityActivate = %d", identifier, (int)activated);
		}
	});

	return YES;
}

#pragma mark - 指令轮询

static void TBPoll(void) {
	NSString *commandPath = TBCommandPathInDocuments();
	NSDictionary *command = [NSDictionary dictionaryWithContentsOfFile:commandPath];

	if (![command isKindOfClass:[NSDictionary class]] || command.count == 0) {
		commandPath = TBCommandPathInPreferences();
		command = [NSDictionary dictionaryWithContentsOfFile:commandPath];
	}

	if (![command isKindOfClass:[NSDictionary class]] || command.count == 0) {
		return;
	}

	// 消费掉指令，避免重复执行
	[[NSFileManager defaultManager] removeItemAtPath:commandPath error:NULL];

	NSString *action = command[@"action"];
	NSString *identifier = command[@"identifier"];
	TBLog(@"收到指令 action=%@ identifier=%@", action, identifier);

	if ([action isEqualToString:@"dump"]) {
		TBDumpTree();
	} else if ([action isEqualToString:@"tap"]) {
		TBTapIdentifier(identifier);
	} else {
		TBLog(@"未知指令：%@", action);
	}
}

%ctor {
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		TBLog(@"UITapTweak 已注入 %@（Documents: %@）",
		      [[NSBundle mainBundle] bundleIdentifier],
		      TBDocumentsDirectory());
		[NSTimer scheduledTimerWithTimeInterval:0.5
		                               repeats:YES
		                                 block:^(NSTimer *timer) {
			@autoreleasepool {
				TBPoll();
			}
		}];
	});
}
