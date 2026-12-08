#import "TBSettingsViewController.h"
#import "TBStore.h"
#import "TBSnapshotManager.h"

@interface TBSettingsViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;

- (void)cacheSwitchChanged:(UISwitch *)sender;
- (void)confirmClearSnapshots;

@end

@implementation TBSettingsViewController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"设置";
	self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
	self.tableView.dataSource = self;
	self.tableView.delegate = self;
	self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.view addSubview:self.tableView];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self.tableView reloadData];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	switch (section) {
		case 0: return @"外观";
		case 1: return @"快照";
		case 2: return @"关于";
		default: return nil;
	}
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section == 1) {
		return @"快照保存在本应用 Documents/Snapshots 下，可在「文件」App 的「应用备份」目录中直接取出。"
		       @"恢复快照会先结束目标 App，再把该账号的数据整体写回。";
	}
	if (section == 2) {
		return @"仅备份本机上目标 App 数据容器中的文件（Documents / Library 等），"
		       @"不解密、不导出 Keychain 中的登录凭据。需要越狱环境并用 TrollStore 安装本应用。";
	}
	return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	switch (section) {
		case 0: return 3;
		case 1: return 2;
		case 2: return 2;
		default: return 0;
	}
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *identifier = @"SettingsCell";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:identifier];
	}

	cell.accessoryType = UITableViewCellAccessoryNone;
	cell.accessoryView = nil;
	cell.textLabel.textColor = [UIColor labelColor];
	cell.detailTextLabel.text = nil;
	cell.selectionStyle = UITableViewCellSelectionStyleDefault;

	if (indexPath.section == 0) {
		NSArray<NSString *> *titles = @[ @"跟随系统", @"浅色", @"深色" ];
		cell.textLabel.text = titles[indexPath.row];
		if ((NSInteger)[TBStore sharedStore].appearance == indexPath.row) {
			cell.accessoryType = UITableViewCellAccessoryCheckmark;
		}
	} else if (indexPath.section == 1) {
		if (indexPath.row == 0) {
			cell.textLabel.text = @"创建时排除缓存";
			cell.selectionStyle = UITableViewCellSelectionStyleNone;
			UISwitch *toggle = [[UISwitch alloc] init];
			toggle.on = [TBStore sharedStore].excludeCaches;
			toggle.onTintColor = [UIColor systemOrangeColor];
			[toggle addTarget:self action:@selector(cacheSwitchChanged:) forControlEvents:UIControlEventValueChanged];
			cell.accessoryView = toggle;
		} else {
			NSByteCountFormatter *formatter = [[NSByteCountFormatter alloc] init];
			formatter.countStyle = NSByteCountFormatterCountStyleFile;
			NSString *size = [formatter stringFromByteCount:(long long)[[TBSnapshotManager sharedManager] totalSnapshotSize]];
			NSUInteger count = [[TBSnapshotManager sharedManager] totalSnapshotCount];

			cell.textLabel.text = @"清空全部快照";
			cell.textLabel.textColor = [UIColor systemRedColor];
			cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu 份 · %@", (unsigned long)count, size];
		}
	} else {
		NSDictionary *info = [[NSBundle mainBundle] infoDictionary];
		cell.selectionStyle = UITableViewCellSelectionStyleNone;
		if (indexPath.row == 0) {
			cell.textLabel.text = @"版本";
			cell.detailTextLabel.text = info[@"CFBundleShortVersionString"] ?: @"1.0.0";
		} else {
			cell.textLabel.text = @"Bundle ID";
			cell.detailTextLabel.text = info[@"CFBundleIdentifier"] ?: @"-";
		}
	}

	return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];

	if (indexPath.section == 0) {
		[TBStore sharedStore].appearance = (TBAppearance)indexPath.row;
		[tableView reloadData];
	} else if (indexPath.section == 1 && indexPath.row == 1) {
		[self confirmClearSnapshots];
	}
}

#pragma mark - Actions

- (void)cacheSwitchChanged:(UISwitch *)sender {
	[TBStore sharedStore].excludeCaches = sender.on;
}

- (void)confirmClearSnapshots {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"清空全部快照？"
	                                                               message:@"所有 App 的账号快照都会被删除，且无法恢复。"
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		NSError *error = nil;
		if (![[TBSnapshotManager sharedManager] clearAllSnapshotsWithError:&error]) {
			UIAlertController *failure = [UIAlertController alertControllerWithTitle:@"清空失败"
			                                                                message:error.localizedDescription
			                                                         preferredStyle:UIAlertControllerStyleAlert];
			[failure addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
			[self presentViewController:failure animated:YES completion:nil];
		}
		[self.tableView reloadData];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
