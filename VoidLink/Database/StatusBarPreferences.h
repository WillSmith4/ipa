#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const StatusBarPreferencesDidChangeNotification;

// Live appearance of the selected Game Profile, also used before profiles load.
@interface StatusBarPreferences : NSObject
@property (class, nonatomic, readonly) StatusBarPreferences *shared;
@property (nonatomic) BOOL alwaysHideStatusBar;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
@end

NS_ASSUME_NONNULL_END
