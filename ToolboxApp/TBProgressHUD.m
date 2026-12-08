#import "TBProgressHUD.h"

@interface TBProgressHUD ()

@property (nonatomic, strong) UIView *card;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *label;

@end

@implementation TBProgressHUD

+ (instancetype)showInView:(UIView *)view title:(NSString *)title {
	TBProgressHUD *hud = [[TBProgressHUD alloc] initWithFrame:view.bounds];
	hud.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	hud.backgroundColor = [UIColor colorWithWhite:0 alpha:0.18];

	UIView *card = [[UIView alloc] init];
	card.backgroundColor = [UIColor colorWithWhite:0 alpha:0.85];
	card.layer.cornerRadius = 14;
	[hud addSubview:card];
	hud.card = card;

	UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
	spinner.color = [UIColor whiteColor];
	[spinner startAnimating];
	[card addSubview:spinner];
	hud.spinner = spinner;

	UILabel *label = [[UILabel alloc] init];
	label.textColor = [UIColor whiteColor];
	label.font = [UIFont systemFontOfSize:13];
	label.textAlignment = NSTextAlignmentCenter;
	label.numberOfLines = 2;
	label.text = title;
	[card addSubview:label];
	hud.label = label;

	[view addSubview:hud];
	return hud;
}

- (void)layoutSubviews {
	[super layoutSubviews];

	CGFloat cardWidth = MIN(240.0, CGRectGetWidth(self.bounds) - 60.0);
	CGFloat cardHeight = 118.0;
	self.card.frame = CGRectMake((CGRectGetWidth(self.bounds) - cardWidth) / 2.0,
	                             (CGRectGetHeight(self.bounds) - cardHeight) / 2.0,
	                             cardWidth, cardHeight);
	self.spinner.frame = CGRectMake((cardWidth - 37.0) / 2.0, 22.0, 37.0, 37.0);
	self.label.frame = CGRectMake(14.0, 68.0, cardWidth - 28.0, 36.0);
}

- (void)updateText:(NSString *)text {
	dispatch_async(dispatch_get_main_queue(), ^{
		self.label.text = text;
	});
}

- (void)hide {
	[UIView animateWithDuration:0.15 animations:^{
		self.alpha = 0;
	} completion:^(BOOL finished) {
		[self.spinner stopAnimating];
		[self removeFromSuperview];
	}];
}

@end
