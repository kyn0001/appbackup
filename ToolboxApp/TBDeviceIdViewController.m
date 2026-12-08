#import "TBDeviceIdViewController.h"
#import "TBDeviceIdScanner.h"
#import "TBStore.h"
#import "TBProgressHUD.h"

@interface TBDeviceIdViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong, nullable) TBInstalledApp *app;
@property (nonatomic, strong) NSArray<TBDeviceIdHit *> *hits;
@property (nonatomic) BOOL scanning;

- (void)startScan;
- (void)includeAllHits;
- (void)refreshHitFlags;
- (void)updateEmptyState;
- (void)presentActionsForHit:(TBDeviceIdHit *)hit;
- (void)toggleIncludeForHit:(TBDeviceIdHit *)hit;
- (NSString *)statusTextForHit:(TBDeviceIdHit *)hit;

@end

@implementation TBDeviceIdViewController

- (instancetype)initWithApp:(TBInstalledApp *)app {
	self = [super initWithNibName:nil bundle:nil];
	if (self) {
		_app = app;
		_hits = @[];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"设备标识";

	self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
	self.tableView.dataSource = self;
	self.tableView.delegate = self;
	self.tableView.rowHeight = 68.0;
	self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.view addSubview:self.tableView];

	self.refreshControl = [[UIRefreshControl alloc] init];
	[self.refreshControl addTarget:self action:@selector(startScan) forControlEvents:UIControlEventValueChanged];
	[self.tableView addSubview:self.refreshControl];

	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"全部纳入"
	                                                                         style:UIBarButtonItemStylePlain
	                                                                        target:self
	                                                                        action:@selector(includeAllHits)];

	[self startScan];
}

#pragma mark - 扫描

- (void)startScan {
	if (self.scanning) {
		[self.refreshControl endRefreshing];
		return;
	}

	NSString *container = self.app.dataContainerPath;
	if (container.length == 0) {
		[self.refreshControl endRefreshing];
		self.hits = @[];
		[self.tableView reloadData];
		[self updateEmptyState];
		return;
	}

	self.scanning = YES;
	TBProgressHUD *hud = [TBProgressHUD showInView:self.view title:@"正在扫描设备标识…"];

	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray<TBDeviceIdHit *> *hits = [TBDeviceIdScanner scanContainer:container
		                                                        progress:^(NSUInteger scanned, NSString *item) {
			[hud updateText:[NSString stringWithFormat:@"已扫描 %lu 个文件\n%@",
			                                           (unsigned long)scanned, item.lastPathComponent]];
		}];

		dispatch_async(dispatch_get_main_queue(), ^{
			[hud hide];
			self.scanning = NO;
			self.hits = hits;
			[self.refreshControl endRefreshing];
			[self.tableView reloadData];
			[self updateEmptyState];
		});
	});
}

- (void)refreshHitFlags {
	NSArray<NSString *> *extra = [TBStore sharedStore].extraIncludePaths;
	for (TBDeviceIdHit *hit in self.hits) {
		hit.manuallyIncluded = [extra containsObject:hit.relativePath];
	}
	[self.tableView reloadData];
}

- (void)includeAllHits {
	NSMutableArray<NSString *> *paths = [NSMutableArray array];
	for (TBDeviceIdHit *hit in self.hits) {
		if (!hit.alreadyInLoginScope && !hit.manuallyIncluded) {
			[paths addObject:hit.relativePath];
		}
	}

	if (paths.count == 0) {
		[self showAlertWithTitle:@"无需纳入"
		                message:@"命中的文件要么已在「仅登录数据」范围内，要么已经纳入过了。"];
		return;
	}

	[[TBStore sharedStore] addExtraIncludePaths:paths];
	[self refreshHitFlags];
	[self showAlertWithTitle:@"已纳入备份"
	                message:[NSString stringWithFormat:@"新增 %lu 个文件，之后创建的快照会一并备份。\n建议重新为每个账号存一份快照。",
	                                                   (unsigned long)paths.count]];
}

#pragma mark - 空态

