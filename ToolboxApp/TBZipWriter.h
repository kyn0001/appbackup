#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 极简 ZIP 写入器：只使用 store（不压缩）模式，兼容 Files.app 与常见解压工具。
/// 之所以不压缩：登录数据多为小文件/已压缩格式，store 模式实现简单且不会损坏数据。
@interface TBZipWriter : NSObject

/// 无法创建目标文件时返回 nil
- (nullable instancetype)initWithDestinationPath:(NSString *)path;

/// 追加一个普通文件，entryName 为 zip 内相对路径（用 / 分隔）
- (BOOL)addFileAtPath:(NSString *)filePath entryName:(NSString *)entryName;

/// 写入中央目录并关闭文件
- (BOOL)finish;

@property (nonatomic, readonly) NSUInteger entryCount;
@property (nonatomic, readonly) unsigned long long totalBytes;

@end

NS_ASSUME_NONNULL_END
