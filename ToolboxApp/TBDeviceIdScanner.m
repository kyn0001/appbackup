#import "TBDeviceIdScanner.h"
#import "TBStore.h"
#import "TBSnapshotManager.h"

static const unsigned long long kTBScanMaxReadBytes = 2ULL * 1024 * 1024; // 只读前 2MB
static const NSUInteger kTBScanSnippetBytes = 64 * 1024;                  // 用于匹配的片段大小

@implementation TBDeviceIdHit

- (NSString *)description {
	return [NSString stringWithFormat:@"<%@ %@ %@>", self.relativePath, self.reasons, @(self.fileSize)];
}

@end

@implementation TBDeviceIdScanner

static BOOL TBScanPathIsCache(NSString *relative) {
	return [relative isEqualToString:@"tmp"] || [relative hasPrefix:@"tmp/"] ||
	       [relative isEqualToString:@"Library/Caches"] || [relative hasPrefix:@"Library/Caches/"] ||
	       [relative hasPrefix:@"Library/Logs/"] ||
	       [relative hasPrefix:@"Library/SplashBoard/"];
}

static BOOL TBNameHintsDevice(NSString *relative) {
	static NSArray<NSString *> *keywords = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		keywords = @[ @"device", @"udid", @"idfv", @"idfa", @"machine", @"hardware", @"serial", @"install" ];
	});
	NSString *lower = relative.lowercaseString;
	for (NSString *keyword in keywords) {
		if ([lower containsString:keyword]) {
			return YES;
		}
	}
	return NO;
}

static NSArray<NSString *> *TBContentKeyHints(void) {
	static NSArray<NSString *> *keys = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		keys = @[ @"device_id", @"deviceid", @"device_uuid", @"udid", @"idfv", @"idfa",
		          @"machine_id", @"serial_number", @"install_id", @"vendor_id" ];
	});
	return keys;
}

+ (NSArray<TBDeviceIdHit *> *)scanContainer:(NSString *)containerPath
                                   progress:(void (^)(NSUInteger, NSString *))progress {
	NSMutableArray<TBDeviceIdHit *> *hits = [NSMutableArray array];
	if (containerPath.length == 0) {
		return hits;
	}

	NSFileManager *fileManager = [NSFileManager defaultManager];
	NSRegularExpression *uuidRegex = [NSRegularExpression regularExpressionWithPattern:
		@"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
	                                                                         options:0
	                                                                           error:NULL];

	NSUInteger scanned = 0;
	NSMutableArray<NSString *> *stack = [NSMutableArray arrayWithObject:containerPath];

	while (stack.count > 0) {
		NSString *current = stack.lastObject;
		[stack removeLastObject];

		NSArray<NSString *> *children = [fileManager contentsOfDirectoryAtPath:current error:NULL];
		for (NSString *child in children) {
			NSString *fullPath = [current stringByAppendingPathComponent:child];
			if (fullPath.length <= containerPath.length + 1) {
				continue;
			}
			NSString *relative = [fullPath substringFromIndex:containerPath.length + 1];

			if (TBScanPathIsCache(relative)) {
				continue;
			}

			NSDictionary *attributes = [fileManager attributesOfItemAtPath:fullPath error:NULL];
			if (!attributes) {
				continue;
			}
			NSString *type = attributes[NSFileType];
			if ([type isEqualToString:NSFileTypeSymbolicLink]) {
				continue;
			}
			if ([type isEqualToString:NSFileTypeDirectory]) {
				[stack addObject:fullPath];
				continue;
			}
			if (![type isEqualToString:NSFileTypeRegular]) {
				continue;
			}

			scanned++;
			if (progress && scanned % 200 == 0) {
				progress(scanned, relative);
			}

			unsigned long long size = [attributes[NSFileSize] unsignedLongLongValue];
			NSMutableArray<NSString *> *reasons = [NSMutableArray array];
			NSString *snippet = nil;

			if (TBNameHintsDevice(relative)) {
				[reasons addObject:@"文件名/路径含设备关键字"];
			}

			if (size <= kTBScanMaxReadBytes) {
				NSData *data = [NSData dataWithContentsOfFile:fullPath options:0 error:NULL];
				if (data.length > kTBScanSnippetBytes) {
					data = [data subdataWithRange:NSMakeRange(0, kTBScanSnippetBytes)];
				}
				if (data.length > 0) {
					NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
					if (!text) {
						text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
					}
					if (text.length > 0) {
						NSRange match = [uuidRegex rangeOfFirstMatchInString:text
						                                             options:0
						                                               range:NSMakeRange(0, text.length)];
						if (match.location != NSNotFound) {
							[reasons addObject:@"内容含 UUID"];
							NSInteger start = MAX(0, (NSInteger)match.location - 30);
							NSInteger length = MIN(90, (NSInteger)text.length - start);
							if (length > 0) {
								snippet = [text substringWithRange:NSMakeRange((NSUInteger)start, (NSUInteger)length)];
							}
						}

						NSString *lower = text.lowercaseString;
						for (NSString *key in TBContentKeyHints()) {
							if ([lower containsString:key]) {
								[reasons addObject:[NSString stringWithFormat:@"含键名 %@", key]];
								break;
							}
						}
					}
				}
			}

			if (reasons.count == 0) {
				continue;
			}

			TBDeviceIdHit *hit = [[TBDeviceIdHit alloc] init];
			hit.relativePath = relative;
			hit.fileSize = size;
			hit.reasons = reasons;
			hit.snippet = snippet;
			hit.alreadyInLoginScope = [TBSnapshotManager isLoginScopeRelativePath:relative isDirectory:NO];
			hit.manuallyIncluded = [[TBStore sharedStore].extraIncludePaths containsObject:relative];
			[hits addObject:hit];
		}
	}

	if (progress) {
		progress(scanned, @"完成");
	}

	[hits sortUsingComparator:^NSComparisonResult(TBDeviceIdHit *a, TBDeviceIdHit *b) {
		return [a.relativePath compare:b.relativePath];
	}];
	return hits;
}

@end