- (void)updateEmptyState {
	if (self.hits.count > 0) {
		self.tableView.backgroundView = nil;
		return;
	}

	NSString *message = nil;
	if (self.app.dataContainerPath.length == 0) {
		message = @"当前目标 App 没有可访问的数据容器，先打开它一次再回来。";
	} else if (self.scanning) {
		message = @"正在扫描…";
	} else {
		message = @"没有在数据容器里发现设备标识文件。\n\n"
		          @"这通常意味着该 App 把设备标识放在 Keychain 或系统里，"
		          @"这两处不在本工具的备份范围。\n"
		          @"此时切号后要求重新验证属于预期行为。";
	}

	UIView *container = [[UIView alloc] initWithFrame:self.tableView.bounds];
	UILabel *label = [[UILabel alloc] init];
	label.text = message;
	label.numberOfLines = 0;
	label.font = [UIFont systemFontOfSize:14];
	label.textColor = [UIColor secondaryLabelColor];
	label.textAlignment = NSTextAlignmentCenter;
	label.translatesAutoresizingMaskIntoConstraints = NO;
	[container addSubview:label];

	[NSLayoutConstraint activateConstraints:@[
		[label.centerXAnchor constraintEqualToAnchor:container.centerXAnchor],
		[label.centerYAnchor constraintEqualToAnchor:container.centerYAnchor constant:-40.0],
		[label.widthAnchor constraintEqualToAnchor:container.widthAnchor constant:-56.0],
	]];
	self.tableView.backgroundView = container;
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return self.hits.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return @"只读扫描：列出容器内疑似存放设备标识（UUID / device_id / udid / idfv）的文件，不会修改任何数据。"
	       @"标记为「未纳入」的文件不会被「仅登录数据」快照包含，点一下即可纳入。\n"
	       @"系统的 IDFV / IDFA 与 Keychain 内容不在容器内，本工具不处理。";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *identifier = @"DeviceIdCell";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
		cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	}

	TBDeviceIdHit *hit = self.hits[indexPath.row];
	cell.textLabel.text = hit.relativePath;
	cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];

	NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)hit.fileSize
	                                               countStyle:NSByteCountFormatterCountStyleFile];
	NSString *reason = [hit.reasons componentsJoinedByString:@" / "];
	cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@ · %@",
	                                                       reason, size, [self statusTextForHit:hit]];

	BOOL included = hit.alreadyInLoginScope || hit.manuallyIncluded;
	cell.detailTextLabel.textColor = included ? [UIColor secondaryLabelColor] : [UIColor systemOrangeColor];
	return cell;
}

- (NSString *)statusTextForHit:(TBDeviceIdHit *)hit {
	if (hit.alreadyInLoginScope) {
		return @"已在登录范围";
	}
	if (hit.manuallyIncluded) {
		return @"已纳入备份";
	}
	return @"未纳入";
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.row >= (NSInteger)self.hits.count) {
		return;
	}
	[self presentActionsForHit:self.hits[indexPath.row]];
}

- (void)presentActionsForHit:(TBDeviceIdHit *)hit {
	UIAlertController *sheet = [UIAlertController alertControllerWithTitle:hit.relativePath
	                                                               message:[hit.reasons componentsJoinedByString:@"\n"]
	                                                        preferredStyle:UIAlertControllerStyleActionSheet];

	if (hit.snippet.length > 0) {
		[sheet addAction:[UIAlertAction actionWithTitle:@"查看命中内容" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[self showAlertWithTitle:@"命中片段" message:hit.snippet];
		}]];
	}

	if (!hit.alreadyInLoginScope) {
		NSString *title = hit.manuallyIncluded ? @"移出备份" : @"纳入备份";
		[sheet addAction:[UIAlertAction actionWithTitle:title
		                                         style:(hit.manuallyIncluded ? UIAlertActionStyleDestructive
		                                                                     : UIAlertActionStyleDefault)
		                                        handler:^(UIAlertAction *action) {
			[self toggleIncludeForHit:hit];
		}]];
	}

	[sheet addAction:[UIAlertAction actionWithTitle:@"复制路径" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[UIPasteboard generalPasteboard].string = hit.relativePath;
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];

	sheet.popoverPresentationController.sourceView = self.view;
	sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
	                                                           CGRectGetMidY(self.view.bounds), 1, 1);
	[self presentViewController:sheet animated:YES completion:nil];
}

- (void)toggleIncludeForHit:(TBDeviceIdHit *)hit {
	if (hit.manuallyIncluded) {
		[[TBStore sharedStore] removeExtraIncludePath:hit.relativePath];
	} else {
		[[TBStore sharedStore] addExtraIncludePaths:@[ hit.relativePath ]];
	}
	[self refreshHitFlags];
}

#pragma mark - 工具

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
	                                                               message:message
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
