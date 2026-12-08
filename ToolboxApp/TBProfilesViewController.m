#import "TBProfilesViewController.h"
#import "TBStore.h"
#import "TBAppScanner.h"
#import "TBSnapshotManager.h"
#import "TBProgressHUD.h"
#import "TBAppsViewController.h"
#import "TBDeviceIdViewController.h"

#pragma mark - 目标 App 卡片

@interface TBProfileHeaderView : UIView

@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UIButton *changeButton;

@end

@implementation TBProfileHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor secondarySystemBackgroundColor];
		self.layer.cornerRadius = 14;
		self.autoresizingMask = UIViewAutoresizingFlexibleWidth;

		_nameLabel = [[UILabel alloc] init];
		_nameLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
		_nameLabel.numberOfLines = 1;
		[self addSubview:_nameLabel];

		_detailLabel = [[UILabel alloc] init];
		_detailLabel.font = [UIFont systemFontOfSize:12];
		_detailLabel.textColor = [UIColor secondaryLabelColor];
		_detailLabel.numberOfLines = 1;
		[self addSubview:_detailLabel];

		_changeButton = [UIButton buttonWithType:UIButtonTypeSystem];
		[_changeButton setTitle:@"更换" forState:UIControlStateNormal];
		_changeButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
		[_changeButton setTitleColor:[UIColor systemOrangeColor] forState:UIControlStateNormal];
		[self addSubview:_changeButton];
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat width = CGRectGetWidth(self.bounds);
	self.changeButton.frame = CGRectMake(width - 76.0, 20.0, 60.0, 32.0);
	self.nameLabel.frame = CGRectMake(16.0, 13.0, width - 108.0, 24.0);
	self.detailLabel.frame = CGRectMake(16.0, 39.0, width - 108.0, 18.0);
}

@end

#pragma mark - 快照主页

@interface TBProfilesViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) TBProfileHeaderView *headerCard;
@property (nonatomic, strong, nullable) TBInstalledApp *app;
@property (nonatomic, strong) NSArray<TBSnapshot *> *snapshots;
@property (nonatomic, strong) NSDateFormatter *dateFormatter;

- (void)setupHeader;
- (void)reloadContent;
- (void)refreshInterface;
- (void)updateEmptyState;
- (void)presentActionsForSnapshot:(TBSnapshot *)snapshot;
- (void)changeTargetApp;
- (void)addSnapshotTapped;
- (void)createSnapshotWithName:(NSString *)name;
- (void)confirmRestoreSnapshot:(TBSnapshot *)snapshot;
- (void)performRestoreSnapshot:(TBSnapshot *)snapshot;
- (void)promptRenameSnapshot:(TBSnapshot *)snapshot;
- (void)exportSnapshot:(TBSnapshot *)snapshot;
- (void)confirmDeleteSnapshot:(TBSnapshot *)snapshot completion:(void (^_Nullable)(BOOL))completion;
- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message;
- (void)shareFileAtPath:(NSString *)path;
- (void)openDeviceIdScanner;

@end

@implementation TBProfilesViewController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"账号快照";
	self.snapshots = @[];

	self.dateFormatter = [[NSDateFormatter alloc] init];
	self.dateFormatter.dateFormat = @"yyyy-MM-dd HH:mm";

	self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
	self.tableView.dataSource = self;
	self.tableView.delegate = self;
	self.tableView.rowHeight = 66.0;
	self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.view addSubview:self.tableView];

	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
	                                                                                      target:self
	                                                                                      action:@selector(addSnapshotTapped)];
	self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"设备标识"
	                                                                        style:UIBarButtonItemStylePlain
	                                                                       target:self
	                                                                       action:@selector(openDeviceIdScanner)];
	[self setupHeader];
}

- (void)setupHeader {
	CGFloat width = [UIScreen mainScreen].bounds.size.width;
	UIView *wrapper = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 96.0)];

	TBProfileHeaderView *card = [[TBProfileHeaderView alloc] initWithFrame:CGRectMake(16.0, 12.0, width - 32.0, 72.0)];
	[card.changeButton addTarget:self action:@selector(changeTargetApp) forControlEvents:UIControlEventTouchUpInside];
	[wrapper addSubview:card];

	self.headerCard = card;
	self.tableView.tableHeaderView = wrapper;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self reloadContent];
}

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];

	UIView *wrapper = self.tableView.tableHeaderView;
	if (!wrapper) {
		return;
	}
	CGFloat width = CGRectGetWidth(self.tableView.bounds);
	if (fabs(CGRectGetWidth(wrapper.frame) - width) > 0.5) {
		CGRect frame = wrapper.frame;
		frame.size.width = width;
		wrapper.frame = frame;
		self.tableView.tableHeaderView = wrapper;
	}
}

