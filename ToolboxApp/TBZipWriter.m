#import "TBZipWriter.h"
#import <zlib.h>
#import <stdio.h>

@interface TBZipWriter () {
	FILE *_file;
	NSMutableArray<NSDictionary *> *_entries;
	unsigned long long _totalBytes;
}
@end

static void TBWriteU16(FILE *file, uint16_t value) {
	fputc(value & 0xFF, file);
	fputc((value >> 8) & 0xFF, file);
}

static void TBWriteU32(FILE *file, uint32_t value) {
	fputc(value & 0xFF, file);
	fputc((value >> 8) & 0xFF, file);
	fputc((value >> 16) & 0xFF, file);
	fputc((value >> 24) & 0xFF, file);
}

static void TBWriteData(FILE *file, NSData *data) {
	if (data.length > 0) {
		fwrite(data.bytes, 1, data.length, file);
	}
}

@implementation TBZipWriter

- (instancetype)initWithDestinationPath:(NSString *)path {
	self = [super init];
	if (self) {
		_file = fopen(path.fileSystemRepresentation, "wb");
		if (!_file) {
			return nil;
		}
		_entries = [NSMutableArray array];
		_totalBytes = 0;
	}
	return self;
}

- (NSUInteger)entryCount {
	return _entries.count;
}

- (unsigned long long)totalBytes {
	return _totalBytes;
}

static void TBDosTimestamp(NSDate *date, uint16_t *outTime, uint16_t *outDate) {
	NSDate *value = date ?: [NSDate date];
	NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
	NSDateComponents *comps = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay |
	                                              NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond)
	                                     fromDate:value];
	NSInteger year = MAX(1980, comps.year);
	*outDate = (uint16_t)(((year - 1980) & 0x7F) << 9 | ((comps.month & 0x0F) << 5) | (comps.day & 0x1F));
	*outTime = (uint16_t)(((comps.hour & 0x1F) << 11) | ((comps.minute & 0x3F) << 5) | ((comps.second / 2) & 0x1F));
}

- (BOOL)addFileAtPath:(NSString *)filePath entryName:(NSString *)entryName {
	if (!_file || entryName.length == 0) {
		return NO;
	}
	// 非 ZIP64：条目数上限保护
	if (_entries.count >= 65000) {
		return NO;
	}

	NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:filePath error:NULL];
	if (!attributes) {
		return NO;
	}
	if (![attributes[NSFileType] isEqualToString:NSFileTypeRegular]) {
		return NO;
	}
	unsigned long long declaredSize = [attributes[NSFileSize] unsignedLongLongValue];
	if (declaredSize > 512ULL * 1024 * 1024) {
		return NO;
	}

	FILE *input = fopen(filePath.fileSystemRepresentation, "rb");
	if (!input) {
		return NO;
	}

	NSData *nameData = [entryName dataUsingEncoding:NSUTF8StringEncoding];
	if (nameData.length == 0 || nameData.length > 0xFFFF) {
		fclose(input);
		return NO;
	}

	uint16_t dosTime = 0;
	uint16_t dosDate = 0;
	TBDosTimestamp(attributes[NSFileModificationDate], &dosTime, &dosDate);

	long headerOffset = ftell(_file);
	if (headerOffset < 0) {
		fclose(input);
		return NO;
	}

	// ---- local file header ----
	TBWriteU32(_file, 0x04034b50);
	TBWriteU16(_file, 20);
	TBWriteU16(_file, 0x0800); // 文件名使用 UTF-8
	TBWriteU16(_file, 0);      // store
	TBWriteU16(_file, dosTime);
	TBWriteU16(_file, dosDate);
	long crcPosition = ftell(_file);
	TBWriteU32(_file, 0); // crc32 占位
	TBWriteU32(_file, 0); // compressed size 占位
	TBWriteU32(_file, 0); // uncompressed size 占位
	TBWriteU16(_file, (uint16_t)nameData.length);
	TBWriteU16(_file, 0);
	TBWriteData(_file, nameData);

	// ---- 数据 + CRC ----
	uLong crc = crc32(0L, Z_NULL, 0);
	uint8_t buffer[64 * 1024];
	uint32_t written = 0;
	size_t readBytes = 0;
	BOOL ok = YES;

	while ((readBytes = fread(buffer, 1, sizeof(buffer), input)) > 0) {
		crc = crc32(crc, buffer, (uInt)readBytes);
		if (fwrite(buffer, 1, readBytes, _file) != readBytes) {
			ok = NO;
			break;
		}
		written += (uint32_t)readBytes;
	}
	if (ferror(input)) {
		ok = NO;
	}
	fclose(input);

	if (!ok) {
		return NO;
	}

	long endPosition = ftell(_file);

	// ---- 回填 crc 与大小 ----
	fseek(_file, crcPosition, SEEK_SET);
	TBWriteU32(_file, (uint32_t)crc);
	TBWriteU32(_file, written);
	TBWriteU32(_file, written);
	fseek(_file, endPosition, SEEK_SET);

	[_entries addObject:@{
		@"name": entryName,
		@"crc": @((uint32_t)crc),
		@"size": @(written),
		@"offset": @((uint32_t)headerOffset),
		@"time": @(dosTime),
		@"date": @(dosDate),
	}];
	_totalBytes += written;
	return YES;
}

- (BOOL)finish {
	if (!_file) {
		return NO;
	}

	long centralStart = ftell(_file);
	for (NSDictionary *entry in _entries) {
		NSData *nameData = [entry[@"name"] dataUsingEncoding:NSUTF8StringEncoding];
		uint32_t size = [entry[@"size"] unsignedIntValue];

		TBWriteU32(_file, 0x02014b50);
		TBWriteU16(_file, 20); // version made by
		TBWriteU16(_file, 20); // version needed
		TBWriteU16(_file, 0x0800);
		TBWriteU16(_file, 0);
		TBWriteU16(_file, [entry[@"time"] unsignedShortValue]);
		TBWriteU16(_file, [entry[@"date"] unsignedShortValue]);
		TBWriteU32(_file, [entry[@"crc"] unsignedIntValue]);
		TBWriteU32(_file, size);
		TBWriteU32(_file, size);
		TBWriteU16(_file, (uint16_t)nameData.length);
		TBWriteU16(_file, 0); // extra
		TBWriteU16(_file, 0); // comment
		TBWriteU16(_file, 0); // disk number
		TBWriteU16(_file, 0); // internal attributes
		TBWriteU32(_file, 0); // external attributes
		TBWriteU32(_file, [entry[@"offset"] unsignedIntValue]);
		TBWriteData(_file, nameData);
	}
	long centralEnd = ftell(_file);

	// ---- end of central directory ----
	uint16_t count = (uint16_t)MIN(_entries.count, (NSUInteger)0xFFFF);
	TBWriteU32(_file, 0x06054b50);
	TBWriteU16(_file, 0);
	TBWriteU16(_file, 0);
	TBWriteU16(_file, count);
	TBWriteU16(_file, count);
	TBWriteU32(_file, (uint32_t)(centralEnd - centralStart));
	TBWriteU32(_file, (uint32_t)centralStart);
	TBWriteU16(_file, 0);

	fclose(_file);
	_file = NULL;
	return YES;
}

- (void)dealloc {
	if (_file) {
		fclose(_file);
		_file = NULL;
	}
}

@end
