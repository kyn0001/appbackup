#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface TBProgressHUD : UIView

+ (instancetype)showInView:(UIView *)view title:(NSString *)title;

- (void)updateText:(NSString *)text;
- (void)hide;

@end

NS_ASSUME_NONNULL_END