#pragma mark - 数据

- (void)reloadContent {
	NSString *bundleID = [TBStore sharedStore].targetBundleID;

	if (bundleID.length == 0) {
		self.app = nil;
		self.snapshots = @[];
		[self refreshInterface];
		return;
	}

	[self refreshInterface];

	if (self.app && [self.app.bundleID isEqualToString:bundleID] && self.app.dataContainerPath.length > 0) {
		self.snapshots = [[TBSnapshotManager sharedManager] snapshotsForBundleID:bundleID];
		[self refreshInterface];
		return;
	}

	__weak TBProfilesViewController *weakSelf = self;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray<TBInstalledApp *> *apps = [TBAppScanner scanInstalledApps];
		TBInstalledApp *found = nil;
		for (TBInstalledApp *app in apps) {
			if ([app.bundleID isEqualToString:bundleID]) {
				found = app;
				break;
			}
		}
		NSArray<TBSnapshot *> *snapshots = [[TBSnapshotManager sharedManager] snapshotsForBundleID:bundleID];

		dispatch_async(dispatch_get_main_queue(), ^{
			TBProfilesViewController *strongSelf = weakSelf;
			if (!strongSelf) {
				return;
			}
			strongSelf.app = found;
			strongSelf.snapshots = snapshots;
			[strongSelf refreshInterface];
		});
	});
}

- (void)refreshInterface {
	TBStore *store = [TBStore sharedStore];
	NSString *bundleID = store.targetBundleID;

	if (bundleID.length == 0) {
		self.headerCard.nameLabel.text = @"未选择目标 App";
		self.headerCard.detailLabel.text = @"先挑一个要管理多个账号的 App";
		[self.headerCard.changeButton setTitle:@"选择" forState:UIControlStateNormal];
	} else {
		self.headerCard.nameLabel.text = store.targetDisplayName.length > 0 ? store.targetDisplayName : bundleID;

		NSString *detail = nil;
		if (!self.app) {
			detail = @"正在读取 App 信息…";
		} else if (self.app.dataContainerPath.length == 0) {
			detail = @"未找到数据容器，请先打开一次该 App";
		} else {
			detail = [NSString stringWithFormat:@"%@ · 已存 %lu 个账号",
			                                    bundleID, (unsigned long)self.snapshots.count];
		}
		self.headerCard.detailLabel.text = detail;
		[self.headerCard.changeButton setTitle:@"更换" forState:UIControlStateNormal];
	}

	[self updateEmptyState];
	[self.tableView reloadData];
}

- (void)updateEmptyState {
	NSString *message = nil;
	if ([TBStore sharedStore].targetBundleID.length == 0) {
		message = @"还没有选择目标 App。\n\n在「应用」页选一个要备份登录账号的 App，或点上方「选择」。";
	} else if (self.snapshots.count == 0) {
		message = @"还没有账号快照。\n\n① 在目标 App 里登录账号 A\n② 回到这里点右上角 +，保存为「账号 A」\n③ 退出登录并登录账号 B，再保存一份\n\n之后点任意快照即可切回对应账号。";
	}

	if (message.length == 0) {
		self.tableView.backgroundView = nil;
		return;
	}

	UIView *container = [[UIView alloc] initWithFrame:self.tableView.bounds];
	UILabel *label = [[UILabel alloc] init];
	label.text = message;
	label.numberOfLines = 0;
	label.font = [UIFont systemFontOfSize:15];
	label.textColor = [UIColor secondaryLabelColor];
	label.textAlignment = NSTextAlignmentCenter;
	label.translatesAutoresizingMaskIntoConstraints = NO;
	[container addSubview:label];

	[NSLayoutConstraint activateConstraints:@[
		[label.centerXAnchor constraintEqualToAnchor:container.centerXAnchor],
		[label.centerYAnchor constraintEqualToAnchor:container.centerYAnchor constant:-30.0],
		[label.widthAnchor constraintEqualToAnchor:container.widthAnchor constant:-64.0],
	]];

	self.tableView.backgroundView = container;
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return self.snapshots.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *identifier = @"SnapshotCell";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
		cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	}

	TBSnapshot *snapshot = self.snapshots[indexPath.row];
	cell.textLabel.text = snapshot.name;
	cell.textLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];

	NSString *time = [self.dateFormatter stringFromDate:snapshot.createdAt] ?: @"";
	NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)snapshot.totalBytes
	                                               countStyle:NSByteCountFormatterCountStyleFile];
	NSString *scopeTag = (snapshot.scope == TBSnapshotScopeLogin) ? @"仅登录" : @"全部";
	cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@ · %lu 个文件 · %@",
	                                                       time, scopeTag, (unsigned long)snapshot.fileCount, size];
	cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
	return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.row >= (NSInteger)self.snapshots.count) {
		return;
	}
	[self presentActionsForSnapshot:self.snapshots[indexPath.row]];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
	trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.row >= (NSInteger)self.snapshots.count) {
		return nil;
	}

	TBSnapshot *snapshot = self.snapshots[indexPath.row];
	UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
	                                                                           title:@"删除"
	                                                                         handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
		[self confirmDeleteSnapshot:snapshot completion:completionHandler];
	}];
	return [UISwipeActionsConfiguration configurationWithActions:@[ deleteAction ]];
}

