// NullrouteNative: a tiny GDExtension written against the plain C interface
// (gdextension_interface.h, dumped from the pinned Godot with --dump-gdextension-interface, so the
// project has no third-party native dependency). It registers one abstract class with static
// methods only; GDScript calls them with ClassDB.class_call_static("NullrouteNative", ...).
// The platform work lives in a backend (backend.h).
#include <stdlib.h>
#include <string.h>

#include "backend.h"
#include "gdextension_interface.h"

#define MAX_ARGS 4
// Opaque sizes on 64-bit builds: String and StringName hold one pointer.
typedef struct {
	void *opaque;
} OpaqueString;

typedef enum {
	RETURN_NONE,
	RETURN_INT,
} ReturnKind;

typedef struct {
	char *strings[MAX_ARGS];
	double floats[MAX_ARGS];
} Args;

typedef struct {
	const char *name;
	uint32_t argc;
	GDExtensionVariantType arg_types[MAX_ARGS];
	const char *arg_names[MAX_ARGS];
	ReturnKind ret;
	int64_t (*fn)(const Args *args);
	OpaqueString sn_name;
	OpaqueString sn_args[MAX_ARGS];
} MethodDef;

static GDExtensionClassLibraryPtr library = NULL;
static GDExtensionInterfaceGetProcAddress get_proc = NULL;

static GDExtensionInterfaceStringNameNewWithUtf8Chars string_name_new = NULL;
static GDExtensionInterfaceStringNewWithUtf8Chars string_new = NULL;
static GDExtensionInterfaceStringToUtf8Chars string_to_utf8 = NULL;
static GDExtensionInterfaceGetVariantFromTypeConstructor get_from_type = NULL;
static GDExtensionInterfaceGetVariantToTypeConstructor get_to_type = NULL;
static GDExtensionInterfaceVariantGetPtrDestructor get_destructor = NULL;
static GDExtensionInterfaceVariantGetType variant_get_type = NULL;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class = NULL;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method = NULL;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class = NULL;

static GDExtensionTypeFromVariantConstructorFunc string_from_variant = NULL;
static GDExtensionTypeFromVariantConstructorFunc int_from_variant = NULL;
static GDExtensionTypeFromVariantConstructorFunc float_from_variant = NULL;
static GDExtensionVariantFromTypeConstructorFunc variant_from_int = NULL;
static GDExtensionPtrDestructor string_destroy = NULL;
static GDExtensionPtrDestructor string_name_destroy = NULL;

static OpaqueString sn_class;
static OpaqueString sn_parent;
static OpaqueString sn_empty;
static OpaqueString str_empty;

// --- Methods -------------------------------------------------------------------------------

static int64_t m_backend_kind(const Args *args) {
	(void)args;
	return nr_backend_kind();
}

static int64_t m_request_permission(const Args *args) {
	(void)args;
	nr_request_notification_permission();
	return 0;
}

static int64_t m_permission(const Args *args) {
	(void)args;
	return nr_notification_permission();
}

static int64_t m_schedule(const Args *args) {
	nr_schedule_notification(args->strings[0], args->strings[1], args->strings[2], args->floats[3]);
	return 0;
}

static int64_t m_cancel(const Args *args) {
	(void)args;
	nr_cancel_notifications();
	return 0;
}

static int64_t m_cancel_one(const Args *args) {
	nr_cancel_notification(args->strings[0]);
	return 0;
}

static int64_t m_scheduled_count(const Args *args) {
	(void)args;
	return nr_scheduled_count();
}

static int64_t m_pending_count(const Args *args) {
	(void)args;
	return nr_pending_count();
}

static int64_t m_failed_count(const Args *args) {
	(void)args;
	return nr_failed_count();
}

static int64_t m_app_icons_supported(const Args *args) {
	(void)args;
	return nr_app_icons_supported();
}

static int64_t m_set_app_icon(const Args *args) {
	nr_set_app_icon(args->strings[0]);
	return 0;
}

static int64_t m_app_icon_failures(const Args *args) {
	(void)args;
	return nr_app_icon_failures();
}

#define T_STRING GDEXTENSION_VARIANT_TYPE_STRING
#define T_FLOAT GDEXTENSION_VARIANT_TYPE_FLOAT

