#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 一条「可能含设备标识」的文件命中记录
@interface TBDeviceIdHit : NSObject

@property (nonatomic, copy) NSString *relativePath;       // 相对数据容器
@property (nonatomic) unsigned long long fileSize;
@property (nonatomic, copy) NSArray<NSString *> *reasons; // 命中原因
@property (nonatomic, copy, nullable) NSString *snippet;  // 命中位置附近的内容
@property (nonatomic) BOOL alreadyInLoginScope;           // 是否已在「仅登录数据」范围内
@property (nonatomic) BOOL manuallyIncluded;              // 是否已手动纳入备份

@end

@interface TBDeviceIdScanner : NSObject

/// 只读扫描：找出容器内可能存放设备标识（UUID / device_id / udid / idfv 等）的文件。
/// 同步执行，请在后台线程调用。
+ (NSArray<TBDeviceIdHit *> *)scanContainer:(nullable NSString *)containerPath
                                   progress:(void (^_Nullable)(NSUInteger scanned, NSString *currentItem))progress;

@end

NS_ASSUME_NONNULL_END