#pragma mark - 操作

- (void)presentActionsForSnapshot:(TBSnapshot *)snapshot {
	UIAlertController *sheet = [UIAlertController alertControllerWithTitle:snapshot.name
	                                                               message:@"选择要执行的操作"
	                                                        preferredStyle:UIAlertControllerStyleActionSheet];

	[sheet addAction:[UIAlertAction actionWithTitle:@"恢复到此账号" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self confirmRestoreSnapshot:snapshot];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"重命名" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self promptRenameSnapshot:snapshot];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"导出 zip" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self exportSnapshot:snapshot];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self confirmDeleteSnapshot:snapshot completion:nil];
	}]];
	[sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];

	sheet.popoverPresentationController.sourceView = self.view;
	sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
	                                                           CGRectGetMidY(self.view.bounds), 1, 1);
	[self presentViewController:sheet animated:YES completion:nil];
}

- (void)changeTargetApp {
	TBAppsViewController *picker = [[TBAppsViewController alloc] init];
	__weak TBProfilesViewController *weakSelf = self;
	picker.onAppSelected = ^(TBInstalledApp *app) {
		TBStore *store = [TBStore sharedStore];
		store.targetBundleID = app.bundleID;
		store.targetDisplayName = app.displayName;

		TBProfilesViewController *strongSelf = weakSelf;
		if (strongSelf) {
			strongSelf.app = app;
			strongSelf.snapshots = [[TBSnapshotManager sharedManager] snapshotsForBundleID:app.bundleID];
			[strongSelf refreshInterface];
			[strongSelf dismissViewControllerAnimated:YES completion:nil];
		}
	};

	UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:picker];
	[self presentViewController:nav animated:YES completion:nil];
}

- (void)addSnapshotTapped {
	TBStore *store = [TBStore sharedStore];
	if (store.targetBundleID.length == 0) {
		[self changeTargetApp];
		return;
	}
	if (!self.app) {
		[self showAlertWithTitle:@"请稍候" message:@"正在读取目标 App 信息，稍后再试。"];
		return;
	}
	if (self.app.dataContainerPath.length == 0) {
		[self showAlertWithTitle:@"无法访问数据"
		                message:@"没有找到该 App 的数据容器。请先手动打开一次目标 App，再回来创建快照。"];
		return;
	}

	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"新建账号快照"
	                                                               message:@"给当前登录的账号起个名字，方便以后切回来。"
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
		textField.placeholder = @"例如：主号 / 小号 A";
		textField.clearButtonMode = UITextFieldViewModeWhileEditing;
	}];
	[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		NSString *name = alert.textFields.firstObject.text;
		[self createSnapshotWithName:name];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)createSnapshotWithName:(NSString *)name {
	NSString *trimmed = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (trimmed.length == 0) {
		[self showAlertWithTitle:@"名称不能为空" message:@"请输入一个能区分账号的名字。"];
		return;
	}

	TBInstalledApp *app = self.app;
	TBSnapshotScope scope = [TBStore sharedStore].snapshotScope;
	TBProgressHUD *hud = [TBProgressHUD showInView:self.view
	                                        title:(scope == TBSnapshotScopeLogin ? @"正在保存登录数据…"
	                                                                            : @"正在保存全部数据…")];

	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSError *error = nil;
		TBSnapshot *snapshot = [[TBSnapshotManager sharedManager] createSnapshotForApp:app
		                                                                         name:trimmed
		                                                                        scope:scope
		                                                                     progress:^(NSUInteger done, NSString *item) {
			[hud updateText:[NSString stringWithFormat:@"已复制 %lu 个文件\n%@", (unsigned long)done, item.lastPathComponent]];
		}
		                                                                        error:&error];

		dispatch_async(dispatch_get_main_queue(), ^{
			[hud hide];
			if (!snapshot) {
				NSString *message = error.localizedDescription ?: @"未知错误";
				if (scope == TBSnapshotScopeLogin) {
					message = [message stringByAppendingString:
						@"\n\n提示：当前范围是「仅登录数据」。若该 App 把登录信息放在别的目录，"
						@"可在「设置 → 备份范围」改为「全部数据」后重试。"];
				}
				[self showAlertWithTitle:@"保存失败" message:message];
				return;
			}
			[self reloadContent];
			NSByteCountFormatter *formatter = [[NSByteCountFormatter alloc] init];
			NSString *size = [formatter stringFromByteCount:(long long)snapshot.totalBytes];
			[self showAlertWithTitle:@"已保存"
			                message:[NSString stringWithFormat:@"「%@」共 %lu 个文件（%@）。\n换另一个账号登录后再点 + 保存下一份。",
			                                                   snapshot.name, (unsigned long)snapshot.fileCount, size]];
		});
	});
}