static MethodDef methods[] = {
	{ .name = "backend_kind", .ret = RETURN_INT, .fn = m_backend_kind },
	{ .name = "request_notification_permission", .ret = RETURN_NONE, .fn = m_request_permission },
	{ .name = "notification_permission", .ret = RETURN_INT, .fn = m_permission },
	{
			.name = "schedule_notification",
			.argc = 4,
			.arg_types = { T_STRING, T_STRING, T_STRING, T_FLOAT },
			.arg_names = { "id", "title", "body", "delay_s" },
			.ret = RETURN_NONE,
			.fn = m_schedule,
	},
	{ .name = "cancel_notifications", .ret = RETURN_NONE, .fn = m_cancel },
	{
			.name = "cancel_notification",
			.argc = 1,
			.arg_types = { T_STRING },
			.arg_names = { "id" },
			.ret = RETURN_NONE,
			.fn = m_cancel_one,
	},
	{ .name = "scheduled_count", .ret = RETURN_INT, .fn = m_scheduled_count },
	{ .name = "pending_count", .ret = RETURN_INT, .fn = m_pending_count },
	{ .name = "failed_count", .ret = RETURN_INT, .fn = m_failed_count },
	{ .name = "app_icons_supported", .ret = RETURN_INT, .fn = m_app_icons_supported },
	{
			.name = "set_app_icon",
			.argc = 1,
			.arg_types = { T_STRING },
			.arg_names = { "name" },
			.ret = RETURN_NONE,
			.fn = m_set_app_icon,
	},
	{ .name = "app_icon_failures", .ret = RETURN_INT, .fn = m_app_icon_failures },
};
#define METHOD_COUNT (sizeof(methods) / sizeof(methods[0]))

// --- Argument conversion -------------------------------------------------------------------

static char *utf8_of(const void *string_ptr) {
	GDExtensionInt length = string_to_utf8((GDExtensionConstStringPtr)string_ptr, NULL, 0);
	char *text = (char *)malloc((size_t)length + 1);
	if (text == NULL) {
		return NULL;
	}
	string_to_utf8((GDExtensionConstStringPtr)string_ptr, text, length);
	text[length] = '\0';
	return text;
}

static void free_args(const MethodDef *method, Args *args) {
	for (uint32_t i = 0; i < method->argc; i++) {
		free(args->strings[i]);
		args->strings[i] = NULL;
	}
}

static int args_valid(const MethodDef *method, const Args *args) {
	for (uint32_t i = 0; i < method->argc; i++) {
		if (method->arg_types[i] == T_STRING && args->strings[i] == NULL) {
			return 0;
		}
	}
	return 1;
}

static void method_call(void *method_userdata, GDExtensionClassInstancePtr p_instance,
		const GDExtensionConstVariantPtr *p_args, GDExtensionInt p_argument_count,
		GDExtensionVariantPtr r_return, GDExtensionCallError *r_error) {
	(void)p_instance;
	const MethodDef *method = (const MethodDef *)method_userdata;
	r_error->error = GDEXTENSION_CALL_OK;
	if (p_argument_count < (GDExtensionInt)method->argc) {
		r_error->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
		r_error->expected = (int32_t)method->argc;
		return;
	}
	if (p_argument_count > (GDExtensionInt)method->argc) {
		r_error->error = GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		r_error->expected = (int32_t)method->argc;
		return;
	}
	Args args;
	memset(&args, 0, sizeof(args));
	for (uint32_t i = 0; i < method->argc; i++) {
		GDExtensionVariantType type = variant_get_type(p_args[i]);
		if (method->arg_types[i] == T_STRING && type == T_STRING) {
			OpaqueString text = { NULL };
			string_from_variant(&text, (GDExtensionVariantPtr)p_args[i]);
			args.strings[i] = utf8_of(&text);
			string_destroy(&text);
		} else if (method->arg_types[i] == T_FLOAT && type == T_FLOAT) {
			float_from_variant(&args.floats[i], (GDExtensionVariantPtr)p_args[i]);
		} else if (method->arg_types[i] == T_FLOAT && type == GDEXTENSION_VARIANT_TYPE_INT) {
			int64_t value = 0;
			int_from_variant(&value, (GDExtensionVariantPtr)p_args[i]);
			args.floats[i] = (double)value;
		} else {
			free_args(method, &args);
			r_error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
			r_error->argument = (int32_t)i;
			r_error->expected = (int32_t)method->arg_types[i];
			return;
		}
	}
	if (!args_valid(method, &args)) {
		free_args(method, &args);
		return;
	}
	int64_t result = method->fn(&args);
	free_args(method, &args);
	if (method->ret == RETURN_INT) {
		variant_from_int(r_return, &result);
	}
}

static void method_ptrcall(void *method_userdata, GDExtensionClassInstancePtr p_instance,
		const GDExtensionConstTypePtr *p_args, GDExtensionTypePtr r_ret) {
	(void)p_instance;
	const MethodDef *method = (const MethodDef *)method_userdata;
	Args args;
	memset(&args, 0, sizeof(args));
	for (uint32_t i = 0; i < method->argc; i++) {
		if (method->arg_types[i] == T_STRING) {
			args.strings[i] = utf8_of(p_args[i]);
		} else {
			args.floats[i] = *(const double *)p_args[i];
		}
	}
	if (!args_valid(method, &args)) {
		free_args(method, &args);
		return;
	}
	int64_t result = method->fn(&args);
	free_args(method, &args);
	if (method->ret == RETURN_INT) {
		*(int64_t *)r_ret = result;
	}
}

