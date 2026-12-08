#import "AppDelegate.h"
#import "TBStore.h"
#import "TBProfilesViewController.h"
#import "TBAppsViewController.h"
#import "TBSettingsViewController.h"

@implementation TBAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	self.window.backgroundColor = [UIColor systemBackgroundColor];

	UITabBarController *tab = [[UITabBarController alloc] init];

	UIViewController *profiles = [[TBProfilesViewController alloc] init];
	UINavigationController *profilesNav = [[UINavigationController alloc] initWithRootViewController:profiles];
	profilesNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"账号"
	                                                      image:[UIImage systemImageNamed:@"person.2"]
	                                                        tag:0];

	UIViewController *apps = [[TBAppsViewController alloc] init];
	UINavigationController *appsNav = [[UINavigationController alloc] initWithRootViewController:apps];
	appsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"应用"
	                                                  image:[UIImage systemImageNamed:@"square.grid.2x2"]
	                                                    tag:1];

	UIViewController *settings = [[TBSettingsViewController alloc] init];
	UINavigationController *settingsNav = [[UINavigationController alloc] initWithRootViewController:settings];
	settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"设置"
	                                                      image:[UIImage systemImageNamed:@"gearshape"]
	                                                        tag:2];

	tab.viewControllers = @[ profilesNav, appsNav, settingsNav ];
	tab.tabBar.tintColor = [UIColor systemOrangeColor];

	if (@available(iOS 15.0, *)) {
		UITabBarAppearance *barAppearance = [[UITabBarAppearance alloc] init];
		[barAppearance configureWithDefaultBackground];
		tab.tabBar.scrollEdgeAppearance = barAppearance;
		tab.tabBar.standardAppearance = barAppearance;

		UINavigationBarAppearance *navAppearance = [[UINavigationBarAppearance alloc] init];
		[navAppearance configureWithDefaultBackground];
		[UINavigationBar appearance].scrollEdgeAppearance = navAppearance;
		[UINavigationBar appearance].standardAppearance = navAppearance;
	}

	self.window.rootViewController = tab;
	[self.window makeKeyAndVisible];

	[[TBStore sharedStore] applyAppearance];
	return YES;
}

@end
