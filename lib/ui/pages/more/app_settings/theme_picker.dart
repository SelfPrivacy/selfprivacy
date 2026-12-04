part of 'app_settings.dart';

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({super.key});

  @override
  Widget build(final BuildContext context) {
    final appController = InheritedAppController.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          title: Text(
            context.tr('application_settings.system_theme_mode_title'),
          ),
          subtitle: Text(
            context.tr('application_settings.system_theme_mode_description'),
          ),
          value: appController.systemThemeModeActive,
          onChanged: (final newValue) =>
              appController.setSystemThemeModeFlag(useSystem: newValue),
        ),
        SwitchListTile.adaptive(
          title: Text(context.tr('application_settings.dark_theme_title')),
          subtitle: Text(
            context.tr('application_settings.change_application_theme'),
          ),
          value: appController.darkThemeModeActive,
          onChanged: appController.systemThemeModeActive
              ? null
              : (final newValue) =>
                    appController.setDarkThemeModeFlag(useDark: newValue),
        ),
      ],
    );
  }
}