// --- Class registration --------------------------------------------------------------------

static void free_instance(void *p_class_userdata, GDExtensionClassInstancePtr p_instance) {
	(void)p_class_userdata;
	(void)p_instance;
}

static void register_methods(void) {
	for (size_t m = 0; m < METHOD_COUNT; m++) {
		MethodDef *method = &methods[m];
		string_name_new(&method->sn_name, method->name);
		GDExtensionPropertyInfo arg_info[MAX_ARGS];
		GDExtensionClassMethodArgumentMetadata arg_meta[MAX_ARGS];
		for (uint32_t i = 0; i < method->argc; i++) {
			string_name_new(&method->sn_args[i], method->arg_names[i]);
			arg_info[i].type = method->arg_types[i];
			arg_info[i].name = &method->sn_args[i];
			arg_info[i].class_name = &sn_empty;
			arg_info[i].hint = 0;
			arg_info[i].hint_string = &str_empty;
			arg_info[i].usage = 6; // PROPERTY_USAGE_DEFAULT
			arg_meta[i] = method->arg_types[i] == T_FLOAT
					? GDEXTENSION_METHOD_ARGUMENT_METADATA_REAL_IS_DOUBLE
					: GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
		}
		GDExtensionPropertyInfo return_info = {
			GDEXTENSION_VARIANT_TYPE_INT, &sn_empty, &sn_empty, 0, &str_empty, 6
		};
		GDExtensionClassMethodInfo info;
		memset(&info, 0, sizeof(info));
		info.name = &method->sn_name;
		info.method_userdata = method;
		info.call_func = method_call;
		info.ptrcall_func = method_ptrcall;
		info.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
		info.has_return_value = method->ret == RETURN_INT;
		info.return_value_info = info.has_return_value ? &return_info : NULL;
		info.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
		info.argument_count = method->argc;
		info.arguments_info = method->argc > 0 ? arg_info : NULL;
		info.arguments_metadata = method->argc > 0 ? arg_meta : NULL;
		register_method(library, &sn_class, &info);
	}
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	string_name_new(&sn_class, "NullrouteNative");
	string_name_new(&sn_parent, "Object");
	string_name_new(&sn_empty, "");
	string_new(&str_empty, "");
	GDExtensionClassCreationInfo6 info;
	memset(&info, 0, sizeof(info));
	info.is_abstract = 1;
	info.is_exposed = 1;
	info.free_instance_func = free_instance;
	register_class(library, &sn_class, &sn_parent, &info);
	register_methods();
	nr_backend_init();
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	unregister_class(library, &sn_class);
	for (size_t m = 0; m < METHOD_COUNT; m++) {
		string_name_destroy(&methods[m].sn_name);
		for (uint32_t i = 0; i < methods[m].argc; i++) {
			string_name_destroy(&methods[m].sn_args[i]);
		}
	}
	string_name_destroy(&sn_class);
	string_name_destroy(&sn_parent);
	string_name_destroy(&sn_empty);
	string_destroy(&str_empty);
}

#if defined(_WIN32)
#define NR_EXPORT __declspec(dllexport)
#else
#define NR_EXPORT __attribute__((visibility("default")))
#endif

NR_EXPORT GDExtensionBool nullroute_native_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	get_proc = p_get_proc_address;
	library = p_library;
	string_name_new = (GDExtensionInterfaceStringNameNewWithUtf8Chars)get_proc("string_name_new_with_utf8_chars");
	string_new = (GDExtensionInterfaceStringNewWithUtf8Chars)get_proc("string_new_with_utf8_chars");
	string_to_utf8 = (GDExtensionInterfaceStringToUtf8Chars)get_proc("string_to_utf8_chars");
	get_from_type = (GDExtensionInterfaceGetVariantFromTypeConstructor)get_proc("get_variant_from_type_constructor");
	get_to_type = (GDExtensionInterfaceGetVariantToTypeConstructor)get_proc("get_variant_to_type_constructor");
	get_destructor = (GDExtensionInterfaceVariantGetPtrDestructor)get_proc("variant_get_ptr_destructor");
	variant_get_type = (GDExtensionInterfaceVariantGetType)get_proc("variant_get_type");
	register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get_proc("classdb_register_extension_class6");
	register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get_proc("classdb_register_extension_class_method");
	unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get_proc("classdb_unregister_extension_class");
	if (!string_name_new || !string_new || !string_to_utf8 || !get_from_type || !get_to_type ||
			!get_destructor || !variant_get_type || !register_class || !register_method ||
			!unregister_class) {
		return 0;
	}
	string_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_STRING);
	int_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_INT);
	float_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
	variant_from_int = get_from_type(GDEXTENSION_VARIANT_TYPE_INT);
	string_destroy = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	string_name_destroy = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r_initialization->userdata = NULL;
	r_initialization->initialize = initialize;
	r_initialization->deinitialize = deinitialize;
	return 1;
}
