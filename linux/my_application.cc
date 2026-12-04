#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void configure_compact_header_bar(GtkHeaderBar* header_bar) {
  //don't reserve space for subtitle.
  gtk_header_bar_set_has_subtitle(header_bar, FALSE);
  gtk_style_context_add_class(
      gtk_widget_get_style_context(GTK_WIDGET(header_bar)),
      "selfprivacy-compact-header");

  constexpr char css[] =
      "headerbar.selfprivacy-compact-header {"
      "  min-height: 28px; padding-top: 2px; padding-bottom: 2px;"
      "}"
      "headerbar.selfprivacy-compact-header button.titlebutton {"
      "  min-height: 24px; padding-top: 0; padding-bottom: 0;"
      "}";
  g_autoptr(GtkCssProvider) provider = gtk_css_provider_new();
  g_autoptr(GError) error = nullptr;
  if (!gtk_css_provider_load_from_data(provider, css, -1, &error)) {
    g_warning("(SelfPrivacy) Failed to load compact header bar CSS: %s", error->message);
    return;
  }

  gtk_style_context_add_provider_for_screen(
      gtk_widget_get_screen(GTK_WIDGET(header_bar)),
      GTK_STYLE_PROVIDER(provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
}

static void handle_window_theme(FlMethodChannel*, FlMethodCall* call,
                                gpointer user_data) {
  if (g_strcmp0(fl_method_call_get_name(call), "setDark") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  FlValue* args = fl_method_call_get_args(call);
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_BOOL) {
    fl_method_call_respond_error(call, "invalid-argument", "Expected a boolean",
                                 nullptr, nullptr);
    return;
  }

  if (user_data != nullptr) {
    g_object_set(user_data, "gtk-application-prefer-dark-theme",
                 fl_value_get_bool(args), nullptr);
  }
  fl_method_call_respond_success(call, nullptr, nullptr);
}

static void register_window_theme(FlView* view, GtkSettings* settings) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "org.selfprivacy.app/window_theme", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      channel, handle_window_theme,
      settings != nullptr ? g_object_ref(settings) : nullptr,
      settings != nullptr ? g_object_unref : nullptr);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_header_bar_set_title(header_bar, "selfprivacy");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
    configure_compact_header_bar(header_bar);
    gtk_widget_show(GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "selfprivacy");
  }

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GtkSettings* settings =
      use_header_bar ? gtk_widget_get_settings(GTK_WIDGET(window)) : nullptr;
  register_window_theme(view, settings);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_show(GTK_WIDGET(window));
  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application, gchar*** arguments, int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
     g_warning("Failed to register: %s", error->message);
     *exit_status = 1;
     return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line = my_application_local_command_line;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     "flags", G_APPLICATION_NON_UNIQUE,
                                     nullptr));
}