- (void)confirmRestoreSnapshot:(TBSnapshot *)snapshot {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:
		[NSString stringWithFormat:@"恢复到「%@」？", snapshot.name]
	                                                             message:@"会先结束目标 App，然后把这份快照里的文件逐个覆盖回去，不会删除快照之外的数据。\n如果当前账号还没保存，建议先新建一份快照。"
	                                                      preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self performRestoreSnapshot:snapshot];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)performRestoreSnapshot:(TBSnapshot *)snapshot {
	TBInstalledApp *app = self.app;
	if (!app) {
		[self showAlertWithTitle:@"无法恢复" message:@"目标 App 信息缺失，请重新选择应用。"];
		return;
	}

	TBProgressHUD *hud = [TBProgressHUD showInView:self.view title:@"正在结束目标 App 并写回…"];

	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSError *error = nil;
		BOOL ok = [[TBSnapshotManager sharedManager] restoreSnapshot:snapshot
		                                                       toApp:app
		                                                    progress:^(NSUInteger done, NSString *item) {
			[hud updateText:[NSString stringWithFormat:@"已写回 %lu 项\n%@", (unsigned long)done, item]];
		}
		                                                       error:&error];

		dispatch_async(dispatch_get_main_queue(), ^{
			[hud hide];
			if (!ok) {
				[self showAlertWithTitle:@"恢复失败" message:error.localizedDescription ?: @"未知错误"];
				return;
			}
			[self showAlertWithTitle:@"恢复完成"
			                message:@"数据已写回。请手动打开目标 App 确认是否已切换到该账号。"];
		});
	});
}

- (void)promptRenameSnapshot:(TBSnapshot *)snapshot {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重命名"
	                                                               message:nil
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
		textField.text = snapshot.name;
		textField.clearButtonMode = UITextFieldViewModeWhileEditing;
	}];
	[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		NSString *newName = alert.textFields.firstObject.text;
		NSError *error = nil;
		if (![[TBSnapshotManager sharedManager] renameSnapshot:snapshot newName:newName error:&error]) {
			[self showAlertWithTitle:@"重命名失败" message:error.localizedDescription ?: @"未知错误"];
			return;
		}
		[self reloadContent];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)exportSnapshot:(TBSnapshot *)snapshot {
	TBProgressHUD *hud = [TBProgressHUD showInView:self.view title:@"正在打包 zip…"];

	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSError *error = nil;
		NSString *zipPath = [[TBSnapshotManager sharedManager] exportSnapshotToZip:snapshot error:&error];

		dispatch_async(dispatch_get_main_queue(), ^{
			[hud hide];
			if (zipPath.length == 0) {
				[self showAlertWithTitle:@"导出失败" message:error.localizedDescription ?: @"未知错误"];
				return;
			}
			[self shareFileAtPath:zipPath];
		});
	});
}

- (void)confirmDeleteSnapshot:(TBSnapshot *)snapshot completion:(void (^)(BOOL))completion {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:
		[NSString stringWithFormat:@"删除「%@」？", snapshot.name]
	                                                             message:@"这份账号快照会被永久删除。"
	                                                      preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
		if (completion) {
			completion(NO);
		}
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		NSError *error = nil;
		BOOL ok = [[TBSnapshotManager sharedManager] deleteSnapshot:snapshot error:&error];
		if (!ok) {
			[self showAlertWithTitle:@"删除失败" message:error.localizedDescription ?: @"未知错误"];
		}
		if (completion) {
			completion(ok);
		}
		[self reloadContent];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - 工具

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
	                                                               message:message
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)openDeviceIdScanner {
	TBDeviceIdViewController *controller = [[TBDeviceIdViewController alloc] initWithApp:self.app];
	[self.navigationController pushViewController:controller animated:YES];
}

- (void)shareFileAtPath:(NSString *)path {
	NSURL *url = [NSURL fileURLWithPath:path];
	UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[ url ]
	                                                                     applicationActivities:nil];
	activity.popoverPresentationController.sourceView = self.view;
	activity.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
	                                                              CGRectGetMidY(self.view.bounds), 1, 1);
	[self presentViewController:activity animated:YES completion:nil];
}

@end
