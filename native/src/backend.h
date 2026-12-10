// Platform backend of the NullrouteNative extension. One implementation per platform:
// backend_ios.m (UserNotifications) and backend_stub.c (desktop builds, records calls only).
#ifndef NULLROUTE_BACKEND_H
#define NULLROUTE_BACKEND_H

#include <stdint.h>

// Values of nr_backend_kind().
#define NR_BACKEND_STUB 0
#define NR_BACKEND_IOS 1

// Values of nr_notification_permission().
#define NR_PERMISSION_UNKNOWN 0
#define NR_PERMISSION_GRANTED 1
#define NR_PERMISSION_DENIED 2

void nr_backend_init(void);
int64_t nr_backend_kind(void);

// Asks the system for permission to show notifications (asynchronous; poll the status).
void nr_request_notification_permission(void);
// Last known permission status (NR_PERMISSION_*). Refreshed asynchronously.
int64_t nr_notification_permission(void);
// Schedules one local notification `delay_s` seconds from now. Replaces one with the same id.
void nr_schedule_notification(const char *id, const char *title, const char *body, double delay_s);
// Removes every pending and delivered notification of the app.
void nr_cancel_notifications(void);
// Removes the pending and delivered notification with this id, if any.
void nr_cancel_notification(const char *id);
// Notifications scheduled since the last cancel (as far as this process knows).
int64_t nr_scheduled_count(void);
// Pending requests as last reported by the system (refreshed asynchronously; -1 until known).
int64_t nr_pending_count(void);
// Schedule requests the system refused since launch.
int64_t nr_failed_count(void);

// 1 when the system supports alternate home-screen icons, else 0.
int64_t nr_app_icons_supported(void);
// Switches the home-screen icon to the alternate icon `name` (declared in Info.plist by
// tools/ci/add_alt_icons.sh); an empty name restores the primary icon. Asynchronous; the
// system shows its own confirmation.
void nr_set_app_icon(const char *name);
// Icon changes the system refused since launch.
int64_t nr_app_icon_failures(void);

#endif
