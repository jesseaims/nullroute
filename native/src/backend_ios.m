// iOS backend: local notifications through UserNotifications. Local notifications need no
// entitlement, so they work with a free Apple ID; the system asks the player once.
// Every UNUserNotificationCenter call is asynchronous and their order is not guaranteed, so
// callers never remove and add the same id in one go (see src/autoload/notifier.gd).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#include <stdatomic.h>

#include "backend.h"

static _Atomic int64_t permission = NR_PERMISSION_UNKNOWN;
static _Atomic int64_t scheduled = 0;
static _Atomic int64_t pending = -1;
static _Atomic int64_t failed = 0;
static _Atomic int64_t icon_failures = 0;

static void refresh_permission(void) {
	UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
	[center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
		switch (settings.authorizationStatus) {
			case UNAuthorizationStatusAuthorized:
			case UNAuthorizationStatusProvisional:
			case UNAuthorizationStatusEphemeral:
				permission = NR_PERMISSION_GRANTED;
				break;
			case UNAuthorizationStatusDenied:
				permission = NR_PERMISSION_DENIED;
				break;
			default:
				permission = NR_PERMISSION_UNKNOWN;
				break;
		}
	}];
}

void nr_backend_init(void) {
	refresh_permission();
}

int64_t nr_backend_kind(void) {
	return NR_BACKEND_IOS;
}

void nr_request_notification_permission(void) {
	UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
	UNAuthorizationOptions options = UNAuthorizationOptionAlert | UNAuthorizationOptionSound;
	[center requestAuthorizationWithOptions:options
						  completionHandler:^(BOOL granted, NSError *error) {
							  (void)error;
							  permission = granted ? NR_PERMISSION_GRANTED : NR_PERMISSION_DENIED;
						  }];
}

int64_t nr_notification_permission(void) {
	refresh_permission();
	return permission;
}

void nr_schedule_notification(const char *id, const char *title, const char *body, double delay_s) {
	UNMutableNotificationContent *content = [[UNMutableNotificationContent alloc] init];
	content.title = [NSString stringWithUTF8String:title];
	content.body = [NSString stringWithUTF8String:body];
	content.sound = [UNNotificationSound defaultSound];
	// The system refuses intervals under one second.
	NSTimeInterval interval = delay_s < 1.0 ? 1.0 : delay_s;
	UNTimeIntervalNotificationTrigger *trigger =
			[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:interval repeats:NO];
	UNNotificationRequest *request =
			[UNNotificationRequest requestWithIdentifier:[NSString stringWithUTF8String:id]
												 content:content
												 trigger:trigger];
	// Called while the app enters the background: keep it running until the system has the
	// request, instead of risking a suspension before the request leaves the process.
	UIApplication *app = [UIApplication sharedApplication];
	__block UIBackgroundTaskIdentifier task = UIBackgroundTaskInvalid;
	task = [app beginBackgroundTaskWithExpirationHandler:^{
		[app endBackgroundTask:task];
		task = UIBackgroundTaskInvalid;
	}];
	[[UNUserNotificationCenter currentNotificationCenter]
			addNotificationRequest:request
			 withCompletionHandler:^(NSError *error) {
				 if (error != nil) {
					 failed++;
					 NSLog(@"NullrouteNative: notification refused: %@", error);
				 }
				 dispatch_async(dispatch_get_main_queue(), ^{
					 if (task != UIBackgroundTaskInvalid) {
						 [app endBackgroundTask:task];
						 task = UIBackgroundTaskInvalid;
					 }
				 });
			 }];
	scheduled++;
}

void nr_cancel_notifications(void) {
	UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
	[center removeAllPendingNotificationRequests];
	[center removeAllDeliveredNotifications];
	scheduled = 0;
}

void nr_cancel_notification(const char *id) {
	UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
	NSArray<NSString *> *ids = @[ [NSString stringWithUTF8String:id] ];
	[center removePendingNotificationRequestsWithIdentifiers:ids];
	[center removeDeliveredNotificationsWithIdentifiers:ids];
}

int64_t nr_scheduled_count(void) {
	return scheduled;
}

int64_t nr_pending_count(void) {
	[[UNUserNotificationCenter currentNotificationCenter]
			getPendingNotificationRequestsWithCompletionHandler:^(NSArray<UNNotificationRequest *> *requests) {
				pending = (int64_t)requests.count;
			}];
	return pending;
}

int64_t nr_failed_count(void) {
	return failed;
}

int64_t nr_app_icons_supported(void) {
	return [UIApplication sharedApplication].supportsAlternateIcons ? 1 : 0;
}

void nr_set_app_icon(const char *name) {
	NSString *icon = name[0] == '\0' ? nil : [NSString stringWithUTF8String:name];
	UIApplication *app = [UIApplication sharedApplication];
	if ((icon == nil && app.alternateIconName == nil) || [icon isEqualToString:app.alternateIconName]) {
		return;
	}
	[app setAlternateIconName:icon
			completionHandler:^(NSError *error) {
				if (error != nil) {
					icon_failures++;
					NSLog(@"NullrouteNative: icon change refused: %@", error);
				}
			}];
}

int64_t nr_app_icon_failures(void) {
	return icon_failures;
}
