// iOS backend: local notifications through UserNotifications. Local notifications need no
// entitlement, so they work with a free Apple ID; the system asks the player once.
#import <Foundation/Foundation.h>
#import <UserNotifications/UserNotifications.h>
#include <stdatomic.h>

#include "backend.h"

static _Atomic int64_t permission = NR_PERMISSION_UNKNOWN;
static _Atomic int64_t scheduled = 0;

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
	[[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:request
														   withCompletionHandler:nil];
	scheduled++;
}

void nr_cancel_notifications(void) {
	UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
	[center removeAllPendingNotificationRequests];
	[center removeAllDeliveredNotifications];
	scheduled = 0;
}

int64_t nr_scheduled_count(void) {
	return scheduled;
}
