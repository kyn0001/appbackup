#import "TBAppsViewController.h"
#import "TBStore.h"

static UIColor *TBColorForString(NSString *string) {
	NSUInteger hash = string.hash;
	CGFloat hue = (CGFloat)(hash % 360) / 360.0;
	return [UIColor colorWithHue:hue saturation:0.5 brightness:0.85 alpha:1.0];
}

#pragma mark - Cell

@interface TBAppCell : UITableViewCell

@property (nonatomic, strong) UIView *iconView;
@property (nonatomic, strong) UILabel *iconLabel;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *detailLabel;

@end

@implementation TBAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
	self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
	if (self) {
		_iconView = [[UIView alloc] init];
		_iconView.layer.cornerRadius = 10.0;
		[self.contentView addSubview:_iconView];

		_iconLabel = [[UILabel alloc] init];
		_iconLabel.textColor = [UIColor whiteColor];
		_iconLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
		_iconLabel.textAlignment = NSTextAlignmentCenter;
		[_iconView addSubview:_iconLabel];

		_nameLabel = [[UILabel alloc] init];
		_nameLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
		_nameLabel.numberOfLines = 1;
		[self.contentView addSubview:_nameLabel];

		_detailLabel = [[UILabel alloc] init];
		_detailLabel.font = [UIFont systemFontOfSize:12];
		_detailLabel.textColor = [UIColor secondaryLabelColor];
		_detailLabel.numberOfLines = 1;
		[self.contentView addSubview:_detailLabel];
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat width = CGRectGetWidth(self.contentView.bounds);
	self.iconView.frame = CGRectMake(16.0, 11.0, 40.0, 40.0);
	self.iconLabel.frame = self.iconView.bounds;
	self.nameLabel.frame = CGRectMake(68.0, 9.0, width - 68.0 - 44.0, 22.0);
	self.detailLabel.frame = CGRectMake(68.0, 31.0, width - 68.0 - 44.0, 17.0);
}

@end

#pragma mark - 应用列表

@interface TBAppsViewController () <UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, strong) UIRefreshControl *refreshControl;

@property (nonatomic, strong) NSArray<TBInstalledApp *> *allApps;
@property (nonatomic, strong) NSArray<TBInstalledApp *> *filteredApps;
@property (nonatomic, copy) NSString *diagnosis;
@property (nonatomic) BOOL hasAccess;
@property (nonatomic) BOOL isLoading;

- (void)loadApps;
- (void)applyFilter;
- (void)updateEmptyState;
- (void)cancelTapped;

@end

@implementation TBAppsViewController

- (void)viewDidLoad {
	[super viewDidLoad];

	self.title = self.onAppSelected ? @"选择目标 App" : @"应用";
	self.allApps = @[];
	self.filteredApps = @[];
	self.diagnosis = @"";

	if (self.onAppSelected) {
		self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
		                                                                                      target:self
		                                                                                      action:@selector(cancelTapped)];
	}

	self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
	self.tableView.dataSource = self;
	self.tableView.delegate = self;
	self.tableView.rowHeight = 62.0;
	self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.view addSubview:self.tableView];

	self.refreshControl = [[UIRefreshControl alloc] init];
	[self.refreshControl addTarget:self action:@selector(loadApps) forControlEvents:UIControlEventValueChanged];
	[self.tableView addSubview:self.refreshControl];

	self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
	self.searchController.searchResultsUpdater = self;
	self.searchController.obscuresBackgroundDuringPresentation = NO;
	self.searchController.searchBar.placeholder = @"搜索 App 或 Bundle ID";
	self.navigationItem.searchController = self.searchController;
	self.navigationItem.hidesSearchBarWhenScrolling = NO;
	self.definesPresentationContext = YES;

	[self loadApps];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	if (self.allApps.count > 0) {
		[self.tableView reloadData];
	}
}

#pragma mark - 加载

- (void)loadApps {
	if (self.isLoading) {
		return;
	}
	self.isLoading = YES;

	__weak TBAppsViewController *weakSelf = self;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray<TBInstalledApp *> *apps = [TBAppScanner scanInstalledApps];
		BOOL hasAccess = [TBAppScanner hasContainerAccess];
		NSString *diagnosis = [TBAppScanner accessDiagnosis];

		dispatch_async(dispatch_get_main_queue(), ^{
			TBAppsViewController *strongSelf = weakSelf;
			if (!strongSelf) {
				return;
			}
			strongSelf.allApps = apps;
			strongSelf.hasAccess = hasAccess;
			strongSelf.diagnosis = diagnosis;
			strongSelf.isLoading = NO;
			[strongSelf.refreshControl endRefreshing];
			[strongSelf applyFilter];
		});
	});
}

- (void)applyFilter {
	NSString *query = self.searchController.searchBar.text;
	NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

	if (trimmed.length == 0) {
		self.filteredApps = self.allApps;
	} else {
		NSMutableArray<TBInstalledApp *> *matched = [NSMutableArray array];
		for (TBInstalledApp *app in self.allApps) {
			if ([app.displayName localizedCaseInsensitiveContainsString:trimmed] ||
			    [app.bundleID localizedCaseInsensitiveContainsString:trimmed]) {
				[matched addObject:app];
			}
		}
		self.filteredApps = matched;
	}

	[self.tableView reloadData];
	[self updateEmptyState];
}

- (void)updateEmptyState {
	if (self.filteredApps.count > 0) {
		self.tableView.backgroundView = nil;
		return;
	}

	NSString *message = nil;
	if (self.allApps.count == 0) {
		message = [NSString stringWithFormat:@"没有扫描到 App。\n\n%@", self.diagnosis];
	} else {
		message = @"没有匹配的 App";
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
	return self.filteredApps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *identifier = @"AppCell";
	TBAppCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[TBAppCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
	}

	TBInstalledApp *app = self.filteredApps[indexPath.row];

	cell.iconView.backgroundColor = TBColorForString(app.bundleID);
	cell.iconLabel.text = app.displayName.length > 0 ? [[app.displayName substringToIndex:1] uppercaseString] : @"?";
	cell.nameLabel.text = app.displayName;

	NSString *detail = app.bundleID ?: @"";
	if (!app.hasBackupableData) {
		detail = [detail stringByAppendingString:@" · 无数据容器"];
	}
	cell.detailLabel.text = detail;

	if ([app.bundleID isEqualToString:[TBStore sharedStore].targetBundleID]) {
		cell.accessoryType = UITableViewCellAccessoryCheckmark;
	} else {
		cell.accessoryType = UITableViewCellAccessoryNone;
	}

	return cell;
}

#pragma mark - 选择

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.row >= (NSInteger)self.filteredApps.count) {
		return;
	}

	TBInstalledApp *app = self.filteredApps[indexPath.row];
	TBStore *store = [TBStore sharedStore];
	store.targetBundleID = app.bundleID;
	store.targetDisplayName = app.displayName;

	[self.tableView reloadData];

	if (self.onAppSelected) {
		self.onAppSelected(app);
		return;
	}

	// Tab 模式：直接跳到「账号快照」
	if (self.tabBarController) {
		self.tabBarController.selectedIndex = 0;
	}
}

- (void)cancelTapped {
	[self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - UISearchResultsUpdating

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
	[self applyFilter];
}

@end
