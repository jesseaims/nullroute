// Desktop backend: no system notifications, but every call is recorded so the bindings can be
// tested on a desktop build of the extension.
#include "backend.h"

static int64_t permission = NR_PERMISSION_UNKNOWN;
static int64_t scheduled = 0;

void nr_backend_init(void) {
	permission = NR_PERMISSION_UNKNOWN;
	scheduled = 0;
}

int64_t nr_backend_kind(void) {
	return NR_BACKEND_STUB;
}

void nr_request_notification_permission(void) {
	permission = NR_PERMISSION_GRANTED;
}

int64_t nr_notification_permission(void) {
	return permission;
}

void nr_schedule_notification(const char *id, const char *title, const char *body, double delay_s) {
	(void)id;
	(void)title;
	(void)body;
	(void)delay_s;
	scheduled++;
}

void nr_cancel_notifications(void) {
	scheduled = 0;
}

void nr_cancel_notification(const char *id) {
	(void)id;
}

int64_t nr_scheduled_count(void) {
	return scheduled;
}

int64_t nr_pending_count(void) {
	return scheduled;
}

int64_t nr_failed_count(void) {
	return 0;
}

int64_t nr_app_icons_supported(void) {
	return 0;
}

void nr_set_app_icon(const char *name) {
	(void)name;
}

int64_t nr_app_icon_failures(void) {
	return 0;
}
