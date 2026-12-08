#import <UIKit/UIKit.h>

@interface TBProgressHUD : UIView

+ (instancetype)showInView:(UIView *)view title:(NSString *)title;

- (void)updateText:(NSString *)text;
- (void)hide;

@end
